package my.id.evanalmunawar.ledga

// local_auth (biometrik) mewajibkan FragmentActivity.
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "ledga/update")
            .setMethodCallHandler { call, result ->
                val path = call.argument<String>("path")
                if (call.method == "install" && path != null) {
                    Updater.install(this, path, result)
                } else {
                    result.notImplemented()
                }
            }
    }
}
