# Getting Owvana onto App Store Connect

You're on Windows, so the iOS build runs on Codemagic's cloud Macs (`codemagic.yaml`).
The project side is ready. These are the steps only you can do, in order.

## 1. Deploy the backend (blocker)

Apple's reviewers can't reach `localhost`. Host `backend/` somewhere public over **HTTPS** (Render, Railway, Fly.io, etc.) with its `.env` (MongoDB Atlas URI, JWT secret). The signup email must really send, because reviewers have to verify an account.
Check `backend/services/mailer.js` for the sender settings. Then deploy `frontend/` too, since verification and reset links open in the browser.

## 2. Apple Developer account

- Join the Apple Developer Program ($99/year): https://developer.apple.com/programs/
- In **Certificates, IDs & Profiles > Identifiers**, register an App ID.
  The bundle ID is currently `com.owvana.owvanaMobile`. Change it to something you own (like `us.copproject.owvana`) in two places:
  `ios/Runner.xcodeproj/project.pbxproj` (search `PRODUCT_BUNDLE_IDENTIFIER`) and `codemagic.yaml`.
- In **App Store Connect > Apps > +**, create the app with that bundle ID. Note its numeric **Apple ID** (App Information).

## 3. Codemagic

1. Sign up at https://codemagic.io and add this GitHub repo (set the app's root to `mobile/`, or use the `codemagic.yaml` here).
2. **Teams > Integrations > App Store Connect**: add an API key (App Store Connect > Users and Access > Integrations > Team Keys, role *App Manager*). Name it to match `integrations.app_store_connect` in `codemagic.yaml`.
3. Fill in the `vars` in `codemagic.yaml`: `APP_STORE_APPLE_ID`, `API_URL` (https), `WEB_URL`.
4. Start the `ios-release` workflow. It tests, signs, builds and uploads to TestFlight.

## 4. App Store listing

Needed in App Store Connect before you can submit for review:

- Screenshots (6.9" iPhone at minimum; you can take them from the simulator on Codemagic or any Mac)
- Description, keywords, support URL, **privacy policy URL**
- App Privacy answers: you collect name and email (linked to the user, used for app functionality), and nothing for tracking
- Age rating, category (Finance or Lifestyle)
- **Demo account** in the review notes: a verified account with a group and some data, because reviewers will need to log in

## Already handled in the project

- In-app **Delete my account** (Profile tab), required by Apple for apps with sign-up, wired to `DELETE /api/deleteUser/:id`
- App icon (`assets/icon.png`, generated; swap it for real artwork and run `dart run flutter_launcher_icons`)
- `ITSAppUsesNonExemptEncryption = false`, so no export-compliance prompt on each upload
- No blanket plain-HTTP exception. Only local networking is allowed, for simulator development
- Release builds with `API_URL` set lock the server address and hide the dev gear icon

## Version numbers

`pubspec.yaml` has `version: 1.0.0+1`. The part before `+` is the version shown in the store. The build number is set automatically by the workflow from the latest TestFlight build, because App Store Connect rejects a repeat.
