plugins { id("com.android.application") }

android {
    namespace = "dev.swiftmultiplatform.uitests.android"
    compileSdk = 37
    defaultConfig {
        applicationId = "dev.swiftmultiplatform.uitests.android"
        minSdk = 28
        targetSdk = 36
        versionCode = 1
        versionName = "1.0"
    }
}
dependencies { rootProject.childProjects.values.filter { it.name != "app" }.forEach { implementation(project(it.path)) } }       // see settings.gradle.kts
