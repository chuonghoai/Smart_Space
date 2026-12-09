import http from 'k6/http';
import ws from 'k6/ws';
import { check } from 'k6';
import { Rate, Trend } from 'k6/metrics';

const BASE_URL = __ENV.BASE_URL || 'http://localhost:8989';
const WS_URL = BASE_URL.replace(/^http/, 'ws') + '/ws';
const CLIENT_EMAIL = __ENV.PERF_CLIENT_EMAIL || 'user@gmail.com';
const PASSWORD = __ENV.PERF_PASSWORD || 'Ad123456!';

const wsStompConnectMs = new Trend('ws_stomp_connect_ms', true);
const wsStompDeliveryMs = new Trend('ws_stomp_delivery_ms', true);
const wsReconnectSuccessRate = new Rate('ws_stomp_success_rate');

export const options = {
  vus: 50,
  duration: '2m',
  thresholds: {
    ws_stomp_connect_ms: ['p(95)<500'],
    ws_stomp_delivery_ms: ['p(95)<300'],
    ws_stomp_success_rate: ['rate>=0.99'],
  },
};

export default function () {
  const devPrimary = `k6-ws-a-${__VU}-${__ITER}`;
  const devTarget = `k6-ws-b-${__VU}-${__ITER}`;

  const login = (deviceId) => {
    const res = http.post(
      `${BASE_URL}/auth/login`,
      JSON.stringify({
        email: CLIENT_EMAIL,
        password: PASSWORD,
        deviceId,
        deviceName: 'k6 WS Bench',
        platform: 'web',
        role: 'client',
        rememberMe: false,
      }),
      { headers: { 'Content-Type': 'application/json' } },
    );
    return res.status === 200 ? res.json('data.access_token') : null;
  };

  const tokenA = login(devPrimary);
  const tokenB = login(devTarget);
  if (!tokenA || !tokenB) {
    wsReconnectSuccessRate.add(false);
    return;
  }

  let delivered = false;
  const connectStart = Date.now();
  let triggerStart = 0;

  const res = ws.connect(WS_URL, {}, (socket) => {
    socket.on('open', () => {
      socket.send(`CONNECT\naccept-version:1.2\nheart-beat:10000,10000\nAuthorization:Bearer ${tokenB}\n\n\u0000`);
    });

    socket.on('message', (data) => {
      if (data.includes('CONNECTED')) {
        wsStompConnectMs.add(Date.now() - connectStart);
        socket.send('SUBSCRIBE\nid:sub-session\ndestination:/user/queue/session\n\n\u0000');
        socket.setTimeout(() => {
          triggerStart = Date.now();
          http.del(`${BASE_URL}/auth/sessions/${devTarget}`, null, {
            headers: { Authorization: `Bearer ${tokenA}` },
          });
        }, 150);
      } else if (data.includes('SESSION_REVOKED') && data.includes(devTarget)) {
        delivered = true;
        if (triggerStart > 0) {
          wsStompDeliveryMs.add(Date.now() - triggerStart);
        }
        socket.send('DISCONNECT\n\n\u0000');
        socket.close();
      }
    });

    socket.setTimeout(() => {
      socket.close();
    }, 5000);
  });

  const ok = check(res, { 'status is 101': (r) => r && r.status === 101 }) && delivered;
  wsReconnectSuccessRate.add(ok);

  http.post(`${BASE_URL}/auth/logout`, null, { headers: { Authorization: `Bearer ${tokenA}` } });
}
