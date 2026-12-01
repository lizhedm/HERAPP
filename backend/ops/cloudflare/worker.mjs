const noStore = { 'Cache-Control': 'no-store' };
const utf8 = new TextEncoder();
const forwardedHeaders = ['Accept', 'Authorization', 'Content-Type', 'If-None-Match', 'X-Gate-Session'];
const retryableStatuses = new Set([502, 503, 504]);
const maxBufferedBytes = 512 * 1024;

function withNoStore(upstream, body = upstream.body) {
  const response = new Response(body, upstream);
  response.headers.set('Cache-Control', 'no-store');
  return response;
}

async function matchesToken(value, token) {
  if (value.length !== token.length) return false;
  const [provided, expected] = await Promise.all(
    [value, token].map(async (item) => new Uint8Array(
      await crypto.subtle.digest('SHA-256', utf8.encode(item)),
    )),
  );
  let difference = 0;
  for (let index = 0; index < expected.length; index++) {
    difference |= provided[index] ^ expected[index];
  }
  return difference === 0;
}

export default {
  async fetch(request, env) {
    const incoming = new URL(request.url);
    if (!incoming.pathname.startsWith('/v1/')) {
      return new Response(null, { status: 404, headers: noStore });
    }
    if (!env.APP_TOKEN || !env.ORIGIN) {
      return new Response(null, { status: 503, headers: noStore });
    }
    const authorization = request.headers.get('Authorization') ?? '';
    if (!await matchesToken(authorization, `Bearer ${env.APP_TOKEN}`)) {
      return Response.json({ detail: 'UNAUTHORIZED' }, {
        status: 401,
        headers: { ...noStore, 'WWW-Authenticate': 'Bearer' },
      });
    }

    const upstreamUrl = new URL('http://127.0.0.1:8765');
    upstreamUrl.pathname = incoming.pathname;
    upstreamUrl.search = incoming.search;
    const headers = new Headers();
    for (const name of forwardedHeaders) {
      if (request.headers.has(name)) headers.set(name, request.headers.get(name));
    }
    const readOnly = request.method === 'GET' || request.method === 'HEAD';
    const attempts = readOnly ? 3 : 1;
    for (let attempt = 1; attempt <= attempts; attempt++) {
      const controller = new AbortController();
      const timeout = readOnly ? setTimeout(() => controller.abort(), 5500) : null;
      try {
        const forward = new Request(upstreamUrl, {
          method: request.method,
          body: request.body,
          duplex: 'half',
          headers,
          redirect: 'manual',
          signal: readOnly ? controller.signal : request.signal,
        });
        const upstream = await env.ORIGIN.fetch(forward);
        if (attempt < attempts && retryableStatuses.has(upstream.status)) {
          if (upstream.body) await upstream.body.cancel().catch(() => {});
          continue;
        }
        // A small response can be retried before status and headers reach the client.
        const length = Number(upstream.headers.get('Content-Length'));
        if (readOnly && upstream.ok && upstream.body && !upstream.headers.has('Content-Encoding') &&
            length > 0 && length <= maxBufferedBytes) {
          const body = await upstream.arrayBuffer();
          if (body.byteLength !== length) throw new Error('Truncated origin response');
          return withNoStore(upstream, body);
        }
        return withNoStore(upstream);
      } catch {
        if (attempt === attempts) {
          return new Response(null, { status: 502, headers: noStore });
        }
      } finally {
        clearTimeout(timeout);
      }
    }
  },
};
