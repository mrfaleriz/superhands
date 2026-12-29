package com.superhands.mobile

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var handCameraController: HandCameraController? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        val controller = HandCameraController(applicationContext)
        handCameraController = controller

        flutterEngine
            .platformViewsController
            .registry
            .registerViewFactory(
                VIEW_TYPE,
                HandCameraViewFactory(controller),
            )

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            METHOD_CHANNEL,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "start" -> {
                    val frontCamera = call.argument<Boolean>("frontCamera") ?: true
                    controller.start(frontCamera)
                    result.success(null)
                }

                "stop" -> {
                    controller.stop()
                    result.success(null)
                }

                "switchCamera" -> {
                    val frontCamera = call.argument<Boolean>("frontCamera") ?: true
                    controller.switchCamera(frontCamera)
                    result.success(null)
                }

                else -> result.notImplemented()
            }
        }

        EventChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            EVENT_CHANNEL,
        ).setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    controller.setEventSink(events)
                }

                override fun onCancel(arguments: Any?) {
                    controller.setEventSink(null)
                }
            },
        )
    }

    override fun onDestroy() {
        handCameraController?.dispose()
        handCameraController = null
        super.onDestroy()
    }

    companion object {
        private const val VIEW_TYPE = "com.superhands.mobile/hand_camera_view"
        private const val METHOD_CHANNEL = "com.superhands.mobile/hand_tracking"
        private const val EVENT_CHANNEL = "com.superhands.mobile/hand_landmarks"
    }
}
