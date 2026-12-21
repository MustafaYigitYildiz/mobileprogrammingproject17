# SubTrack setup (everything is free)

SubTrack runs **without any setup**: Gmail scanning falls back to a *demo inbox* and the
content-overlap screen shows *demo numbers*. Follow the steps below to use your **real Gmail**
and **real streaming catalogues**. No credit card or billing account is needed anywhere.

---

## 1. Open and run the app in Android Studio

1. Android Studio → **File → Open** → select the `subtrack_app` folder.
2. Wait for "Gradle sync" and "flutter pub get" to finish (bottom status bar).
3. Start the emulator (**Device Manager → Pixel 10 Pro → ▶**) or plug in your phone.
4. Pick `main.dart` in the run configuration dropdown and press **Run ▶** (Shift + F10).

Command line alternative:

```bash
flutter run
```

> First build only: Android Studio may download the Android NDK 28.2 (Flutter needs it).
> Accept it, or install it from **Settings → Languages & Frameworks → Android SDK → SDK Tools → NDK (Side by side)**.

---

## 2. Connect your real Gmail (Google Cloud, free, ~10 minutes)

### 2.1 Create the project and enable the Gmail API
1. Open <https://console.cloud.google.com/> and sign in with your Gmail.
2. Top bar → project picker → **New project** → name it `SubTrack` → **Create**.
3. Menu ☰ → **APIs & Services → Library** → search **Gmail API** → **Enable**.

### 2.2 OAuth consent screen
1. **APIs & Services → OAuth consent screen** (called **Google Auth Platform** in the new UI) → **Get started**.
2. App name `SubTrack`, support email = your Gmail → **Audience: External** → finish.
3. **Data access → Add or remove scopes** → add `https://www.googleapis.com/auth/gmail.readonly` → **Save**.
4. **Audience → Test users → Add users** → add your Gmail (and your teacher's, if they will test it).
   *The app stays in "Testing" mode: up to 100 test users, no Google review needed.
   Test users have to sign in again every 7 days.*

### 2.3 Android OAuth client (tells Google this app is yours)
1. Get your debug **SHA-1** fingerprint. In a terminal:

   ```powershell
   & "C:\Program Files\Android\Android Studio\jbr\bin\keytool.exe" -list -v -keystore "$env:USERPROFILE\.android\debug.keystore" -alias androiddebugkey -storepass android -keypass android
   ```

   (`keytool` comes with Android Studio but is usually not on your PATH, hence the full path.
   The debug keystore is created the first time you build the app.)
   Copy the line `SHA1: AA:BB:...`.
2. **Clients → Create client** → type **Android**.
   - Package name: `com.subtrack.subtrack`
   - SHA-1: paste it → **Create**.

### 2.4 Web OAuth client (needed by Google Sign-In on Android)
1. **Clients → Create client** → type **Web application** → name `SubTrack server` → **Create**.
2. Copy its **Client ID** (`1234567890-xxxx.apps.googleusercontent.com`).
3. Paste it into `lib/core/secrets.dart`:

   ```dart
   static const String googleServerClientId = String.fromEnvironment(
     'GOOGLE_SERVER_CLIENT_ID',
     defaultValue: '1234567890-xxxx.apps.googleusercontent.com',
   );
   ```

4. Run the app again → **Continue with Google** → choose your account → allow read-only Gmail.

**Troubleshooting**
| Symptom | Fix |
|---|---|
| "Google Sign-In isn't set up yet" dialog | `googleServerClientId` is empty in `secrets.dart` |
| Account picker closes immediately / "canceled" | SHA-1 or package name in the Android client is wrong |
| Scan fails with "not a test user" | Add your Gmail under **Audience → Test users** |
| Scan fails with 403 | Gmail API is not enabled in this Cloud project |

---

## 3. Real streaming catalogues for "Content overlap" (TMDB, free)

1. Create a free account at <https://www.themoviedb.org/signup>.
2. Profile → **Settings → API → Create → Developer**, fill in the form (personal / educational use).
3. Copy either the **API Key** or the **API Read Access Token**.
4. Paste it into `lib/core/secrets.dart` → `tmdbApiKey` `defaultValue`.

TMDB's terms ask for credit: SubTrack shows "Catalogue data: TMDB · Streaming availability: JustWatch" on the screen.
*This product uses the TMDB API but is not endorsed or certified by TMDB.*

---

## 4. Try the renewal reminder quickly

The demo inbox has **Netflix renewing tomorrow**. After the first scan you get the
"Netflix renews tomorrow" notification immediately (Android asks for notification permission first).
Normal reminders arrive at **09:00, one day before** each charge. You can change this per subscription
(Subscription → Remind me → 1/2/3/7 days before).

To keep your private Gmail data out of Git, **don't commit `secrets.dart` with real keys** to a public repository.
