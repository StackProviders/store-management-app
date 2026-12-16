package com.stackprovider.store_management_app

import android.content.Context
import android.graphics.RectF
import android.hardware.camera2.CameraCharacteristics
import android.hardware.camera2.CameraManager
import android.hardware.camera2.CaptureRequest
import android.hardware.camera2.params.MeteringRectangle
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.util.Log
import androidx.camera.camera2.interop.Camera2CameraControl
import androidx.camera.camera2.interop.Camera2CameraInfo
import androidx.camera.camera2.interop.CaptureRequestOptions
import androidx.camera.camera2.interop.ExperimentalCamera2Interop
import androidx.camera.core.Camera
import androidx.camera.core.CameraSelector
import androidx.camera.lifecycle.ProcessCameraProvider
import androidx.core.content.ContextCompat
import androidx.fragment.app.FragmentActivity
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * What the scanner needs of the camera and its package does not give
 * (lib/core/scan_camera.dart).
 *
 * The package opens the camera; this only steers it. CameraX keeps one
 * provider for the app, and binding to it with nothing to bind hands back the
 * camera that is already open.
 */
@androidx.annotation.OptIn(ExperimentalCamera2Interop::class)
class ScanCamera(private val activity: FragmentActivity, messenger: BinaryMessenger) {
    private val main = Handler(Looper.getMainLooper())

    /** Counts what was asked for, so a search that is overtaken stops where it is. */
    private var turns = 0

