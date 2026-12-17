import type { APIRequestContext } from '@playwright/test';
import { test, expect, loginViaApi, logoutViaApi } from '../fixtures/api.fixture';
import { PW_ENV, type TestRole } from '../config/env';
import { openStompWebSocket, type StompConnectResult } from '../helpers/stomp-client';

const wsUrl = () => `${PW_ENV.backendUrl.replace(/^http/, 'ws')}/ws`;
const auth = (token: string) => ({ Authorization: `Bearer ${token}` });
const sleep = (ms: number) => new Promise((r) => setTimeout(r, ms));

async function loginRole(request: APIRequestContext, role: TestRole) {
  const creds = PW_ENV.getCredentials(role)!;
  return loginViaApi(request, { email: creds.email, password: creds.password, role });
}

async function createReport(request: APIRequestContext, token: string, title: string): Promise<string> {
  const res = await request.post('/reports', {
    headers: auth(token),
    data: {
      title,
      description: 'Phản ánh tạo bởi kiểm thử tự động, sẽ được hủy hoặc từ chối ngay sau khi kiểm tra.',
      latitude: 10.8506,
      longitude: 106.772,
      is_anonymous: false,
      address: 'Số 1 Võ Văn Ngân, TP. Thủ Đức',
    },
  });
  expect(res.status()).toBe(200);
  const id = (await res.json()).data?.id as string;
  expect(id).toBeTruthy();
  return id;
}

async function unreadCount(request: APIRequestContext, token: string): Promise<number> {
  const res = await request.get('/notifications/unread-count', { headers: auth(token) });
  expect(res.status()).toBe(200);
  return Number((await res.json()).data?.notif_number ?? 0);
}

