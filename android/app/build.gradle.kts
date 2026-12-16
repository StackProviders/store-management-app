import com.google.firebase.crashlytics.buildtools.gradle.CrashlyticsExtension
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
    // Crash reports (plan step 7, ঢ১২): stamps the build id the Crashlytics SDK needs at start-up.
    id("com.google.firebase.crashlytics")
}

// Release signing: android/key.properties (git-ignored, see README "Release
// builds"). Without it, release builds fall back to the debug key so
// `flutter run --release` still works locally.
val keystoreProperties = Properties().apply {
    val file = rootProject.file("key.properties")
    if (file.exists()) file.inputStream().use { load(it) }
}
val hasReleaseKey = keystoreProperties.getProperty("storeFile") != null

android {
    namespace = "com.stackprovider.store_management_app"
    // Pinned above Flutter's default (36 on Flutter 3.47) because
    // flutter_local_notifications 23 and androidx.core 1.19 are built against
    // 37 and refuse to be consumed by a lower one. compileSdk only says which
    // APIs the code may compile against and is backward compatible, so
    // `minSdk` and `targetSdk` below are untouched and no device is affected.
    // AGP 9.1.0 warns that 36 is its highest *recommended* value; that is a
    // recommendation, not a limit. Drop this line once Flutter's own default
    // reaches 37.
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        // flutter_local_notifications needs library desugaring to back-port
        // java.time onto older Android. Required even though this app does not
        // schedule local notifications itself (push is scheduled server-side).
        isCoreLibraryDesugaringEnabled = true
    }

    defaultConfig {
        // Can't change after the first Play Store release (docs/PLAN.md, open question 1).
        applicationId = "com.stackprovider.store_management_app"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (hasReleaseKey) {
            create("release") {
                storeFile = file(keystoreProperties.getProperty("storeFile"))
                storePassword = keystoreProperties.getProperty("storePassword")
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName(if (hasReleaseKey) "release" else "debug")
            // No google-services.json (Firebase starts from env/*.json), so no app id to upload mappings under.
            configure<CrashlyticsExtension> { mappingFileUploadEnabled = false }
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

dependencies {
    // AppCompat launch themes (styles.xml) for local_auth's biometric prompt.
    implementation("androidx.appcompat:appcompat:1.7.1")
    // CameraX, which the scanner and camera plugins bring already: ScanCamera.kt
    // steers the camera they open. Keep it at the version they resolve to.
    implementation("androidx.camera:camera-camera2:1.6.2")
    implementation("androidx.camera:camera-lifecycle:1.6.2")
    // Paired with isCoreLibraryDesugaringEnabled above.
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.5")
}

flutter {
    source = "../.."
}
