#!/usr/bin/env bash
# Teste de fumaça do docker-compose:
#   docker compose -f docker/docker-compose.yml up -d --build --wait && ./scripts/smoke-test.sh
# Confere status HTTP, conteúdo das respostas e a entrega do evento no SQS.
set -uo pipefail

json='Content-Type: application/json'
fail=0

ok()   { echo "OK     $1"; }
nok()  { echo "FALHA  $1"; fail=1; }

# expect <nome> <trecho esperado na resposta> <curl args...>
expect() {
  local name=$1 want=$2; shift 2
  local body
  if body=$(curl -fsS "$@" 2>&1) && grep -q -- "$want" <<<"$body"; then
    ok "$name"
  else
    nok "$name (esperado conter '$want'; resposta: ${body:0:300})"
  fi
}

for port in 8081 8082 8083; do
  expect "health :$port" '"status":"ok"' "http://localhost:$port/health"
done

expect "ngo: cadastrar"  '"email":"smoke@teste.org"' -H "$json" -d '{"name":"ONG Teste","email":"smoke@teste.org","cause":"Educacao","city":"Osasco"}' http://localhost:8081/ngos
expect "ngo: listar"     'smoke@teste.org'            http://localhost:8081/ngos
code=$(curl -s -o /dev/null -w '%{http_code}' -H "$json" -d '{"name":"ONG Teste","email":"smoke@teste.org","cause":"Educacao","city":"Osasco"}' http://localhost:8081/ngos)
[ "$code" = 409 ] && ok "ngo: e-mail duplicado retorna 409" || nok "ngo: e-mail duplicado deveria retornar 409 (retornou $code)"

expect "doacao: registrar"  '"status":"APPROVED"' -H "$json" -d '{"ngo_id":1,"amount":50.5,"donor_name":"Maria"}' http://localhost:8082/donations
expect "doacao: listar"     'Maria'               http://localhost:8082/donations

expect "voluntario: inscrever" '"ngo_id":1' -H "$json" -d '{"name":"Joao","email":"joao@teste.org","ngo_id":1}' http://localhost:8083/volunteers
expect "voluntario: listar"    'joao@teste.org' http://localhost:8083/volunteers/1

# Métricas Prometheus com os nomes consultados pelos dashboards (SRE / Golden Metrics)
expect "metricas: donation-service" 'http_requests_total{method="POST",path="/donations",status="201"}' http://localhost:8082/metrics
expect "metricas: ngo-service"      'flask_http_request_total{method="POST",status="201"}'                http://localhost:8081/metrics
expect "metricas: volunteer-service" 'flask_http_request_total{method="POST",status="201"}'               http://localhost:8083/metrics

# O evento é publicado em segundo plano: aguarda até 20s a mensagem aparecer na fila.
queue='http://localhost:9324/000000000000/solidarytech-donations'
for _ in $(seq 1 20); do
  attrs=$(curl -fsS "$queue?Action=GetQueueAttributes&AttributeName.1=ApproximateNumberOfMessages" 2>/dev/null || true)
  if grep -Eq '<Value>[1-9][0-9]*</Value>' <<<"$attrs"; then
    ok "sqs: evento da doacao chegou na fila"; seen=1; break
  fi
  sleep 1
done
[ "${seen:-0}" = 1 ] || nok "sqs: nenhuma mensagem na fila apos 20s (resposta: ${attrs:0:300})"

if [ "$fail" -eq 0 ]; then echo "Tudo certo."; else echo "Houve falhas."; exit 1; fi
