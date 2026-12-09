# Spin Central: build plan

Original social slots for iPhone. Virtual coins only. Short, fast sessions with no pop-up clutter.

## Where we are: Stage 2 built (£0 spent). Waiting on your Firebase project to go live

| Stage 2 feature | Status |
|---|---|
| Guest accounts: Firebase Anonymous Auth over REST (no plugin), with login kept between launches | Built; tested against a local fake Firebase |
| Server-owned wallet: one Cloud Function (`server/functions`) decides every spin, reward and top-up inside a Firestore transaction | Built; 8 server tests pass |
| Firestore locked: players can't read or write anything directly | Built (`server/firestore.rules`) |
| Game and server rules proven identical (300 spins and 360 economy steps replayed) | Passing |
| Reels keep spinning while the server answers, so there's no visible lag | Done |
| Daily reward: 7-day streak (2K → 15K), claimed in the lobby, resets after a missed day | Done |
| Daily missions: 3 a day (easy/medium/hard) built on Volt Grid mechanics, with a progress strip on the machine screen | Done |
| 8 personal achievements with one-time coin rewards | Done |
| Weekly leaderboard data: best win ÷ bet, recorded on the server (screen comes later) | Recorded |
| Account deletion in Settings (an Apple requirement) | Done |
| Offline mode: same rules on the device when no Firebase config exists | Done (the default for now) |

**To go live:** follow [FIREBASE_SETUP.md](FIREBASE_SETUP.md). It takes about 15 minutes and needs a card for the Blaze plan, which stays inside the free allowance.

## Stage 1 (done)

**Volt Grid**, the first original machine, is fully playable on your PC.

