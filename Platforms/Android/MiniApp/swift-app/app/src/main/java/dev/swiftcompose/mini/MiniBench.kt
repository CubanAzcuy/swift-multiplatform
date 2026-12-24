package dev.swiftcompose.mini

import dev.swiftmultiplatform.*
class MiniBench : dev.swiftcompose.bench.Bench() {
    override fun rows() = MiniBridge.rows()
    override fun onCreate(a: android.os.Bundle?) { holdFirstFrame = a?.getString("hold") != "0"; super.onCreate(a) }
}
class MiniAccess : dev.swiftcompose.bench.Access() {
    override fun prepare(activity: android.app.Activity) { (activity as MiniActivity).host.forceAccessibilityForTesting = true }
}
class MiniTyping : dev.swiftcompose.bench.Typing() { override fun activityName() = "dev.swiftcompose.mini.MiniActivity" }
class MiniHandles : dev.swiftcompose.bench.Handles() { override fun activityName() = "dev.swiftcompose.mini.MiniActivity" }
