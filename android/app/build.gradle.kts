import java.util.Properties

// Release signing: android/key.properties (git-ignored) points at the upload key in ~/.keystore; ~/Documents/Keystore
// (iCloud) is its backup, not read by the build (macOS guards Documents: "Operation not permitted").
val keyProps = Properties().apply {
    rootProject.file("key.properties").takeIf { it.exists() }?.inputStream()?.use { load(it) }
}

plugins {
    id("com.android.application")
    id("com.google.gms.google-services")
    id("com.google.firebase.crashlytics")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.bukuresipi"
    compileSdk = 37 // receive_sharing_intent 1.9 needs 37; flutter.compileSdkVersion is 36
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.bukuresipi"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = 24 // flutter_secure_storage needs 23+; 24 = Android 7, ~99% of devices
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        create("release") {
            keyAlias = keyProps["keyAlias"] as String?
            keyPassword = keyProps["keyPassword"] as String?
            storeFile = (keyProps["storeFile"] as String?)?.let { file(it) }
            storePassword = keyProps["storePassword"] as String?
        }
    }

    buildTypes {
        // Minify (R8) and resource shrinking are on by default for release in the Flutter Gradle plugin.
        release {
            signingConfig = signingConfigs.getByName("release")
            // Our keep rules on top of Flutter's (proguard-rules.pro: why).
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")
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
    // Passkeys (MainActivity's "bukuresipi/passkey" channel). The same Credential Manager google_sign_in_android
    // already ships: keep the versions equal. play-services-auth = passkeys on Android 9-13.
    implementation("androidx.credentials:credentials:1.6.0")
    implementation("androidx.credentials:credentials-play-services-auth:1.6.0")
    // Google's live QR scanner for a receipt's e-invoice (MainActivity's "bukuresipi/qr"): runs in Play services.
    implementation("com.google.android.gms:play-services-code-scanner:16.1.0")
}
