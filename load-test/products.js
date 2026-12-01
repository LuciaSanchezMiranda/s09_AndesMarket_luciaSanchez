import http from 'k6/http';
import { check, sleep } from 'k6';
import { Trend } from 'k6/metrics';
const latency = new Trend('andes_api_latency');
export const options = { duration: '3m', vus: 30, thresholds: { http_req_failed: ['rate<0.05'] } };
export default function () {
  const response = http.get(`${__ENV.BASE_URL}/api/products`);
  latency.add(response.timings.duration);
  check(response, { 'GET /api/products responde 200': (r) => r.status === 200 });
  sleep(0.2);
}
