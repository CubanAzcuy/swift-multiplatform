pluginManagement { repositories { google(); mavenCentral(); gradlePluginPortal() } }
dependencyResolutionManagement { repositories { google(); mavenCentral() } }
rootProject.name = "TestApp"
include(":app", ":metalcompose")
project(":metalcompose").projectDir = file("../../host")
