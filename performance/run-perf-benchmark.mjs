import fs from 'node:fs';
import path from 'node:path';

function parseArgs(argv) {
  const opts = {
    baseUrl: process.env.BASE_URL || 'http://localhost:8989',
    vus: Number(process.env.PERF_VUS || 10),
    durationSec: Number(process.env.PERF_DURATION_SEC || 15),
    adminEmail: process.env.PERF_ADMIN_EMAIL || process.env.PW_ADMIN_EMAIL || 'admin@gmail.com',
    clientEmail: process.env.PERF_CLIENT_EMAIL || process.env.PW_CLIENT_EMAIL || 'user@gmail.com',
    password: process.env.PERF_PASSWORD || process.env.PW_CLIENT_PASSWORD || 'Ad123456!',
    outFile: path.resolve(process.cwd(), 'performance/results/latest-benchmark.json'),
  };
  for (let i = 0; i < argv.length; i++) {
    const a = argv[i];
    if (a === '--base-url' && argv[i + 1]) opts.baseUrl = argv[++i];
    else if (a === '--vus' && argv[i + 1]) opts.vus = Number(argv[++i]);
    else if (a === '--duration-sec' && argv[i + 1]) opts.durationSec = Number(argv[++i]);
    else if (a === '--out' && argv[i + 1]) opts.outFile = path.resolve(process.cwd(), argv[++i]);
  }
  return opts;
}

function percentile(sorted, p) {
  if (sorted.length === 0) return null;
  const idx = Math.min(sorted.length - 1, Math.max(0, Math.ceil((p / 100) * sorted.length) - 1));
  return Number(sorted[idx].toFixed(2));
}

function summarizeLatencies(values) {
  const sorted = [...values].sort((a, b) => a - b);
  const sum = sorted.reduce((acc, v) => acc + v, 0);
  return {
    count: sorted.length,
    minMs: sorted.length ? Number(sorted[0].toFixed(2)) : null,
    avgMs: sorted.length ? Number((sum / sorted.length).toFixed(2)) : null,
    p50Ms: percentile(sorted, 50),
    p95Ms: percentile(sorted, 95),
    p99Ms: percentile(sorted, 99),
    maxMs: sorted.length ? Number(sorted[sorted.length - 1].toFixed(2)) : null,
  };
}

async function login(baseUrl, email, password, role, deviceId) {
  const res = await fetch(`${baseUrl}/auth/login`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({
      email,
      password,
      deviceId,
      deviceName: 'SmartSpace Benchmark',
      platform: 'web',
      role,
      rememberMe: false,
    }),
  });
  if (!res.ok) {
    throw new Error(`Login failed for ${role} (${email}): HTTP ${res.status}`);
  }
  const body = await res.json();
  return body.data.access_token;
}

async function logout(baseUrl, token) {
  if (!token) return;
  try {
    await fetch(`${baseUrl}/auth/logout`, {
      method: 'POST',
      headers: { Authorization: `Bearer ${token}` },
    });
  } catch {
    // ignore
  }
}

async function runRestLoad(opts, tokens) {
  const readDurations = [];
  let total = 0;
  let success = 0;
  let serverErrors = 0;

  const endpoints = [
    { path: '/news', token: null },
    { path: '/reports/feed?page=1&size=10', token: tokens.clientToken },
    { path: '/reports/map?min_lat=10.7&max_lat=10.9&min_lng=106.6&max_lng=106.8&filter=all', token: tokens.clientToken },
    { path: '/reports/density?south=10.7&north=10.9&west=106.6&east=106.8&timeframe=all', token: tokens.clientToken },
    { path: '/admin/home/overview', token: tokens.adminToken },
  ];

  const startedAt = performance.now();
  const stopAt = startedAt + opts.durationSec * 1000;

  const workers = Array.from({ length: opts.vus }, (_, idx) => (async () => {
    let i = idx;
    while (performance.now() < stopAt) {
      const target = endpoints[i % endpoints.length];
      i++;
      const t0 = performance.now();
      total++;
      try {
        const res = await fetch(`${opts.baseUrl}${target.path}`, {
          headers: target.token ? { Authorization: `Bearer ${target.token}` } : {},
        });
        readDurations.push(performance.now() - t0);
        if (res.status >= 200 && res.status < 300) success++;
        else if (res.status >= 500) serverErrors++;
      } catch {
        serverErrors++;
      }
    }
  })());

  await Promise.all(workers);
  const elapsedSec = (performance.now() - startedAt) / 1000;
  return {
    vus: opts.vus,
    durationSec: Number(elapsedSec.toFixed(2)),
    totalRequests: total,
    successRequests: success,
    successRatePct: total > 0 ? Number(((success / total) * 100).toFixed(2)) : 0,
    serverErrorRatePct: total > 0 ? Number(((serverErrors / total) * 100).toFixed(2)) : 0,
    rps: elapsedSec > 0 ? Number((total / elapsedSec).toFixed(2)) : 0,
    readLatency: summarizeLatencies(readDurations),
  };
}

