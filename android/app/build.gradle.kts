import java.util.Properties

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val signingProperties = Properties().apply {
    val signingPropertiesFile = rootProject.file("key.properties")
    if (signingPropertiesFile.exists()) {
        signingPropertiesFile.inputStream().use { load(it) }
    }
}

android {
    namespace = "com.karim971210.snake_battle"
    // Use a minimum compileSdk of 36 to satisfy plugin AAR metadata requirements
    compileSdk = 36
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    buildFeatures {
        buildConfig = true
        resValues = true
    }

    defaultConfig {
        applicationId = "com.karim971210.snake_battle"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        multiDexEnabled = true
    }

    flavorDimensions += listOf("version")

    productFlavors {
        create("noads") {
            dimension = "version"
            applicationIdSuffix = ".debug"
            versionNameSuffix = "-debug"
            buildConfigField("String", "AD_TYPE", "\"NONE\"")
            buildConfigField("boolean", "ENABLE_ADMOB", "false")
            buildConfigField("boolean", "ENABLE_YANDEX", "false")
        }
        create("yandex") {
            dimension = "version"
            applicationIdSuffix = ".yandex"
            versionNameSuffix = "-yandex"
            buildConfigField("String", "AD_TYPE", "\"YANDEX\"")
            buildConfigField("boolean", "ENABLE_ADMOB", "false")
            buildConfigField("boolean", "ENABLE_YANDEX", "true")
            resValue("string", "yandex_app_id", "20277709")
        }
        create("admob") {
            dimension = "version"
            applicationId = "com.karim971210.snake_battle.admob"
            versionNameSuffix = "-admob"
            buildConfigField("String", "AD_TYPE", "\"ADMOB\"")
            buildConfigField("boolean", "ENABLE_ADMOB", "true")
            buildConfigField("boolean", "ENABLE_YANDEX", "false")
        }
    }

    signingConfigs {
        create("release") {
            val storePath = signingProperties.getProperty("storeFile")
                ?: throw GradleException("Missing storeFile in android/key.properties")
            storeFile = rootProject.file(storePath)
            storePassword = signingProperties.getProperty("storePassword")
                ?: throw GradleException("Missing storePassword in android/key.properties")
            keyAlias = signingProperties.getProperty("keyAlias")
                ?: throw GradleException("Missing keyAlias in android/key.properties")
            keyPassword = signingProperties.getProperty("keyPassword")
                ?: throw GradleException("Missing keyPassword in android/key.properties")
        }
    }

    buildTypes {
        debug {
            signingConfig = signingConfigs.getByName("debug")
            isDebuggable = true
        }
        release {
            signingConfig = signingConfigs.getByName("release")
            isMinifyEnabled = false
            isShrinkResources = false
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget.set(org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17)
    }
}

flutter {
    source = "../.."
}

dependencies {
    implementation("androidx.appcompat:appcompat:1.6.1")
    implementation("com.google.android.material:material:1.9.0")
    // Keep Yandex's legacy GMA adapter isolated to the AdMob mediation flavor.
    add("admobImplementation", "com.yandex.ads.adapter:admob-mobileads:7.18.7.0")
    add("admobImplementation", "com.yandex.android:mobileads:7.18.7")
    implementation("com.google.firebase:firebase-analytics:21.2.2")
    implementation("com.google.firebase:firebase-core:21.1.1")
    implementation("androidx.multidex:multidex:2.0.1")
}
