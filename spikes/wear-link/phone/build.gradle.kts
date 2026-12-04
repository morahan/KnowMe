plugins { id("com.android.application") }
android {
    namespace = "spike"
    compileSdk = 36
    defaultConfig {
        applicationId = "com.freiolabs.knowme"
        minSdk = 30
        targetSdk = 36
        versionCode = 9
        versionName = "spike"
        buildConfigField("String", "SIDE", "\"phone\"")
    }
    buildFeatures { buildConfig = true }
    sourceSets["main"].kotlin.srcDir("../shared/kotlin")
}
dependencies { implementation("com.google.android.gms:play-services-wearable:20.0.1") }
