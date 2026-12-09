import crypto from 'node:crypto';
import { test, expect, loginViaApi, logoutViaApi } from '../fixtures/api.fixture';
import { PW_ENV } from '../config/env';

interface StompConnectResult {
  connectedFrame: string | null;
  errorOrClosed: string | null;
  latencyMs: number;
  receivedMessages: string[];
  close: () => void;
  subscribe: (id: string, destination: string) => void;
  waitForMessage: (needle: string, timeoutMs?: number) => Promise<{ frame: string; elapsedMs: number }>;
}

function openStompWebSocket(wsUrl: string, bearerToken: string | null): Promise<StompConnectResult> {
  return new Promise((resolve) => {
    const WsCtor = (globalThis as unknown as { WebSocket: new (url: string) => any }).WebSocket;
    if (!WsCtor) {
      resolve({
        connectedFrame: null,
        errorOrClosed: 'WebSocket global is unavailable in this Node runtime',
        latencyMs: 0,
        receivedMessages: [],
        close: () => {},
        subscribe: () => {},
        waitForMessage: async () => {
          throw new Error('WebSocket unavailable');
        },
      });
      return;
    }

    const ws = new WsCtor(wsUrl);
    const startedAt = performance.now();
    const receivedMessages: string[] = [];
    const waiters: Array<{ needle: string; started: number; ok: (v: { frame: string; elapsedMs: number }) => void }> = [];
    let settled = false;
    let buffer = '';

    const finishConnect = (connectedFrame: string | null, errorOrClosed: string | null) => {
      if (settled) return;
      settled = true;
      resolve({
        connectedFrame,
        errorOrClosed,
        latencyMs: performance.now() - startedAt,
        receivedMessages,
        close: () => {
          try {
            if (ws.readyState === 1) {
              ws.send('DISCONNECT\n\n\u0000');
            }
            ws.close();
          } catch {
            // ignore
          }
        },
        subscribe: (id: string, destination: string) => {
          ws.send(`SUBSCRIBE\nid:${id}\ndestination:${destination}\n\n\u0000`);
        },
        waitForMessage: (needle: string, timeoutMs = 5000) => {
          const existing = receivedMessages.find((m) => m.includes(needle));
          if (existing) {
            return Promise.resolve({ frame: existing, elapsedMs: 0 });
          }
          return new Promise((ok, fail) => {
            const t = setTimeout(() => fail(new Error(`Timeout waiting STOMP frame containing "${needle}"`)), timeoutMs);
            const waitStarted = performance.now();
            waiters.push({
              needle,
              started: waitStarted,
              ok: (val) => {
                clearTimeout(t);
                ok(val);
              },
            });
          });
        },
      });
    };

    const timer = setTimeout(() => {
      try {
        ws.close();
      } catch {
        // ignore
      }
      finishConnect(null, 'TIMEOUT');
    }, 5000);

    ws.addEventListener('open', () => {
      const headers = ['CONNECT', 'accept-version:1.2', 'heart-beat:10000,10000'];
      if (bearerToken) {
        headers.push(`Authorization:Bearer ${bearerToken}`);
      }
      ws.send(`${headers.join('\n')}\n\n\u0000`);
    });

    ws.addEventListener('message', (ev: { data: unknown }) => {
      buffer += String(ev.data ?? '');
      const parts = buffer.split('\u0000');
      buffer = parts.pop() ?? '';
      for (const raw of parts) {
        const frame = raw.trim();
        if (!frame) continue;
        if (frame.startsWith('CONNECTED')) {
          clearTimeout(timer);
          finishConnect(frame, null);
        } else if (frame.startsWith('ERROR')) {
          clearTimeout(timer);
          finishConnect(null, frame);
        } else {
          receivedMessages.push(frame);
          for (let i = waiters.length - 1; i >= 0; i--) {
            const w = waiters[i];
            if (frame.includes(w.needle)) {
              waiters.splice(i, 1);
              w.ok({ frame, elapsedMs: performance.now() - w.started });
            }
          }
        }
      }
    });

    ws.addEventListener('close', () => {
      clearTimeout(timer);
      finishConnect(null, 'CLOSED');
    });

    ws.addEventListener('error', () => {
      clearTimeout(timer);
      finishConnect(null, 'ERROR');
    });
  });
}

