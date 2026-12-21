'use strict';

// Env must be set BEFORE the app is created so it uses a temp data file.
const fs = require('fs');
const os = require('os');
const path = require('path');

const tmpDir = fs.mkdtempSync(path.join(os.tmpdir(), 'neta-khel-test-'));
process.env.DATA_FILE = path.join(tmpDir, 'db.json');
process.env.JWT_SECRET = 'test-secret';
process.env.JWT_EXPIRES = '1h';
process.env.CORS_ORIGIN = '*';

const { test, before, after } = require('node:test');
const assert = require('node:assert/strict');
const { createApp } = require('../src/app');

let server;
let base;
let accessToken;
let refreshToken;
let mobileRefreshToken;

const player = {
  name: 'Test Player',
  age: 28,
  mobile: '+91 98765 43210',
  email: 'player@example.com',
  password: 'Secret@123',
};

async function call(method, url, { body, token } = {}) {
  const res = await fetch(`${base}${url}`, {
    method,
    headers: {
      'content-type': 'application/json',
      ...(token ? { authorization: `Bearer ${token}` } : {}),
    },
    body: body === undefined ? undefined : JSON.stringify(body),
  });
  const text = await res.text();
  let json = null;
  try { json = JSON.parse(text); } catch { /* non-JSON */ }
  return { status: res.status, json, headers: res.headers };
}

before(async () => {
  const app = createApp();
  await new Promise((resolve) => {
    server = app.listen(0, '127.0.0.1', resolve);
  });
  base = `http://127.0.0.1:${server.address().port}`;
});

after(async () => {
  await new Promise((resolve) => server.close(resolve));
  fs.rmSync(tmpDir, { recursive: true, force: true });
});

test('health', async () => {
  const { status, json } = await call('GET', '/api/health');
  assert.equal(status, 200);
  assert.equal(json.ok, true);
  assert.equal(json.service, 'neta-khel-api');
  assert.ok(json.time);
});

test('register validation errors: bad mobile / age / email / short password', async () => {
  const cases = [
    { ...player, mobile: '5876543210' }, // must start 6-9
    { ...player, age: 3 },
    { ...player, email: 'not-an-email' },
    { ...player, password: 'short' },
  ];
  for (const body of cases) {
    const { status, json } = await call('POST', '/api/auth/register', { body });
    assert.equal(status, 400, JSON.stringify(body));
    assert.equal(json.error.code, 'VALIDATION_ERROR');
  }
});

test('register ok, mobile normalized, no password material returned', async () => {
  const { status, json } = await call('POST', '/api/auth/register', { body: player });
  assert.equal(status, 201);
  assert.equal(json.user.name, 'Test Player');
  assert.equal(json.user.mobile, '9876543210');
  assert.equal(json.user.email, 'player@example.com');
  assert.ok(json.user.id);
  assert.ok(json.accessToken);
  assert.ok(json.refreshToken);
  assert.equal(json.user.password, undefined);
  assert.equal(json.user.passwordHash, undefined);
  accessToken = json.accessToken;
  refreshToken = json.refreshToken;
});

test('duplicate email and duplicate mobile both 409', async () => {
  const dupEmail = await call('POST', '/api/auth/register', {
    body: { ...player, mobile: '9123456780' },
  });
  assert.equal(dupEmail.status, 409);
  const dupMobile = await call('POST', '/api/auth/register', {
    body: { ...player, email: 'other@example.com' },
  });
  assert.equal(dupMobile.status, 409);
});

test('login wrong password 401', async () => {
  const { status, json } = await call('POST', '/api/auth/login', {
    body: { identifier: player.email, password: 'Wrong@123' },
  });
  assert.equal(status, 401);
  assert.equal(json.error.code, 'UNAUTHORIZED');
});

test('login ok with email and with mobile', async () => {
  const byEmail = await call('POST', '/api/auth/login', {
    body: { identifier: player.email, password: player.password },
  });
  assert.equal(byEmail.status, 200);
  assert.ok(byEmail.json.accessToken);
  accessToken = byEmail.json.accessToken;
  refreshToken = byEmail.json.refreshToken;

  const byMobile = await call('POST', '/api/auth/login', {
    body: { identifier: '+919876543210', password: player.password },
  });
  assert.equal(byMobile.status, 200);
  assert.equal(byMobile.json.user.email, player.email);
  mobileRefreshToken = byMobile.json.refreshToken;
});

test('GET /api/auth/me with bearer, 401 without', async () => {
  const ok = await call('GET', '/api/auth/me', { token: accessToken });
  assert.equal(ok.status, 200);
  assert.equal(ok.json.user.email, player.email);

  const noToken = await call('GET', '/api/auth/me');
  assert.equal(noToken.status, 401);
});

test('PATCH /api/auth/me updates name/age, rejects bad age', async () => {
  const ok = await call('PATCH', '/api/auth/me', {
    token: accessToken,
    body: { name: 'Renamed Player', age: 29 },
  });
  assert.equal(ok.status, 200);
  assert.equal(ok.json.user.name, 'Renamed Player');
  assert.equal(ok.json.user.age, 29);

  const bad = await call('PATCH', '/api/auth/me', { token: accessToken, body: { age: 999 } });
  assert.equal(bad.status, 400);
});

