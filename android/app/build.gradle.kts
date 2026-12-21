import java.io.FileInputStream
import java.net.URI
import java.util.Base64
import java.util.Properties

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

// The Google Play upload key (docs/PLAY_STORE_RELEASE.md). android/key.properties names its keystore and holds its
// password, and is never committed (android/.gitignore). Without it a release build is signed with the debug key, as
// every build was until Dec 2026, so `flutter run --release` and a tester's APK still build on any machine; a bundle
// for the Play Store refuses to, because Play turns away a debug-signed upload.
val keystorePropertiesFile = rootProject.file("key.properties")
val keystoreProperties =
    Properties().apply {
        if (keystorePropertiesFile.exists()) FileInputStream(keystorePropertiesFile).use { load(it) }
    }
val hasUploadKey = keystorePropertiesFile.exists()
fun uploadKey(name: String): String =
    keystoreProperties.getProperty(name)?.takeIf { it.isNotBlank() }
        ?: throw GradleException("android/key.properties has no $name (docs/PLAY_STORE_RELEASE.md).")
if (!hasUploadKey && gradle.startParameter.taskNames.any { it.contains("bundleRelease", ignoreCase = true) }) {
    throw GradleException(
        "A Play Store bundle is signed with the upload key: copy key.properties into android/ first " +
            "(docs/PLAY_STORE_RELEASE.md).",
    )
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
        // The app's name on the phone and on Google Play (owner's choice, 21 Dec 2026). Play never lets it change
        // once the app is published. The Kotlin code keeps its `org.icr.icr_mobile` namespace, which is only where
        // its classes live. The website's assetlinks.json names this ID with every key a build is signed with.
        applicationId = "com.vinfraa.icr"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        manifestPlaceholders["appLinkHost"] = appLinkHost
    }

    signingConfigs {
        if (hasUploadKey) {
            create("release") {
                keyAlias = uploadKey("keyAlias")
                keyPassword = uploadKey("keyPassword")
                storeFile = file(uploadKey("storeFile"))
                storePassword = uploadKey("storePassword")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName(if (hasUploadKey) "release" else "debug")
        }
    }
}

flutter {
    source = "../.."
}
