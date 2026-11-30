# Yomi (يومي)

A personal daily-life app: prayers and azkar, goals, work, family, and money in one place, with voice capture in Egyptian Arabic and English.

- Plan: [docs/PLAN.md](docs/PLAN.md)
- Design: [docs/design/yomi-design.html](docs/design/yomi-design.html)

## Status

Phase 1 (MVP): five tabs (Today, Plan, Deen, Family, Money), encrypted database, English/Arabic with RTL,
PIN + fingerprint lock, prayer times and azkar, goals and tasks, budget with bank-SMS import, voice notes,
and notifications. Test checklist: [docs/PHASE1_TESTING.md](docs/PHASE1_TESTING.md).

## Setup

1. Install Flutter **3.50.1** (stable) and Android Studio (for the Android SDK).
2. `flutter pub get`
3. `flutter test` runs all tests.
4. `flutter run` with a phone connected over USB.

## Getting the app on your phone

Every push to `main` builds the app and publishes it as a GitHub Release.

1. On your phone, open **https://github.com/Sabryeno/yomi/releases/latest** (sign in to GitHub if asked, because the repo is private).
2. Tap **yomi.apk** to download it, then open it.
3. Allow "Install unknown apps" for your browser when asked.
4. For updates, repeat the same steps. The new version installs over the old one and keeps your data.

On Android 13 and newer, sideloaded apps start with "restricted settings". To let Yomi read SMS and bank notifications:
**Settings → Apps → Yomi → ⋮ (top right) → Allow restricted settings**, then grant the permissions inside Yomi.
On Samsung, also turn off **Auto Blocker** while installing (Settings → Security and privacy → Auto Blocker), and set Yomi to **Unrestricted** battery use so prayer alerts arrive on time.

Sideloaded builds are signed with a shared debug key (`android/app/debug.keystore`, not a secret) so updates install over each other.

## Signing a release build

Release builds are signed with your own key. Create it once on any computer with Java:

```bash
keytool -genkey -v -keystore yomi-release.jks -keyalg RSA -keysize 2048 -validity 10000 -alias yomi
```

Keep `yomi-release.jks` and its passwords safe. Losing them means you can't update the app.
Then add four secrets in GitHub (**Settings → Secrets and variables → Actions**):

| Secret | Value |
|---|---|
| `ANDROID_KEYSTORE_BASE64` | output of `base64 -w0 yomi-release.jks` |
| `ANDROID_KEYSTORE_PASSWORD` | keystore password |
| `ANDROID_KEY_ALIAS` | `yomi` |
| `ANDROID_KEY_PASSWORD` | key password |

With the secrets present, the APK is signed with your release key instead of the shared debug key. Switching keys means uninstalling the old app once, so do this before you rely on data in the app (or keep using the debug key until Play is needed).

## Uploading to the Play Console (internal testing)

Only the `play` flavour goes to Play, because Google Play does not allow SMS permissions for apps that are not the default SMS app (this applies to internal testing too). The `personal` flavour with SMS is installed directly as an APK.

1. Play Console → **Create app** → name "Yomi", app, free.
2. **Testing → Internal testing → Create new release**, upload the `.aab` from the CI artifact.
3. Add your Google account to the testers list and open the opt-in link on your phone.

## Privacy

Everything is stored on the phone in an encrypted database. No analytics, ads or trackers. See "What leaves the phone" in [docs/PLAN.md](docs/PLAN.md).
