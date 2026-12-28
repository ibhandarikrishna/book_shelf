import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Android only installs an update over the old app, keeping its books, when both
// are signed with the same key. The key comes from the environment (GitHub) or
// from android/key.properties (this computer), and is used for every build type.
val keyProperties = Properties().apply {
    val file = rootProject.file("key.properties")
    if (file.exists()) file.inputStream().use { load(it) }
}
val signingFromEnvironment = listOf(
    "ANDROID_KEYSTORE_PATH",
    "ANDROID_KEYSTORE_PASSWORD",
    "ANDROID_KEY_ALIAS",
    "ANDROID_KEY_PASSWORD",
).map { System.getenv(it) }
val releaseSigningValues = if (signingFromEnvironment.any { !it.isNullOrBlank() }) {
    signingFromEnvironment
} else {
    listOf("storeFile", "storePassword", "keyAlias", "keyPassword")
        .map { keyProperties.getProperty(it) }
}
require(
    releaseSigningValues.all { it.isNullOrBlank() } ||
        releaseSigningValues.all { !it.isNullOrBlank() },
) {
    "Set all four signing values, in the environment or in android/key.properties, or none."
}
val hasReleaseSigning = releaseSigningValues.all { !it.isNullOrBlank() }
if (hasReleaseSigning) {
    require(file(releaseSigningValues[0]!!).exists()) {
        "The signing key ${releaseSigningValues[0]} is missing. Connect its drive or restore " +
            "your backup of it. An app signed with another key cannot update the installed one."
    }
} else {
    logger.warn(
        "WARNING: No signing key is set, so this app cannot update an installed Book Shelf. " +
            "See \"Updating without losing books\" in README.md.",
    )
}

android {
    namespace = "dev.bookshelf.book_shelf"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    signingConfigs {
        if (hasReleaseSigning) {
            create("release") {
                storeFile = file(releaseSigningValues[0]!!)
                storePassword = releaseSigningValues[1]
                keyAlias = releaseSigningValues[2]
                keyPassword = releaseSigningValues[3]
            }
        }
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "dev.bookshelf.book_shelf"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = 26 // Android 8, needed for word progress in speech
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        if (hasReleaseSigning) {
            configureEach { signingConfig = signingConfigs.getByName("release") }
        }
        release {
            signingConfig = signingConfigs.getByName(
                if (hasReleaseSigning) "release" else "debug",
            )
            proguardFiles("proguard-rules.pro")
        }
    }
}

// Some plugins bring libraries for every kind of processor. Keep only those for
// the platforms being built, which saves over 50 MB.
val abiOfPlatform = mapOf(
    "android-arm" to "armeabi-v7a",
    "android-arm64" to "arm64-v8a",
    "android-x64" to "x86_64",
)
val builtPlatforms = (findProperty("target-platform") as String?)?.split(",").orEmpty()
if (builtPlatforms.isNotEmpty()) {
    val unused = abiOfPlatform.filterKeys { it !in builtPlatforms }.values + "x86"
    androidComponents.onVariants { variant ->
        unused.forEach { variant.packaging.jniLibs.excludes.add("lib/$it/**") }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

dependencies {
    // Recognises Hindi and English print. Comes with the app and works offline.
    implementation("com.google.mlkit:text-recognition-devanagari:16.0.1")
}

flutter {
    source = "../.."
}

// Flutter always calls the finished file app-release.apk. This adds a copy
// next to it that is named after the app.
val nameApkAfterApp by tasks.registering(Copy::class) {
    from(layout.buildDirectory.file("outputs/flutter-apk/app-release.apk"))
    into(layout.buildDirectory.dir("outputs/flutter-apk"))
    rename { "Book Shelf.apk" }
}
tasks.matching { it.name == "assembleRelease" }.configureEach {
    finalizedBy(nameApkAfterApp)
}
