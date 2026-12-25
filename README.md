# Ibrahim Poultry Management System

First login: user `admin`, PIN `1234`. Change the PIN immediately.

## Build the APK (Linux)
1. Install Flutter (docs.flutter.dev/get-started/install) and Android Studio (for the Android SDK).
2. `flutter doctor --android-licenses`, then `flutter doctor` until Flutter and Android toolchain pass.
3. In this folder:

       flutter create . --platforms android --org com.ibrahim --project-name ipms
       flutter pub get
       dart run flutter_launcher_icons
       flutter build apk --release

4. APK: `build/app/outputs/flutter-apk/app-release.apk`

## Build without installing anything
Upload this folder to a private GitHub repo (keep the hidden `.github` folder),
open Actions, run "Build APK", download the `ipms-apk` artifact.

## Sharing and updating
Send the APK by WhatsApp or Drive; on the phone allow "Install unknown apps".
The default signing key is per computer. Build updates on the same laptop.
A GitHub-built APK gets a new key each run, so it cannot update an installed
app, and uninstalling deletes all data. Set up a release keystore before real use:
docs.flutter.dev/deployment/android

## Limits of version 1
- Data stays on one phone; no sync between phones.
- Weekly analysis is formula based, not an AI model. Photos are stored, not read,
  and are not included in exports.
- PDF export supports English/Latin text, not Urdu script.
