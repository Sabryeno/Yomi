# Yomi (يومي)

A personal daily-life app: prayers and azkar, goals, work, family, and money in one place, with voice capture in Egyptian Arabic and English.

- Plan: [docs/PLAN.md](docs/PLAN.md)
- Design: [docs/design/yomi-design.html](docs/design/yomi-design.html)

## Status

Phase 0: project setup, CI, and the ADCB bank-SMS parser with tests.

## Setup

1. Install Flutter **3.50.1** (stable) and Android Studio (for the Android SDK).
2. `flutter pub get`
3. `flutter test` runs all tests.
4. `flutter run` with a phone connected over USB.

## Getting the app on your phone

Every push to `main` runs the **Build** workflow on GitHub:

1. Open the repo on GitHub, then **Actions**, then the latest **Build** run.
2. Download the `yomi-apk` artifact, unzip it, and open the `.apk` on your phone.
3. Allow "Install unknown apps" for your browser or file manager when asked.

On Android 13 and newer, sideloaded apps start with "restricted settings". To let Yomi read SMS and bank notifications:
**Settings → Apps → Yomi → ⋮ (top right) → Allow restricted settings**, then grant the permissions inside Yomi.
On Samsung, also turn off **Auto Blocker** while installing (Settings → Security and privacy → Auto Blocker), and set Yomi to **Unrestricted** battery use so prayer alerts arrive on time.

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

With the secrets present, CI also builds a signed release APK and AAB. Without them it builds a debug APK only.

## Uploading to the Play Console (internal testing)

Only the `play` flavour goes to Play, because Google Play does not allow SMS permissions for apps that are not the default SMS app (this applies to internal testing too). The `personal` flavour with SMS is installed directly as an APK.

1. Play Console → **Create app** → name "Yomi", app, free.
2. **Testing → Internal testing → Create new release**, upload the `.aab` from the CI artifact.
3. Add your Google account to the testers list and open the opt-in link on your phone.

## Privacy

Everything is stored on the phone in an encrypted database. No analytics, ads or trackers. See "What leaves the phone" in [docs/PLAN.md](docs/PLAN.md).
