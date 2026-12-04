package com.freiolabs.knowme.watchlink

import android.content.Context
import android.net.Uri
import android.util.Log
import com.google.android.gms.tasks.Tasks
import com.google.android.gms.wearable.DataClient
import com.google.android.gms.wearable.DataMapItem
import com.google.android.gms.wearable.PutDataMapRequest
import com.google.android.gms.wearable.Wearable
import expo.modules.kotlin.exception.Exceptions
import expo.modules.kotlin.modules.Module
import expo.modules.kotlin.modules.ModuleDefinition

/**
 * `WatchLink` as src/features/watch-link/native.ts describes it, over the Wear OS Data Layer.
 * Each side keeps one JSON document as a data item, so the latest one waits for whichever side
 * opens next. This file moves strings. What may be in them is decided in src/features/watch-link.
 * The names below are shared with wear/app/.../link/PhoneLink.kt.
 */
class WatchLinkModule : Module() {
  private val context: Context
    get() = appContext.reactContext ?: throw Exceptions.AppContextLost()

  private val listener = DataClient.OnDataChangedListener { events ->
    events.release()
    sendEvent("onWatchDoc")
  }

  override fun definition() = ModuleDefinition {
    Name("WatchLink")

    Events("onWatchDoc")

    OnStartObserving {
      // A phone with no Wear OS support has no link. The app runs the same without it.
      runCatching { Wearable.getDataClient(context).addListener(listener, WATCH_DOC_URI, DataClient.FILTER_LITERAL) }
    }

    OnStopObserving {
      runCatching { Wearable.getDataClient(context).removeListener(listener) }
    }

    AsyncFunction("getWatchDoc") {
      watchDoc()
    }

    AsyncFunction("publish") { doc: String ->
      val request = PutDataMapRequest.create(PHONE_DOC_PATH).apply { dataMap.putString(KEY, doc) }
        .asPutDataRequest().setUrgent()
      try {
        Tasks.await(Wearable.getDataClient(context).putDataItem(request))
        // Sizes and outcomes only. A document's contents are never logged.
        Log.i(TAG, "published ${doc.length} chars")
      } catch (error: Exception) {
        Log.w(TAG, "publish of ${doc.length} chars failed: ${error.javaClass.simpleName}")
        throw error
      }
    }
  }

  /** The watch's latest document, or null when there is none or no watch to ask. */
  private fun watchDoc(): String? = try {
    val items = Tasks.await(Wearable.getDataClient(context).getDataItems(WATCH_DOC_URI))
    try {
      items.firstNotNullOfOrNull { DataMapItem.fromDataItem(it).dataMap.getString(KEY) }
    } finally {
      items.release()
    }
  } catch (error: Exception) {
    null
  }

  private companion object {
    const val TAG = "KnowMeWatchLink"
    const val KEY = "doc"

    /** Where the phone keeps its document. */
    const val PHONE_DOC_PATH = "/knowme/phone-doc"

    /** Where the watch keeps its document, on whichever node the watch is. */
    val WATCH_DOC_URI: Uri = Uri.parse("wear://*/knowme/watch-doc")
  }
}