    init {
        MethodChannel(messenger, "my_store/scan_camera").setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "warm" -> {
                        // Starts CameraX, which the first scan otherwise waits for. Opens no camera.
                        ProcessCameraProvider.getInstance(activity)
                        result.success(startZoom())
                    }
                    "focus" -> result.success(focus(call))
                    else -> result.notImplemented()
                }
            } catch (error: Exception) {
                // Never the scanner's problem: the camera then focuses as it always did.
                Log.w("ScanCamera", call.method, error)
                result.success(null)
            }
        }
    }

    /**
     * How far to zoom in from the start, so that a label fills the box at a
     * distance the lens can focus at. Large sensors cannot focus nearer than
     * 10 to 15 cm, and at 1x people hold a small label nearer than that: the
     * picture then stays blurred however long it tries.
     */
    private fun startZoom(): Double {
        val manager = activity.getSystemService(Context.CAMERA_SERVICE) as CameraManager
        val back = manager.cameraIdList.map(manager::getCameraCharacteristics)
            .firstOrNull { it[CameraCharacteristics.LENS_FACING] == CameraCharacteristics.LENS_FACING_BACK } ?: return 1.0
        val sensor = back[CameraCharacteristics.SENSOR_INFO_PHYSICAL_SIZE] ?: return 1.0
        val focal = back[CameraCharacteristics.LENS_INFO_AVAILABLE_FOCAL_LENGTHS]?.firstOrNull() ?: return 1.0
        // In dioptres; 0 is a lens that does not focus, sharp from about 30 cm.
        val nearest = back[CameraCharacteristics.LENS_INFO_MINIMUM_FOCUS_DISTANCE]?.takeIf { it > 0 }?.let { 1000f / it } ?: 300f
        val across = minOf(sensor.width, sensor.height, maxOf(sensor.width, sensor.height) * 9f / 16f)
        val held = LABEL_MM * focal / (LABEL_FILLS * across)
        val most = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            back[CameraCharacteristics.CONTROL_ZOOM_RATIO_RANGE]?.upper
        } else {
            back[CameraCharacteristics.SCALER_AVAILABLE_MAX_DIGITAL_ZOOM]
        } ?: 1f
        return (nearest * 1.1f / held).coerceAtMost(minOf(most, MAX_START_ZOOM)).coerceAtLeast(1f).toDouble()
    }

    /**
     * Keeps the camera's focus and light on a part of the picture, given in
     * fractions of it as it is seen. Focus stays continuous, so it follows the
     * phone as it moves nearer. `sweep`: look for focus there now, for when
     * continuous focus has settled on the wrong thing.
     */
    private fun focus(call: MethodCall): Boolean {
        val camera = openCamera() ?: return false
        val seen = RectF(
            call.argument<Double>("left")!!.toFloat(),
            call.argument<Double>("top")!!.toFloat(),
            call.argument<Double>("right")!!.toFloat(),
            call.argument<Double>("bottom")!!.toFloat(),
        )
        val turned = camera.cameraInfo.getSensorRotationDegrees(displayRotation())
        val onSensor = turned(seen, turned)
        val info = Camera2CameraInfo.from(camera.cameraInfo)
        val area = info.getCameraCharacteristic(CameraCharacteristics.SENSOR_INFO_ACTIVE_ARRAY_SIZE) ?: return false

        // The picture is cut from the middle of a sensor of another shape. An
        // older phone zooms by cutting too, and then counts in the uncut sensor.
        val zoomsByRatio = Build.VERSION.SDK_INT >= Build.VERSION_CODES.R &&
            info.getCameraCharacteristic(CameraCharacteristics.CONTROL_ZOOM_RATIO_RANGE) != null
        val cut = if (zoomsByRatio) 1f else camera.cameraInfo.zoomState.value?.zoomRatio ?: 1f
        val width = area.width() / cut
        val height = minOf(area.height().toFloat(), area.width() / call.argument<Double>("shape")!!.toFloat()) / cut
        val left = (area.width() - width) / 2
        val top = (area.height() - height) / 2
        val region = arrayOf(
            MeteringRectangle(
                (left + onSensor.left * width).toInt().coerceIn(0, area.width() - 2),
                (top + onSensor.top * height).toInt().coerceIn(0, area.height() - 2),
                (onSensor.width() * width).toInt().coerceAtLeast(1),
                (onSensor.height() * height).toInt().coerceAtLeast(1),
                MeteringRectangle.METERING_WEIGHT_MAX - 1,
            ),
        )
        fun has(key: CameraCharacteristics.Key<Int>) = (info.getCameraCharacteristic(key) ?: 0) > 0
        val focuses = has(CameraCharacteristics.CONTROL_MAX_REGIONS_AF)
        val meters = has(CameraCharacteristics.CONTROL_MAX_REGIONS_AE)
        fun options(vararg more: Pair<CaptureRequest.Key<Int>, Int>) = CaptureRequestOptions.Builder().apply {
            if (focuses) setCaptureRequestOption(CaptureRequest.CONTROL_AF_REGIONS, region)
            if (meters) setCaptureRequestOption(CaptureRequest.CONTROL_AE_REGIONS, region)
            for ((key, value) in more) setCaptureRequestOption(key, value)
        }.build()

        val control = Camera2CameraControl.from(camera.cameraControl)
        val turn = ++turns
        val mayFocus = CaptureRequest.CONTROL_AF_MODE_AUTO in (info.getCameraCharacteristic(CameraCharacteristics.CONTROL_AF_AVAILABLE_MODES) ?: intArrayOf())
        if (call.argument<Boolean>("sweep") != true || !mayFocus) {
            control.setCaptureRequestOptions(options())
            return true
        }

        // One search, then continuous focus again, the area the same throughout.
        // Not CameraX's own startFocusAndMetering: after it the area is the
        // whole picture for as long as the camera is open, and the lens is held
        // still for five seconds while the phone moves on.
        val once = CaptureRequest.CONTROL_AF_MODE to CaptureRequest.CONTROL_AF_MODE_AUTO
        fun then(delay: Long, next: () -> Unit) = main.postDelayed({ if (turn == turns) next() }, delay)
        control.setCaptureRequestOptions(options(once, CaptureRequest.CONTROL_AF_TRIGGER to CaptureRequest.CONTROL_AF_TRIGGER_START))
            .addListener({
                if (turn != turns) return@addListener
                control.setCaptureRequestOptions(options(once))
                then(SWEEP_MS) {
                    control.setCaptureRequestOptions(options(CaptureRequest.CONTROL_AF_TRIGGER to CaptureRequest.CONTROL_AF_TRIGGER_CANCEL))
                    then(CANCEL_MS) { control.setCaptureRequestOptions(options()) }
                }
            }, ContextCompat.getMainExecutor(activity))
        return true
    }

    @Suppress("DEPRECATION")
    private fun displayRotation() =
        (if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) activity.display else activity.windowManager.defaultDisplay)?.rotation ?: 0

    private fun openCamera(): Camera? {
        val provider = ProcessCameraProvider.getInstance(activity)
        if (!provider.isDone) return null
        return provider.get().bindToLifecycle(activity, CameraSelector.DEFAULT_BACK_CAMERA)
    }

    /** A part of the picture as it is seen, as the sensor has it: [degrees] clockwise stand the sensor's picture upright. */
    private fun turned(seen: RectF, degrees: Int) = when (degrees) {
        90 -> RectF(seen.top, 1 - seen.right, seen.bottom, 1 - seen.left)
        180 -> RectF(1 - seen.right, 1 - seen.bottom, 1 - seen.left, 1 - seen.top)
        270 -> RectF(1 - seen.bottom, seen.left, 1 - seen.top, seen.right)
        else -> seen
    }

    private companion object {
        /** Time for one search of the lens, and to read what it found. */
        const val SWEEP_MS = 1100L
        const val CANCEL_MS = 100L

        /** A small barcode or IMEI label. */
        const val LABEL_MM = 30f

        /** How much of the picture's width such a label should take up. */
        const val LABEL_FILLS = 0.5f

        /** Under 2, where many phones change to another lens that focuses farther off still. */
        const val MAX_START_ZOOM = 1.8f
    }
}
