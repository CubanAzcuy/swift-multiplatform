pluginManagement { repositories { google(); mavenCentral(); gradlePluginPortal() } }
dependencyResolutionManagement { repositories { google(); mavenCentral() } }
rootProject.name = "Mini"
include(":app", ":metalcompose")
project(":metalcompose").projectDir = file("../../host")
