# NETA KHEL — Backend API

Node.js (≥18) + Express API for NETA KHEL: registration/login, scores and
leaderboards for the 13 games. Fictional satire only — no real persons,
parties or symbols. Storage is a JSON file by default (zero setup); see
"Swapping the storage layer" for Mongo/Postgres.

Dependencies (only these): `express`, `cors`, `jsonwebtoken`, `bcryptjs`,
`dotenv`. Security headers are set by a small manual middleware (no helmet).

## Quick start

```bash
cd backend
npm install
cp .env.example .env        # then set a real JWT_SECRET
npm run seed                # optional demo account + scores
npm start                   # http://localhost:4000
npm test                    # node:test suite (temp data file, ephemeral port)
npm run dev                 # watch mode
```

Demo account from `npm run seed`: `demo@netakhel.local` / `Demo@1234`
(name "Demo Player", age 25, mobile 9876543210).
**Remove/disable the demo account before any production deployment.**

## Environment (.env)

| Variable       | Default          | Meaning                                             |
| -------------- | ---------------- | --------------------------------------------------- |
| `PORT`         | `4000`           | HTTP port                                           |
| `JWT_SECRET`   | (dev fallback)   | Secret for access-token JWTs — set a long random one in production |
| `JWT_EXPIRES`  | `1h`             | Access-token lifetime                               |
| `REFRESH_DAYS` | `30`             | Refresh-token lifetime in days                      |
| `CORS_ORIGIN`  | `*`              | `*`, or a comma-separated allowlist of origins      |
| `DATA_FILE`    | `./data/db.json` | JSON store path (relative paths resolve inside `backend/`) |

## Endpoints

All errors use the envelope `{ "error": { "code": "...", "message": "..." } }`.
Passwords/hashes are never returned. Authenticated routes need
`Authorization: Bearer <accessToken>`.

### Health
- `GET /api/health` → `{ ok: true, service: "neta-khel-api", time: "<ISO>" }`

### Auth
- `POST /api/auth/register` `{ name, age, mobile, email, password }`
  - name 2–60 chars; age integer 5–120; Indian mobile: 10 digits starting
    6–9, optional `+91`/`91` prefix (stored normalized to 10 digits);
    valid email; password ≥ 8 chars. Unique email + mobile (`409` on clash).
  - → `201 { user: { id, name, age, mobile, email }, accessToken, refreshToken }`
- `POST /api/auth/login` `{ identifier, password }` — identifier is email or mobile.
  → `200 { user, accessToken, refreshToken }`; wrong credentials → `401`.
- `POST /api/auth/refresh` `{ refreshToken }` → new `{ user, accessToken, refreshToken }`.
  Refresh tokens rotate: the old token is revoked on use. Reusing a revoked
  token revokes **all** of that user's refresh tokens (theft detection).
- `POST /api/auth/logout` `{ refreshToken }` → `{ ok: true }` (revokes that token).
- `GET /api/auth/me` (Bearer) → `{ user }`
- `PATCH /api/auth/me` (Bearer) `{ name?, age? }` → `{ user }` (same validation)
- `POST /api/auth/change-password` (Bearer) `{ currentPassword, newPassword }`
  → `{ ok: true }`; revokes all refresh tokens, so log in again afterwards.

Access tokens are JWTs (default 1h). Refresh tokens are opaque 48-byte hex
values; only their SHA-256 hashes are stored, with expiry (default 30 days).

### Scores & leaderboards
Game IDs (exactly these 13): `kursi_dangal`, `kursi_race`, `bike_rally`,
`sansad_sprint`, `vote_catcher`, `poster_pop`, `memory_match`, `rally_snake`,
`wall_tod`, `helicopter_hawa`, `sixer_challenge`, `tug_of_war`, `janata_quiz`.

- `POST /api/scores` (Bearer) `{ gameId, score, meta? }` — score integer
  0–10,000,000; `meta` optional object.
  → `201 { score: { id, gameId, score, createdAt }, best, isBest }`
- `GET /api/leaderboard/:gameId?limit=20` → best score per user, desc:
  `[{ rank, name, score, gameId }]` (limit 1–100)
- `GET /api/leaderboard?limit=20` → overall: sum of each user's per-game bests:
  `[{ rank, name, score }]`
- `GET /api/scores/me` (Bearer) → `{ bests: { gameId: score }, bestList: [{ gameId, score }], recent: [...] }`

## Security notes

- bcrypt password hashing (10 rounds); login compares against a dummy hash
  for unknown accounts to avoid timing-based account enumeration.
- CORS from `CORS_ORIGIN`; JSON body limit 100kb; manual security headers
  (`X-Content-Type-Options`, `X-Frame-Options: DENY`, `Referrer-Policy`,
  CSP `default-src 'none'`, …); `X-Powered-By` disabled.
- In-memory rate limits per IP: auth routes 20 / 15 min, general 300 / 15 min
  (`429 { error: { code: "RATE_LIMITED" } }` with `Retry-After`).
- Central error handler; no stack traces in responses; `404` envelope for
  unknown routes.
- Run behind HTTPS in production and set a strong `JWT_SECRET`. The rate
  limiter and JSON store are single-instance only.

## Project structure

```
src/
  index.js               entrypoint (dotenv + listen)
  app.js                 createApp() — express wiring, headers, limits
  seed.js                demo account + scores (npm run seed)
  config/env.js          env read at create time
  routes/                auth.routes.js, scores.routes.js
  controllers/           auth.controller.js, scores.controller.js
  middleware/            auth.js, rateLimit.js, errorHandler.js, validate.js
  models/store.js        JSON file store (atomic tmp+rename writes)
  utils/                 tokens.js, validation.js, gameIds.js
test/api.test.js         node:test + fetch integration tests
```

## Swapping the storage layer (Mongo / Postgres)

All persistence goes through `src/models/store.js`, which exposes a small
repository-style interface: `createUser`, `findUserById/Email/Mobile`,
`updateUser`, `createRefreshToken`, `findRefreshTokenByHash`,
`revokeRefreshToken`, `revokeAllRefreshTokensForUser`, `createScore`,
`scoresForUser`, `allScores`. Controllers/routes never touch the file.

To move to a real database:

1. Create e.g. `src/models/store.mongo.js` (or `store.postgres.js`)
   implementing the same method names. Keep the record shapes:
   `users { id, name, age, mobile, email, passwordHash, createdAt, updatedAt }`,
   `refreshTokens { id, userId, tokenHash, expiresAt, revokedAt, createdAt }`,
   `scores { id, userId, gameId, score, meta, createdAt }`.
2. Add unique indexes on `users.email`, `users.mobile` and
   `refreshTokens.tokenHash`; index `scores(userId, gameId)` and
   `scores(gameId, score desc)` for leaderboards.
3. Make the methods `async` and `await` them in the controllers (the only
   call-site change), then point `createStore` in `src/app.js` (and
   `src/seed.js`) at the new implementation, reading the connection string
   from an env var such as `DATABASE_URL`.
4. For leaderboards at scale, replace the in-memory aggregation in
   `scores.controller.js` with a `GROUP BY user_id` max/sum query.

The JSON store is fine for local play, demos and a single small instance;
it rewrites the whole file on each write and is not safe for concurrent
multi-instance deployments.
