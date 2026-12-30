pluginManagement {
    val flutterSdkPath =
        run {
            val properties = java.util.Properties()
            file("local.properties").inputStream().use { properties.load(it) }
            val flutterSdkPath = properties.getProperty("flutter.sdk")
            require(flutterSdkPath != null) { "flutter.sdk not set in local.properties" }
            flutterSdkPath
        }

    includeBuild("$flutterSdkPath/packages/flutter_tools/gradle")

    repositories {
        google()
        mavenCentral()
        gradlePluginPortal()
    }
}

plugins {
    // Flutter Gradle Plugin Loader
    id("dev.flutter.flutter-plugin-loader") version "1.0.0"

    // Android Application Plugin
    id("com.android.application") version "9.3.1" apply false

    // Kotlin Android Plugin
    id("org.jetbrains.kotlin.android") version "2.4.20" apply false

    // Firebase Google Services Plugin
    id("com.google.gms.google-services") version "4.4.4" apply false
    id("com.google.firebase.crashlytics") version "3.0.6" apply false
}

include(":app")
