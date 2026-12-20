package org.icr.icr_mobile

import android.app.Activity
import android.content.Intent
import android.os.Bundle

/**
 * Where Android sends a page of the ICR website tapped outside the app (the App Links filter in AndroidManifest.xml).
 * It draws nothing: it hands the page to [MainActivity] in the app's own task and closes.
 *
 * Why not [MainActivity] itself: an app that opens a link without FLAG_ACTIVITY_NEW_TASK (a plain link in a message;
 * Android's own `URLSpan` opens links that way) would start MainActivity inside that app's task, a second copy of ICR
 * with its own Flutter engine beside the one already running, or beside the one the launcher opens later. Each copy
 * holds the session and refreshes it, and the API refuses the second refresh of a rotated token, signing the member
 * out. Started from here with NEW_TASK, CLEAR_TOP and SINGLE_TOP, the page always reaches the one MainActivity in the
 * app's own task (`onNewIntent`), whatever sits above it there (a sign-in tab, a file picker, which close), or starts
 * that task when the app is not running. A card left in Recents with no screen in it (Back on Home, a force stop) is
 * not reused: the page starts a new task, and MainActivity removes the older card as it starts (`removeStaleTasks`),
 * so Recents keeps one ICR.
 *
 * A page the app itself asked the phone to open comes here too, now that the app is the phone's handler for those
 * pages: a payment the website still takes (Promote and Get Featured, through `openExternal`; every other payment, Get
 * Tickets included, moved into the app's own payment view, `runCheckout`, by 4 Nov 2026). It goes on to the browser by
 * name, as before, never back into the app, which would show the page the member just left.
 */
class LinkActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val data = intent?.data
        val link = intent?.let { IncomingLinksChannel.linkOf(it) }
        if (savedInstanceState == null && data != null && link != null) {
            if (fromThisApp()) {
                IncomingLinksChannel.openInBrowser(this, link)
            } else {
                startActivity(
                    Intent(this, MainActivity::class.java)
                        .setAction(Intent.ACTION_VIEW)
                        .setData(data)
                        .addFlags(
                            Intent.FLAG_ACTIVITY_NEW_TASK or
                                Intent.FLAG_ACTIVITY_CLEAR_TOP or
                                Intent.FLAG_ACTIVITY_SINGLE_TOP,
                        ),
                )
            }
        }
        finish()
    }

    /** The app itself asked the phone to open the page (url_launcher from [MainActivity]). */
    private fun fromThisApp(): Boolean {
        val from = referrer ?: return false
        return from.scheme == "android-app" && from.host == packageName
    }
}
