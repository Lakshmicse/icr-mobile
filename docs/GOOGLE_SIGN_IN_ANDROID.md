# Google / LinkedIn sign-in on Android and iOS

**Since 28 Dec 2026 every build uses the app's own return** (owner: Google
sign-in did not work in the Play Store app). The app starts the API's
round-trip with `client=app` and the S256 challenge of a secret it keeps
(`SocialFlow.appRedirect` in `lib/core/auth/social_sign_in.dart`). The API sends
the browser back to `in.org.icr://auth?code=…` (or `?signup=…` / `?error=…`),
and only that secret can redeem the code (`POST /auth/social/exchange`) or the
sign-up token (`POST /auth/register`). A custom scheme reaches the app whatever
key signed it, and on iOS too, so nothing below is needed for sign-in. Every ICR
API has supported it since 28 Oct 2026. Someone new to ICR finishes the app's
own short sign-up (`social_signup_screen.dart`).

Why it changed: the website's return (`SocialFlow.website`, below, now only for
`--dart-define=SOCIAL_FLOW=website`) reaches an app only through
`assetlinks.json`. A Play Store install is signed with Google's app signing key,
which the file did not list, so the sign-in ended on the website. An App Store
build would never come back, as icr.org.in serves no apple-app-site-association.

The rest of this file describes the website's return. `assetlinks.json` still
matters for the app links (an ICR link opening the app), which also need
Google's app signing key in the file.

## The website's return (no longer the default)

The API's callback sends the browser back to the website
(`https://icr.org.in/auth/callback?code=…`), the website swaps that one-time
code for tokens, and the app does the same: it takes the return address from
Chrome's **Auth Tab** (`flutter_web_auth_2` 5.x) and posts the code to
`POST /auth/social/exchange` (the website's own call, no secret).

## What Android needs: the website has to vouch for the app

Chrome hands an `https` address to an app only when the site says the app is
its own (Digital Asset Links). So `icr.org.in` must serve

    https://icr.org.in/.well-known/assetlinks.json

The file is in the portal: `frontend/public/.well-known/assetlinks.json` (a
static file, served by the frontend as-is). It names the app, `com.vinfraa.icr`
since 21 Dec 2026 (`org.icr.icr_mobile` before), and the SHA-256 of every key a
build is signed with. **Until the frontend carrying a key is deployed, Google
sign-in from a build signed with it cannot come back to the app** (it ends on
the website's page).

Three keys sign the app:

- the debug key of the machine that builds the testers' APKs
  (`~/.android/debug.keystore`), which signs a `release` build too when
  `android/key.properties` is missing;
- the Play upload key (`docs/PLAY_STORE_RELEASE.md`), which signs a `release`
  build when `android/key.properties` is there;
- the app signing key Google holds once the app is on Play. A Play install is
  signed with that one, so its fingerprint (Play Console → App signing) must be
  in the file before sign-in works from the Play Store app.

A keystore's fingerprint:

    keytool -list -v -keystore <keystore> -alias <alias>   # SHA256 line

## Checking it

    curl -s https://icr.org.in/.well-known/assetlinks.json          # the file, as JSON
    adb shell pm verify-app-links --re-verify com.vinfraa.icr
    adb shell pm get-app-links com.vinfraa.icr                       # icr.org.in: verified

Chrome 137 or newer uses the Auth Tab; an older Chrome opens a normal tab and
the sign-in ends on the website.

## What the person sees

With the app's own return (every build since 28 Dec 2026):

- Someone with an ICR account (the common case): Google, back to the app,
  signed in.
- Someone new to ICR: back to the app's short sign-up, which asks what the
  provider did not give.
- A refusal: the website's sentence for its code (`SocialSignIn.errors`) in the
  app. Turning the provider down reads as closing the tab.

With the website's return (`SOCIAL_FLOW=website`), someone new finishes sign-up
on the website's `/register?social=…` page in the tab, and a refusal shows the
website's own sentence there.
