plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "id.quran.alquran"
    // flutter_local_notifications 23 membutuhkan compileSdk minimal 37.
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        // Desugaring dibutuhkan flutter_local_notifications untuk jadwal notifikasi.
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "id.quran.alquran"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        release {
            // Belum ada keystore rilis: APK rilis ditandatangani dengan kunci debug
            // supaya bisa langsung dipasang. Ganti dengan keystore sendiri sebelum
            // mengunggah ke Play Store.
            signingConfig = signingConfigs.getByName("debug")
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}

flutter {
    source = "../.."
}