test.describe.serial('Backend Report lifecycle, Notification & Chat realtime API (Playwright)', () => {
  test.beforeEach(() => {
    const missing = (['admin', 'staff', 'client'] as TestRole[]).filter((r) => !PW_ENV.getCredentials(r));
    test.skip(missing.length > 0, `Chưa cấu hình tài khoản PW_* cho: ${missing.join(', ')}`);
  });

  // Test Case ID: SMP-429
  // Description: Kiểm tra Client sửa và hủy phản ánh đang chờ xử lý qua REST, sau khi hủy (trạng thái rejected) thì sửa/hủy lần nữa bị từ chối 400.
  test('[SMP-429] Client sửa, hủy phản ánh đang chờ và bị chặn 400 khi phản ánh đã rời trạng thái chờ', async ({ request }) => {
    const client = await loginRole(request, 'client');
    try {
      const id = await createReport(request, client.accessToken, `[PW] Đèn hành lang chập chờn ${Date.now()}`);

      const editRes = await request.put(`/reports/${id}`, {
        headers: auth(client.accessToken),
        data: { title: '[PW] Đèn hành lang tầng 5 chập chờn' },
      });
      expect(editRes.status()).toBe(200);
      expect((await editRes.json()).data?.title).toBe('[PW] Đèn hành lang tầng 5 chập chờn');

      const cancelRes = await request.post(`/reports/${id}/cancel`, { headers: auth(client.accessToken) });
      expect(cancelRes.status()).toBe(200);
      expect((await cancelRes.json()).data?.status).toBe('rejected');

      const editAgain = await request.put(`/reports/${id}`, {
        headers: auth(client.accessToken),
        data: { title: '[PW] Sửa sau khi hủy' },
      });
      expect(editAgain.status()).toBe(400);
      const cancelAgain = await request.post(`/reports/${id}/cancel`, { headers: auth(client.accessToken) });
      expect(cancelAgain.status()).toBe(400);
    } finally {
      await logoutViaApi(request, client.accessToken);
    }
  });

  // Test Case ID: SMP-430
  // Description: Kiểm tra Admin từ chối phản ánh với lý do toàn khoảng trắng bị chặn 400; có lý do thì trả 200 và phản ánh chuyển sang rejected.
  test('[SMP-430] Admin từ chối phản ánh: lý do rỗng bị chặn 400, có lý do thì chuyển rejected', async ({ request }) => {
    const client = await loginRole(request, 'client');
    const admin = await loginRole(request, 'admin');
    try {
      const id = await createReport(request, client.accessToken, `[PW] Phản ánh trùng lặp ${Date.now()}`);

      const blankRes = await request.patch(`/admin/reports/${id}/status`, {
        headers: auth(admin.accessToken),
        data: { status: 'rejected', reason: '   ' },
      });
      expect(blankRes.status()).toBe(400);

      const okRes = await request.patch(`/admin/reports/${id}/status`, {
        headers: auth(admin.accessToken),
        data: { status: 'rejected', reason: 'Trùng với phản ánh đã được tiếp nhận' },
      });
      expect(okRes.status()).toBe(200);
      expect((await okRes.json()).data?.status).toBe('rejected');
    } finally {
      await logoutViaApi(request, client.accessToken);
      await logoutViaApi(request, admin.accessToken);
    }
  });

  // Test Case ID: SMP-431
  // Description: Kiểm tra Admin nhận thông báo phản ánh mới qua STOMP /user/queue/notifications, số chưa đọc tăng, đánh dấu một thông báo đã đọc làm giảm 1 và đánh dấu tất cả đưa về 0.
  test('[SMP-431] Thông báo phản ánh mới đến Admin qua STOMP; đánh dấu đã đọc cập nhật số chưa đọc', async ({ request }) => {
    const client = await loginRole(request, 'client');
    const admin = await loginRole(request, 'admin');
    let adminConn: StompConnectResult | null = null;
    let reportId: string | null = null;
    try {
      adminConn = await openStompWebSocket(wsUrl(), admin.accessToken);
      expect(adminConn.connectedFrame).toContain('CONNECTED');
      adminConn.subscribe('sub-notif-admin', '/user/queue/notifications');
      await sleep(300);

      const before = await unreadCount(request, admin.accessToken);
      const title = `[PW] Rò nước phòng rác ${Date.now()}`;
      const framePromise = adminConn.waitForMessage(title, 8000);
      reportId = await createReport(request, client.accessToken, title);
      const { frame } = await framePromise;
      expect(frame).toContain('MESSAGE');

      const afterCreate = await unreadCount(request, admin.accessToken);
      expect(afterCreate).toBeGreaterThanOrEqual(before + 1);

      const listRes = await request.get('/notifications/my?page=0&size=20&unread=true', { headers: auth(admin.accessToken) });
      expect(listRes.status()).toBe(200);
      const items = ((await listRes.json()).data?.content ?? []) as Array<{ id: string; message?: string }>;
      const mine = items.find((n) => n.message === title);
      expect(mine, 'Không tìm thấy thông báo của phản ánh vừa tạo').toBeTruthy();

      const readOne = await request.put(`/notifications/${mine!.id}/read`, { headers: auth(admin.accessToken) });
      expect(readOne.status()).toBe(200);
      expect(await unreadCount(request, admin.accessToken)).toBe(afterCreate - 1);

      const readAll = await request.put('/notifications/my/read-all', { headers: auth(admin.accessToken) });
      expect(readAll.status()).toBe(200);
      expect(await unreadCount(request, admin.accessToken)).toBe(0);
    } finally {
      adminConn?.close();
      if (reportId) {
        await request.post(`/reports/${reportId}/cancel`, { headers: auth(client.accessToken) });
      }
      await logoutViaApi(request, client.accessToken);
      await logoutViaApi(request, admin.accessToken);
    }
  });

  // Test Case ID: SMP-432
  // Description: Kiểm tra Staff gửi tin nhắn văn bản qua STOMP /smartspace/chat.send trong hội thoại riêng với Admin và Admin nhận ngay trên /topic/conversation.{id} mà không cần gọi lại REST.
  test('[SMP-432] Tin nhắn Staff gửi qua STOMP /smartspace/chat.send đến Admin theo thời gian thực', async ({ request }) => {
    const staff = await loginRole(request, 'staff');
    const admin = await loginRole(request, 'admin');
    let staffConn: StompConnectResult | null = null;
    let adminConn: StompConnectResult | null = null;
    try {
      const meRes = await request.get('/auth/me', { headers: auth(admin.accessToken) });
      expect(meRes.status()).toBe(200);
      const adminId = (await meRes.json()).data?.id as string;

      const convRes = await request.post('/conversations', {
        headers: auth(staff.accessToken),
        data: { conversationType: 'PRIVATE', participantIds: [adminId] },
      });
      expect(convRes.status()).toBe(200);
      const conversationId = (await convRes.json()).data?.id as string;
      expect(conversationId).toBeTruthy();

      staffConn = await openStompWebSocket(wsUrl(), staff.accessToken);
      adminConn = await openStompWebSocket(wsUrl(), admin.accessToken);
      expect(staffConn.connectedFrame).toContain('CONNECTED');
      expect(adminConn.connectedFrame).toContain('CONNECTED');
      adminConn.subscribe('sub-conv-admin', `/topic/conversation.${conversationId}`);
      await sleep(300);

      const content = `[PW] Báo cáo tiến độ ${Date.now()}`;
      const received = adminConn.waitForMessage(content, 8000);
      staffConn.send('/smartspace/chat.send', {
        tempId: `pw-${Date.now()}`,
        conversationId,
        content,
        messageType: 'text',
      });
      const { frame, elapsedMs } = await received;
      expect(frame).toContain(conversationId);
      expect(elapsedMs).toBeLessThan(8000);
    } finally {
      staffConn?.close();
      adminConn?.close();
      await logoutViaApi(request, staff.accessToken);
      await logoutViaApi(request, admin.accessToken);
    }
  });

  // Test Case ID: SMP-433
  // Description: Kiểm tra DELETE /auth/sessions thu hồi tất cả thiết bị khác: hai thiết bị còn lại nhận 401, thiết bị hiện tại vẫn dùng được.
  test('[SMP-433] Thu hồi tất cả thiết bị khác chỉ giữ lại phiên của thiết bị hiện tại', async ({ request }) => {
    const creds = PW_ENV.getCredentials('client')!;
    const loginDevice = async (deviceId: string) => {
      const res = await request.post('/auth/login', {
        data: {
          email: creds.email,
          password: creds.password,
          deviceId,
          deviceName: `Playwright ${deviceId}`,
          platform: 'web',
          role: 'client',
          rememberMe: false,
        },
      });
      expect(res.status()).toBe(200);
      return (await res.json()).data.access_token as string;
    };
    const tokenA = await loginDevice(`pw-all-a-${crypto.randomUUID()}`);
    const tokenB = await loginDevice(`pw-all-b-${crypto.randomUUID()}`);
    const tokenC = await loginDevice(`pw-all-c-${crypto.randomUUID()}`);
    try {
      const revokeRes = await request.delete('/auth/sessions', { headers: auth(tokenA) });
      expect(revokeRes.status()).toBe(200);

      expect((await request.get('/auth/me', { headers: auth(tokenB) })).status()).toBe(401);
      expect((await request.get('/auth/me', { headers: auth(tokenC) })).status()).toBe(401);
      expect((await request.get('/auth/me', { headers: auth(tokenA) })).status()).toBe(200);
    } finally {
      await logoutViaApi(request, tokenA);
    }
  });

  // Test Case ID: SMP-434
  // Description: Kiểm tra cập nhật hồ sơ qua PUT /auth/update-profile được lưu (đọc lại qua /auth/me) rồi khôi phục; đổi mật khẩu sai mật khẩu hiện tại hoặc xác nhận không khớp bị từ chối 400.
  test('[SMP-434] Cập nhật hồ sơ được lưu; đổi mật khẩu sai hoặc xác nhận không khớp bị chặn 400', async ({ request }) => {
    const creds = PW_ENV.getCredentials('client')!;
    const client = await loginRole(request, 'client');
    const headers = auth(client.accessToken);
    const meRes = await request.get('/auth/me', { headers });
    expect(meRes.status()).toBe(200);
    const original = (await meRes.json()).data as { fullname: string; phone?: string | null };
    try {
      const newName = `${original.fullname} PW`;
      const updRes = await request.put('/auth/update-profile', {
        headers,
        data: { fullName: newName, phone: original.phone ?? null },
      });
      expect(updRes.status()).toBe(200);
      const meAfter = await request.get('/auth/me', { headers });
      expect((await meAfter.json()).data?.fullname).toBe(newName);

      const wrongCurrent = await request.put('/auth/change-password', {
        headers,
        data: { currentPassword: `${creds.password}-sai`, newPassword: 'Moi123456!', confirmPassword: 'Moi123456!' },
      });
      expect(wrongCurrent.status()).toBe(400);

      const mismatch = await request.put('/auth/change-password', {
        headers,
        data: { currentPassword: creds.password, newPassword: 'Moi123456!', confirmPassword: 'Khac123456!' },
      });
      expect(mismatch.status()).toBe(400);
    } finally {
      await request.put('/auth/update-profile', {
        headers,
        data: { fullName: original.fullname, phone: original.phone ?? null },
      });
      await logoutViaApi(request, client.accessToken);
    }
  });
});
