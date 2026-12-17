import { test, expect, loginViaApi, logoutViaApi } from '../fixtures/api.fixture';
import { PW_ENV } from '../config/env';
import { openStompWebSocket, type StompConnectResult } from '../helpers/stomp-client';

test.describe.serial('Backend Voice Call WebRTC API & STOMP Signaling (Playwright)', () => {
  // Test Case ID: SMP-401
  // Description: Kiểm tra các endpoint /calls yêu cầu JWT (401) và validate thiếu receiverId khi khởi tạo cuộc gọi (400).
  test('[SMP-401] Các endpoint /calls yêu cầu JWT (401) và validate thiếu receiverId (400)', async ({ request }) => {
    expect((await request.get('/calls/ice-servers')).status()).toBe(401);
    expect((await request.get('/calls/permission?targetUserId=u1')).status()).toBe(401);
    expect((await request.post('/calls', { data: { receiverId: 'u1' } })).status()).toBe(401);

    const staffCreds = PW_ENV.getCredentials('staff');
    if (staffCreds) {
      const staffLogin = await loginViaApi(request, {
        email: staffCreds.email,
        password: staffCreds.password,
        role: 'staff',
      });
      try {
        const badReqRes = await request.post('/calls', {
          headers: { Authorization: `Bearer ${staffLogin.accessToken}` },
          data: {},
        });
        expect(badReqRes.status()).toBe(400);
      } finally {
        await logoutViaApi(request, staffLogin.accessToken);
      }
    }
  });

  // Test Case ID: SMP-402
  // Description: Kiểm tra lấy danh sách ICE servers, kiểm tra quyền gọi staff->admin và từ chối khởi tạo cuộc gọi khi chưa kết nối WebSocket.
  test('[SMP-402] Lấy cấu hình ICE servers, kiểm tra quyền gọi staff->admin và từ chối khi thiếu WebSocket', async ({ request }) => {
    const staffCreds = PW_ENV.getCredentials('staff');
    const adminCreds = PW_ENV.getCredentials('admin');
    test.skip(!staffCreds || !adminCreds, 'Chưa cấu hình PW_STAFF_* hoặc PW_ADMIN_* trong biến môi trường');

    const staffLogin = await loginViaApi(request, {
      email: staffCreds!.email,
      password: staffCreds!.password,
      role: 'staff',
    });
    const adminLogin = await loginViaApi(request, {
      email: adminCreds!.email,
      password: adminCreds!.password,
      role: 'admin',
    });

    try {
      const staffHeaders = { Authorization: `Bearer ${staffLogin.accessToken}` };
      const adminHeaders = { Authorization: `Bearer ${adminLogin.accessToken}` };

      const adminMeRes = await request.get('/auth/me', { headers: adminHeaders });
      expect(adminMeRes.status()).toBe(200);
      const adminId = (await adminMeRes.json()).data?.id as string;
      expect(adminId).toBeTruthy();

      const iceRes = await request.get('/calls/ice-servers', { headers: staffHeaders });
      expect(iceRes.status()).toBe(200);
      const iceBody = await iceRes.json();
      expect(iceBody.success).toBe(true);
      expect(Array.isArray(iceBody.data?.iceServers)).toBe(true);
      expect(iceBody.data.iceServers.length).toBeGreaterThan(0);

      const permRes = await request.get(`/calls/permission?targetUserId=${encodeURIComponent(adminId)}`, {
        headers: staffHeaders,
      });
      expect(permRes.status()).toBe(200);
      const permBody = await permRes.json();
      expect(permBody.success).toBe(true);
      expect(permBody.data?.allowed).toBe(true);

      const noWsRes = await request.post('/calls', {
        headers: staffHeaders,
        data: { receiverId: adminId },
      });
      expect(noWsRes.status()).toBe(400);
      const noWsBody = await noWsRes.json();
      expect(noWsBody.success).toBe(false);
    } finally {
      await logoutViaApi(request, staffLogin.accessToken);
      await logoutViaApi(request, adminLogin.accessToken);
    }
  });

  // Test Case ID: SMP-403
  // Description: Kiểm tra vòng đời gọi thoại đầy đủ qua REST và STOMP WebSocket từ CONNECTING -> RINGING -> ACCEPTED -> SIGNAL -> ONGOING -> ENDED.
  test('[SMP-403] Vòng đời gọi thoại đầy đủ qua REST và STOMP WebSocket (CONNECTING -> ENDED)', async ({ request }) => {
    const staffCreds = PW_ENV.getCredentials('staff');
    const adminCreds = PW_ENV.getCredentials('admin');
    test.skip(!staffCreds || !adminCreds, 'Chưa cấu hình PW_STAFF_* hoặc PW_ADMIN_* trong biến môi trường');

    const staffLogin = await loginViaApi(request, {
      email: staffCreds!.email,
      password: staffCreds!.password,
      role: 'staff',
    });
    const adminLogin = await loginViaApi(request, {
      email: adminCreds!.email,
      password: adminCreds!.password,
      role: 'admin',
    });

    const staffHeaders = { Authorization: `Bearer ${staffLogin.accessToken}` };
    const adminHeaders = { Authorization: `Bearer ${adminLogin.accessToken}` };
    const wsUrl = `${PW_ENV.backendUrl.replace(/^http/, 'ws')}/ws`;

    let staffConn: StompConnectResult | null = null;
    let adminConn: StompConnectResult | null = null;
    let callId: string | null = null;
    let ended = false;

    try {
      const adminMeRes = await request.get('/auth/me', { headers: adminHeaders });
      expect(adminMeRes.status()).toBe(200);
      const adminId = (await adminMeRes.json()).data?.id as string;
      expect(adminId).toBeTruthy();

      staffConn = await openStompWebSocket(wsUrl, staffLogin.accessToken);
      adminConn = await openStompWebSocket(wsUrl, adminLogin.accessToken);
      expect(staffConn.connectedFrame).toContain('CONNECTED');
      expect(adminConn.connectedFrame).toContain('CONNECTED');

      staffConn.subscribe('sub-call-staff', '/user/queue/call');
      adminConn.subscribe('sub-call-admin', '/user/queue/call');
      await new Promise((r) => setTimeout(r, 300));

      const incomingPromise = adminConn.waitForMessage('CALL_INCOMING', 5000);
      const initRes = await request.post('/calls', {
        headers: staffHeaders,
        data: { receiverId: adminId },
      });
      expect(initRes.status()).toBe(200);
      const initBody = await initRes.json();
      expect(initBody.data?.status).toBe('CONNECTING');
      callId = initBody.data?.callId as string;
      expect(callId).toBeTruthy();

      const incoming = await incomingPromise;
      expect(incoming.frame).toContain(callId);

      const ringingRes = await request.post(`/calls/${callId}/ringing`, { headers: adminHeaders });
      expect(ringingRes.status()).toBe(200);
      expect((await ringingRes.json()).data?.status).toBe('RINGING');

      const acceptRes = await request.post(`/calls/${callId}/accept`, { headers: adminHeaders });
      expect(acceptRes.status()).toBe(200);
      expect((await acceptRes.json()).data?.status).toBe('ACCEPTED');

      const signalPromise = adminConn.waitForMessage('CALL_SIGNAL', 5000);
      const signalRes = await request.post(`/calls/${callId}/signal`, {
        headers: staffHeaders,
        data: {
          callId,
          signalType: 'OFFER',
          sdp: 'v=0\r\no=- 0 0 IN IP4 127.0.0.1\r\n',
        },
      });
      expect(signalRes.status()).toBe(200);
      const signalFrame = await signalPromise;
      expect(signalFrame.frame).toContain('OFFER');

      const connectedRes = await request.post(`/calls/${callId}/connected`, { headers: staffHeaders });
      expect(connectedRes.status()).toBe(200);
      expect((await connectedRes.json()).data?.status).toBe('ONGOING');

      const endPromise = adminConn.waitForMessage('CALL_ENDED', 5000);
      const endRes = await request.post(`/calls/${callId}/end`, {
        headers: staffHeaders,
        data: { reason: 'HANGUP' },
      });
      expect(endRes.status()).toBe(200);
      expect((await endRes.json()).data?.status).toBe('ENDED');
      ended = true;
      await endPromise;
    } finally {
      if (callId && !ended) {
        await request.post(`/calls/${callId}/end`, {
          headers: staffHeaders,
          data: { reason: 'TEST_CLEANUP' },
        }).catch(() => {});
      }
      staffConn?.close();
      adminConn?.close();
      await logoutViaApi(request, staffLogin.accessToken);
      await logoutViaApi(request, adminLogin.accessToken);
    }
  });

  // Test Case ID: SMP-404
  // Description: Kiểm tra luồng hủy cuộc gọi (CANCELLED -> CALL_CANCELLED) và từ chối cuộc gọi (REJECTED -> CALL_REJECTED) qua REST và STOMP WebSocket.
  test('[SMP-404] Hủy và từ chối cuộc gọi thoại qua REST và STOMP WebSocket', async ({ request }) => {
    const staffCreds = PW_ENV.getCredentials('staff');
    const adminCreds = PW_ENV.getCredentials('admin');
    test.skip(!staffCreds || !adminCreds, 'Chưa cấu hình PW_STAFF_* hoặc PW_ADMIN_* trong biến môi trường');

    const staffLogin = await loginViaApi(request, {
      email: staffCreds!.email,
      password: staffCreds!.password,
      role: 'staff',
    });
    const adminLogin = await loginViaApi(request, {
      email: adminCreds!.email,
      password: adminCreds!.password,
      role: 'admin',
    });

    const staffHeaders = { Authorization: `Bearer ${staffLogin.accessToken}` };
    const adminHeaders = { Authorization: `Bearer ${adminLogin.accessToken}` };
    const wsUrl = `${PW_ENV.backendUrl.replace(/^http/, 'ws')}/ws`;

    let staffConn: StompConnectResult | null = null;
    let adminConn: StompConnectResult | null = null;
    let callId1: string | null = null;
    let callId2: string | null = null;
    let call1Done = false;
    let call2Done = false;

    try {
      const adminMeRes = await request.get('/auth/me', { headers: adminHeaders });
      expect(adminMeRes.status()).toBe(200);
      const adminId = (await adminMeRes.json()).data?.id as string;
      expect(adminId).toBeTruthy();

      staffConn = await openStompWebSocket(wsUrl, staffLogin.accessToken);
      adminConn = await openStompWebSocket(wsUrl, adminLogin.accessToken);
      expect(staffConn.connectedFrame).toContain('CONNECTED');
      expect(adminConn.connectedFrame).toContain('CONNECTED');

      staffConn.subscribe('sub-call-staff', '/user/queue/call');
      adminConn.subscribe('sub-call-admin', '/user/queue/call');
      await new Promise((r) => setTimeout(r, 300));

      // 1. Hủy cuộc gọi từ phía caller -> CANCELLED
      const incoming1 = adminConn.waitForMessage('CALL_INCOMING', 5000);
      const init1Res = await request.post('/calls', {
        headers: staffHeaders,
        data: { receiverId: adminId },
      });
      expect(init1Res.status()).toBe(200);
      callId1 = (await init1Res.json()).data?.callId as string;
      expect(callId1).toBeTruthy();
      await incoming1;

      const ring1Res = await request.post(`/calls/${callId1}/ringing`, { headers: adminHeaders });
      expect(ring1Res.status()).toBe(200);

      const cancelledPromise = adminConn.waitForMessage('CALL_CANCELLED', 5000);
      const cancelRes = await request.post(`/calls/${callId1}/cancel`, { headers: staffHeaders });
      expect(cancelRes.status()).toBe(200);
      expect((await cancelRes.json()).data?.status).toBe('CANCELLED');
      call1Done = true;
      expect((await cancelledPromise).frame).toContain(callId1);

      // 2. Từ chối cuộc gọi từ phía receiver -> REJECTED
      const init2Res = await request.post('/calls', {
        headers: staffHeaders,
        data: { receiverId: adminId },
      });
      expect(init2Res.status()).toBe(200);
      callId2 = (await init2Res.json()).data?.callId as string;
      expect(callId2).toBeTruthy();
      await adminConn.waitForMessage(callId2, 5000);

      const rejectedPromise = staffConn.waitForMessage('CALL_REJECTED', 5000);
      const rejectRes = await request.post(`/calls/${callId2}/reject`, {
        headers: adminHeaders,
        data: { reason: 'BUSY' },
      });
      expect(rejectRes.status()).toBe(200);
      expect((await rejectRes.json()).data?.status).toBe('REJECTED');
      call2Done = true;
      expect((await rejectedPromise).frame).toContain(callId2);
    } finally {
      if (callId1 && !call1Done) {
        await request.post(`/calls/${callId1}/end`, { headers: staffHeaders }).catch(() => {});
      }
      if (callId2 && !call2Done) {
        await request.post(`/calls/${callId2}/end`, { headers: staffHeaders }).catch(() => {});
      }
      staffConn?.close();
      adminConn?.close();
      await logoutViaApi(request, staffLogin.accessToken);
      await logoutViaApi(request, adminLogin.accessToken);
    }
  });
});
