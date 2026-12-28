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

    androidResources {
        // Godot's imported resources live in the hidden .godot directory.
        ignoreAssetsPattern = "!.svn:!.git:!.gitignore:!.ds_store:!*.scc:<dir>_*:!CVS:!thumbs.db:!picasa.ini:!*~"
    }

    defaultConfig {
        applicationId = "com.karim971210.snake_battle"
        // Android API 23+ is required by the Yandex Mobile Ads SDK adapter.
        minSdk = maxOf(flutter.minSdkVersion, 23)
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
            // Dual-provider release: AdMob is primary; the Yandex SDK and its
            // AdMob mediation adapter are packaged for Yandex demand and direct
            // fallback when AdMob banner or rewarded requests fail.
            // Keep the published AdMob package ID and select the AdMob service,
            // which invokes Yandex fallback without creating a second app flavor.
            applicationId = "com.karim971210.snake_battle.admob"
            buildConfigField("String", "AD_TYPE", "\"ADMOB\"")
            buildConfigField("boolean", "ENABLE_ADMOB", "true")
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
    // Godot Android library and its runtime dependencies.
    implementation("org.godotengine:godot:4.7.2.stable")
    implementation("androidx.fragment:fragment:1.9.1")
    implementation("androidx.core:core-splashscreen:1.2.0")

    // AdMob mediation Custom Event adapter for Yandex Ads (Android SDK 8).
    // AdMob SDK is supplied by the google_mobile_ads Flutter plugin.
    add("yandexImplementation", "com.yandex.android:mobileads:8.7.1")
    add("yandexImplementation", "com.yandex.ads.adapter:admob-mobileads:8.0.0.0")
}

// Import Godot resources and copy only the Godot project + shared game assets
// into the Android APK assets. No second APK and no manual editor export.
val godotProjectDir = rootProject.projectDir.parentFile
val godotEditor = file("/home/karim/Tools/Godot-4.7.2-32/Godot_v4.7.2-stable_linux.x86_32")

tasks.register<Exec>("importGodotBattleResources") {
    workingDir(godotProjectDir)
    executable(godotEditor.absolutePath)
    args("--headless", "--editor", "--path", godotProjectDir.absolutePath, "--quit")
    doFirst {
        if (!godotEditor.exists()) {
            throw GradleException("Godot 4.7.2 executable not found: $godotEditor")
        }
    }
}

tasks.register<Sync>("syncGodotBattleAssets") {
    dependsOn("importGodotBattleResources")
    from(godotProjectDir) {
        include("project.godot")
        include("godot_battle/**")
        include("downloads/nature-countryside/**")
        include("downloads/battle-nature/**")
        include("assets/images/battle_world_*.jpg")
        include("assets/images/battle_world_*.jpg.import")
        include("assets/background/**")
        include("assets/dragons/snake_dragon.glb")
        include(".godot/**")
        exclude(".godot/editor/**")
        // Keep source archives in Git, but never package them in the Android app.
        // They are not loaded by the game at runtime and can add tens or hundreds of MB.
        exclude("**/*.zip", "**/*.7z", "**/*.rar", "**/*.tar", "**/*.tar.gz")
    }
    into(layout.projectDirectory.dir("src/main/assets"))
    doLast {
        val requiredBattleBackgrounds = listOf(
            "battle_world_tropical.jpg",
            "battle_world_village.jpg",
            "battle_world_snow.jpg",
            "battle_world_river.jpg",
            "battle_world_bridges.jpg",
            "battle_world_railway.jpg",
            "battle_world_wetlands.jpg"
        )
        val missingBattleBackgrounds = requiredBattleBackgrounds.filter { name ->
            !layout.projectDirectory.file("src/main/assets/assets/images/$name").asFile.isFile
        }
        if (missingBattleBackgrounds.isNotEmpty()) {
            throw GradleException(
                "Battle world images were not copied into Android assets: " +
                    missingBattleBackgrounds.joinToString()
            )
        }

        val requiredNatureModels = listOf(
            "downloads/battle-nature/kaykit/Tree_1_A_Color1.gltf",
            "downloads/battle-nature/megakit/CommonTree_1.gltf"
        )
        val missingNatureModels = requiredNatureModels.filter { path ->
            !layout.projectDirectory.file("src/main/assets/$path").asFile.isFile
        }
        if (missingNatureModels.isNotEmpty()) {
            throw GradleException(
                "Battle nature models were not copied into Android assets: " +
                    missingNatureModels.joinToString()
            )
        }
    }
}

tasks.named("preBuild").configure {
    dependsOn("syncGodotBattleAssets")
}


