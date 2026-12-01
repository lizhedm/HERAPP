import test from 'node:test';
import assert from 'node:assert/strict';
import worker from './worker.mjs';

const base = 'https://lingling.example.test';
const token = 'x'.repeat(43);
const authorized = { Authorization: `Bearer ${token}` };

test('missing or old tokens never reach the origin', async () => {
  const env = { APP_TOKEN: token, ORIGIN: { fetch: () => assert.fail() } };
  for (const headers of [{}, { Authorization: 'Bearer dev-local' }]) {
    assert.equal((await worker.fetch(new Request(base + '/v1/manifest', { headers }), env)).status, 401);
  }
});

test('misconfiguration fails closed and non-API paths are private', async () => {
  const origin = { fetch: () => assert.fail() };
  assert.equal((await worker.fetch(new Request(base + '/v1/manifest', { headers: authorized }), { ORIGIN: origin })).status, 503);
  assert.equal((await worker.fetch(new Request(base + '/docs', { headers: authorized }), { APP_TOKEN: token, ORIGIN: origin })).status, 404);
});

test('authorized API requests forward body and ETags without caching', async () => {
  const request = new Request(base + '/v1/userdata?limit=2', {
    method: 'POST',
    headers: { ...authorized, 'Content-Type': 'application/json', 'If-None-Match': '"x"', 'X-Gate-Session': 'ta-session', Cookie: 'ignore' },
    body: '[{"entity":"fixture"}]',
  });
  const env = {
    APP_TOKEN: token,
    ORIGIN: {
      async fetch(forwarded) {
        assert.equal(forwarded.url, 'http://127.0.0.1:8765/v1/userdata?limit=2');
        assert.equal(forwarded.headers.get('Authorization'), authorized.Authorization);
        assert.equal(forwarded.headers.get('If-None-Match'), '"x"');
        assert.equal(forwarded.headers.get('X-Gate-Session'), 'ta-session');
        assert.equal(forwarded.headers.has('Cookie'), false);
        assert.equal(forwarded.redirect, 'manual');
        assert.equal(await forwarded.text(), '[{"entity":"fixture"}]');
        return new Response('ok', { headers: { 'Cache-Control': 'public, max-age=300' } });
      },
    },
  };
  const response = await worker.fetch(request, env);
  assert.equal(await response.text(), 'ok');
  assert.equal(response.headers.get('Cache-Control'), 'no-store');
});

test('a transient gateway failure is retried for read-only sync', async () => {
  let attempts = 0;
  const env = { APP_TOKEN: token, ORIGIN: { fetch: async () =>
    ++attempts === 1 ? new Response(null, { status: 502 }) : new Response('ready'),
  } };
  const response = await worker.fetch(new Request(base + '/v1/manifest', { headers: authorized }), env);
  assert.equal(response.status, 200);
  assert.equal(await response.text(), 'ready');
  assert.equal(attempts, 2);
});

test('a truncated small cover is retried before committing the response', async () => {
  let attempts = 0;
  const env = { APP_TOKEN: token, ORIGIN: { fetch: async () => {
    const complete = ++attempts > 1;
    return new Response(complete ? 'webp' : 'we', {
      headers: { 'Content-Length': '4', 'Content-Type': 'image/webp', ETag: '"cover"' },
    });
  } } };
  const response = await worker.fetch(new Request(base + '/v1/covers/default', { headers: authorized }), env);
  assert.equal(await response.text(), 'webp');
  assert.equal(response.headers.get('ETag'), '"cover"');
  assert.equal(attempts, 2);
});

test('write requests and authentication errors are not retried', async () => {
  for (const [method, status] of [['POST', 502], ['GET', 401]]) {
    let attempts = 0;
    const env = { APP_TOKEN: token, ORIGIN: { fetch: async () => {
      attempts++;
      return new Response(null, { status });
    } } };
    const response = await worker.fetch(new Request(base + '/v1/userdata', { headers: authorized, method }), env);
    assert.equal(response.status, status);
    assert.equal(attempts, 1);
  }
});