function measureStompOnce(wsUrl, bearerToken, triggerAction) {
  return new Promise((resolve) => {
    const WsCtor = globalThis.WebSocket;
    if (!WsCtor) {
      resolve({ ok: false, error: 'WebSocket global unavailable' });
      return;
    }

    const connectStart = performance.now();
    let connectMs = null;
    let deliveryMs = null;
    let triggerStart = null;
    let buffer = '';
    const ws = new WsCtor(wsUrl);

    const timer = setTimeout(() => {
      try {
        ws.close();
      } catch {
        // ignore
      }
      resolve({ ok: false, connectMs, deliveryMs, error: 'timeout' });
    }, 5000);

    ws.addEventListener('open', () => {
      ws.send(`CONNECT\naccept-version:1.2\nheart-beat:10000,10000\nAuthorization:Bearer ${bearerToken}\n\n\u0000`);
    });

    ws.addEventListener('message', async (ev) => {
      buffer += String(ev.data ?? '');
      const parts = buffer.split('\u0000');
      buffer = parts.pop() ?? '';
      for (const raw of parts) {
        const frame = raw.trim();
        if (!frame) continue;
        if (frame.startsWith('CONNECTED')) {
          connectMs = performance.now() - connectStart;
          ws.send('SUBSCRIBE\nid:sub-bench\ndestination:/user/queue/session\n\n\u0000');
          await new Promise((r) => setTimeout(r, 100));
          triggerStart = performance.now();
          await triggerAction();
        } else if (frame.includes('SESSION_REVOKED')) {
          deliveryMs = triggerStart ? performance.now() - triggerStart : null;
          clearTimeout(timer);
          try {
            ws.send('DISCONNECT\n\n\u0000');
            ws.close();
          } catch {
            // ignore
          }
          resolve({ ok: true, connectMs, deliveryMs });
        }
      }
    });

    ws.addEventListener('error', () => {
      clearTimeout(timer);
      resolve({ ok: false, connectMs, deliveryMs, error: 'ws_error' });
    });
  });
}

async function runWsBench(opts, primaryToken, iterations = 10) {
  const wsUrl = `${opts.baseUrl.replace(/^http/, 'ws')}/ws`;
  const connectLatencies = [];
  const deliveryLatencies = [];
  let passed = 0;

  for (let i = 0; i < iterations; i++) {
    const devTarget = `bench-ws-${Date.now()}-${i}`;
    const tokenTarget = await login(opts.baseUrl, opts.clientEmail, opts.password, 'client', devTarget);
    const res = await measureStompOnce(wsUrl, tokenTarget, async () => {
      await fetch(`${opts.baseUrl}/auth/sessions/${devTarget}`, {
        method: 'DELETE',
        headers: { Authorization: `Bearer ${primaryToken}` },
      });
    });
    if (res.ok) {
      passed++;
      if (res.connectMs !== null) connectLatencies.push(res.connectMs);
      if (res.deliveryMs !== null) deliveryLatencies.push(res.deliveryMs);
    } else {
      await logout(opts.baseUrl, tokenTarget);
    }
  }

  return {
    iterations,
    passed,
    successRatePct: Number(((passed / iterations) * 100).toFixed(2)),
    connectLatency: summarizeLatencies(connectLatencies),
    deliveryLatency: summarizeLatencies(deliveryLatencies),
  };
}

async function main() {
  const opts = parseArgs(process.argv.slice(2));
  const adminToken = await login(opts.baseUrl, opts.adminEmail, opts.password, 'admin', `bench-admin-${Date.now()}`);
  const clientToken = await login(opts.baseUrl, opts.clientEmail, opts.password, 'client', `bench-client-${Date.now()}`);

  try {
    console.log(`[PERF] Running REST benchmark: baseUrl=${opts.baseUrl}, vus=${opts.vus}, duration=${opts.durationSec}s`);
    const rest = await runRestLoad(opts, { adminToken, clientToken });
    console.log(`[PERF] Running WebSocket STOMP delivery benchmark (10 iterations)...`);
    const websocket = await runWsBench(opts, clientToken, 10);

    const report = {
      generatedAt: new Date().toISOString(),
      baseUrl: opts.baseUrl,
      rest,
      websocket,
    };

    fs.mkdirSync(path.dirname(opts.outFile), { recursive: true });
    fs.writeFileSync(opts.outFile, JSON.stringify(report, null, 2), 'utf8');
    console.log(JSON.stringify(report, null, 2));
    console.log(`[PERF] Saved report to ${opts.outFile}`);
  } finally {
    await logout(opts.baseUrl, adminToken);
    await logout(opts.baseUrl, clientToken);
  }
}

main().catch((err) => {
  console.error('[PERF ERROR]', err.message);
  process.exit(1);
});
