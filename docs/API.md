# NETA KHEL API

Base: `http://localhost:4000` · JSON · errors `{ "error": { "code": "...", "message": "..." } }`

## Health
`GET /api/health` → `{ ok: true, service: "neta-khel-api", time: "..." }`

## Auth
| Method | Path | Body | Notes |
|---|---|---|---|
| POST | /api/auth/register | {name, age, mobile, email, password} | age 5–120, Indian mobile 10 digits 6–9 (optional +91), password ≥ 8. 409 if email/mobile exists. Returns {user, accessToken, refreshToken} |
| POST | /api/auth/login | {identifier, password} | identifier = email or mobile |
| POST | /api/auth/refresh | {refreshToken} | rotates refresh token; old token revoked |
| POST | /api/auth/logout | {refreshToken} | revokes refresh token |
| GET | /api/auth/me | — | Bearer access token |
| PATCH | /api/auth/me | {name?, age?} | Bearer |
| POST | /api/auth/change-password | {currentPassword, newPassword} | Bearer; revokes all refresh tokens |

Access token: JWT, 1h default. Refresh token: opaque, hashed at rest,
30 days default, rotated on every use.

## Scores & leaderboard
| Method | Path | Notes |
|---|---|---|
| POST | /api/scores | Bearer. {gameId, score, meta?}. gameId must be one of the 13 game ids; score 0–10,000,000 |
| GET | /api/leaderboard/:gameId?limit=20 | Best score per user for that game |
| GET | /api/leaderboard | Overall: sum of per-game bests |
| GET | /api/scores/me | Bearer. My best per game + recent scores |

Game IDs: kursi_dangal, kursi_race, bike_rally, sansad_sprint, vote_catcher,
poster_pop, memory_match, rally_snake, wall_tod, helicopter_hawa,
sixer_challenge, tug_of_war, janata_quiz.

Rate limits: auth 20 req/15 min/IP, general 300 req/15 min/IP.
