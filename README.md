# CashMate – Cash Declaration

Flutter starter project for Android and iOS.

## Included in v1
- Store code/name, date, POS number, cashier ID/name
- Denomination quantity entry for ₹2000, ₹1000, ₹500, ₹200, ₹100, ₹50, ₹20, ₹10, ₹5, ₹2 and ₹1 coins
- Automatic denomination totals and total cash
- Pick-up, Float and Loan are all subtracted from total cash
- Cash in Hand calculation
- Save declarations locally on the device
- Previous declarations list
- PDF export / print

## Run
1. Install Flutter SDK and Android Studio / Xcode.
2. From this folder run `flutter pub get`.
3. Run `flutter run` on an emulator or connected device.
4. Build Android: `flutter build appbundle`.
5. Build iOS on macOS with Xcode: `flutter build ipa`.

## Notes
- Saved declarations are stored locally on the device; they are not synced between devices.
- Store identity, brand assets, and Play Store listing should only be added with authorization. This app is an independent cash calculator and is not affiliated with Reliance.
- Before public release, test calculations, PDF output, device compatibility, privacy disclosures, and current Play Console requirements.
