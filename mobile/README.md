# MetroMate for Android

See the [project README](../README.md) for installation, local prerequisites, and database and API setup.

## Development builds

Run `flutter doctor -v`, then use `flutter pub get` and `flutter run` from this directory. The Android emulator defaults to `http://10.0.2.2:8787/api`.

For a development phone connected by USB, run `adb reverse tcp:8787 tcp:8787` and pass `--dart-define=API_BASE_URL=http://127.0.0.1:8787/api` to `flutter run`. The published APK uses the cloud API directly.

## Release builds

Run the following from the repository root in PowerShell. Supply `METROMATE_KEYSTORE_PATH`, `METROMATE_KEYSTORE_PASSWORD`, `METROMATE_KEY_ALIAS`, and `METROMATE_KEY_PASSWORD` through your local build environment. Keep the keystore and passwords private.

~~~powershell
pwsh -NoProfile -File mobile/build-android.ps1 -Action BuildCloud -ApiBaseUrl "https://metromate-faisalabad.vercel.app/api"
~~~

The script writes the signed release artifact to `mobile/artifacts/metromate-cloud.apk`. The public release attachment is named `MetroMate.apk`. [Cloud deployment report](../reports/CLOUD_DEPLOYMENT_REPORT.md)

## Android tests

Run `flutter analyze` and `flutter test` from this directory. The [test report](../reports/TEST_CASES.md) describes backend and Android integration coverage.
