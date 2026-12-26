// The dashboard and the document page of kotlin-app on an iPad or iPhone: Compose Multiplatform's newest stable, the same files.
plugins {
    kotlin("multiplatform") version "2.4.20"
    id("org.jetbrains.kotlin.plugin.compose") version "2.4.20"
    id("org.jetbrains.compose") version "1.13.0"
}
kotlin {
    iosArm64 { binaries.framework { baseName = "MiniKit"; isStatic = true } }
    sourceSets {
        iosMain {
            kotlin.srcDir("../kotlin-app/app/src/main/java")
            kotlin.include("MainIos.kt", "**/Dashboard.kt", "**/Markdown.kt")
            dependencies { implementation(compose.runtime); implementation(compose.foundation); implementation(compose.ui) }
        }
    }
}
