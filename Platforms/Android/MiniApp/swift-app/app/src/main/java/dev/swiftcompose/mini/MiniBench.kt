package dev.swiftcompose.mini
class MiniBench : dev.swiftcompose.bench.Bench() {
    override fun rows() = Bridge.stat(0)
    override fun onCreate(a: android.os.Bundle?) { holdFirstFrame = a?.getString("hold") != "0"; super.onCreate(a) }
}
class MiniAccess : dev.swiftcompose.bench.Access() {
    override fun prepare(activity: android.app.Activity) { (activity as MiniActivity).host.accessibility.forceServicesForTesting = true }
}
