package com.stackprovider.store_management_app

import android.Manifest
import android.annotation.SuppressLint
import android.app.Activity
import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothClass
import android.bluetooth.BluetoothDevice
import android.bluetooth.BluetoothManager
import android.bluetooth.BluetoothSocket
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.IOException
import java.util.UUID
import java.util.concurrent.Executors
import kotlin.math.min

/**
 * Native half of Bluetooth receipt printing (lib/core/print/bluetooth_printer.dart):
 * lists the devices paired with the phone and writes ESC/POS bytes to one of
 * them over the serial port profile, which the shops' 58/80 mm Bluetooth
 * printers speak. The printer is chosen from the paired list, so the app
 * never scans and needs only "Nearby devices" (Android 12+), not location.
 */
// Every Bluetooth call is behind permitted() or catches SecurityException,
// which lint cannot see through.
@SuppressLint("MissingPermission")
class ReceiptPrinter(private val activity: Activity, messenger: BinaryMessenger) : MethodChannel.MethodCallHandler {
    private val worker = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())
    private var pendingPermission: MethodChannel.Result? = null

    init {
        MethodChannel(messenger, CHANNEL).setMethodCallHandler(this)
    }

    private val adapter: BluetoothAdapter?
        get() = (activity.getSystemService(Context.BLUETOOTH_SERVICE) as? BluetoothManager)?.adapter

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "status" -> result.success(status())
            "requestPermission" -> requestPermission(result)
            "paired" -> paired(result)
            "print" -> print(call.argument<String>("address")!!, call.argument<ByteArray>("bytes")!!, result)
            "openSettings" -> result.success(openSettings())
            else -> result.notImplemented()
        }
    }

    /** Android 12+ asks the user; older versions grant Bluetooth with the install. */
    private fun permitted(): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.S ||
            ContextCompat.checkSelfPermission(activity, Manifest.permission.BLUETOOTH_CONNECT) == PackageManager.PERMISSION_GRANTED

    private fun enabled(adapter: BluetoothAdapter): Boolean = try {
        adapter.isEnabled
    } catch (_: SecurityException) {
        false
    }

    private fun status(): Map<String, Boolean> {
        val adapter = adapter
        return mapOf(
            "available" to (adapter != null),
            "enabled" to (adapter != null && enabled(adapter)),
            "permitted" to permitted(),
        )
    }

    private fun requestPermission(result: MethodChannel.Result) {
        if (permitted()) {
            result.success(true)
            return
        }
        // A second ask while the first is open answers the first as refused.
        pendingPermission?.success(false)
        pendingPermission = result
        ActivityCompat.requestPermissions(activity, arrayOf(Manifest.permission.BLUETOOTH_CONNECT), PERMISSION_REQUEST)
    }

    /** From MainActivity; true when the answer was for this class. */
    fun onPermissionResult(requestCode: Int, grantResults: IntArray): Boolean {
        if (requestCode != PERMISSION_REQUEST) return false
        val granted = grantResults.isNotEmpty() && grantResults.all { it == PackageManager.PERMISSION_GRANTED }
        pendingPermission?.success(granted)
        pendingPermission = null
        return true
    }

    private fun paired(result: MethodChannel.Result) {
        val adapter = adapter ?: return result.error("NO_BLUETOOTH", null, null)
        if (!permitted()) return result.error("NO_PERMISSION", null, null)
        try {
            val devices = adapter.bondedDevices.orEmpty().map { device ->
                mapOf(
                    "name" to device.name,
                    "address" to device.address,
                    "isPrinter" to (device.bluetoothClass?.majorDeviceClass == BluetoothClass.Device.Major.IMAGING),
                )
            }
            result.success(devices)
        } catch (e: SecurityException) {
            result.error("NO_PERMISSION", e.message, null)
        }
    }

    private fun print(address: String, bytes: ByteArray, result: MethodChannel.Result) {
        worker.execute {
            try {
                val adapter = adapter ?: throw PrintError("NO_BLUETOOTH")
                if (!permitted()) throw PrintError("NO_PERMISSION")
                if (!enabled(adapter)) throw PrintError("BT_OFF")
                val device = adapter.getRemoteDevice(address)
                // A scan in progress slows a connection down badly. Stopping
                // one needs the scan permission, which the app does not ask for.
                try {
                    adapter.cancelDiscovery()
                } catch (_: SecurityException) {
                }
                val socket = connect(device)
                try {
                    val out = socket.outputStream
                    var offset = 0
                    while (offset < bytes.size) {
                        val count = min(CHUNK, bytes.size - offset)
                        out.write(bytes, offset, count)
                        out.flush()
                        offset += count
                        // The cheap printers' buffers are small; a steady
                        // trickle keeps them from dropping bytes.
                        Thread.sleep(CHUNK_PAUSE_MS)
                    }
                    // Closing the socket at once can cut off the end of the
                    // receipt while it is still on its way.
                    Thread.sleep(min(MAX_DRAIN_MS, 500L + bytes.size / 25))
                } catch (e: IOException) {
                    throw PrintError("WRITE_FAILED", e.message)
                } finally {
                    try {
                        socket.close()
                    } catch (_: IOException) {
                    }
                }
                main.post { result.success(null) }
            } catch (e: PrintError) {
                main.post { result.error(e.code, e.message, null) }
            } catch (e: SecurityException) {
                main.post { result.error("NO_PERMISSION", e.message, null) }
            } catch (e: Exception) {
                main.post { result.error("CONNECT_FAILED", e.message, null) }
            }
        }
    }

    /**
     * Some printers only answer one of these, so each is tried in turn: the
     * usual secure serial socket, the insecure one some older printers need,
     * and the raw channel 1 a few Android builds only reach this way.
     */
    private fun connect(device: BluetoothDevice): BluetoothSocket {
        val attempts = listOf<() -> BluetoothSocket>(
            { device.createRfcommSocketToServiceRecord(SERIAL_PORT) },
            { device.createInsecureRfcommSocketToServiceRecord(SERIAL_PORT) },
            { device.javaClass.getMethod("createRfcommSocket", Int::class.javaPrimitiveType).invoke(device, 1) as BluetoothSocket },
        )
        var last: Exception? = null
        for (attempt in attempts) {
            var socket: BluetoothSocket? = null
            try {
                socket = attempt()
                socket.connect()
                return socket
            } catch (e: SecurityException) {
                throw e
            } catch (e: Exception) {
                last = e
                try {
                    socket?.close()
                } catch (_: IOException) {
                }
            }
        }
        throw PrintError("CONNECT_FAILED", last?.message)
    }

    private fun openSettings(): Boolean = try {
        activity.startActivity(Intent(Settings.ACTION_BLUETOOTH_SETTINGS))
        true
    } catch (_: ActivityNotFoundException) {
        false
    }

    private class PrintError(val code: String, message: String? = null) : Exception(message)

    companion object {
        private const val CHANNEL = "mystore/printer"
        private const val PERMISSION_REQUEST = 4401
        private const val CHUNK = 512
        private const val CHUNK_PAUSE_MS = 8L
        private const val MAX_DRAIN_MS = 10_000L

        /** The serial port profile every Bluetooth receipt printer offers. */
        private val SERIAL_PORT: UUID = UUID.fromString("00001101-0000-1000-8000-00805F9B34FB")
    }
}
