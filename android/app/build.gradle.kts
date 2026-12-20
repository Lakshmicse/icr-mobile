import java.net.URI
import java.util.Base64

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// The host whose pages the app takes from outside (the App Links filter on LinkActivity, `${appLinkHost}` in
// AndroidManifest.xml): the website this build reaches, worked out from the same --dart-define values as
// lib/core/config.dart's AppConfig.siteFor (SITE_URL, else an https API_BASE_URL's host, else production), when that
// site's assetlinks.json vouches for the app (appLinkHosts, the same set as lib/core/links/incoming_links.dart);
// else production's. One host per build: a dev build never takes production's links, and a production build's
// verification never depends on dev's (Android 6-11 verify every claimed host or none).
// The Flutter tool hands the defines to Gradle as `dart-defines`, each `KEY=value` base64-encoded, comma-separated.
val dartDefines: Map<String, String> =
    (project.findProperty("dart-defines") as String?)
        .orEmpty()
        .split(",")
        .filter { it.isNotBlank() }
        .mapNotNull { encoded -> runCatching { String(Base64.getDecoder().decode(encoded)) }.getOrNull() }
        .mapNotNull { define -> define.split("=", limit = 2).takeIf { it.size == 2 }?.let { it[0] to it[1] } }
        .toMap()
val appLinkHosts = setOf("icr.org.in", "dev.icr.org.in")
val appLinkHost: String =
    run {
        val site = dartDefines["SITE_URL"].orEmpty()
        val api = dartDefines["API_BASE_URL"].orEmpty()
        val uri = runCatching { URI(if (site.isNotEmpty()) site else api) }.getOrNull()
        val host = if (site.isNotEmpty() || uri?.scheme == "https") uri?.host?.lowercase() else null
        if (host != null && host in appLinkHosts) host else "icr.org.in"
    }

android {
    namespace = "org.icr.icr_mobile"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "org.icr.icr_mobile"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        manifestPlaceholders["appLinkHost"] = appLinkHost
    }

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
        }
    }
}

flutter {
    source = "../.."
}
