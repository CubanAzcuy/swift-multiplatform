// The dashboard of kotlin-app on the Mac: Compose Multiplatform's newest stable, the same Dashboard.kt.
plugins {
    kotlin("jvm") version "2.4.20"
    id("org.jetbrains.kotlin.plugin.compose") version "2.4.20"
    id("org.jetbrains.compose") version "1.13.0"
}
kotlin { sourceSets.main { kotlin.srcDir("../kotlin-app/app/src/main/java"); kotlin.include("Main.kt", "**/Dashboard.kt") } }
dependencies { implementation(compose.desktop.macos_arm64) }
compose.desktop { application { mainClass = "dev.swiftcompose.kt.MainKt" } }
