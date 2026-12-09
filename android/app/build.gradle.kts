import java.util.Properties

plugins {
    id("com.android.application")
    id("kotlin-android")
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
        // Yandex Google Next-Gen mediation requires Android API 24+.
        minSdk = maxOf(flutter.minSdkVersion, 24)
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
            // Preserve the published applicationId for an in-place update.
            applicationId = "com.karim971210.snake_battle.admob"
            buildConfigField("String", "AD_TYPE", "\"YANDEX\"")
            buildConfigField("boolean", "ENABLE_ADMOB", "false")
            buildConfigField("boolean", "ENABLE_YANDEX", "true")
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
    implementation("androidx.multidex:multidex:2.0.1")

    // Google demand is mediated by Yandex in the Yandex release flavor.
    // Pin the Android SDK version required by the current Google Next-Gen adapter.
    // The Flutter plugin currently bundles Yandex Mobile Ads 8.7.0; Gradle resolves
    // this explicit 8.7.1 dependency for the Yandex release flavor.
    add("yandexImplementation", "com.yandex.android:mobileads:8.7.1")
    // The legacy Google adapter is retired; use the supported Next-Gen adapter.
    // Its transitive dependency supplies the compatible Google Mobile Ads SDK.
    add("yandexImplementation", "com.yandex.ads.mediation:mobileads-google-nextgen:1.6.0.0")
}
