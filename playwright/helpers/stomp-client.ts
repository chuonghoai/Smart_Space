export interface StompConnectResult {
  connectedFrame: string | null;
  errorOrClosed: string | null;
  latencyMs: number;
  receivedMessages: string[];
  close: () => void;
  subscribe: (id: string, destination: string) => void;
  send: (destination: string, body: unknown) => void;
  waitForMessage: (needle: string, timeoutMs?: number) => Promise<{ frame: string; elapsedMs: number }>;
}

export function openStompWebSocket(wsUrl: string, bearerToken: string | null): Promise<StompConnectResult> {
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
        send: () => {},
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
        // Gửi frame SEND với body JSON tới @MessageMapping của backend
        send: (destination: string, body: unknown) => {
          ws.send(`SEND\ndestination:${destination}\ncontent-type:application/json\n\n${JSON.stringify(body)}\u0000`);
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
