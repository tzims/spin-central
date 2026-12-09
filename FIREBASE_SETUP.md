# Connecting Spin Central to Firebase (about 15 minutes)

Until this is done, the game runs in **offline mode**: same rules, saved on the device.
After it's done, every player gets a guest account and the server owns every coin.

You'll need a Google account and a payment card. The card is for Firebase's Blaze plan, which
Cloud Functions require. Our usage should stay inside the free allowance. Step 3 sets an alert
so you'd be warned long before any real cost.

## 1. Create the project
1. Go to https://console.firebase.google.com and click **Create a project**.
2. Name it `spin-central` (Firebase adds a suffix, e.g. `spin-central-4f2a1`). Note the **project ID**.
3. Google Analytics: you can turn it on (useful in Stage 5) or skip it for now.

## 2. Turn on guest sign-in and the database
1. **Build → Authentication → Get started → Sign-in method → Anonymous → Enable → Save.**
2. **Build → Firestore Database → Create database.** For location, choose `europe-west2 (London)`, and start in **production mode**.
   (Our rules block all direct access anyway; only our server function can read or write.)

## 3. Switch to Blaze and set a budget alert
1. Click **Upgrade** (bottom-left) and choose **Blaze**, then add your card.
2. Set a budget of **£5** with alerts at 50%, 90% and 100%. Firebase offers this during the upgrade, or you can find it in Google Cloud Console → Billing → Budgets & alerts.

Free monthly allowance at the time of writing (check the Firebase pricing page): 2 million function calls;
Firestore 50,000 reads and 20,000 writes **per day**. Each spin uses 1 read and 1 write.

## 4. Deploy the server (from this PC)
Open PowerShell and run these one at a time:

```powershell
cd "C:\Users\thoma\OneDrive\App\server"
```

```powershell
firebase login
```

```powershell
firebase use --add
```
Pick your project and give it the alias `default`. This replaces the placeholder in `server/.firebaserc`.

```powershell
firebase deploy --only "functions,firestore:rules"
```
The first deploy takes a few minutes. When it finishes it prints the function URL, something like
`https://europe-west2-spin-central-4f2a1.cloudfunctions.net/api`.

## 5. Point the game at it
1. Firebase console → **Project settings (gear) → General → Web API key**. Copy it.
2. Copy `SpinCentral/config/firebase.example.json` to `SpinCentral/config/firebase.json` and fill in:
   ```json
   {
     "api_key": "AIza...your key...",
     "functions_url": "https://europe-west2-YOUR-PROJECT-ID.cloudfunctions.net/api"
   }
   ```
3. Run the game. Settings should now say **Guest account** instead of *Offline test profile*.

The Web API key only identifies your project; it isn't a password. Our Firestore rules and the
server's token check are what protect the data. Later (Stage 4) we'll add **App Check** so only the
real Spin Central app can call the server.

## Before deploying any rule change
Server and game must stay identical. After editing `economy.gd` or `volt_math.gd`:

```powershell
& "C:\Users\thoma\OneDrive\App\tools\godot\Godot_v4.7.2-stable_win64_console.exe" --headless --path "C:\Users\thoma\OneDrive\App\SpinCentral" --script res://tests/make_vectors.gd
```

```powershell
cd "C:\Users\thoma\OneDrive\App\server\functions"; npm test
```

All tests must pass before `firebase deploy`.

## Testing the online code without Firebase
`npm run fake-server` (in `server/functions`) starts a local stand-in on port 8787. Then put this in `SpinCentral/config/firebase.json`:
```json
{ "api_key": "fake", "functions_url": "http://127.0.0.1:8787/api",
  "test_sign_up_url": "http://127.0.0.1:8787/signUp", "test_refresh_url": "http://127.0.0.1:8787/token" }
```
The `test_` lines only work in test builds. Delete this file afterwards to return to offline mode.
