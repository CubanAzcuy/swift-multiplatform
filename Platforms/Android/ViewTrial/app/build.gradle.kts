plugins { id("com.android.application") }

android {
    namespace = "dev.swiftcompose.trial"
    compileSdk = 35
    defaultConfig {
        applicationId = "dev.swiftcompose.trial"
        minSdk = 29
        targetSdk = 35
        versionCode = 1
        versionName = "1"
        ndk { abiFilters += "arm64-v8a" }
    }
}
