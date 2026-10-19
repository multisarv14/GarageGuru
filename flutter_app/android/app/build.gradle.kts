import java.util.Properties

plugins {
    id("com.android.application")
    id("com.google.gms.google-services")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Same keystore setup as the Kotlin app: keystore.properties at the repo root (gitignored),
// with environment variables taking precedence for CI.
val keystoreProps = Properties().apply {
    val file = rootProject.file("../../keystore.properties")
    if (file.exists()) file.inputStream().use { load(it) }
}
fun signingSetting(key: String, env: String): String? = System.getenv(env) ?: keystoreProps.getProperty(key)
val releaseStorePath = signingSetting("storeFile", "KEYSTORE_PATH") ?: "client-test-key.jks"
val releaseStoreFile = rootProject.file("../../$releaseStorePath").takeIf { it.exists() }
    ?: file(releaseStorePath).takeIf { it.exists() }

android {
    namespace = "com.multisarv.garageguru"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // Kept identical to the Kotlin app so this build installs as an update over it and
        // keeps using the same Firebase Android app registration.
        applicationId = "com.multisarv.garageguru"
        minSdk = 24
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        create("release") {
            if (releaseStoreFile != null) {
                storeFile = releaseStoreFile
                storePassword = signingSetting("storePassword", "STORE_PASSWORD")
                keyAlias = signingSetting("keyAlias", "KEY_ALIAS") ?: "upload"
                keyPassword = signingSetting("keyPassword", "KEY_PASSWORD")
            }
        }
    }

    buildTypes {
        release {
            // Falls back to debug signing only when no release keystore is present locally,
            // so `flutter run --release` still works on a fresh checkout.
            signingConfig = if (releaseStoreFile != null) signingConfigs.getByName("release")
            else signingConfigs.getByName("debug")
            isMinifyEnabled = false
            isShrinkResources = false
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
