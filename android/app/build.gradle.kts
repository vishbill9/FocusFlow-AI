import java.util.Properties

plugins {
    id("com.android.application")
    id("kotlin-android")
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
val smartSpectraVersion: String = (project.findProperty("smartSpectraVersion") as String?) ?: "3.4.0"

android {
    namespace = "com.focusflow.ai"
    compileSdk = 35
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    buildFeatures {
        buildConfig = true
    }

    defaultConfig {
        applicationId = "com.focusflow.ai"
        // Presage SmartSpectra Android SDK requires API 28+ and arm64-v8a hardware.
        minSdk = 28
        targetSdk = 35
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
    implementation("androidx.core:core-ktx:1.15.0")
    implementation("androidx.lifecycle:lifecycle-runtime-ktx:2.8.7")
    implementation("androidx.camera:camera-view:1.4.1")
    implementation("org.jetbrains.kotlinx:kotlinx-coroutines-android:1.9.0")

    // Presage SmartSpectra Android SDK (verify latest version/repo in Presage Portal).
    implementation("com.presagetech:smartspectra:$smartSpectraVersion")
}

flutter {
    source = "../.."
}
