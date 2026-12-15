#!/usr/bin/env bash
# Teste de fumaça do docker-compose: docker compose up -d --build --wait && ./scripts/smoke-test.sh
set -euo pipefail

json='Content-Type: application/json'
check() { # nome comando...
  local name=$1; shift
  if "$@" >/dev/null; then echo "OK   $name"; else echo "FALHA $name"; exit 1; fi
}

for port in 8081 8082 8083; do
  check "health :$port" curl -fsS "http://localhost:$port/health"
done

check "ngo: cadastrar" curl -fsS -H "$json" -d '{"name":"ONG Teste","email":"smoke@teste.org","cause":"Educação","city":"Osasco"}' http://localhost:8081/ngos
check "ngo: listar" curl -fsS http://localhost:8081/ngos
check "doação: registrar (publica no SQS)" curl -fsS -H "$json" -d '{"ngo_id":1,"amount":50.5,"donor_name":"Maria"}' http://localhost:8082/donations
check "doação: listar" curl -fsS http://localhost:8082/donations
check "voluntário: inscrever" curl -fsS -H "$json" -d '{"name":"João","email":"joao@teste.org","ngo_id":1}' http://localhost:8083/volunteers
check "voluntário: listar" curl -fsS http://localhost:8083/volunteers/1
echo "Tudo certo."