test.describe('Backend Security Matrix & WebSocket STOMP Realtime (Playwright)', () => {
  // Test Case ID: SMP-368
  // Description: Kiểm tra ma trận phân quyền RBAC trên các endpoint trọng yếu (/notifications/broadcast-test, /notifications/test, /admin/sos, /admin/auto-assign/config, /emergency-contacts).
  test('[SMP-368] Ma trận RBAC chặn Client và Staff truy cập các endpoint quản trị/nhạy cảm (403)', async ({ request }) => {
    const clientCreds = PW_ENV.getCredentials('client');
    const staffCreds = PW_ENV.getCredentials('staff');
    test.skip(!clientCreds || !staffCreds, 'Chưa cấu hình PW_CLIENT_* hoặc PW_STAFF_* trong biến môi trường');

    const clientLogin = await loginViaApi(request, {
      email: clientCreds!.email,
      password: clientCreds!.password,
      role: 'client',
    });
    const staffLogin = await loginViaApi(request, {
      email: staffCreds!.email,
      password: staffCreds!.password,
      role: 'staff',
    });

    try {
      const clientHeaders = { Authorization: `Bearer ${clientLogin.accessToken}` };
      const staffHeaders = { Authorization: `Bearer ${staffLogin.accessToken}` };

      expect((await request.post('/notifications/broadcast-test', { headers: clientHeaders })).status()).toBe(403);
      expect((await request.post('/notifications/test', { headers: clientHeaders })).status()).toBe(403);
      expect((await request.get('/admin/sos', { headers: clientHeaders })).status()).toBe(403);
      expect((await request.get('/admin/auto-assign/config', { headers: clientHeaders })).status()).toBe(403);

      expect((await request.post('/notifications/broadcast-test', { headers: staffHeaders })).status()).toBe(403);
      expect((await request.post('/notifications/test', { headers: staffHeaders })).status()).toBe(403);
      expect((await request.get('/emergency-contacts', { headers: staffHeaders })).status()).toBe(403);
      expect((await request.get('/sos/active', { headers: staffHeaders })).status()).toBe(403);
      expect((await request.get('/admin/sos', { headers: staffHeaders })).status()).toBe(403);
      expect((await request.get('/admin/auto-assign/config', { headers: staffHeaders })).status()).toBe(403);
    } finally {
      await logoutViaApi(request, clientLogin.accessToken);
      await logoutViaApi(request, staffLogin.accessToken);
    }
  });

  // Test Case ID: SMP-369
  // Description: Kiểm tra thu hồi phiên thiết bị từ xa qua DELETE /auth/sessions/{deviceId} vô hiệu hóa ngay Access Token của thiết bị bị thu hồi (401).
  test('[SMP-369] Thu hồi phiên thiết bị qua REST làm Access Token cũ trả về 401 ngay lập tức', async ({ request }) => {
    const clientCreds = PW_ENV.getCredentials('client');
    test.skip(!clientCreds, 'Chưa cấu hình PW_CLIENT_EMAIL / PW_CLIENT_PASSWORD trong biến môi trường');

    const deviceA = `pw-sess-a-${crypto.randomUUID()}`;
    const deviceB = `pw-sess-b-${crypto.randomUUID()}`;

    const loginDevice = async (deviceId: string) => {
      const res = await request.post('/auth/login', {
        data: {
          email: clientCreds!.email,
          password: clientCreds!.password,
          deviceId,
          deviceName: `Playwright ${deviceId}`,
          platform: 'web',
          role: 'client',
          rememberMe: false,
        },
      });
      expect(res.status()).toBe(200);
      const body = await res.json();
      return body.data.access_token as string;
    };

    const tokenA = await loginDevice(deviceA);
    const tokenB = await loginDevice(deviceB);

    try {
      const listRes = await request.get(`/auth/sessions?currentDeviceId=${deviceA}`, {
        headers: { Authorization: `Bearer ${tokenA}` },
      });
      expect(listRes.status()).toBe(200);
      const listText = await listRes.text();
      expect(listText).toContain(deviceB);

      const revokeRes = await request.delete(`/auth/sessions/${deviceB}`, {
        headers: { Authorization: `Bearer ${tokenA}` },
      });
      expect(revokeRes.status()).toBe(200);

      const meBAfter = await request.get('/auth/me', {
        headers: { Authorization: `Bearer ${tokenB}` },
      });
      expect(meBAfter.status()).toBe(401);
    } finally {
      await logoutViaApi(request, tokenA);
      await logoutViaApi(request, tokenB);
    }
  });

  // Test Case ID: SMP-370
  // Description: Kiểm tra kết nối WebSocket STOMP /ws từ chối token lỗi, xác thực JWT hợp lệ và đẩy sự kiện SESSION_REVOKED theo thời gian thực.
  test('[SMP-370] WebSocket STOMP /ws xác thực JWT và đẩy sự kiện SESSION_REVOKED tức thời', async ({ request }) => {
    const clientCreds = PW_ENV.getCredentials('client');
    test.skip(!clientCreds, 'Chưa cấu hình PW_CLIENT_EMAIL / PW_CLIENT_PASSWORD trong biến môi trường');

    const wsUrl = `${PW_ENV.backendUrl.replace(/^http/, 'ws')}/ws`;

    // 1. Từ chối kết nối STOMP với JWT giả
    const invalidConn = await openStompWebSocket(wsUrl, 'invalid.jwt.token');
    expect(invalidConn.connectedFrame).toBeNull();
    invalidConn.close();

    // 2. Đăng nhập 2 thiết bị và xác minh push SESSION_REVOKED
    const devA = `pw-ws-a-${crypto.randomUUID()}`;
    const devB = `pw-ws-b-${crypto.randomUUID()}`;

    const loginWithDevice = async (deviceId: string) => {
      const res = await request.post('/auth/login', {
        data: {
          email: clientCreds!.email,
          password: clientCreds!.password,
          deviceId,
          deviceName: `Playwright WS ${deviceId}`,
          platform: 'web',
          role: 'client',
          rememberMe: false,
        },
      });
      expect(res.status()).toBe(200);
      const body = await res.json();
      return body.data.access_token as string;
    };

    const tokenA = await loginWithDevice(devA);
    const tokenB = await loginWithDevice(devB);
    const connB = await openStompWebSocket(wsUrl, tokenB);

    try {
      expect(connB.connectedFrame).toBeTruthy();
      expect(connB.connectedFrame).toContain('CONNECTED');

      connB.subscribe('sub-session', '/user/queue/session');
      await new Promise((r) => setTimeout(r, 250));

      const waitPromise = connB.waitForMessage('SESSION_REVOKED', 5000);
      const revokeRes = await request.delete(`/auth/sessions/${devB}`, {
        headers: { Authorization: `Bearer ${tokenA}` },
      });
      expect(revokeRes.status()).toBe(200);

      const { frame } = await waitPromise;
      expect(frame).toContain('SESSION_REVOKED');
      expect(frame).toContain(devB);
    } finally {
      connB.close();
      await logoutViaApi(request, tokenA);
      await logoutViaApi(request, tokenB);
    }
  });
});
