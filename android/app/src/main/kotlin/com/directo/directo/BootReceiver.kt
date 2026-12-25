package com.directo.directo

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/**
 * Restart order listening after reboot (kitchen tablets stay
 * plugged in; after a power cut Directo must come back alone).
 * FGS start from BOOT_COMPLETED is best-effort per Android version.
 */
class BootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        if (intent?.action == Intent.ACTION_BOOT_COMPLETED ||
            intent?.action == "android.intent.action.QUICKBOOT_POWERON"
        ) {
            DirectoForegroundService.start(context)
        }
    }
}
