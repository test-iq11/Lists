package com.school.exam_lists

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Bundle
import android.os.CancellationSignal
import android.os.ParcelFileDescriptor
import android.print.PageRange
import android.print.PrintAttributes
import android.print.PrintDocumentAdapter
import android.print.PrintManager
import android.webkit.JavascriptInterface
import android.webkit.WebResourceRequest
import android.webkit.WebView
import android.webkit.WebViewClient
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory
import org.json.JSONObject

internal class StudioViewFactory(
    private val activity: Activity,
    private val messenger: BinaryMessenger
) : PlatformViewFactory(StandardMessageCodec.INSTANCE) {
    override fun create(context: Context, viewId: Int, args: Any?): PlatformView {
        val payload = (args as? Map<*, *>)?.get("payload") as? String ?: "{}"
        return StudioView(activity, context, messenger, viewId, payload)
    }
}

private class StudioView(
    private val activity: Activity,
    context: Context,
    messenger: BinaryMessenger,
    viewId: Int,
    private val payload: String
) : PlatformView {
    private val channel = MethodChannel(messenger, "exam_lists/studio/$viewId")
    private val browser = WebView(context)
    private val editor = "file:///android_asset/flutter_assets/assets/studio/qawaemi-preview.html"
    private var ready = false
    private var disposed = false
    private var printing = false

    init {
        browser.setBackgroundColor(0xfff8f7f3.toInt())
        browser.settings.apply {
            javaScriptEnabled = true
            domStorageEnabled = true
            // Android's packaged assets remain readable with filesystem access off.
            allowFileAccess = false
            allowContentAccess = false
            javaScriptCanOpenWindowsAutomatically = false
            blockNetworkLoads = true
            useWideViewPort = true
            loadWithOverviewMode = true
        }
        browser.webViewClient = object : WebViewClient() {
            override fun shouldOverrideUrlLoading(view: WebView, request: WebResourceRequest): Boolean {
                if (request.url.toString() == editor) return false
                val uri = request.url
                if (request.isForMainFrame && uri.scheme == "https" && uri.host == "github.com" &&
                    uri.path?.startsWith("/test-iq11/Lists/") == true) {
                    try {
                        activity.startActivity(Intent(Intent.ACTION_VIEW, uri))
                    } catch (_: ActivityNotFoundException) {
                        send("message", "تعذّر فتح رابط GitHub")
                    }
                }
                return true
            }

            override fun onPageFinished(view: WebView, url: String) {
                if (url != editor || ready || disposed) return
                ready = true
                view.evaluateJavascript("window.qawaemiPayload = '';", null)
                for (part in payload.chunked(32_000)) {
                    view.evaluateJavascript("window.qawaemiPayload += " + JSONObject.quote(part), null)
                }
                view.evaluateJavascript(
                    "window.qawaemiStart(window.qawaemiPayload); delete window.qawaemiPayload;",
                    null
                )
            }
        }
        browser.addJavascriptInterface(EditorBridge(), "QawaemiApp")
        browser.loadUrl(editor)
    }

    override fun getView(): WebView = browser

    override fun dispose() {
        disposed = true
        browser.removeJavascriptInterface("QawaemiApp")
        browser.stopLoading()
        browser.destroy()
    }

    private fun send(method: String, arguments: Any? = null) {
        browser.post {
            if (ready && !disposed && browser.url == editor) {
                channel.invokeMethod(method, arguments)
            }
        }
    }

    private inner class EditorBridge {
        @JavascriptInterface
        fun save(draft: String) = send("save", draft)

        @JavascriptInterface
        fun openWorkspace() = send("workspace")

        @JavascriptInterface
        fun openSource(url: String) {
            browser.post {
                if (disposed || browser.url != editor) return@post
                val uri = Uri.parse(url)
                if (uri.scheme != "https" || uri.host != "github.com" ||
                    uri.path?.startsWith("/test-iq11/Lists/") != true) return@post
                try {
                    activity.startActivity(Intent(Intent.ACTION_VIEW, uri))
                } catch (_: ActivityNotFoundException) {
                    send("message", "تعذّر فتح رابط GitHub")
                }
            }
        }

        @JavascriptInterface
        fun printPaper(size: String, orientation: String) {
            browser.post {
                if (!ready || disposed || browser.url != editor || printing) return@post
                openPrint(size, orientation)
            }
        }
    }

    private fun openPrint(size: String, orientation: String) {
        val manager = activity.getSystemService(Context.PRINT_SERVICE) as? PrintManager
        if (manager == null) {
            browser.evaluateJavascript("window.qawaemiAfterPrint()", null)
            send("message", "خدمة الطباعة غير متاحة على هذا الجهاز")
            return
        }
        val base = if (size == "A3") PrintAttributes.MediaSize.ISO_A3 else PrintAttributes.MediaSize.ISO_A4
        val media = if (orientation == "landscape") base.asLandscape() else base.asPortrait()
        val attributes = PrintAttributes.Builder()
            .setMediaSize(media)
            .setMinMargins(PrintAttributes.Margins.NO_MARGINS)
            .setColorMode(PrintAttributes.COLOR_MODE_COLOR)
            .build()
        val delegate = browser.createPrintDocumentAdapter("قوائمي")
        val adapter = object : PrintDocumentAdapter() {
            override fun onStart() = delegate.onStart()

            override fun onLayout(
                oldAttributes: PrintAttributes,
                newAttributes: PrintAttributes,
                signal: CancellationSignal,
                callback: LayoutResultCallback,
                extras: Bundle?
            ) = delegate.onLayout(oldAttributes, newAttributes, signal, callback, extras)

            override fun onWrite(
                pages: Array<PageRange>,
                destination: ParcelFileDescriptor,
                signal: CancellationSignal,
                callback: WriteResultCallback
            ) = delegate.onWrite(pages, destination, signal, callback)

            override fun onFinish() {
                delegate.onFinish()
                printing = false
                if (!disposed) browser.evaluateJavascript("window.qawaemiAfterPrint()", null)
            }
        }
        printing = true
        try {
            manager.print("قوائمي", adapter, attributes)
        } catch (error: RuntimeException) {
            printing = false
            browser.evaluateJavascript("window.qawaemiAfterPrint()", null)
            send("message", "تعذّر فتح نافذة الطباعة")
        }
    }
}
