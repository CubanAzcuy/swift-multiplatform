pluginManagement { repositories { google(); mavenCentral(); gradlePluginPortal() } }
dependencyResolutionManagement { repositories { google(); mavenCentral() } }
rootProject.name = "Mini"
include(":app", ":swiftmultiplatform")
project(":swiftmultiplatform").projectDir = file("../../../../../swift-multiplatform-android/Android")
