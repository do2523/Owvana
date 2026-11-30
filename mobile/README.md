# Owvana mobile

The Flutter version of the expense tracker in `../frontend`. It talks to the same backend (`../backend`) and has the same features:

- Sign up, email verification prompt, log in, forgot / reset password
- Dashboard with totals, groups, payments waiting on you, recent activity
- Per group: expenses (search, filter, sort, split equal / exact / percent / shares), people with private links, payments (confirm / dispute / record cash / "I sent it"), categories
- Private participant link page, no login (paste a link from the login screen)
- Profile and log out

## Run it

1. Start the backend from the repo root (`npm start`, or `cd backend && npm start`). It listens on port 5000.
2. From this folder:

   ```bash
   flutter pub get
   flutter run
   ```

The app picks a default server address: `http://10.0.2.2:5000` on the Android emulator (that is how the emulator reaches your computer) and `http://localhost:5000` elsewhere, such as the iOS simulator.

On a real phone, tap the gear icon on the login screen and enter your computer's address, like `http://192.168.1.20:5000` (same Wi-Fi). You can also set it at build time:

```bash
flutter run --dart-define=API_URL=http://192.168.1.20:5000
```

The gear icon also has a **Web app** address. It is only used to build the private links you share with people (`<web app>/p/<token>`), so point it at wherever the web frontend is hosted.

## Layout

```
lib/
  main.dart            app entry, picks login vs. the app
  api.dart             backend calls + saved settings (token, server address)
  store.dart           in-memory copy of the data, syncs changes to the backend,
                       balances / debts math (port of frontend/src/store.ts)
  models.dart          data classes
  utils.dart           money, dates, split rounding, password rules
  theme.dart           colors + group backgrounds
  widgets.dart         shared widgets
  pages/               screens
test/                  money math + screen smoke tests (flutter test)
```

## Notes

- Opening a private link (or "Preview" on a person) uses its own store, so it never mixes with the logged in owner's data.
- Email verification and the reset-password email open in the browser, like the web app. After verifying, come back and log in. To finish a password reset in the app, paste the link (or its token) into the reset screen.
- Not ported from the web app: CSV export and the product tour.
- Plain HTTP is allowed (Android `usesCleartextTraffic`, iOS ATS) so it can reach a local dev backend. Use HTTPS and tighten both before a production release.
