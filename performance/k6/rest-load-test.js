import http from 'k6/http';
import { check, sleep } from 'k6';
import { Rate, Trend } from 'k6/metrics';

const BASE_URL = __ENV.BASE_URL || 'http://localhost:8989';
const ADMIN_EMAIL = __ENV.PERF_ADMIN_EMAIL || 'admin@gmail.com';
const CLIENT_EMAIL = __ENV.PERF_CLIENT_EMAIL || 'user@gmail.com';
const PASSWORD = __ENV.PERF_PASSWORD || 'Ad123456!';

const readDuration = new Trend('read_api_duration', true);
const apiSuccessRate = new Rate('api_success_rate');

export const options = {
  stages: [
    { duration: '30s', target: 25 },
    { duration: '2m', target: 50 },
    { duration: '30s', target: 0 },
  ],
  thresholds: {
    http_req_duration: ['p(95)<500'],
    read_api_duration: ['p(95)<500'],
    http_req_failed: ['rate<0.01'],
    api_success_rate: ['rate>=0.99'],
    http_reqs: ['rate>=50'],
  },
};

function login(email, role) {
  const res = http.post(
    `${BASE_URL}/auth/login`,
    JSON.stringify({
      email,
      password: PASSWORD,
      deviceId: `k6-${role}-setup`,
      deviceName: 'k6 Load Test',
      platform: 'web',
      role,
      rememberMe: false,
    }),
    { headers: { 'Content-Type': 'application/json' } },
  );
  if (res.status !== 200) {
    throw new Error(`Login failed for ${role} (${email}): HTTP ${res.status}`);
  }
  return res.json('data.access_token');
}

export function setup() {
  return {
    adminToken: login(ADMIN_EMAIL, 'admin'),
    clientToken: login(CLIENT_EMAIL, 'client'),
  };
}

export default function (data) {
  const clientHeaders = { Authorization: `Bearer ${data.clientToken}` };
  const adminHeaders = { Authorization: `Bearer ${data.adminToken}` };

  const requests = [
    ['GET', `${BASE_URL}/news`, null, {}],
    ['GET', `${BASE_URL}/reports/feed?page=1&size=10`, null, { headers: clientHeaders }],
    ['GET', `${BASE_URL}/reports/map?min_lat=10.7&max_lat=10.9&min_lng=106.6&max_lng=106.8&filter=all`, null, { headers: clientHeaders }],
    ['GET', `${BASE_URL}/reports/density?south=10.7&north=10.9&west=106.6&east=106.8&timeframe=all`, null, { headers: clientHeaders }],
    ['GET', `${BASE_URL}/admin/home/overview`, null, { headers: adminHeaders }],
  ];

  const responses = http.batch(requests);
  for (const res of responses) {
    readDuration.add(res.timings.duration);
    const ok = check(res, { 'status is 200': (r) => r.status === 200 });
    apiSuccessRate.add(ok);
  }
  sleep(0.5);
}

export function teardown(data) {
  http.post(`${BASE_URL}/auth/logout`, null, { headers: { Authorization: `Bearer ${data.adminToken}` } });
  http.post(`${BASE_URL}/auth/logout`, null, { headers: { Authorization: `Bearer ${data.clientToken}` } });
}
