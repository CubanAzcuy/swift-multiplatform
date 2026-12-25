plugins { id("com.android.application") }

android {
    namespace = "dev.swiftmultiplatform.lab.android"
    compileSdk = 37
    sourceSets { getByName("main") { assets.srcDir("../../../assets") } }        // shared with the other platforms
    defaultConfig {
        applicationId = "dev.swiftmultiplatform.lab.android"
        minSdk = 29
        targetSdk = 36
        versionCode = 1
        versionName = "1.0"
    }
    buildTypes {
        getByName("release") {
            isMinifyEnabled = true
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"))
            signingConfig = signingConfigs.getByName("debug")       // use your own key to publish
        }
    }
}
dependencies { rootProject.childProjects.values.filter { it.name != "app" }.forEach { implementation(project(it.path)) } }       // see settings.gradle.kts
// EmojiCompat, which the library uses where the app has it (GoogleWindowsScreen).
dependencies { implementation("androidx.emoji2:emoji2:1.4.0") }
