plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.foodstock.foodstockmobile"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.foodstock.foodstockmobile"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-apk-splits)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        // Gerätetests laufen als eigene App (-P appIdSuffix=.test), damit sie die
        // installierte App und ihre Anmeldung nicht berühren.
        applicationIdSuffix = project.findProperty("appIdSuffix") as String?
        // Auf dem Handy heißt sie anders und hat ein eigenes Symbol, damit man beide unterscheiden kann.
        val isTest = !applicationIdSuffix.isNullOrEmpty()
        manifestPlaceholders["appLabel"] = if (isTest) "FoodStock Test" else "FoodStock"
        manifestPlaceholders["appIcon"] = if (isTest) "@mipmap/ic_launcher_test" else "@mipmap/ic_launcher"
        if (isTest) sourceSets["main"].res.srcDir("src/testversion/res")
    }

    // Bibliotheken in der APK komprimieren: halb so großer Download, passt so in
    // Messenger und Mail. Auf dem Handy belegt die App dafür etwas mehr Platz.
    packaging {
        jniLibs.useLegacyPackaging = true
    }

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
            isMinifyEnabled = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
            )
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
