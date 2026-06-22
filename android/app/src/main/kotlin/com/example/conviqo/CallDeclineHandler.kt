package com.example.conviqo

import android.content.Context
import android.os.Bundle
import android.util.Log
import com.hiennv.flutter_callkit_incoming.CallkitEventCallback
import org.json.JSONObject
import java.io.File
import java.net.HttpURLConnection
import java.net.URL

/**
 * Notifies the caller that we declined a call when the app is fully killed.
 *
 * When the receiver's app is terminated, tapping "Decline" on the native call
 * screen runs ONLY native code — no Flutter engine, so the Dart side can't send
 * the REJECT and the caller would ring until its timeout. The plugin invokes
 * registered [CallkitEventCallback]s on decline (even in a cold-started
 * process), so we hook in here and POST the REJECT over plain HTTP using the
 * access token mirrored to app-private storage by `CallAuthCache` (Dart).
 *
 * Best-effort: fired on a background thread with short timeouts. If the backend
 * is cold/slow and the process is reclaimed first, the caller still falls back
 * to its own ring timeout.
 */
class CallDeclineHandler(private val context: Context) : CallkitEventCallback {

    companion object {
        private const val TAG = "CallDeclineHandler"
        // Matches CallkitConstants.EXTRA_CALLKIT_EXTRA + CallAuthCache file name.
        private const val EXTRA_KEY = "EXTRA_CALLKIT_EXTRA"
        private const val AUTH_FILE = "conviqo_call_auth.json"
    }

    override fun onCallEvent(event: CallkitEventCallback.CallEvent, callData: Bundle) {
        if (event != CallkitEventCallback.CallEvent.DECLINE) return
        try {
            @Suppress("DEPRECATION")
            val extra = callData.getSerializable(EXTRA_KEY) as? HashMap<*, *> ?: return
            val conversationId = extra["conversationId"]?.toString()?.takeIf { it.isNotBlank() }
                ?: return
            val callId = extra["callId"]?.toString() ?: ""
            sendReject(conversationId, callId)
        } catch (t: Throwable) {
            Log.w(TAG, "decline handling failed: ${t.message}")
        }
    }

    private fun sendReject(conversationId: String, callId: String) {
        val authFile = File(context.filesDir, AUTH_FILE)
        if (!authFile.exists()) return
        val json = try {
            JSONObject(authFile.readText())
        } catch (t: Throwable) {
            return
        }
        val token = json.optString("token", "")
        val apiBaseUrl = json.optString("apiBaseUrl", "")
        if (token.isEmpty() || apiBaseUrl.isEmpty()) return

        Thread {
            var conn: HttpURLConnection? = null
            try {
                val url = URL("$apiBaseUrl/calls/$conversationId/signal")
                conn = (url.openConnection() as HttpURLConnection).apply {
                    requestMethod = "POST"
                    connectTimeout = 8000
                    readTimeout = 8000
                    doOutput = true
                    setRequestProperty("Content-Type", "application/json")
                    setRequestProperty("Authorization", "Bearer $token")
                }
                val body = JSONObject()
                    .put("type", "REJECT")
                    .put("callId", callId)
                    .toString()
                conn.outputStream.use { it.write(body.toByteArray(Charsets.UTF_8)) }
                Log.d(TAG, "REST REJECT sent, code=${conn.responseCode}")
            } catch (t: Throwable) {
                Log.w(TAG, "REST REJECT failed: ${t.message}")
            } finally {
                conn?.disconnect()
            }
        }.start()
    }
}
