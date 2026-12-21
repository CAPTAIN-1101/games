# Setup — NETA KHEL

## 1. Frontend demo (no backend needed)
```bash
unzip neta_khel_flutter_getx.zip
cd neta_khel
flutter create --platforms=web,android,ios .
cp docs/web_index_backup.html web/index.html   # restore SEO/meta (create may overwrite)
flutter pub get
flutter analyze && flutter test
flutter run -d chrome        # web demo
flutter run                  # Android device/emulator
flutter build web --release  # production web build -> build/web
```
Deploy `build/web` to any static host with an SPA fallback rewrite to
`index.html` (Netlify `_redirects`: `/* /index.html 200`; Vercel rewrites;
Firebase hosting rewrites) so deep links/refresh work.

Guest demo includes: all 13 games, local best scores, character gallery,
local leaderboard, sound settings. No account, no server.

## 2. Backend (accounts + global leaderboard)
Requires Node >= 18.
```bash
cd backend
cp .env.example .env
# edit .env: set JWT_SECRET to a long random string
npm install
npm run seed     # optional: demo@netakhel.local / Demo@1234 (LOCAL TESTING ONLY)
npm start        # API on http://localhost:4000
npm test         # API test suite
```
Environment: `PORT`, `JWT_SECRET`, `JWT_EXPIRES`, `REFRESH_DAYS`,
`CORS_ORIGIN` (comma list or *), `DATA_FILE` (JSON store path).

## 3. Connect app to backend
App → Settings → API URL:
- Web, same computer: `http://localhost:4000`
- Android emulator: `http://10.0.2.2:4000`
- Real phone on same Wi-Fi: `http://<computer-LAN-IP>:4000`
  (start backend with PORT=4000; allow firewall port)
- Production: `https://api.yourdomain.com`
Use **Test connection** in Settings (calls `GET /api/health`).
If the backend is unreachable the app stays fully playable as guest;
scores queue locally and sync after next login.

## 4. Production deploy notes
- Host backend on Render/Railway/Fly/VPS with HTTPS; set env vars there.
- JSON file store suits demo/small scale. For real users migrate
  `backend/src/models/store.js` to MongoDB/Postgres — controllers only use
  its repository functions, so routes don't change.
- Delete the demo seed user, set `CORS_ORIGIN` to your web domain.
- Add: privacy policy page, Play Store data-safety form (account data:
  name/age/mobile/email), satire disclaimer in listing, support email for
  complaints/removal requests.
- Future: OTP verification for mobile, password reset email, admin panel,
  anti-cheat score sanity (bounds already enforced server-side).

## 3D characters (v1.1)
Sprites: `assets/characters/<id>.png` + `<id>_action.png` (transparent,
512px tall). Models: `assets/models/<id>.glb` viewed with
`model_viewer_plus` (^1.10.0) in the character detail screen.
Replace either file 1:1 with professional artwork/models (same names) —
no code change. Regenerate: `python3 tool/process_sprites.py` (needs the
raw sheets in `assets/characters_raw/`, not shipped in the zip) and
`python3 tool/generate_models.py`. Android: viewer uses WebView — see the
model_viewer_plus README if blank on old devices. AR is disabled.
