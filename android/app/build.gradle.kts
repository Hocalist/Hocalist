import java.util.Properties

plugins {
    id("com.android.application")
    id("com.google.gms.google-services") apply false
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val hocalistJonsDev = System.getenv("HOCALIST_JONS_DEV") == "true"
val isolatedWalletQa = System.getenv("HOCALIST_ISOLATED_WALLET_QA") == "true"
val communityReleaseQa = System.getenv("HOCALIST_COMMUNITY_RELEASE_QA") == "true"
if (communityReleaseQa && (hocalistJonsDev || System.getenv("HOCALIST_WEBSITE_UPDATES") == "true")) {
    throw GradleException("Community release QA must use the private release package without website updates.")
}
if (isolatedWalletQa && !hocalistJonsDev) {
    throw GradleException("The isolated wallet APK requires a private debug build.")
}
if (!hocalistJonsDev) {
    apply(plugin = "com.google.gms.google-services")
}

// Maps SDK for Android credential injection contract.
//
// The restricted development key is read from the environment variable
// HOCALIST_GOOGLE_MAPS_ANDROID_API_KEY or from `local.properties` under the
// same name. Never commit the value; an empty placeholder keeps prototype
// builds working without a map key. iOS Maps credentials stay deferred per
// the owner and are not configured here.
val hocalistLocalProperties = Properties().apply {
    val configurationFile = rootProject.file("local.properties")
    if (configurationFile.exists()) {
        configurationFile.inputStream().use { load(it) }
    }
}
val hocalistMapsApiKey: String = sequenceOf(
    System.getenv("HOCALIST_GOOGLE_MAPS_ANDROID_API_KEY"),
    project.findProperty("HOCALIST_GOOGLE_MAPS_ANDROID_API_KEY") as String?,
    hocalistLocalProperties.getProperty("HOCALIST_GOOGLE_MAPS_ANDROID_API_KEY"),
).firstOrNull { !it.isNullOrBlank() } ?: ""

// Release credentials are supplied by the packaging environment, never source.
val hocalistReleaseStore = System.getenv("HOCALIST_RELEASE_STORE_FILE")
val hocalistReleaseStorePassword = System.getenv("HOCALIST_RELEASE_STORE_PASSWORD")
val hocalistReleaseAlias = System.getenv("HOCALIST_RELEASE_KEY_ALIAS")
val hocalistReleaseKeyPassword = System.getenv("HOCALIST_RELEASE_KEY_PASSWORD")
val hocalistReleaseSigningReady = listOf(
    hocalistReleaseStore, hocalistReleaseStorePassword,
    hocalistReleaseAlias, hocalistReleaseKeyPassword,
).all { !it.isNullOrBlank() }
val hocalistReleaseRequested = gradle.startParameter.taskNames.any {
    it.contains("release", ignoreCase = true)
}
if (hocalistReleaseRequested && !communityReleaseQa && !hocalistReleaseSigningReady) {
    throw GradleException("Hocalist release signing is not configured. Supply all HOCALIST_RELEASE_* signing variables; use a debug build for local testing.")
}
if (hocalistJonsDev && hocalistReleaseRequested) {
    throw GradleException("Release Check is a debug-only build.")
}

android {
    namespace = "com.hocalist.app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion
    if (System.getenv("HOCALIST_WEBSITE_UPDATES") == "true") {
        sourceSets.getByName("release").manifest.srcFile("src/websiteUpdates/AndroidManifest.xml")
    }
    if (communityReleaseQa) {
        sourceSets.getByName("release").manifest.srcFile("src/communityReleaseQa/AndroidManifest.xml")
        sourceSets.getByName("release").res.srcDir("src/communityReleaseQa/res")
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.hocalist.app"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        manifestPlaceholders["HOCALIST_MAPS_API_KEY"] = hocalistMapsApiKey
        manifestPlaceholders["HOCALIST_APP_LABEL"] = "Hocalist"
        manifestPlaceholders["HOCALIST_CALLBACK_SCHEME"] = "com.hocalist.app"
    }

    signingConfigs {
        if (hocalistReleaseSigningReady) {
            create("hocalistRelease") {
                storeFile = file(hocalistReleaseStore!!)
                storePassword = hocalistReleaseStorePassword
                keyAlias = hocalistReleaseAlias
                keyPassword = hocalistReleaseKeyPassword
            }
        }
    }

    buildTypes {
        debug {
            if (hocalistJonsDev) {
                applicationIdSuffix = if (isolatedWalletQa) ".walletqa" else ".jonsdev"
                manifestPlaceholders["HOCALIST_APP_LABEL"] = when {
                    isolatedWalletQa -> "Hocalist - Wallet Test"
                    System.getenv("HOCALIST_MEETUP_QA") == "true" -> "Hocalist - Jon’s Dev"
                    else -> "Hocalist - Release Check"
                }
                manifestPlaceholders["HOCALIST_CALLBACK_SCHEME"] = if (isolatedWalletQa) "com.hocalist.app.walletqa" else "com.hocalist.app.jonsdev"
                manifestPlaceholders["HOCALIST_MAPS_API_KEY"] = ""
            }
        }
        release {
            if (communityReleaseQa) {
                applicationIdSuffix = ".jonsdev"
                manifestPlaceholders["HOCALIST_APP_LABEL"] = "Hocalist - Community QA"
                manifestPlaceholders["HOCALIST_CALLBACK_SCHEME"] = "com.hocalist.app.jonsdev"
                manifestPlaceholders["HOCALIST_MAPS_API_KEY"] = ""
                signingConfig = signingConfigs.getByName("debug")
            } else {
                signingConfig = signingConfigs.findByName("hocalistRelease")
            }
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}

dependencies {
    implementation("androidx.credentials:credentials:1.6.0")
    implementation("androidx.credentials:credentials-play-services-auth:1.6.0")
    implementation("com.google.android.libraries.identity.googleid:googleid:1.2.0")
    // Keep aligned with the existing firebase_core Android SDK version.
    implementation(platform("com.google.firebase:firebase-bom:34.19.0"))
    implementation("com.google.firebase:firebase-analytics")
}
