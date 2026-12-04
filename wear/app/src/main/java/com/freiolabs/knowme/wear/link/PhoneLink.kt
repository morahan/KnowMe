package com.freiolabs.knowme.wear.link

import android.content.Context
import android.net.Uri
import android.util.Log
import com.freiolabs.knowme.wear.core.PhoneDoc
import com.freiolabs.knowme.wear.core.WatchDoc
import com.freiolabs.knowme.wear.core.WatchJson
import com.google.android.gms.wearable.CapabilityClient
import com.google.android.gms.wearable.CapabilityInfo
import com.google.android.gms.wearable.DataClient
import com.google.android.gms.wearable.DataEventBuffer
import com.google.android.gms.wearable.DataMapItem
import com.google.android.gms.wearable.PutDataMapRequest
import com.google.android.gms.wearable.Wearable

/** The watch's end of the link. The app model talks to this, so it can be walked without a phone. */
interface PhoneLink {
    /** Both are called on the main thread. */
    var onPhoneDoc: ((PhoneDoc) -> Unit)?
    var onPhoneApp: ((Boolean) -> Unit)?

    /** The phone's latest document, if it has left one. */
    val latest: PhoneDoc?

    fun start()

    fun publish(doc: WatchDoc)
}

/**
 * The link over the Wear OS Data Layer. Each side keeps one JSON document as a data item, so the
 * latest one waits for whichever side opens next. Nothing here reaches a network of our own.
 * The names below are shared with modules/watch-link/android.
 */
class DataLayerPhoneLink(private val context: Context) : PhoneLink {
    /** Null until `start`, and for good on a watch with no Play services. */
    private var data: DataClient? = null

    // The Data Layer does not announce an item equal to the last one, so a phone app that was deleted
    // and installed again might never hear from this watch. A stamp per launch makes the first send
    // of each launch new.
    private val launch = System.currentTimeMillis()

    override var onPhoneDoc: ((PhoneDoc) -> Unit)? = null
    override var onPhoneApp: ((Boolean) -> Unit)? = null
    override var latest: PhoneDoc? = null
        private set

    /** A document that could not be sent yet. */
    private var waiting: WatchDoc? = null

    private val dataListener = DataClient.OnDataChangedListener { events: DataEventBuffer ->
        events.release()
        readPhoneDoc()
    }
    private val capabilityListener = CapabilityClient.OnCapabilityChangedListener { info: CapabilityInfo ->
        phoneApp(info.nodes.isNotEmpty())
    }

    override fun start() {
        // A watch with no Play services has no link. The app is whole without it.
        runCatching {
            val capabilities = Wearable.getCapabilityClient(context)
            val client = Wearable.getDataClient(context)
            client.addListener(dataListener, PHONE_DOC_URI, DataClient.FILTER_LITERAL)
            capabilities.addListener(capabilityListener, PHONE_CAPABILITY)
            capabilities.getCapability(PHONE_CAPABILITY, CapabilityClient.FILTER_ALL)
                .addOnSuccessListener { phoneApp(it.nodes.isNotEmpty()) }
            data = client
            readPhoneDoc()
        }.onFailure { Log.w(TAG, "no link: ${it.javaClass.simpleName}") }
    }

    private fun phoneApp(installed: Boolean) {
        onPhoneApp?.invoke(installed)
        waiting?.let(::publish)
    }

    private fun readPhoneDoc() {
        data?.getDataItems(PHONE_DOC_URI)?.addOnSuccessListener { items ->
            val doc = try {
                items.firstNotNullOfOrNull { decode(DataMapItem.fromDataItem(it).dataMap.getString(KEY)) }
            } finally {
                items.release()
            }
            latest = doc
            waiting?.let(::publish)
            if (doc != null) onPhoneDoc?.invoke(doc)
        }
    }

    override fun publish(doc: WatchDoc) {
        waiting = doc
        val data = data ?: return
        val text = WatchJson.encodeToString(WatchDoc.serializer(), doc)
        val request = PutDataMapRequest.create(WATCH_DOC_PATH).apply {
            dataMap.putString(KEY, text)
            dataMap.putLong("launch", launch)
        }.asPutDataRequest().setUrgent()
        runCatching {
            data.putDataItem(request)
                .addOnSuccessListener {
                    if (waiting == doc) waiting = null
                    // Sizes and outcomes only. A document's contents are never logged.
                    Log.i(TAG, "published ${text.length} chars")
                }
                // Kept in `waiting`; the next event from the phone tries again.
                .addOnFailureListener { Log.w(TAG, "publish of ${text.length} chars failed: ${it.javaClass.simpleName}") }
        }
    }

    private fun decode(text: String?): PhoneDoc? =
        text?.let { runCatching { WatchJson.decodeFromString(PhoneDoc.serializer(), it) }.getOrNull() }?.takeIf { it.v == 1 }

    companion object {
        private const val TAG = "KnowMeWatchLink"
        private const val KEY = "doc"

        /** Where the watch keeps its document. */
        const val WATCH_DOC_PATH = "/knowme/watch-doc"

        /** Where the phone keeps its document, on whichever node the phone is. */
        val PHONE_DOC_URI: Uri = Uri.parse("wear://*/knowme/phone-doc")

        /** The phone app declares this, so the watch can tell it is installed. */
        const val PHONE_CAPABILITY = "knowme_phone"
    }
}
