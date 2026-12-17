import { test, expect } from '../fixtures/api.fixture';
import { PW_ENV } from '../config/env';

test.describe('Backend OTP Registration & Password Reset API (Playwright)', () => {
  // Test Case ID: SMP-397
  // Description: Kiểm tra POST /auth/send-otp-register từ chối email sai định dạng, vai trò đặc quyền (admin/staff) và email đã tồn tại (400).
  test('[SMP-397] POST /auth/send-otp-register từ chối email sai, vai trò đặc quyền và email đã tồn tại (400)', async ({ request }) => {
    const emptyRes = await request.post('/auth/send-otp-register', {
      data: { email: '', role: 'client' },
    });
    expect(emptyRes.status()).toBe(400);

    const invalidEmailRes = await request.post('/auth/send-otp-register', {
      data: { email: 'not-an-email', role: 'client' },
    });
    expect(invalidEmailRes.status()).toBe(400);

    for (const privilegedRole of ['admin', 'staff']) {
      const privRes = await request.post('/auth/send-otp-register', {
        data: { email: 'privileged-probe@example.com', role: privilegedRole },
      });
      expect(privRes.status()).toBe(400);
      const privBody = await privRes.json();
      expect(privBody.success).toBe(false);
    }

    const clientCreds = PW_ENV.getCredentials('client');
    if (clientCreds) {
      const existingRes = await request.post('/auth/send-otp-register', {
        data: { email: clientCreds.email, role: 'client' },
      });
      expect(existingRes.status()).toBe(400);
      const existingBody = await existingRes.json();
      expect(existingBody.success).toBe(false);
    }
  });

  // Test Case ID: SMP-398
  // Description: Kiểm tra POST /auth/verify-otp-register phân biệt lỗi vai trò admin và lỗi OTP chưa tồn tại trên Redis cho client (400).
  test('[SMP-398] POST /auth/verify-otp-register phân biệt lỗi vai trò admin và lỗi OTP Redis cho client (400)', async ({ request }) => {
    const headers = { 'Accept-Language': 'vi' };

    const adminRes = await request.post('/auth/verify-otp-register', {
      headers,
      data: { email: 'otp-probe@example.com', role: 'admin', otp: '000000' },
    });
    expect(adminRes.status()).toBe(400);
    const adminBody = await adminRes.json();
    expect(adminBody.success).toBe(false);
    expect(adminBody.message).toBeTruthy();

    const clientRes = await request.post('/auth/verify-otp-register', {
      headers,
      data: { email: 'otp-probe@example.com', role: 'client', otp: '000000' },
    });
    expect(clientRes.status()).toBe(400);
    const clientBody = await clientRes.json();
    expect(clientBody.success).toBe(false);
    expect(clientBody.message).toBeTruthy();
    expect(clientBody.message).not.toBe(adminBody.message);
  });

  // Test Case ID: SMP-399
  // Description: Kiểm tra POST /auth/register từ chối mật khẩu yếu, mật khẩu không khớp, vai trò admin và email chưa xác thực OTP (400).
  test('[SMP-399] POST /auth/register từ chối mật khẩu yếu, không khớp, vai trò admin và email chưa xác thực OTP (400)', async ({ request }) => {
    const weakRes = await request.post('/auth/register', {
      data: {
        email: 'weak-pw-probe@example.com',
        role: 'client',
        password: '123456',
        confirm_password: '123456',
        deviceId: 'pw-reg-weak',
      },
    });
    expect(weakRes.status()).toBe(400);

    const mismatchRes = await request.post('/auth/register', {
      data: {
        email: 'mismatch-pw-probe@example.com',
        role: 'client',
        password: 'ValidPass1!',
        confirm_password: 'OtherPass1!',
        deviceId: 'pw-reg-mismatch',
      },
    });
    expect(mismatchRes.status()).toBe(400);
    const mismatchBody = await mismatchRes.json();
    expect(mismatchBody.success).toBe(false);

    const adminRes = await request.post('/auth/register', {
      data: {
        email: 'admin-reg-probe@example.com',
        role: 'admin',
        password: 'ValidPass1!',
        confirm_password: 'ValidPass1!',
        deviceId: 'pw-reg-admin',
      },
    });
    expect(adminRes.status()).toBe(400);
    const adminBody = await adminRes.json();
    expect(adminBody.success).toBe(false);

    const unverifiedRes = await request.post('/auth/register', {
      data: {
        email: 'unverified-pw-probe@example.com',
        role: 'client',
        password: 'ValidPass1!',
        confirm_password: 'ValidPass1!',
        deviceId: 'pw-reg-unverified',
      },
    });
    expect(unverifiedRes.status()).toBe(400);
    const unverifiedBody = await unverifiedRes.json();
    expect(unverifiedBody.success).toBe(false);
  });

  // Test Case ID: SMP-400
  // Description: Kiểm tra API khôi phục mật khẩu từ chối email sai định dạng, mật khẩu mới yếu/không khớp và tài khoản không tồn tại (400).
  test('[SMP-400] Khôi phục mật khẩu từ chối email sai định dạng, mật khẩu không khớp và tài khoản không tồn tại (400)', async ({ request }) => {
    const emptyEmailRes = await request.post('/auth/send-otp-forgot-password', {
      data: { email: '' },
    });
    expect(emptyEmailRes.status()).toBe(400);

    const badEmailRes = await request.post('/auth/send-otp-forgot-password', {
      data: { email: 'invalid-email' },
    });
    expect(badEmailRes.status()).toBe(400);

    const weakResetRes = await request.post('/auth/reset-password', {
      data: {
        email: 'nonexistent-reset-pw@smartspace.invalid',
        role: 'client',
        otp: '000000',
        new_password: 'weak',
        confirm_password: 'weak',
      },
    });
    expect(weakResetRes.status()).toBe(400);

    const mismatchResetRes = await request.post('/auth/reset-password', {
      data: {
        email: 'nonexistent-reset-pw@smartspace.invalid',
        role: 'client',
        otp: '000000',
        new_password: 'ValidPass1!',
        confirm_password: 'OtherPass1!',
      },
    });
    expect(mismatchResetRes.status()).toBe(400);
    const mismatchResetBody = await mismatchResetRes.json();
    expect(mismatchResetBody.success).toBe(false);

    const missingUserRes = await request.post('/auth/reset-password', {
      data: {
        email: 'nonexistent-reset-pw@smartspace.invalid',
        role: 'client',
        otp: '000000',
        new_password: 'ValidPass1!',
        confirm_password: 'ValidPass1!',
      },
    });
    expect(missingUserRes.status()).toBe(400);
    const missingUserBody = await missingUserRes.json();
    expect(missingUserBody.success).toBe(false);
  });
});
