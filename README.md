# Hisaab

Offline expense tracker for Android. It reads your bank, card and UPI SMS on the phone, works out who you paid and why, and shows weekly, monthly and yearly totals. No account, no server, and no internet permission.

## What it does

- Imports all old bank SMS once, then new ones each time you open the app
- Understands UPI, debit card, credit card, net banking, ATM and wallet messages from most Indian banks
- Counts credit card purchases once: paying the card bill later is not counted again
- Groups spending by payee and by category, with an Uncategorized bucket for unnamed UPI IDs
- Name a payee once ("Canteen · Ramesh", "Mom") and every past and future payment follows
- People tab for money sent to and received from family and friends; family can be excluded from spending
- Self transfers between your own accounts are detected and hidden from totals
- Add cash spends by hand
- Messages it couldn't read are kept, so new bank formats can be added later

## Install and update

Each version tagged `v*` builds a signed APK on GitHub Actions and attaches it to a GitHub Release.

- First install: download `hisaab.apk` from the latest release and open it on your phone.
- Updates: install [Obtainium](https://github.com/ImranR98/Obtainium), add this repository (with a GitHub token, since it is private), and it will offer each new release with one tap.

Every release is signed with the same key, so updates keep your data.

## Develop

```
flutter pub get
flutter test
flutter run
```

Code layout: `lib/core` (SMS parser, models, categories), `lib/data` (SQLite database, SMS reader, repository), `lib/ui` (screens). The SMS inbox is read by `MainActivity.kt` through a method channel.
