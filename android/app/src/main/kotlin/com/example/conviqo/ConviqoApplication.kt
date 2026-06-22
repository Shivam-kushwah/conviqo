package com.example.conviqo

import android.app.Application
import android.util.Log
import com.hiennv.flutter_callkit_incoming.FlutterCallkitIncomingPlugin

/**
 * Custom Application so we can register a native call-event callback.
 *
 * When the app is killed and the user declines an incoming call, Android starts
 * the process to deliver the decline broadcast and runs [onCreate] BEFORE the
 * plugin's receiver — so registering here guarantees [CallDeclineHandler] is in
 * place to relay the REJECT to the caller. The plugin keeps callbacks as weak
 * references, so we hold a strong one in a field.
 */
class ConviqoApplication : Application() {

    private var declineHandler: CallDeclineHandler? = null

    override fun onCreate() {
        super.onCreate()
        try {
            val handler = CallDeclineHandler(this)
            declineHandler = handler
            FlutterCallkitIncomingPlugin.registerEventCallback(handler)
        } catch (t: Throwable) {
            Log.w("ConviqoApplication", "callkit callback registration failed: ${t.message}")
        }
    }
}
