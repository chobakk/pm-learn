import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.chobakk.pmlearn"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    lint { disable += "ExpiredTargetSdkVersion" }      // the app is not on Google Play; without this line the release build stops because of targetSdk 34

    defaultConfig {
        applicationId = "com.chobakk.pmlearn"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = 34      // the in-app update was written for the rules of Android 14; check it again before raising this
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        release {
            // android/key.properties (storeFile, password) and release.jks are never in the repository; phones refuse an update signed with another key
            signingConfig = signingConfigs.create("release") {
                val k = Properties().apply { rootProject.file("key.properties").inputStream().use { load(it) } }
                storeFile = rootProject.file(k.getProperty("storeFile")); storePassword = k.getProperty("password"); keyAlias = "pm"; keyPassword = storePassword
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
