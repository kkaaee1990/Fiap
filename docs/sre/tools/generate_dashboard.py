"""Gera o dashboard SRE (SLOs e consumo do Error Budget) do donation-service.

Uso (na raiz do repositório):
  python3 docs/sre/tools/generate_dashboard.py          → grava o JSON e atualiza o ConfigMap em dashboards.yaml
  python3 docs/sre/tools/generate_dashboard.py --check  → falha se os arquivos estiverem desatualizados (CI)
"""

import json
import sys

DS = {"type": "prometheus", "uid": "prometheus"}
SVC = 'service="donation-service"'
JSON_FILE = "eks/grafana/dashboards/sre-slo-error-budget.json"
CM_FILE = "eks/grafana/dashboards.yaml"
CM_HEADER = """apiVersion: v1
kind: ConfigMap
metadata:
  name: grafana-dashboard-sre-slo
  namespace: monitoring
  labels:
    grafana_dashboard: "1"
  annotations:
    grafana_folder: "SolidaryTech - Phase 5"
data:
  sre-slo-error-budget.json: |
"""

_id = 0


def pid():
    global _id
    _id += 1
    return _id


def target(expr, legend="", ref="A", instant=False, fmt="time_series"):
    return {"datasource": DS, "expr": expr, "legendFormat": legend, "refId": ref,
            "instant": instant, "range": not instant, "format": fmt}


def thresholds(*steps):
    return {"mode": "absolute", "steps": [{"color": c, "value": v} for c, v in steps]}


def row(title, y, collapsed=False, panels=None):
    return {"type": "row", "id": pid(), "title": title, "collapsed": collapsed,
            "gridPos": {"h": 1, "w": 24, "x": 0, "y": y}, "panels": panels or []}


def stat(title, expr, x, y, w=4, h=5, unit="percentunit", decimals=3, steps=None, desc="", graph="none"):
    return {"type": "stat", "id": pid(), "title": title, "description": desc, "datasource": DS,
            "gridPos": {"h": h, "w": w, "x": x, "y": y},
            "targets": [target(expr, instant=True)],
            "options": {"reduceOptions": {"calcs": ["lastNotNull"], "fields": "", "values": False},
                        "colorMode": "background", "graphMode": graph, "textMode": "value",
                        "justifyMode": "center", "orientation": "auto"},
            "fieldConfig": {"defaults": {"unit": unit, "decimals": decimals,
                                         "noValue": "sem tráfego",
                                         "thresholds": steps or thresholds(("green", None))},
                            "overrides": []}}


def gauge(title, expr, x, y, desc=""):
    return {"type": "gauge", "id": pid(), "title": title, "description": desc, "datasource": DS,
            "gridPos": {"h": 5, "w": 4, "x": x, "y": y},
            "targets": [target(expr, instant=True)],
            "options": {"reduceOptions": {"calcs": ["lastNotNull"], "fields": "", "values": False},
                        "showThresholdLabels": False, "showThresholdMarkers": True},
            "fieldConfig": {"defaults": {"unit": "percentunit", "decimals": 1, "min": 0, "max": 1,
                                         "noValue": "sem tráfego",
                                         "thresholds": thresholds(("red", None), ("orange", 0.25),
                                                                  ("yellow", 0.5), ("green", 0.75))},
                            "overrides": []}}


def timeseries(title, targets, x, y, w=12, h=8, unit="percentunit", desc="", steps=None,
               threshold_style="off", min_=None, max_=None, decimals=None):
    defaults = {"unit": unit, "custom": {"lineWidth": 2, "fillOpacity": 10, "showPoints": "never",
                                         "spanNulls": True,
                                         "thresholdsStyle": {"mode": threshold_style}},
                "thresholds": steps or thresholds(("green", None))}
    if min_ is not None:
        defaults["min"] = min_
    if max_ is not None:
        defaults["max"] = max_
    if decimals is not None:
        defaults["decimals"] = decimals
    return {"type": "timeseries", "id": pid(), "title": title, "description": desc, "datasource": DS,
            "gridPos": {"h": h, "w": w, "x": x, "y": y}, "targets": targets,
            "options": {"legend": {"displayMode": "table", "placement": "bottom",
                                   "calcs": ["lastNotNull", "max"]},
                        "tooltip": {"mode": "multi", "sort": "desc"}},
            "fieldConfig": {"defaults": defaults, "overrides": []}}


