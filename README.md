# CashMate – Smart Bazar Edition

Flutter cash declaration app update (v1.1.0+2).

## Included
- Smart Bazar-inspired red and blue theme.
- First-run cashier profile/login (cashier ID and full name); cashier profile persists on device.
- Store defaults to Barrackpore Smart bazar. Store code is entered once during initial profile setup and included in each PDF.
- POS number is entered on each declaration; date defaults to the current date; shifts are Morning and Evening only.
- Larger denomination quantity controls and editable number fields.
- System/expected cash section appears before denomination counting.
- Loan is added to cash (+); pickup and opening float are deducted.
- Automatic local save after edits, full declaration history, and edit by opening a saved declaration.
- Weekly and monthly cash analysis based on saved declarations.
- Full PDF/print/share declaration with embedded DejaVu Sans font to render the ₹ symbol.

## Build

```bash
flutter pub get
flutter build apk --release
```

APK output: `build/app/outputs/flutter-apk/app-release.apk`.

Data is stored locally on the device with SharedPreferences. It is not synced to a cloud account and will not automatically transfer to another phone.
