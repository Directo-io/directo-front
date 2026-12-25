package com.directo.directo

import android.Manifest
import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothManager
import android.content.pm.PackageManager
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.IOException
import java.util.UUID
import kotlin.concurrent.thread

/**
 * Bluetooth printer bridge (channel "directo/printer_bluetooth").
 *
 * - listPaired: bonded devices [{name, address}] for Réglages autoscan.
 *   Requests BLUETOOTH_CONNECT at runtime on Android 12+ and resumes
 *   the pending call once the user answers.
 * - print: {address, bytes} written over SPP/RFCOMM on a worker
 *   thread; result delivered back on the UI thread.
 *
 * Error codes are mapped to French messages in Dart.
 */
class MainActivity : FlutterActivity() {

    private var pendingResult: MethodChannel.Result? = null

    companion object {
        private const val CHANNEL = "directo/printer_bluetooth"
        private const val CHANNEL_BG = "directo/background"
        private const val REQUEST_BT_CONNECT = 4101
        private const val REQUEST_NOTIFICATIONS = 4102
        private val SPP_UUID: UUID =
            UUID.fromString("00001101-0000-1000-8000-00805F9B34FB")
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "listPaired" -> listPaired(result)
                    "print" -> {
                        val address = call.argument<String>("address")
                        val bytes = call.argument<ByteArray>("bytes")
                        if (address.isNullOrBlank() || bytes == null) {
                            result.error("CONNECT", "Adresse ou données manquantes", null)
                        } else {
                            printBluetooth(address, bytes, result)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL_BG)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "start" -> {
                        DirectoForegroundService.start(this)
                        result.success(true)
                    }
                    "stop" -> {
                        DirectoForegroundService.stop(this)
                        result.success(true)
                    }
                    "notifyNewOrder" -> {
                        DirectoForegroundService.notifyNewOrder(
                            this,
                            call.argument<String>("title") ?: "Nouvelle commande",
                            call.argument<String>("body") ?: "",
                            call.argument<Int>("id") ?: 0,
                        )
                        result.success(true)
                    }
                    "requestNotificationPermission" -> {
                        if (Build.VERSION.SDK_INT >= 33 &&
                            checkSelfPermission(
                                Manifest.permission.POST_NOTIFICATIONS,
                            ) != PackageManager.PERMISSION_GRANTED
                        ) {
                            requestPermissions(
                                arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                                REQUEST_NOTIFICATIONS,
                            )
                            result.success(false)
                        } else {
                            result.success(true)
                        }
                    }
                    "notificationsGranted" -> {
                        val granted = Build.VERSION.SDK_INT < 33 ||
                            checkSelfPermission(
                                Manifest.permission.POST_NOTIFICATIONS,
                            ) == PackageManager.PERMISSION_GRANTED
                        result.success(granted)
                    }
                    "isIgnoringBatteryOptimizations" -> {
                        val power = getSystemService(PowerManager::class.java)
                        result.success(
                            power?.isIgnoringBatteryOptimizations(packageName)
                                ?: false,
                        )
                    }
                    "requestIgnoreBatteryOptimizations" -> {
                        try {
                            val intent = Intent(
                                Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS,
                                Uri.parse("package:$packageName"),
                            )
                            startActivity(intent)
                            result.success(true)
                        } catch (e: Exception) {
                            try {
                                startActivity(
                                    Intent(
                                        Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS,
                                    ),
                                )
                                result.success(true)
                            } catch (e2: Exception) {
                                result.success(false)
                            }
                        }
                    }
                    "shareText" -> {
                        val text = call.argument<String>("text") ?: ""
                        val send = Intent(Intent.ACTION_SEND).apply {
                            type = "text/plain"
                            putExtra(Intent.EXTRA_TEXT, text)
                        }
                        startActivity(Intent.createChooser(send, "Partager"))
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun adapter(): BluetoothAdapter? {
        val manager = getSystemService(BluetoothManager::class.java)
        return manager?.adapter
    }

    private fun hasConnectPermission(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return true
        return checkSelfPermission(Manifest.permission.BLUETOOTH_CONNECT) ==
            PackageManager.PERMISSION_GRANTED
    }

    private fun listPaired(result: MethodChannel.Result) {
        val adapter = adapter()
        if (adapter == null) {
            result.error("NO_BLUETOOTH", "Bluetooth non disponible", null)
            return
        }
        if (!hasConnectPermission()) {
            pendingResult = result
            requestPermissions(
                arrayOf(Manifest.permission.BLUETOOTH_CONNECT),
                REQUEST_BT_CONNECT,
            )
            return
        }
        if (!adapter.isEnabled) {
            result.error("DISABLED", "Bluetooth désactivé", null)
            return
        }
        try {
            val devices = adapter.bondedDevices.orEmpty().map { device ->
                mapOf(
                    "name" to (device.name ?: ""),
                    "address" to device.address,
                )
            }
            result.success(devices)
        } catch (e: SecurityException) {
            result.error("PERMISSION", "Autorisation Bluetooth refusée", null)
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != REQUEST_BT_CONNECT) return
        val result = pendingResult ?: return
        pendingResult = null
        val granted = grantResults.isNotEmpty() &&
            grantResults[0] == PackageManager.PERMISSION_GRANTED
        if (granted) {
            listPaired(result)
        } else {
            result.error("PERMISSION", "Autorisation Bluetooth refusée", null)
        }
    }

    private fun printBluetooth(
        address: String,
        bytes: ByteArray,
        result: MethodChannel.Result,
    ) {
        val adapter = adapter()
        if (adapter == null) {
            result.error("NO_BLUETOOTH", "Bluetooth non disponible", null)
            return
        }
        if (!hasConnectPermission()) {
            result.error("PERMISSION", "Autorisation Bluetooth refusée", null)
            return
        }
        if (!adapter.isEnabled) {
            result.error("DISABLED", "Bluetooth désactivé", null)
            return
        }
        thread(name = "directo-bt-print") {
            var socket: android.bluetooth.BluetoothSocket? = null
            try {
                @Suppress("DEPRECATION")
                adapter.cancelDiscovery()
                val device = adapter.getRemoteDevice(address)
                socket = device.createRfcommSocketToServiceRecord(SPP_UUID)
                socket.connect()
                socket.outputStream.write(bytes)
                socket.outputStream.flush()
                // Give the printer a moment to drain before closing;
                // closing immediately truncates tickets on cheap SPP modules.
                Thread.sleep(400)
                runOnUiThread { result.success(null) }
            } catch (e: SecurityException) {
                runOnUiThread {
                    result.error("PERMISSION", "Autorisation Bluetooth refusée", null)
                }
            } catch (e: IOException) {
                runOnUiThread {
                    result.error("CONNECT", e.message ?: "Connexion impossible", null)
                }
            } catch (e: Exception) {
                runOnUiThread {
                    result.error("CONNECT", e.message ?: "Erreur Bluetooth", null)
                }
            } finally {
                try {
                    socket?.close()
                } catch (_: IOException) {
                    // Already closed / never connected.
                }
            }
        }
    }
}
