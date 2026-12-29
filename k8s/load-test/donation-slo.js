// Teste de carga do donation-service com os SLOs como critério de aprovação (k6).
//
// No cluster:  kubectl apply -k k8s/load-test   (Job "donation-load-test" no namespace application)
// Local:       docker run --rm -i --network host -e TARGET=http://localhost:8082 \
//                grafana/k6 run - < k8s/load-test/donation-slo.js
//
// Variáveis: TARGET (URL base), RATE (req/s, padrão 5), DURATION (padrão 10m)
import http from "k6/http";
import { check } from "k6";

const TARGET = __ENV.TARGET || "http://donation-service.application.svc.cluster.local";
const RATE = parseInt(__ENV.RATE || "5", 10);
const DURATION = __ENV.DURATION || "10m";

export const options = {
  scenarios: {
    donations: {
      executor: "constant-arrival-rate",
      rate: RATE,
      timeUnit: "1s",
      duration: DURATION,
      preAllocatedVUs: 10,
      maxVUs: 50,
    },
  },
  // Mesmos objetivos do SLO (docs/sre/README.md): o teste falha se violar o SLO
  thresholds: {
    "http_req_failed{endpoint:donations}": ["rate<0.001"], // disponibilidade ≥ 99,9%
    "http_req_duration{endpoint:donations}": ["p(99)<300"], // 99% em até 300 ms
  },
  summaryTrendStats: ["avg", "p(90)", "p(95)", "p(99)", "max"],
};

const headers = { "Content-Type": "application/json" };

export default function () {
  // 85% doações novas (caminho crítico), 15% consultas
  if (Math.random() < 0.85) {
    const body = JSON.stringify({
      ngo_id: 1 + Math.floor(Math.random() * 20),
      amount: Math.round((10 + Math.random() * 490) * 100) / 100,
      donor_name: `Doador k6 ${__VU}-${__ITER}`,
    });
    const res = http.post(`${TARGET}/donations`, body, { headers, tags: { endpoint: "donations" } });
    check(res, { "doação registrada (201)": (r) => r.status === 201 });
  } else {
    const res = http.get(`${TARGET}/donations`, { tags: { endpoint: "donations" } });
    check(res, { "listagem ok (200)": (r) => r.status === 200 });
  }
}
