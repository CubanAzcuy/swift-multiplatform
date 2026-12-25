pluginManagement { repositories { google(); mavenCentral(); gradlePluginPortal() } }
dependencyResolutionManagement { repositories { google(); mavenCentral() } }
rootProject.name = "Mini"
include(":app")
// The Kotlin that comes with the Swift packages this app uses. `compose-android build` writes the list.
val modules = file("../swift/.build/android-modules.txt")
require(modules.exists()) { "Run this once in Platforms/Android/MiniApp: compose-android build" }
modules.readLines().filter { it.isNotBlank() }.forEach {
    val (name, folder) = it.split("\t")
    include(":$name"); project(":$name").projectDir = file(folder)
}
