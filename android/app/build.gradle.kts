plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val releaseSigningValues = listOf(
    System.getenv("ANDROID_KEYSTORE_PATH"),
    System.getenv("ANDROID_KEYSTORE_PASSWORD"),
    System.getenv("ANDROID_KEY_ALIAS"),
    System.getenv("ANDROID_KEY_PASSWORD"),
)
require(
    releaseSigningValues.all { it.isNullOrBlank() } ||
        releaseSigningValues.all { !it.isNullOrBlank() },
) {
    "Set all Android release signing environment variables or leave all unset."
}
val hasReleaseSigning = releaseSigningValues.all { !it.isNullOrBlank() }

android {
    namespace = "dev.bookshelf.book_shelf"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    signingConfigs {
        if (hasReleaseSigning) {
            create("release") {
                storeFile = file(requireNotNull(System.getenv("ANDROID_KEYSTORE_PATH")))
                storePassword = requireNotNull(System.getenv("ANDROID_KEYSTORE_PASSWORD"))
                keyAlias = requireNotNull(System.getenv("ANDROID_KEY_ALIAS"))
                keyPassword = requireNotNull(System.getenv("ANDROID_KEY_PASSWORD"))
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
