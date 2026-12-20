package org.icr.icr_mobile

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Pages of the ICR website opened from outside the app (a link in Chrome, WhatsApp, an email): [LinkActivity] takes
 * them from Android (the App Links filter in AndroidManifest.xml) and hands them to [MainActivity], and this hands each
 * one to Dart once (`lib/core/links/incoming_links.dart`), which opens it the way a link inside the app opens.
 *
 * `listen` -> the addresses that came before Dart asked (the one the app was opened with), each handed over once and
 * then forgotten; after that each new one is sent to Dart as `link(url)`.
 *
 * `browse(url)` -> opens an https page in the phone's browser by name, so Android does not hand it back to the app: a
 * page of the other ICR site, a page the app must not show (a payment, a file), or the sign-in screen's "Open in
 * Browser". True when a browser took it.
 *
 * Only https addresses: the sign-in return (`in.org.icr://auth`) is flutter_web_auth_2's CallbackActivity's.
 */
class IncomingLinksChannel(private val activity: Activity) : MethodChannel.MethodCallHandler {
    private var channel: MethodChannel? = null
    private val waiting = mutableListOf<String>()
    private var listening = false

    fun attach(messenger: BinaryMessenger) {
        channel = MethodChannel(messenger, NAME).also { it.setMethodCallHandler(this) }
    }

    fun detach() {
        channel?.setMethodCallHandler(null)
        channel = null
        listening = false
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "listen" -> {
                listening = true
                result.success(waiting.toList())
                waiting.clear()
            }
            "browse" -> {
                val url = call.arguments as? String
                val https = url != null && Uri.parse(url).scheme == "https"
                result.success(https && openInBrowser(activity, url!!))
            }
            else -> result.notImplemented()
        }
    }

    /**
     * The intent the activity was created with. Not when Android re-creates the activity (its saved state is the
     * page that was open) or starts it again from Recents, which hands back the intent it was first opened with: the
     * link was taken then.
     */
    fun onCreate(intent: Intent?, restored: Boolean) {
        if (intent == null || restored) return
        if (intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0) return
        linkOf(intent)?.let(::deliver)
    }

    /** A link while the app runs ([LinkActivity] brought the app's task forward with it). */
    fun onNewIntent(intent: Intent) {
        linkOf(intent)?.let(::deliver)
    }

    private fun deliver(link: String) {
        val ch = channel
        if (!listening || ch == null) {
            waiting.add(link)
            return
        }
        ch.invokeMethod("link", link)
    }

    companion object {
        const val NAME = "org.icr.icr_mobile/links"

        /** The https address an intent opens, or null for anything else. */
        fun linkOf(intent: Intent): String? {
            if (intent.action != Intent.ACTION_VIEW) return null
            val data = intent.data ?: return null
            if (data.scheme != "https") return null
            return data.toString()
        }

        /**
         * Opens [link] in the phone's browser by name (`setPackage`), which no App Link can take back: the default
         * browser when it can open it, else the first that can. False when none can.
         */
        fun openInBrowser(activity: Activity, link: String): Boolean {
            val view = Intent(Intent.ACTION_VIEW, Uri.parse(link)).addCategory(Intent.CATEGORY_BROWSABLE)
            val pm = activity.packageManager
            val own = activity.packageName
            @Suppress("DEPRECATION")
            val browsers = pm.queryIntentActivities(view, PackageManager.MATCH_ALL)
                .map { it.activityInfo.packageName }
                .filter { it != own }
                .distinct()
            // What a page of no app's own site opens: the default browser, or the system's chooser when none is set.
            val probe = Intent(Intent.ACTION_VIEW, Uri.parse("https://example.com/")).addCategory(Intent.CATEGORY_BROWSABLE)
            @Suppress("DEPRECATION")
            val default = pm.resolveActivity(probe, PackageManager.MATCH_DEFAULT_ONLY)?.activityInfo?.packageName
            val browser = if (default != null && default in browsers) default else browsers.firstOrNull() ?: return false
            return try {
                activity.startActivity(view.setPackage(browser))
                true
            } catch (e: ActivityNotFoundException) {
                // The browser went away between the question and the call: nothing else may open it.
                false
            }
        }
    }
}
