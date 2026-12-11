# Stage 3: getting ads and coin packs live on iPhone

The code is ready and tested on the PC with a **test store** and **test ad**. The steps below are what's left.
Most need accounts that only you can create. Do them roughly in this order; I can help with each one.

Money: the only required spend is the **Apple Developer Program (about £79/year)**. Codemagic's free
tier (500 macOS build minutes a month), AdMob and Firebase's free allowance cover the rest.

---

## 1. Apple Developer Program (£79/year)
- Enrol at developer.apple.com/programs.
  - **Individual:** fastest (usually 1–2 days), and your legal name shows as the seller on the App Store.
  - **Company:** the company name shows instead. You need a limited company and a free **D-U-N-S number** first, which can take a few days.
  - You can't switch an individual account to a company later without help from Apple. Pick the option you'd be happy to launch under.
- Once enrolled: in **Certificates, Identifiers & Profiles → Identifiers**, register a **bundle ID**, e.g. `uk.yourname.spincentral`. It's permanent, so choose it carefully.

## 2. App Store Connect: app record and coin packs
1. **Agreements, Tax and Banking:** accept the **Paid Apps** agreement and add bank and tax details. Coin packs can't be sold until this shows as *Active*.
2. **Apps → +:** create *Spin Central* (iOS) with your bundle ID.
3. **Monetization → In-App Purchases → +**, type **Consumable**, six times. The Product IDs must match exactly:

   | Product ID | Coins | Price |
   |---|---|---|
   | `sc.coins.40k` | 40,000 | £0.99 |
   | `sc.coins.140k` | 140,000 | £2.99 |
   | `sc.coins.260k` | 260,000 | £4.99 |
   | `sc.coins.600k` | 600,000 | £9.99 |
   | `sc.coins.1400k` | 1,400,000 | £19.99 |
   | `sc.starter` | Starter pack: 30 bets of coins + 10 free-spin tokens | £1.99 |

   Coins are the amounts at levels 1–4; the server pays 2x, 4x or 8x as the player levels up, so keep descriptions general ("A bag of virtual coins. No cash value."). The starter pack is Consumable too: the server only lets each player buy it once.

   Each needs a display name, a description (e.g. "140,000 virtual coins. No cash value.") and a review screenshot of the shop.
4. **Users and Access → Sandbox testers:** add a test Apple ID so you can buy packs on TestFlight without being charged.
5. Note the app's numeric **Apple ID** (App Information). The server needs it (step 6).

## 3. Code on GitHub and builds with Codemagic
- You have a GitHub account. Create a **private** repository called `spin-central`.
- Git isn't installed on this PC yet. With your OK I'll install it, make the first commit and push.
  The `.gitignore` already keeps out secrets (`.p8`, `.p12`, provisioning profiles, `.env`, `firebase.json`).
- At codemagic.io, sign in with GitHub and add the repository. In **Teams → Integrations → App Store Connect**,
  add an **App Store Connect API key** (App Store Connect → Users and Access → Integrations → Keys, role *App Manager*).
  The `.p8` file is downloaded **once**: store it safely, and never put it in the repository.
- I'll write `codemagic.yaml`. It exports the Godot iOS project, signs it automatically with the API key,
  builds it and uploads it to **TestFlight**. Install TestFlight on your iPhone to play the build.

## 4. Native plugins (done in the first Codemagic build)
The game talks to plugins only through `scripts/core/monetization.gd`, so they slot in without touching screens.
- **Purchases (StoreKit 2):** `godot-iap` (OpenIAP) is the most complete. Its iOS side reportedly needs **iOS 17+**, which covers most iPhones in use.
  The app attaches `Economy.account_token(uid)` to each purchase, so a receipt can't be used on another account.
- **Ads:** Poing Studios **AdMob plugin 5.x** (Godot 4.5+, iOS dependencies resolved automatically). It supports
  rewarded ads, Google's consent form (UMP) and the App Tracking Transparency prompt.
- I'll write and test the adapters on the first TestFlight build. iOS plugins can only run on a real iPhone, not on this PC.

