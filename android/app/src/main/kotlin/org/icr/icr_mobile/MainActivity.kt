package org.icr.icr_mobile

import android.app.ActivityManager
import android.content.ComponentName
import android.content.Intent
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * What the app needs from the phone and Flutter cannot do alone:
 *
 *  - `org.icr.icr_mobile/pdf`: draws a PDF's pages with Android's own PdfRenderer (see [PdfViewerChannel]),
 *    so a document can be read in the app.
 *  - `org.icr.icr_mobile/links`: a page of the ICR website opened from outside the app, which [LinkActivity] brings
 *    here from the App Links in AndroidManifest.xml, handed to Dart once (see [IncomingLinksChannel]); and the
 *    phone's browser by name for a page the app does not open.
 *  - One ICR in Recents: an older card with no screen in it is removed as this activity starts
 *    ([removeStaleTasks]).
 *
 * Flutter's own deep linking stays off (`flutter_deeplinking_enabled` in the manifest, and [shouldHandleDeeplinking]):
 * it would push a link's path as a named route, and the app has none.
 *
 * The window is never marked FLAG_SECURE: screenshots and screen recording are allowed everywhere (owner, 5 Nov
 * 2026, taking off the library's screenshot lock of 28 Oct).
 */
class MainActivity : FlutterActivity() {
    private var pdf: PdfViewerChannel? = null
    private val links = IncomingLinksChannel(this)

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        removeStaleTasks()
        links.onCreate(intent, restored = savedInstanceState != null)
    }

    /**
     * Keeps one ICR in Recents (the emulator check of 18 Dec 2026). Back on Home finishes this activity, and a force
     * stop or an app update ends it, but the card stays in Recents with no screen in it, and only a tap on that card
     * puts one there again. A link ([LinkActivity]) starts a new task beside it, and so does the launcher icon beside a
     * card a link started: `taskAffinity=""` gives Android nothing to match the two on, and their first intents
     * differ. A tap on the older card then starts a second copy of the app, with its own Flutter engine. Each copy
     * refreshes the session, and the API refuses the second refresh of a rotated token, which signs the member out.
     *
     * So as this activity starts, every other task of it that holds no running screen is removed. Never a task that
     * still holds one (the one the member may be looking at, or one waiting in the background), never the task this
     * activity is in, and never a task another activity started (the sign-in return's CallbackActivity, a
     * [LinkActivity] on its way). The page this activity was opened with is its own intent, so it is never lost.
     */
    private fun removeStaleTasks() {
        val manager = getSystemService(ActivityManager::class.java) ?: return
        val self = ComponentName(this, MainActivity::class.java)
        val tasks =
            try {
                manager.appTasks
            } catch (e: Exception) {
                return
            }
        for (task in tasks) {
            try {
                val info = task.taskInfo
                if (baseOf(info) != self || idOf(info) == taskId || isRunning(info)) continue
                task.finishAndRemoveTask()
            } catch (e: Exception) {
                // The task went away meanwhile (IllegalArgumentException), or could not be read: it is left as it is.
            }
        }
    }

    /**
     * The activity [info]'s task was started for. Before Android 10 `baseIntent` is RecentTaskInfo's own field, while
     * today's SDK declares it on TaskInfo, which came with Android 10. So there it is read by name, which holds
     * whichever class a compiler or Android's API check takes the field from.
     */
    private fun baseOf(info: ActivityManager.RecentTaskInfo): ComponentName? =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            info.baseIntent?.component
        } else {
            (info.javaClass.getField("baseIntent").get(info) as? Intent)?.component
        }

    /** The task's id, valid whether or not it is running. */
    @Suppress("DEPRECATION")
    private fun idOf(info: ActivityManager.RecentTaskInfo): Int =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) info.taskId else info.persistentId

    /**
     * Whether [info]'s task still holds a screen that is not finishing (one Android keeps for the member to come back
     * to counts, even after its process ended). Before Android 10, `id` is -1 when it holds none.
     */
    @Suppress("DEPRECATION")
    private fun isRunning(info: ActivityManager.RecentTaskInfo): Boolean =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) info.isRunning else info.id != -1

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger

        pdf = PdfViewerChannel(this, cacheDir).also {
            MethodChannel(messenger, "org.icr.icr_mobile/pdf").setMethodCallHandler(it)
        }
        links.attach(messenger)
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        links.detach()
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        links.onNewIntent(intent)
    }

    override fun shouldHandleDeeplinking(): Boolean = false

    override fun onDestroy() {
        pdf?.closeAll()
        super.onDestroy()
    }
}
