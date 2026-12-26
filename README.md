# SplitUp

Share a room, split the bills, see who owes whom.

A group joins a room (by 6-character code, invite link or email), adds bills,
and tracks each person's share from **Unpaid → Marked paid → Paid**. Monthly
bills like rent repeat automatically, with reminders before and after the due
date.

- **App:** Flutter + GetX, for Android (iOS works too; there is no web app)
- **Backend:** Firebase — Auth, Firestore, Cloud Functions (TypeScript), Storage, Cloud Messaging
- **Firebase project:** `split-up-f4f1d`

## What's in it

| Area | Features |
| --- | --- |
| Delete account | Profile > Delete account (required by Google Play): allowed once you are settled up |
| Account | **No-password sign-in**: Google (name and photo filled in, no profile step) or an emailed one-tap sign-in link; Apple on iPhone; email + password still available; profile name, photo, phone |
| Rooms | Create (name, currency, icon); unique code without look-alike characters; share invite link; invite by email (waits for people who haven't signed up); approve new members; admins; transfer ownership; remove, leave; reset code and link |
| Splits | Google Pay-style "Split an expense": up to 20 people, equal, exact amounts, percentages or shares (2:1:1) with a live per-person preview; **any currency per expense**; paid by anyone; due date; note; receipt photo; "Send requests" notifies everyone; edit and delete with the permission rules below |
| Payments | Money moves outside the app (cash or transfer). "I've paid" with method, note and proof photo; the person who got the money confirms or rejects with a reason; mark paid directly for cash; undo; **Remind** everyone who hasn't paid; split shows Settled when everyone has paid |
| Monthly bills | Repeat on day 1–28 or the last day, due N days later, optional end month; pause, resume, skip next month, change the amount, end; a re-run of the job never creates a duplicate |
| Reminders | 2 days before, on the due date, then every 3 days while overdue |
| Balances | Net balance per member in every room; "You owe" / "You're owed" totals across all rooms on Home |
| Settle up | Per person: pay everything you owe them in one go (they confirm), or mark everything they owe you as received; "Confirm all"; plus the fewest-payments plan for the whole room |
| Comments | A comment thread on every bill; everyone on the bill is notified |
| Find & export | Search bills, filter (you owe / owed to you / overdue / monthly), export the room to CSV |
| Stats | Spending per month (last 6 months), your share, who paid the most |
| Monthly summary | On the 1st, everyone gets last month's totals for each room |
| Log | Room activity log and per-split history |
| Notifications | Push (FCM, high-priority Android channel) plus an in-app banner the moment something arrives and an inbox; tapping opens the split; opening a split marks its notifications read; switches per kind (requests, payments, reminders, comments, monthly summary) and mute per room |

**Design.** Plus Jakarta Sans (bundled, works offline), light and dark themes,
gradient balance cards, amounts that count up, staggered list entrances, press
feedback, room icons and amounts that fly between screens, skeleton loaders and
confetti when everything is settled. All motion switches off when the phone's
"reduce motion" setting is on.

**Money is never a floating-point number.** Every amount is an integer in minor
units (1 QAR = 100 dirhams). Rounding leftovers go one unit at a time to the
first people in the list, so shares always add up to the total exactly.
`lib/core/utils/split_calculator.dart` and `functions/src/calc.ts` are the same
algorithm with the same tests.

**The app never writes money or membership.** Every change goes through a
Cloud Function that re-checks permissions and the current status inside a
transaction. Firestore rules make those documents read-only to clients.

### Who can do what

| Action | Room owner / admin | Split creator | Payer | Participant |
| --- | --- | --- | --- | --- |
| Rename room, invite, remove members, reset code | Yes | No | No | No |
| Add a split | Yes | Yes | Yes | Yes |
| Edit or delete a split nobody has paid | Yes | Yes | No | No |
| Edit a split after someone paid (title, date, note only) | Yes | No | No | No |
| Tap "I've paid" on own share | Yes | Yes | n/a | Yes |
| Confirm or reject a Marked paid share | Yes | Yes | Yes | No |
| Mark any share paid directly | Yes | Yes | Yes | No |
| Undo a paid share | Yes | Yes | No | No |

## Project layout

```
lib/
  main.dart                  start-up, emulator switch
  firebase_options.dart      PLACEHOLDER: generate with flutterfire configure
  app/                       config, routes, theme, start-up bindings
  core/
    services/                api (Cloud Functions), auth, push, deep links, storage
    utils/                   money, split_calculator, dates, ui helpers
    widgets/                 avatar, status chip, amount field, empty state...
  data/                      models and live Firestore queries
  modules/                   one folder per screen (controller + view)
functions/
  src/                       rooms, invites, splits, shares, scheduled, notify
  test/unit                  calculator tests
  test/e2e                   end-to-end tests against the emulators
firestore.rules  storage.rules  firestore.indexes.json  firebase.json
```

## Run it locally (no Firebase setup needed)

Needs Flutter 3.47+, Node 22 and the Firebase CLI (`npm i -g firebase-tools`).

```bash
cd functions && npm install && npm run build && cd ..
```

```bash
firebase emulators:start --project demo-splitup
```

In a second terminal:

```bash
flutter run --dart-define=USE_EMULATOR=true
```

On an Android emulator the app reaches the emulators at `10.0.2.2`
automatically. On a real phone, pass your computer's IP:
`--dart-define=EMULATOR_HOST=192.168.1.20`. The emulator UI at
http://localhost:4000 shows the data. Push notifications don't run against the
emulators; everything still appears in the in-app inbox.

## Tests

```bash
flutter test
```

```bash
cd functions && npm test
```

```bash
cd functions && npm run test:e2e
```

`test:e2e` starts the emulators and runs 21 scenarios through the real
callable functions: joining, approvals, every split type, I've paid → reject →
confirm, two confirmations at once, mark paid directly, undo, edit and delete
rules, monthly bills (including a re-run creating nothing), reminders, leaving,
email invites before and after sign-up, roles, resetting the code, settle up
and confirm all, comments, skipping a month and changing a monthly amount,
the monthly summary, and rejecting signed-out calls.

## Going live

App ID everywhere: **`com.splitroom.app`** (Android package and iOS bundle ID).
Firebase project: **`split-up-f4f1d`**.

### 1. Firebase console

1. **Upgrade to Blaze** (pay as you go). Cloud Functions and the daily jobs need
   it; a small group stays inside the free quota.
2. **Build > Authentication > Sign-in method:** enable **Email/Password** and,
   inside it, **Email link (passwordless sign-in)**; enable **Google**; enable
   **Apple** (needed on iPhone).
3. **Build > Firestore Database:** create the database in production mode, in a
   region near you (for example `me-central1` Doha, or `europe-west1`).
4. **Build > Storage:** create the default bucket.
5. **Project settings > General > Your apps:**
   - **Android app**, package `com.splitroom.app`. Add the SHA-1 and SHA-256 of
     your debug key and of your Google Play upload key (step 3 below), then
     download **`google-services.json`** into `android/app/`.
   - **Apple app**, bundle ID `com.splitroom.app`. Download
     **`GoogleService-Info.plist`** into `ios/Runner/` (add it to the Runner
     target in Xcode) and add its `REVERSED_CLIENT_ID` as a URL scheme.
   With those, `lib/firebase_options.dart` can be written (or run
   `flutterfire configure --project=split-up-f4f1d`).
6. **Project settings > Cloud Messaging:** upload an **APNs key** for iPhone
   notifications. Android needs nothing more: the app creates the "Payment
   requests and updates" notification channel itself.
7. **Extensions** (optional): install **Trigger Email from Firestore** with the
   collection `mail`, so email invites reach people who have no account yet.

### 2. Deploy from GitHub (no keys on your computer)

`.github/workflows/deploy.yml` deploys functions, rules, indexes and the website
on every push to `main`. It needs one repository secret:

1. Google Cloud console > IAM & Admin > Service Accounts (project
   `split-up-f4f1d`) > **Create service account** `github-deploy` with roles
   **Firebase Admin**, **Cloud Functions Admin**, **Cloud Run Admin**,
   **Service Account User**, **Artifact Registry Administrator** and
   **Cloud Scheduler Admin**.
2. On that account: Keys > Add key > JSON. Keep the file private.
3. GitHub repo > Settings > Secrets and variables > Actions > **New repository
   secret** named **`FIREBASE_SERVICE_ACCOUNT`**, paste the whole JSON file.
4. Merge into `main` (or run the workflow from the Actions tab).

   **Still on the free Spark plan?** Actions > Deploy to Firebase > Run workflow,
   and choose **`hosting`** under "What to deploy". That publishes the privacy
   policy, delete-account, invite and sign-in pages, which Google Play needs.
   Cloud Functions (rooms, bills, payments, notifications) need the Blaze plan.

`.github/workflows/ci.yml` runs the analyzer, the app tests and the backend
tests on the emulators for every push.

### 3. Google Play

1. Create the upload key once, on your computer (keep the file and passwords
   safe; Google Play needs the same key for every update):

   ```bash
   keytool -genkey -v -keystore upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
   ```

2. Add four repository secrets: **`ANDROID_KEYSTORE_BASE64`** (the output of
   `base64 -w0 upload-keystore.jks`), **`ANDROID_KEYSTORE_PASSWORD`**,
   **`ANDROID_KEY_ALIAS`** (`upload`) and **`ANDROID_KEY_PASSWORD`**.
3. Push a tag like `v1.0.0`. `.github/workflows/android-release.yml` builds a
   signed **app bundle**; download it from the run's Artifacts and upload it in
   the Play Console. (Locally: create `android/key.properties` as described in
   `android/app/build.gradle.kts` and run `flutter build appbundle`.)
4. Store listing, Data safety answers and content rating: see
   `docs/google-play-listing.md`. The privacy policy is served at
   `https://split-up-f4f1d.web.app/privacy.html` (replace `borntough0101@gmail.com` in
   `hosting/privacy.html` and the listing first).

### 4. Invite links and sign-in links on phones

Firebase Hosting serves only the small site in `hosting/` (there is no web
app): the privacy policy, `/j/<code>` invite pages that open the app or send
people to Google Play, the email sign-in landing page, and the files that let
those links open the Android app directly.

- `hosting/.well-known/assetlinks.json` lists the SHA-256 of every key the app
  is signed with. It has the debug key of the MacBook used for development; add
  the SHA-256 of your Play **app signing** key (Play Console > Setup > App
  integrity) as a second entry in `sha256_cert_fingerprints` before release.
- Put your Apple Team ID in `hosting/.well-known/apple-app-site-association` and
  turn on Associated Domains, Push Notifications and Sign in with Apple for the
  app ID in your Apple developer account.

## Changing things

- Currencies: `Money.currencies` in `lib/core/utils/money.dart` and
  `CURRENCIES` in `functions/src/config.ts` (keep them the same).
- Time zone for due dates, the monthly job (06:00) and reminders (10:00):
  `TIME_ZONE` in `functions/src/config.ts` (default `Asia/Qatar`).
- Functions region: `REGION` in `functions/src/config.ts` and
  `AppConfig.functionsRegion` in `lib/app/app_config.dart`.

## Not built yet

PDF export and a monthly summary *email* (the summary is sent in-app and as a
push notification). Settle up records payments between two people; the
"fewest payments" plan for the whole room is shown as a suggestion.
