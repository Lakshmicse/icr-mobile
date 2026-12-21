# Releasing the app on Google Play

On Google Play the app is `com.vinfraa.icr` (owner's choice, 21 Dec 2026), published from Vinfraa's organisation
account. Play never lets that ID change once the app is published.

## The upload key

Every bundle sent to Play is signed with the upload key: `icr-upload-keystore.jks`, alias `upload`, RSA 4096, valid
until May 2054. Google re-signs what reaches phones with the app signing key it holds (Play App Signing).

- The keystore and `key.properties` (its password) are kept outside git: on the build machine in
  `C:\Users\chetu\.icr-keys\`, and in the owner's backup. Never commit either (`android/.gitignore` ignores both).
- Copy `key.properties` into `android/` to sign release builds. `android/app/build.gradle.kts` signs a release build
  with the upload key when that file is there and with the debug key when it is not, and refuses to build a bundle
  without it.
- Upload key SHA-256: `50:D7:38:67:F2:EF:5D:4E:DA:DD:00:28:8F:87:19:D4:2A:F3:07:BF:DA:D3:00:19:B6:BA:0B:AD:E0:63:9F:5C`
- A lost upload key is replaced through Play Console → Setup → App signing → Request upload key reset, which takes a
  few days.

## Building the bundle

From a clean checkout of `main`, with `android/key.properties` in place:

    flutter build appbundle --release --dart-define=API_BASE_URL=https://icr.org.in/api/v1 --build-number=<n>

- `<n>` is the version code. It must be higher than every bundle Play already has; the testers' APKs count from the
  same sequence, so take the next number after the last tester build.
- No `STORE_RULES`: on Android the app keeps its own checkout (PayU), the owner's call of 21 Dec 2026. If Play's
  review refuses the app under its Payments policy, hide digital purchases on Android as on iPhone
  (`lib/core/store_rules.dart`).
- The bundle is `build/app/outputs/bundle/release/app-release.aab`. Before uploading, check that the upload key signed
  it:

      keytool -printcert -jarfile build/app/outputs/bundle/release/app-release.aab   # SHA256: 50:D7:…:9F:5C

## After the first upload: the website must vouch for the Play build

Google and LinkedIn sign-in come back through `https://icr.org.in/auth/callback`, which Android hands to the app only
when the site's `/.well-known/assetlinks.json` lists the app with the key that signed it
(`docs/GOOGLE_SIGN_IN_ANDROID.md`). A Play install is signed with the **app signing key**, not the upload key: Play
Console → Test and release → Setup → App signing shows its SHA-256. Add it to the `com.vinfraa.icr` statement in the
portal's `frontend/public/.well-known/assetlinks.json` and deploy the website, or sign-in from a Play install ends on
the website.
