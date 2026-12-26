plugins { id("com.android.application") }

android {
    sourceSets { getByName("main") { java.srcDir("../../bench/java"); kotlin.srcDir("../../bench/java"); assets.srcDir("../../bench/assets") } }
    namespace = "dev.swiftcompose.mini"
    compileSdk = 37
    buildTypes { getByName("debug") { isDebuggable = false; isMinifyEnabled = true; proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "rules.pro") } }
    defaultConfig {
        applicationId = "dev.swiftcompose.mini"
        minSdk = 28
        targetSdk = 35
        versionCode = 1
        versionName = "1"
        ndk { abiFilters += "arm64-v8a" }
    }
}
dependencies { rootProject.childProjects.values.filter { it.name != "app" }.forEach { implementation(project(it.path)) } }       // see settings.gradle.kts
