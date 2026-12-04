plugins {
    id("com.android.application")
    // Both match the Kotlin that Android Gradle Plugin 9.2.1 brings (see `./gradlew buildEnvironment`).
    id("org.jetbrains.kotlin.plugin.compose") version "2.2.10"
    id("org.jetbrains.kotlin.plugin.serialization") version "2.2.10"
}

// The phone app's release numbers, so one release carries one version on the phone and the watch.
val expo = (groovy.json.JsonSlurper().parseText(
    providers.fileContents(rootProject.layout.projectDirectory.file("../app.json")).asText.get(),
) as Map<*, *>)["expo"] as Map<*, *>

android {
    namespace = "com.freiolabs.knowme.wear"
    // Compose 1.13 needs the 37.1 APIs. targetSdk stays where the phone app is.
    compileSdk { version = release(37) { minorApiLevel = 1 } }
    defaultConfig {
        // The same id as the phone app, so Play lists them as one app and the Data Layer pairs them.
        applicationId = "com.freiolabs.knowme"
        minSdk = 30
        targetSdk = 36
        // Play wants a number no phone build uses: the phone's build number, plus 100000.
        versionCode = 100000 + ((expo["android"] as Map<*, *>)["versionCode"] as Int)
        versionName = expo["version"] as String
    }
    buildFeatures { compose = true }
    testOptions {
        unitTests {
            // The walk runs the real activity on the JVM, so it needs the manifest and resources.
            isIncludeAndroidResources = true
            all {
                it.systemProperty("roborazzi.test.record", "true")
                it.systemProperty("robolectric.pixelCopyRenderMode", "hardware")
            }
        }
    }
    buildTypes {
        release {
            isMinifyEnabled = true
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"))
        }
    }
}

dependencies {
    implementation(platform("androidx.compose:compose-bom:2026.12.00"))
    implementation("androidx.activity:activity-compose:1.13.0")
    implementation("androidx.wear.compose:compose-foundation:1.7.2")
    implementation("androidx.wear.compose:compose-material3:1.7.2")
    implementation("androidx.wear.compose:compose-navigation:1.7.2")
    implementation("org.jetbrains.kotlinx:kotlinx-serialization-json:1.9.0")
    // The Data Layer: the link to the phone app, over the pairing the watch already has.
    implementation("com.google.android.gms:play-services-wearable:20.0.1")
    testImplementation("junit:junit:4.13.2")
    testImplementation("org.robolectric:robolectric:4.18.1")
    testImplementation("androidx.compose.ui:ui-test-junit4")
    testImplementation("io.github.takahirom.roborazzi:roborazzi:1.81.0")
    testImplementation("io.github.takahirom.roborazzi:roborazzi-compose:1.81.0")
    // An empty activity for the walks that build the app around a stand-in phone.
    debugImplementation("androidx.compose.ui:ui-test-manifest")
}
