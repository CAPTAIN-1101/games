# NETA KHEL — Political Satire Game Hub

13 fictional neta mini-games with **9 netas in 3D** in one Flutter + GetX app
(Web + Android/iOS),
with an optional Node.js backend for accounts and leaderboards.
**Play as Guest works 100% without the backend** — perfect for showing a demo.

> **Satire disclaimer:** All characters are fictional parody archetypes created
> for entertainment. Names are deliberately altered puns. This game is not
> affiliated with, endorsed by, or connected to any political party, leader,
> government body or news organisation. No real persons, party symbols or
> quotes are used. Cartoon fighting is fictional — do not imitate it.

## Games
Kursi Dangal (fighting) · Kursi Race (car) · Bike Rally Rush · Sansad Sprint
(endless runner) · Vote Catcher · Poster Pop · Neta Memory Match · Rally
Snake · Wall Tod (brick breaker) · Helicopter Hawa (flappy) · Sixer
Challenge (cricket timing) · Rassi Kheench (tug of war) · Janata Quiz.
Controls and scoring: [docs/GAMES.md](docs/GAMES.md).

## 3D characters (v1.1)
- **In games:** original 3D-render-style sprite artwork for all 9 netas
  (idle + action poses, transparent PNGs in `assets/characters/`), animated
  with bob/lean/squash/flip/hit-flash in every canvas game, hub, gallery and
  character-select strips. The procedural vector painter remains as an
  automatic fallback if a sprite fails to load.
- **True 3D gallery:** tap any neta (hub strip or Characters tab) for an
  interactive 3D model viewer — drag to rotate, pinch to zoom, auto-rotate
  toggle — powered by `model_viewer_plus` and real `.glb` models in
  `assets/models/` (procedurally generated stylised low-poly characters,
  `tool/generate_models.py`).
- **Swap in professional assets 1:1:** replace `assets/characters/<id>.png`
  / `<id>_action.png` (transparent PNG, ~512px tall) and/or
  `assets/models/<id>.glb` (glTF binary, ~1.8 units tall, origin at feet,
  facing +Z — e.g. exported from Blender/Mixamo) with the same file names.
  No code changes needed. Regenerate sprites with `tool/process_sprites.py`
  and models with `python3 tool/generate_models.py`.
- Roster: Jogi Ji, Harul Bhaiya, Mota Bhai, Didi Express, Cyclewala Bhaiya,
  Jhaadu Lal, Anna Ji, Pradhan Ji, Thalaiva Star — fictional parody
  archetypes only, no real likenesses, names, parties or symbols.
- Android note: `model_viewer_plus` renders via WebView; if the viewer is
  blank on an old Android version, check the package README (minSdk /
  cleartext notes). iOS uses WKWebView. AR is disabled.

## Quick start — demo (no backend)
```bash
unzip neta_khel_flutter_getx.zip
cd neta_khel
flutter create --platforms=web,android,ios .
cp docs/web_index_backup.html web/index.html
flutter pub get
flutter run -d chrome        # or: flutter run  (Android device/emulator)
```
Tap **Play as Guest (Demo)**. All 13 games, local best scores, sound settings
work offline. Note: this project was not compiled in the build VM (no Flutter
SDK there) — first `flutter analyze` on your machine is the real check; paste
any error output to get it fixed.

## Optional backend — accounts + leaderboard
```bash
cd backend
cp .env.example .env         # set a strong JWT_SECRET
npm install
npm run seed                 # optional demo user (local testing only)
npm start                    # http://localhost:4000
```
Then in the app: **Settings → API URL** —
web on same machine: `http://localhost:4000` ·
Android emulator: `http://10.0.2.2:4000` ·
real phone: `http://<your-computer-LAN-IP>:4000`.
Sign up with name, age, mobile, email, password; scores sync to the global
leaderboard. API reference: [docs/API.md](docs/API.md).
Full setup + deploy notes: [docs/SETUP.md](docs/SETUP.md).

## Structure
```
lib/app/       routes, theme, bindings, config
lib/data/      characters, games catalogue, models, services (api/auth/score/audio/storage)
lib/modules/   title, hub, auth, characters, leaderboard, profile, settings
lib/games/     shared shell/painter + one folder per game
backend/       Node.js Express API (auth, scores, leaderboard)
tool/          generate_audio.py · generate_models.py · process_sprites.py
assets/audio/  WAV sfx + dhol music loop (generated, no copyrighted audio)
assets/characters/  3D-style sprite PNGs (idle + action, 9 netas)
assets/models/      true 3D .glb models for the gallery viewer
```

## Production checklist
- Backend: strong `JWT_SECRET`, HTTPS host (Render/Railway/VPS), move JSON
  store to MongoDB/Postgres (repository layer is ready), remove demo seed,
  set `CORS_ORIGIN` to your domain.
- App: point API URL to production, add privacy policy, Play Store listing
  with satire disclaimer, consider flutter_secure_storage for tokens and
  OTP/mobile verification if accounts grow.