def build():
    panels = []
    y = 0
    panels.append(row("🎯 Objetivos — janela de 30 dias", y)); y += 1
    panels += [
        stat("Disponibilidade (30d) · SLO 99,9%",
             f'1 - slo:sli_error:ratio_rate30d{{{SVC},slo="availability"}}', 0, y,
             steps=thresholds(("red", None), ("green", 0.999)),
             desc="SLI: % de requisições em /donations sem resposta 5xx (30 dias)."),
        stat("Latência ≤ 300 ms (30d) · SLO 99%",
             f'1 - slo:sli_error:ratio_rate30d{{{SVC},slo="latency"}}', 4, y,
             steps=thresholds(("red", None), ("green", 0.99)),
             desc="SLI: % de requisições em /donations atendidas em até 300 ms (30 dias)."),
        gauge("Error Budget restante · disponibilidade",
              f'slo:error_budget_remaining:ratio{{{SVC},slo="availability"}}', 8, y,
              desc="1 − (erros observados ÷ erros permitidos). 0% = SLO violado."),
        gauge("Error Budget restante · latência",
              f'slo:error_budget_remaining:ratio{{{SVC},slo="latency"}}', 12, y),
        stat("Indisponibilidade ainda permitida",
             f'clamp_min(slo:error_budget_remaining:ratio{{{SVC},slo="availability"}}, 0) * 43.2', 16, y,
             unit="m", decimals=1,
             steps=thresholds(("red", None), ("orange", 10.8), ("green", 21.6)),
             desc="Budget de 0,1% em 30 dias = 43,2 minutos. Quanto ainda resta neste mês."),
        stat("Burn rate atual (1h) · disponibilidade",
             f'slo:burn_rate:ratio_rate1h{{{SVC},slo="availability"}}', 20, y,
             unit="x", decimals=2, graph="area",
             steps=thresholds(("green", None), ("yellow", 1), ("orange", 6), ("red", 14.4)),
             desc="1x = consome exatamente o budget em 30 dias. 14,4x dispara page (2% do budget em 1h)."),
    ]
    y += 5
    panels.append(row("🔥 Consumo do Error Budget", y)); y += 1
    panels += [
        timeseries("Error Budget restante (30 dias)", [
            target(f'slo:error_budget_remaining:ratio{{{SVC},slo="availability"}}', "Disponibilidade", "A"),
            target(f'slo:error_budget_remaining:ratio{{{SVC},slo="latency"}}', "Latência", "B")],
            0, y, w=8, max_=1, steps=thresholds(("red", None), ("transparent", 0)),
            threshold_style="line",
            desc="Queda contínua = budget sendo consumido. Abaixo de 0 o SLO foi violado (congelar deploys)."),
        timeseries("Burn rate · disponibilidade", [
            target(f'slo:burn_rate:ratio_rate1h{{{SVC},slo="availability"}}', "1h", "A"),
            target(f'slo:burn_rate:ratio_rate6h{{{SVC},slo="availability"}}', "6h", "B"),
            target(f'slo:burn_rate:ratio_rate3d{{{SVC},slo="availability"}}', "3d", "C")],
            8, y, w=8, unit="x", decimals=1, min_=0,
            steps=thresholds(("green", None), ("yellow", 1), ("orange", 6), ("red", 14.4)),
            threshold_style="line",
            desc="Linhas: 1x (ticket em 3d), 6x (page em 6h) e 14,4x (page em 1h)."),
        timeseries("Burn rate · latência", [
            target(f'slo:burn_rate:ratio_rate1h{{{SVC},slo="latency"}}', "1h", "A"),
            target(f'slo:burn_rate:ratio_rate6h{{{SVC},slo="latency"}}', "6h", "B"),
            target(f'slo:burn_rate:ratio_rate3d{{{SVC},slo="latency"}}', "3d", "C")],
            16, y, w=8, unit="x", decimals=1, min_=0,
            steps=thresholds(("green", None), ("yellow", 1), ("orange", 6), ("red", 14.4)),
            threshold_style="line"),
    ]
    y += 8
    panels.append(row("📏 SLIs em tempo real e alertas", y)); y += 1
    panels += [
        timeseries("SLI de disponibilidade (5 min) vs SLO", [
            target(f'1 - slo:sli_error:ratio_rate5m{{{SVC},slo="availability"}}', "SLI 5m", "A"),
            target(f'slo:objective:ratio{{{SVC},slo="availability"}}', "SLO 99,9%", "B")],
            0, y, w=8, decimals=3, max_=1),
        timeseries("SLI de latência (5 min) vs SLO", [
            target(f'1 - slo:sli_error:ratio_rate5m{{{SVC},slo="latency"}}', "SLI 5m", "A"),
            target(f'slo:objective:ratio{{{SVC},slo="latency"}}', "SLO 99%", "B")],
            8, y, w=8, decimals=3, max_=1),
        {"type": "table", "id": pid(), "title": "Alertas de SLO ativos", "datasource": DS,
         "description": "Alertas do Prometheus para o donation-service (detalhes e runbook no Alertmanager).",
         "gridPos": {"h": 8, "w": 8, "x": 16, "y": y},
         "targets": [target(f'ALERTS{{{SVC},alertstate=~"firing|pending"}}', ref="A",
                            instant=True, fmt="table")],
         "options": {"showHeader": True, "cellHeight": "sm"},
         "fieldConfig": {"defaults": {"noValue": "Nenhum alerta ativo ✅"}, "overrides": []},
         "transformations": [{"id": "organize", "options": {
             "excludeByName": {"Time": True, "Value": True, "__name__": True, "team": True,
                               "service": True},
             "renameByName": {"alertname": "Alerta", "alertstate": "Estado",
                              "severity": "Severidade", "slo": "SLO"}}}]},
    ]
    y += 8
    context = [
        timeseries("Tráfego e erros 5xx (req/s)", [
            target(f'sum(rate(http_requests_total{{{SVC},path="/donations"}}[5m]))', "total", "A"),
            target(f'sum(rate(http_requests_total{{{SVC},path="/donations",status=~"5.."}}[5m]))',
                   "5xx", "B")], 0, y + 1, w=12, unit="reqps", decimals=2),
        timeseries("Latência p95 / p99", [
            target('histogram_quantile(0.95, sum by (le) (rate(http_request_duration_seconds_bucket'
                   f'{{{SVC},path="/donations"}}[5m])))', "p95", "A"),
            target('histogram_quantile(0.99, sum by (le) (rate(http_request_duration_seconds_bucket'
                   f'{{{SVC},path="/donations"}}[5m])))', "p99", "B")],
            12, y + 1, w=12, unit="s", decimals=3,
            steps=thresholds(("green", None), ("red", 0.3)), threshold_style="line"),
    ]
    panels.append(row("🔎 Contexto do hot path (Golden Signals)", y, collapsed=True, panels=context))

    return {
        "uid": "solidarytech-sre-slo",
        "title": "SolidaryTech · SRE — SLOs e Error Budget (donation-service)",
        "description": "SLOs de disponibilidade (99,9%) e latência (99% ≤ 300 ms) do donation-service. "
                       "Definições em docs/sre/README.md.",
        "tags": ["solidarytech", "sre", "slo", "error-budget"],
        "timezone": "browser",
        "editable": True,
        "graphTooltip": 1,
        "refresh": "30s",
        "time": {"from": "now-24h", "to": "now"},
        "schemaVersion": 39,
        "version": 1,
        "links": [],
        "templating": {"list": []},
        "annotations": {"list": [
            {"builtIn": 1, "datasource": {"type": "grafana", "uid": "-- Grafana --"}, "enable": True,
             "hide": True, "iconColor": "rgba(0, 211, 255, 1)", "name": "Annotations & Alerts",
             "type": "dashboard"},
            {"datasource": DS, "enable": True, "iconColor": "purple", "name": "Deploys (Argo CD)",
             "expr": 'changes(kube_deployment_status_observed_generation{namespace="application",'
                     'deployment="donation-service"}[2m]) > 0',
             "step": "60s", "titleFormat": "Deploy do donation-service",
             "textFormat": "Nova geração do Deployment (rollout)"}]},
        "panels": panels,
    }


def render():
    text = json.dumps(build(), indent=2, ensure_ascii=False) + "\n"
    cm_body = "".join(("    " + line) if line.strip() else line for line in text.splitlines(True))
    return text, cm_body


if __name__ == "__main__":
    text, cm_body = render()
    cm = open(CM_FILE, encoding="utf-8").read()
    head = cm[: cm.index(CM_HEADER)]
    new_cm = head + CM_HEADER + cm_body
    if "--check" in sys.argv:
        if open(JSON_FILE, encoding="utf-8").read() != text or cm != new_cm:
            sys.exit("Dashboard SRE desatualizado: rode python3 docs/sre/tools/generate_dashboard.py")
        print("Dashboard SRE em dia.")
    else:
        open(JSON_FILE, "w", encoding="utf-8").write(text)
        open(CM_FILE, "w", encoding="utf-8").write(new_cm)
        print("Dashboard SRE atualizado.")
