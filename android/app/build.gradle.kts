import java.io.FileInputStream
import java.util.Properties
import org.gradle.api.GradleException

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
val hasKeystoreProperties = keystorePropertiesFile.isFile
if (hasKeystoreProperties) {
    FileInputStream(keystorePropertiesFile).use { keystoreProperties.load(it) }
}

gradle.taskGraph.whenReady {
    val isReleaseTask = allTasks.any { task ->
        task.name.contains("Release", ignoreCase = true)
    }
    if (isReleaseTask && !hasKeystoreProperties) {
        throw GradleException(
            "Release signing requires android/key.properties (storeFile, storePassword, keyAlias, keyPassword).",
        )
    }
}

android {
    namespace = "com.reveriesoft.focuspath"
    // flutter_local_notifications + androidx.core:1.19.0 require compileSdk >= 37 (backward compatible);
    // targetSdk remains pinned to 36 (Android 16) for Play Store compliance.
    compileSdk = maxOf(flutter.compileSdkVersion, 37)
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.reveriesoft.focuspath"
        minSdk = maxOf(flutter.minSdkVersion, 23)
        targetSdk = 36
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        create("release") {
            if (hasKeystoreProperties) {
                val storeFilePath = keystoreProperties.getProperty("storeFile")?.trim()
                    ?: throw GradleException(
                        "Missing 'storeFile' in android/key.properties for release signing.",
                    )
                val resolvedStoreFile = file(storeFilePath).takeIf { it.exists() }
                    ?: rootProject.file(storeFilePath)
                storeFile = resolvedStoreFile
                storePassword = keystoreProperties.getProperty("storePassword")
                    ?: throw GradleException(
                        "Missing 'storePassword' in android/key.properties for release signing.",
                    )
                keyAlias = keystoreProperties.getProperty("keyAlias")
                    ?: throw GradleException(
                        "Missing 'keyAlias' in android/key.properties for release signing.",
                    )
                keyPassword = keystoreProperties.getProperty("keyPassword")
                    ?: throw GradleException(
                        "Missing 'keyPassword' in android/key.properties for release signing.",
                    )
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("release")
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
