"""Gera as regras SLO do donation-service (recording + alerting) para o values.yaml do Prometheus."""
import sys

import yaml

SVC = "donation-service"
SEL = f'service="{SVC}",path="/donations"'
RUNBOOK = "https://github.com/kkaaee1990/Fiap/blob/main/docs/sre/runbooks"
SLOS = {
    # slo: (objetivo, expressão do "evento ruim" / total em [{w}])
    "availability": (0.999,
        f'(sum(rate(http_requests_total{{{SEL},status=~"5.."}}[{{w}}])) or vector(0))\n'
        f'/\nsum(rate(http_requests_total{{{SEL}}}[{{w}}]))'),
    "latency": (0.99,
        f'1 - (\n  sum(rate(http_request_duration_seconds_bucket{{{SEL},le="0.3"}}[{{w}}]))\n'
        f'  /\n  sum(rate(http_request_duration_seconds_count{{{SEL}}}[{{w}}]))\n)'),
}
SHORT = ["5m", "30m", "1h", "2h", "6h"]
LONG = ["1d", "3d", "30d"]

def sli_rules(windows):
    out = []
    for slo, (_, expr) in SLOS.items():
        for w in windows:
            out.append({"record": f"slo:sli_error:ratio_rate{w}",
                        "expr": expr.replace("{w}", w),
                        "labels": {"service": SVC, "slo": slo}})
    return out

recording = {"groups": [
    {"name": "slo-donation-service-sli-short", "interval": "30s", "rules": sli_rules(SHORT)},
    {"name": "slo-donation-service-sli-long", "interval": "5m", "rules": sli_rules(LONG)},
    {"name": "slo-donation-service-budget", "interval": "1m", "rules":
        [{"record": "slo:objective:ratio", "expr": str(obj), "labels": {"service": SVC, "slo": slo}}
         for slo, (obj, _) in SLOS.items()] + [
        {"record": "slo:error_budget_remaining:ratio",
         "expr": "1 - (\n  slo:sli_error:ratio_rate30d\n  /\n  on(service, slo) (1 - slo:objective:ratio)\n)"},
        {"record": "slo:burn_rate:ratio_rate1h",
         "expr": "slo:sli_error:ratio_rate1h / on(service, slo) (1 - slo:objective:ratio)"},
        {"record": "slo:burn_rate:ratio_rate6h",
         "expr": "slo:sli_error:ratio_rate6h / on(service, slo) (1 - slo:objective:ratio)"},
        {"record": "slo:burn_rate:ratio_rate3d",
         "expr": "slo:sli_error:ratio_rate3d / on(service, slo) (1 - slo:objective:ratio)"},
    ]},
]}

# Multi-window, multi-burn-rate (Google SRE Workbook, cap. 5)
BURNS = [
    # nome, fator, janela longa, janela curta, for, severidade, % do budget gasto
    ("FastBurn", 14.4, "1h", "5m", "2m", "critical", "2% do budget mensal em 1h"),
    ("SlowBurn", 6, "6h", "30m", "15m", "critical", "5% do budget mensal em 6h"),
    ("BudgetErosion", 1, "3d", "6h", "1h", "warning", "10% do budget mensal em 3 dias"),
]
alerts = []
for slo, (obj, _) in SLOS.items():
    budget = round(1 - obj, 6)
    pretty = {"availability": "Disponibilidade", "latency": "Latência"}[slo]
    for name, factor, lw, sw, for_, sev, desc in BURNS:
        thr = round(factor * budget, 6)
        alerts.append({
            "alert": f"DonationService{slo.capitalize()}{name}",
            "expr": (f'slo:sli_error:ratio_rate{lw}{{service="{SVC}",slo="{slo}"}} > {thr}\n'
                     f'and\nslo:sli_error:ratio_rate{sw}{{service="{SVC}",slo="{slo}"}} > {thr}'),
            "for": for_,
            "labels": {"severity": sev, "service": SVC, "slo": slo, "team": "sre"},
            "annotations": {
                "summary": f"{pretty} do donation-service consumindo o Error Budget {factor}x mais rápido que o sustentável",
                "description": (f"Burn rate > {factor}x nas janelas de {lw} e {sw} ({desc}). "
                                f"Taxa de eventos ruins em {lw}: {{{{ $value | humanizePercentage }}}} "
                                f"(SLO {obj*100:g}%)."),
                "runbook_url": f"{RUNBOOK}/slo-{slo}.md",
                "dashboard": "solidarytech-sre-slo",
            },
        })
