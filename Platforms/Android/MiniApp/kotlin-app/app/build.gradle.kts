plugins { id("com.android.application"); id("org.jetbrains.kotlin.plugin.compose") }

android {
    sourceSets { getByName("main") { java.srcDir("../../bench/java"); kotlin.srcDir("../../bench/java"); assets.srcDir("../../bench/assets") } }
    namespace = "dev.swiftcompose.kt"
    compileSdk { version = release(37) { minorApiLevel = 1 } }
    buildTypes { getByName("debug") { isDebuggable = false; isMinifyEnabled = true; proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt")) } }
    buildFeatures { compose = true }
    defaultConfig {
        applicationId = "dev.swiftcompose.kt"
        minSdk = 28
        targetSdk = 35
        versionCode = 1
        versionName = "1"
    }
}
dependencies {
    implementation("androidx.compose.foundation:foundation:1.13.1")
    implementation("androidx.compose.material3:material3:1.5.0")
    implementation("androidx.tv:tv-material:1.1.0")
    implementation("androidx.activity:activity-compose:1.13.0")
}
