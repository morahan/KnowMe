package spike

import android.app.Activity
import android.os.Bundle
import android.util.Log
import android.widget.ScrollView
import android.widget.TextView
import com.google.android.gms.wearable.CapabilityClient
import com.google.android.gms.wearable.DataClient
import com.google.android.gms.wearable.DataEventBuffer
import com.google.android.gms.wearable.DataMapItem
import com.google.android.gms.wearable.PutDataMapRequest
import com.google.android.gms.wearable.Wearable

class MainActivity : Activity(), DataClient.OnDataChangedListener {
    private val side = BuildConfig.SIDE
    private lateinit var text: TextView

    private fun log(line: String) {
        Log.i("KMSPIKE", "$side $line")
        runOnUiThread { text.append("$line\n") }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        text = TextView(this).apply { textSize = 10f; setPadding(40, 40, 40, 40) }
        setContentView(ScrollView(this).apply { addView(text) })
    }

    override fun onResume() {
        super.onResume()
        val data = Wearable.getDataClient(this)
        data.addListener(this)
        Wearable.getNodeClient(this).connectedNodes
            .addOnSuccessListener { nodes -> log("nodes=${nodes.map { "${it.displayName}/${it.id}/nearby=${it.isNearby}" }}") }
            .addOnFailureListener { log("nodes error $it") }
        val peer = if (side == "wear") "knowme_phone" else "knowme_watch"
        Wearable.getCapabilityClient(this).getCapability(peer, CapabilityClient.FILTER_ALL)
            .addOnSuccessListener { log("capability $peer nodes=${it.nodes.map { n -> n.id }}") }
            .addOnFailureListener { log("capability error $it") }
        data.dataItems.addOnSuccessListener { items ->
            for (item in items) log("existing ${item.uri} ${DataMapItem.fromDataItem(item).dataMap}")
            items.release()
        }.addOnFailureListener { log("getDataItems error $it") }
        val req = PutDataMapRequest.create("/knowme/$side").apply {
            dataMap.putString("from", side)
            dataMap.putLong("t", System.currentTimeMillis())
        }.asPutDataRequest().setUrgent()
        data.putDataItem(req)
            .addOnSuccessListener { log("put ok ${it.uri}") }
            .addOnFailureListener { log("put error $it") }
    }

    override fun onPause() {
        super.onPause()
        Wearable.getDataClient(this).removeListener(this)
    }

    override fun onDataChanged(events: DataEventBuffer) {
        for (e in events) log("changed ${e.dataItem.uri} ${DataMapItem.fromDataItem(e.dataItem).dataMap}")
    }
}
