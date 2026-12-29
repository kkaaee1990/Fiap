# Game day: evidenciar o MTTR do donation-service

Simula uma falha real, mede detecção e recuperação e gera os prints do relatório.
Anote o horário de cada marco **(M1 a M5)**.

## Antes de começar

- [ ] `donation-service` e `github-webhook` **Synced/Healthy** no Argo CD
- [ ] Secret `github-webhook-secrets` com um `GH_PAT` válido (escopo `repo`), em base64
- [ ] Runner self-hosted **Idle** no GitHub e secrets `*_PRD` cadastrados
- [ ] Pelo menos um pod do `donation-service` ativo. O KEDA está com `minReplicaCount: 0` e pode
      zerar os pods com a fila vazia; use `1` durante a demonstração
- [ ] No Prometheus, `http_requests_total{service="donation-service"}` retorna dados

## Roteiro

1. **Gere tráfego** por toda a demonstração e espere 5 minutos com o SLI em 100%:

   ```bash
   kubectl run carga -n application --image=curlimages/curl --restart=Never -- sh -c \
     'while true; do curl -s -o /dev/null -X POST http://donation-service-svc:8082/donations \
      -H "Content-Type: application/json" -d "{\"ngo_id\":1,\"amount\":10,\"donor_name\":\"Game day\"}"; sleep 0.5; done'
   ```

2. **M1, início da falha.** Retire a permissão de escrita no banco. Toda doação passa a responder 500:

   ```bash
   psql "host=$RDSHOST02 port=5432 dbname=donation_db user=donation_service" \
     -c 'REVOKE INSERT ON donations FROM donation_service;'
   ```

3. **M2, alerta disparado.** `DonationServiceHigh5xx` passa de *pending* para *firing* no Prometheus.
4. **M3, resposta automática.** O workflow *Self Automation* roda e reinicia o serviço. O resumo da
   execução mostra o tempo entre o disparo e o fim do restart.
5. **M4, causa encontrada.** O erro continua, porque a causa está no banco. No Loki, abra um log com
   `erro ao salvar doação` e siga o `trace_id` até o Tempo: o span `db insert` mostra `permission denied`.
6. **M5, recuperação.** Devolva a permissão e espere o SLI voltar a 100% e o alerta resolver:

   ```bash
   psql "host=$RDSHOST02 port=5432 dbname=donation_db user=donation_service" \
     -c 'GRANT INSERT ON donations TO donation_service;'
   kubectl delete pod carga -n application
   ```

## Contas

- **MTTD** = M2 − M1
- **Resposta automática** = M3 − M2
- **Diagnóstico** = M4 − M1
- **Tempo de recuperação** = M5 − M1

As doações criadas aqui têm `donor_name = 'Game day'`; apague-as no fim, se quiser.