## 5. AdMob
1. Create an AdMob account (free) at admob.google.com, add the app (iOS), and create one **Rewarded** ad unit.
2. In the ad unit's **server-side verification** setting, enter the URL of the `admobReward` function
   (`https://europe-west2-YOUR-PROJECT.cloudfunctions.net/admobReward`). The app passes the player's id with each ad,
   and Google tells our server directly when an ad is finished. The server checks Google's signature, pays once per ad and stops after 5 a day.
3. **Privacy & messaging:** create a **GDPR** consent message (needed for UK and EU players) and an **IDFA explainer**
   for Apple's tracking prompt.
4. **Policy notes:**
   - AdMob treats *social casino games* as a standard ad category, and those ads are **on by default** in our app. You can turn them off under Blocking controls → Sensitive categories. Since our players already like slots, I'd leave them on but review this after launch.
   - We never offer real-money prizes, cash-outs or sweepstakes. That keeps us a *social casino* app and out of the stricter gambling rules.
   - If you ever **advertise** Spin Central on Google Ads, that needs a separate Social Casino Games certification. Since September 2026 you apply for it from inside your Google Ads account.
5. While testing, use test ads only. Never tap live ads on your own phone, as AdMob can suspend the account for it.

## 6. Server update (after steps 1, 2 and 5)
```powershell
cd "C:\Users\thoma\OneDrive\App\server\functions"; Copy-Item .env.example .env; notepad .env
```
Fill in `APPLE_BUNDLE_ID` and `APPLE_APP_ID`, then deploy as in FIREBASE_SETUP.md. This adds the `admobReward` function.

## 6b. Text-message codes for friend invites (when you want invites live)
Friend bonuses need a linked phone, and the code is sent by Twilio Verify. Until this is set up, the app says "Phone linking isn't available yet" and everything else works.
1. Sign up at twilio.com, add a little credit, then **Verify → Services → Create**. Name it "Spin Central" and keep the 6-digit SMS code.
2. Copy the **Account SID** and **Auth Token** (Console home) and the **Service SID** (starts `VA`).
3. In `.env` fill in `TWILIO_ACCOUNT_SID`, `TWILIO_AUTH_TOKEN`, `TWILIO_VERIFY_SID`, and set `PHONE_HASH_SECRET` to a long random string. Make one with:
```powershell
-join ((48..57) + (97..122) | Get-Random -Count 40 | ForEach-Object { [char]$_ })
```
Never change `PHONE_HASH_SECRET` once live: it's what recognises a number that has already claimed a bonus.
4. Deploy again. Cost is roughly 5–10p per phone linked.
5. Before sending any offers by text: only text players whose Settings show **Offers by text: ON** (their number and consent time are in Firestore `contacts/`), say who you are, and honour STOP replies (Twilio handles STOP automatically for its numbers).

## 7. App Store review answers (Stage 5, noted now)
- Age rating questionnaire: **Simulated Gambling: Frequent**. This gives the top age rating, and the app is 18+ only anyway.
- Review notes: "Social casino with virtual coins only. Coins have no monetary value, cannot be cashed out or transferred, and no real-world prizes are offered."
- Privacy "nutrition label": identifiers (advertising, when the player allows tracking), purchase history, gameplay data, **phone number** (only if the player links it: account management and fraud prevention, plus marketing if they opt in). A privacy policy URL is required.

---

### What's already built (Stage 3 prep)
- Shop (the **+** on the coin counter): 5 coin packs plus "Watch a short ad", with clear wording that coins have no cash value. It never pops up by itself.
- Rewarded ads: **2,500 coins, up to 5 a day**. Offered in the shop and in the "Out of coins" window, and only ever started by the player.
- Server checks:
  - Apple-signed purchases are checked with Apple's own library.
  - Each transaction pays once. Repeats from the same player are safely ignored. Receipts from another player's account, refunds and unknown products are refused.
  - Google-signed ad callbacks are checked, paid once each and capped per day.
- If the connection drops mid-purchase, nothing is lost: the purchase is only marked complete after the server adds the coins, so iOS re-sends it at the next launch.
- Test store and test ad, used in test builds only, so the full flow runs on the PC (offline and against the fake server).

### Later (Stage 4)
- Apple refund notifications: take back coins from refunded packs.
- Firebase **App Check**, so only the genuine app can call the server.