| Feature | Status |
|---|---|
| 5x3 cluster grid, Volt Core wild, 6 symbols drawn as neon vector art | Done |
| Charge mechanic: winning cells become x2 → x3 → x5 and stack into multipliers on the next win | Done |
| Overload meter → 8 free spins where charges never fade | Done |
| Charges and the meter saved per bet size (switching bets can't be exploited) | Done |
| Spin animation with blur, bounce landing, lightning arcs, win count-up, big-win and Overload celebrations | Done |
| Synthesised sound effects and iPhone haptics | Done (placeholder sounds) |
| Lobby: hero machine, 4 locked machines (Orbit L5, Prism Split L10, two TBC at L15/L20) | Done |
| Coins, XP and levels, bets unlocked by level, free top-up when broke, settings | Done (saved locally) |
| Rule tests (23) and payout simulator | Done |

**Payout balance (600,000 simulated spins):** 95.6% of coins bet are paid back, a win every 2.6 spins, Overload about every 94 paid spins, biggest win 360x the bet.

### Run it

The editor is in `tools/godot`. To open the project in Godot:

```powershell
& "C:\Users\thoma\OneDrive\App\tools\godot\Godot_v4.7.2-stable_win64.exe" --path "C:\Users\thoma\OneDrive\App\SpinCentral" -e
```

Press **F5** in the editor to play. The space bar spins.

To play without opening the editor:

```powershell
& "C:\Users\thoma\OneDrive\App\tools\godot\Godot_v4.7.2-stable_win64.exe" --path "C:\Users\thoma\OneDrive\App\SpinCentral"
```

Game tests (Godot, `--headless --path SpinCentral --script`): `res://tests/test_volt.gd` (23), `res://tests/test_economy.gd` (30). Balance check: `res://tests/sim_volt.gd -- --spins=300000`.
Server tests: `cd server/functions; npm test` (8, including game/server parity).

### Project layout

```
SpinCentral/                  the Godot game
  config/                     firebase.json goes here (see FIREBASE_SETUP.md); absent = offline mode
  scripts/core/
    economy.gd                wallet, XP, daily reward, missions, achievements (reference rules)
    game_state.gd             the game's mirror of the player + local settings
    local_backend.gd          offline backend (same rules, saved on device)
    firebase_backend.gd       online backend (guest login + server calls over REST)
  scripts/machines/volt_grid/
    volt_math.gd              Volt Grid rules and payouts (reference rules)
    volt_board.gd             reels, charge frames, lightning
    volt_grid_screen.gd       spin flow, bet, auto, Overload, mission strip, rules
  scripts/ui/                 lobby (daily reward, missions), design kit, modals, effects
  tests/                      rule tests, economy tests, payout simulator, parity vector generator
server/                       Firebase project
  firestore.rules             blocks all direct access
  functions/src/              volt.js + economy.js (ports of the .gd rules), handler.js
  functions/index.js          the "api" Cloud Function (London region)
  functions/test/             parity, rule, safety and flow tests
  functions/tools/fake_server.js   local stand-in for Firebase
```

---

## Stage 2: what's left before it counts as finished

- Create the Firebase project and deploy ([FIREBASE_SETUP.md](FIREBASE_SETUP.md)).
- Later, add **Sign in with Apple** so players can keep their account across devices and reinstalls. Right now a guest account is lost if the app is deleted.

## Stage 3: rewarded ads and coin purchases (Apple fee £79)

**Prep done (£0 spent):**

| Feature | Status |
|---|---|
| Shop from the **+** on the coin counter: 5 coin packs (£0.99–£19.99) and "Watch a short ad" | Built; works with the test store |
| Rewarded ads: 2,500 coins, 5 a day, only when the player taps (shop and Out of coins) | Built; works with the test ad |
| Server checks Apple-signed purchases (Apple's library). Each pays once; other players' receipts, refunds and unknown products are refused | Built; tested with fake receipts |
| Server checks Google-signed ad callbacks (AdMob server-side verification), pays once each, daily cap | Built; tested with signed test callbacks |
| A purchase interrupted by lost signal is re-sent at the next launch, never lost | Built into the flow |
| Game/server rules identical (parity vectors now include ads and packs) | 12 server tests, 37 economy tests pass |

**Still to do:** follow [STAGE3_CHECKLIST.md](STAGE3_CHECKLIST.md):
- Apple Developer Program (£79).
- App Store Connect products.
- GitHub and Codemagic, then TestFlight.
- Native StoreKit and AdMob plugins: their adapters go in `scripts/core/monetization.gd` and are tested on your iPhone.
- AdMob account with consent messages.

## Stage 4: security, privacy and compliance testing

- The server decides every spin and every purchase, so the phone is only a display.
- Rate limits, and anti-tamper checks on Cloud Functions.
- Privacy policy (free hosting on Firebase Hosting), App Store privacy labels, and **in-app account deletion** (Apple requires this once accounts exist).
- **Age gate on first launch (18+).**
- App Store review prep (see the rules below).

## Stage 5: submit and measure

- App Store listing built around Volt Grid's look, since no other slot game resembles it.
- Firebase Analytics for day-1, day-7 and day-30 retention, session length, and how often missions get completed.
- **Weekly leaderboard:** ranked by **best win as a multiple of the bet**, not total coins. Players who spend more or bet bigger can't buy their way up. This is a fair competition and a key difference from other social slots.

---

## Rules we design around

These are product guardrails, not legal advice. Check App Store Review Guideline 5.3 and a UK source before launch.

1. **Coins never turn into anything of value.** They can't be cashed out, gifted, traded or used for prizes. This keeps us a social game and not gambling. It's also why friend coin-gifting is left out by design.
2. **Honest randomness.** No near-miss fakery. Results come from the same maths the simulator checks. Published rules show the pays.
3. **App Store:** expect the highest age rating for frequent simulated gambling. Purchases go through Apple's in-app purchase system only. Apple turns away copycat apps in crowded categories, and our original machines are the answer to that.
4. **No pressure design:** no pop-ups on launch, no countdown sales, and no interstitial ads.

## Budget (£100 to £200)

| Item | Cost | When |
|---|---|---|
| Godot, Firebase Spark, GitHub, Codemagic free tier | £0 | Now to Stage 3 |
| Apple Developer Program | ~£79 / year | Start of Stage 3 |
| Firebase Blaze (pay-as-you-go) | ~£0 at our scale, with a £5 alert | Stage 2 |
| Optional domain for privacy policy and support | ~£10 / year | Stage 4 |
| **Buffer** | £10 to £110 | Designed sounds, or a short Apple Search Ads test at launch |

## To set up before Stage 3

- [ ] Install Git and create a free GitHub account. Codemagic builds from a GitHub repository.
- [ ] Decide whether you're enrolling with Apple as an individual or a company. This changes the seller name shown on the App Store.
