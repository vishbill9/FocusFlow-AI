import java.util.Properties

plugins {
    id("com.android.application")
    id("dev.flutter.flutter-gradle-plugin")
}

val localProperties = Properties()
val localPropertiesFile = rootProject.file("local.properties")
if (localPropertiesFile.exists()) {
    localPropertiesFile.inputStream().use { localProperties.load(it) }
}
val smartSpectraApiKey: String =
    localProperties.getProperty("SMARTSPECTRA_API_KEY")
        ?: System.getenv("SMARTSPECTRA_API_KEY")
        ?: ""
val smartSpectraVersion: String = (project.findProperty("smartSpectraVersion") as String?) ?: "3.5.0"

android {
    namespace = "com.focusflow.ai"
    // SmartSpectra 3.5.0's AAR metadata requires compileSdk 36.1 or later.
    compileSdk {
        version = release(36) {
            minorApiLevel = 1
        }
    }
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    buildFeatures {
        buildConfig = true
    }

    defaultConfig {
        applicationId = "com.focusflow.ai"
        // Presage SmartSpectra Android SDK requires API 28+ and arm64-v8a hardware.
        minSdk = 28
        targetSdk = 36
        versionCode = flutter.versionCode
        versionName = flutter.versionName

        ndk {
            abiFilters += listOf("arm64-v8a")
        }

        buildConfigField(
            "String",
            "SMARTSPECTRA_API_KEY",
            "\"${smartSpectraApiKey.replace("\"", "\\\"")}\""
        )
    }

    buildTypes {
        release {
            // Configure release signing via android/key.properties before Play Store distribution.
            signingConfig = signingConfigs.getByName("debug")
            isMinifyEnabled = false
            isShrinkResources = false
        }
    }
}

dependencies {
    // Versions match what SmartSpectra 3.5.0 itself depends on (its POM on Maven Central).
    implementation("androidx.core:core-ktx:1.18.0")
    implementation("androidx.lifecycle:lifecycle-runtime-ktx:2.10.0")
    implementation("androidx.lifecycle:lifecycle-livedata-ktx:2.10.0")
    implementation("androidx.camera:camera-view:1.6.0")
    implementation("org.jetbrains.kotlinx:kotlinx-coroutines-android:1.9.0")

    // Presage SmartSpectra Android SDK (Maven Central, proprietary licence).
    implementation("com.presagetech:smartspectra:$smartSpectraVersion")
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