test('unauthorized score submit 401', async () => {
  const { status } = await call('POST', '/api/scores', {
    body: { gameId: 'kursi_dangal', score: 100 },
  });
  assert.equal(status, 401);
});

test('score submit ok, invalid gameId 400, invalid score 400', async () => {
  const ok = await call('POST', '/api/scores', {
    token: accessToken,
    body: { gameId: 'kursi_dangal', score: 1500, meta: { level: 3 } },
  });
  assert.equal(ok.status, 201);
  assert.equal(ok.json.best, 1500);
  assert.equal(ok.json.isBest, true);

  const lower = await call('POST', '/api/scores', {
    token: accessToken,
    body: { gameId: 'kursi_dangal', score: 900 },
  });
  assert.equal(lower.status, 201);
  assert.equal(lower.json.best, 1500);
  assert.equal(lower.json.isBest, false);

  const badGame = await call('POST', '/api/scores', {
    token: accessToken,
    body: { gameId: 'not_a_game', score: 10 },
  });
  assert.equal(badGame.status, 400);

  const badScore = await call('POST', '/api/scores', {
    token: accessToken,
    body: { gameId: 'kursi_dangal', score: -5 },
  });
  assert.equal(badScore.status, 400);
});

test('leaderboard for game contains user with best score; overall sums bests', async () => {
  await call('POST', '/api/scores', {
    token: accessToken,
    body: { gameId: 'vote_catcher', score: 500 },
  });

  const game = await call('GET', '/api/leaderboard/kursi_dangal?limit=20');
  assert.equal(game.status, 200);
  assert.ok(Array.isArray(game.json));
  const row = game.json.find((r) => r.name === 'Renamed Player');
  assert.ok(row, 'user present on kursi_dangal leaderboard');
  assert.equal(row.score, 1500);
  assert.equal(row.gameId, 'kursi_dangal');
  assert.equal(row.rank, 1);

  const overall = await call('GET', '/api/leaderboard');
  assert.equal(overall.status, 200);
  const overallRow = overall.json.find((r) => r.name === 'Renamed Player');
  assert.ok(overallRow);
  assert.equal(overallRow.score, 2000); // 1500 + 500

  const unknown = await call('GET', '/api/leaderboard/nope_game');
  assert.equal(unknown.status, 400);
});

test('GET /api/scores/me returns bests and recent', async () => {
  const { status, json } = await call('GET', '/api/scores/me', { token: accessToken });
  assert.equal(status, 200);
  assert.equal(json.bests.kursi_dangal, 1500);
  assert.equal(json.bests.vote_catcher, 500);
  assert.ok(Array.isArray(json.recent) && json.recent.length >= 3);
});

test('logout revokes refresh token', async () => {
  const token = mobileRefreshToken;

  const logout = await call('POST', '/api/auth/logout', { body: { refreshToken: token } });
  assert.equal(logout.status, 200);
  assert.equal(logout.json.ok, true);

  const refresh = await call('POST', '/api/auth/refresh', { body: { refreshToken: token } });
  assert.equal(refresh.status, 401);
});

test('refresh rotation works; reuse of old token rejected and revokes sessions', async () => {
  // Fresh login: the logout test's revoked-token reuse revoked all sessions.
  const login = await call('POST', '/api/auth/login', {
    body: { identifier: player.email, password: player.password },
  });
  assert.equal(login.status, 200);
  refreshToken = login.json.refreshToken;

  const rotated = await call('POST', '/api/auth/refresh', { body: { refreshToken } });
  assert.equal(rotated.status, 200);
  assert.ok(rotated.json.accessToken);
  assert.ok(rotated.json.refreshToken);
  assert.notEqual(rotated.json.refreshToken, refreshToken);
  const newRefreshToken = rotated.json.refreshToken;

  const reuse = await call('POST', '/api/auth/refresh', { body: { refreshToken } });
  assert.equal(reuse.status, 401);

  // Reuse detection revoked ALL sessions, including the freshly rotated one.
  const afterReuse = await call('POST', '/api/auth/refresh', { body: { refreshToken: newRefreshToken } });
  assert.equal(afterReuse.status, 401);
});

test('change-password revokes refresh tokens and new password works', async () => {
  const login = await call('POST', '/api/auth/login', {
    body: { identifier: player.email, password: player.password },
  });
  assert.equal(login.status, 200);
  const token = login.json.refreshToken;
  const bearer = login.json.accessToken;

  const changed = await call('POST', '/api/auth/change-password', {
    token: bearer,
    body: { currentPassword: player.password, newPassword: 'NewSecret@123' },
  });
  assert.equal(changed.status, 200);

  const refresh = await call('POST', '/api/auth/refresh', { body: { refreshToken: token } });
  assert.equal(refresh.status, 401);

  const relogin = await call('POST', '/api/auth/login', {
    body: { identifier: player.email, password: 'NewSecret@123' },
  });
  assert.equal(relogin.status, 200);
});

test('unknown route 404 with error envelope', async () => {
  const { status, json } = await call('GET', '/api/does-not-exist');
  assert.equal(status, 404);
  assert.equal(json.error.code, 'NOT_FOUND');
});