alerts += [
    {"alert": "DonationServiceErrorBudgetLow",
     "expr": 'slo:error_budget_remaining:ratio{service="donation-service"} < 0.25',
     "for": "15m",
     "labels": {"severity": "warning", "service": SVC, "team": "sre"},
     "annotations": {
         "summary": "Error Budget do SLO {{ $labels.slo }} abaixo de 25%",
         "description": "Restam {{ $value | humanizePercentage }} do Error Budget de 30 dias. Política: priorizar confiabilidade e reduzir mudanças arriscadas.",
         "runbook_url": f"{RUNBOOK}/error-budget-policy.md"}},
    {"alert": "DonationServiceErrorBudgetExhausted",
     "expr": 'slo:error_budget_remaining:ratio{service="donation-service"} <= 0',
     "for": "5m",
     "labels": {"severity": "critical", "service": SVC, "team": "sre"},
     "annotations": {
         "summary": "Error Budget do SLO {{ $labels.slo }} esgotado",
         "description": "O SLO de 30 dias foi violado. Política: congelar deploys de features até o budget voltar a ficar positivo.",
         "runbook_url": f"{RUNBOOK}/error-budget-policy.md"}},
    # Sintomas que antecedem/explicam a queima do budget (ajudam no diagnóstico → MTTR)
    {"alert": "DonationServiceDown",
     "expr": 'sum(up{service="donation-service"}) == 0 or absent(up{service="donation-service"})',
     "for": "2m",
     "labels": {"severity": "critical", "service": SVC, "team": "sre"},
     "annotations": {
         "summary": "Nenhum pod do donation-service respondendo ao Prometheus",
         "description": "Todos os alvos de scrape do donation-service estão fora (ou não existem) há 2 minutos.",
         "runbook_url": f"{RUNBOOK}/donation-service-down.md"}},
    {"alert": "ApplicationPodCrashLooping",
     "expr": 'increase(kube_pod_container_status_restarts_total{namespace="application"}[15m]) > 3',
     "for": "5m",
     "labels": {"severity": "warning", "team": "sre"},
     "annotations": {
         "summary": "Pod {{ $labels.pod }} reiniciando repetidamente",
         "description": "{{ $value | humanize }} reinícios em 15 minutos no container {{ $labels.container }}.",
         "runbook_url": f"{RUNBOOK}/donation-service-down.md"}},
    {"alert": "ApplicationHPAMaxedOut",
     "expr": ('kube_horizontalpodautoscaler_status_current_replicas{namespace="application"}\n'
              '>= on(namespace, horizontalpodautoscaler)\n'
              'kube_horizontalpodautoscaler_spec_max_replicas{namespace="application"}'),
     "for": "15m",
     "labels": {"severity": "warning", "team": "sre"},
     "annotations": {
         "summary": "HPA {{ $labels.horizontalpodautoscaler }} no limite máximo de réplicas",
         "description": "Sem folga para novos picos de acesso há 15 minutos: avaliar maxReplicas ou capacidade dos nós.",
         "runbook_url": f"{RUNBOOK}/slo-latency.md"}},
]
alerting = {"groups": [{"name": "slo-donation-service-alerts", "rules": alerts}]}

class D(yaml.SafeDumper): pass
def _str(d, s):
    return d.represent_scalar("tag:yaml.org,2002:str", s, style="|" if "\n" in s else None)
D.add_representer(str, _str)
def dump(o): return yaml.dump(o, Dumper=D, sort_keys=False, allow_unicode=True, width=200)

VALUES = "eks/prometheus/values.yaml"
MARKER = "\nserverFiles:\n"


def render_block():
    def indent(text, n):
        return "\n".join((" " * n + line) if line else line for line in text.split("\n"))
    return ("serverFiles:\n  recording_rules.yml:\n" + indent(dump(recording).rstrip("\n"), 4)
            + "\n  alerting_rules.yml:\n" + indent(dump(alerting).rstrip("\n"), 4) + "\n")


if __name__ == "__main__":
    # Uso (na raiz do repositório):
    #   python3 docs/sre/tools/generate_rules.py          → reescreve o bloco serverFiles do values.yaml
    #   python3 docs/sre/tools/generate_rules.py --check  → falha se o values.yaml estiver desatualizado (CI)
    content = open(VALUES, encoding="utf-8").read()
    head = content[: content.index(MARKER) + 1]
    updated = head + render_block()
    if "--check" in sys.argv:
        if updated != content:
            sys.exit(f"{VALUES} desatualizado: rode python3 docs/sre/tools/generate_rules.py")
        print("Regras SLO em dia.")
    else:
        open(VALUES, "w", encoding="utf-8").write(updated)
        print(f"{VALUES} atualizado.")
