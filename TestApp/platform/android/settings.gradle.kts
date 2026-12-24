pluginManagement { repositories { google(); mavenCentral(); gradlePluginPortal() } }
dependencyResolutionManagement { repositories { google(); mavenCentral() } }
rootProject.name = "TestApp"
include(":app", ":swiftmultiplatform")
project(":swiftmultiplatform").projectDir = file("../../../Platforms/Android/host")
// Video. Leave these two lines and the app's dependency out and there is no Media3 in the app.
include(":composeplayer")
project(":composeplayer").projectDir = file("../../../Platforms/Android/player")
