package com.villagetoone.villagetalk

import android.content.Context
import androidx.compose.runtime.mutableStateListOf
import androidx.compose.runtime.mutableStateOf
import com.google.android.gms.nearby.Nearby
import com.google.android.gms.nearby.connection.*
import org.json.JSONObject
import java.util.UUID

data class Msg(val id: String, val from: String, val to: String?, val kind: String,
               val text: String, val audio: ByteArray?, val lat: Double?, val lon: Double?, val time: Long)

/** Phone-to-phone mesh over Google Nearby Connections (Bluetooth + Wi-Fi, no internet).
 *  Each phone relays unseen messages so they hop across a group. Private messages are E2E sealed. */
class Mesh(private val ctx: Context, val myName: String, private val crypto: Crypto) {
    private val SERVICE = "com.villagetoone.villagetalk"
    private val client = Nearby.getConnectionsClient(ctx)
    val messages = mutableStateListOf<Msg>()
    val peers = mutableStateListOf<String>()
    val lastPtt = mutableStateOf<Msg?>(null)
    private val endpoints = HashMap<String, String>()   // endpointId -> name
    private val seen = HashSet<String>()
    var onPtt: (ByteArray) -> Unit = {}

    fun start() {
        val opt = AdvertisingOptions.Builder().setStrategy(Strategy.P2P_CLUSTER).build()
        client.startAdvertising(myName, SERVICE, connLifecycle, opt)
        client.startDiscovery(SERVICE, discovery, DiscoveryOptions.Builder().setStrategy(Strategy.P2P_CLUSTER).build())
    }
    fun stop() { client.stopAdvertising(); client.stopDiscovery(); client.stopAllEndpoints() }

    fun send(text: String? = null, to: String? = null, kind: String = "text",
             audio: ByteArray? = null, lat: Double? = null, lon: Double? = null) {
        val o = JSONObject().put("id", UUID.randomUUID().toString()).put("from", myName)
            .put("kind", kind).put("ttl", 8).put("time", System.currentTimeMillis())
        if (to != null) o.put("to", to)
        if (text != null) {
            val sealed = if (to != null) crypto.seal(text, to) else null
            if (sealed != null) o.put("enc", b64(sealed)) else o.put("text", text)
        }
        if (audio != null) o.put("audio", b64(audio))
        if (lat != null && lon != null) { o.put("lat", lat); o.put("lon", lon) }
        seen.add(o.getString("id"))
        if (kind != "ptt") addLocal(o)
        blast(o, null)
    }

    private fun hello(endpointId: String) {
        val o = JSONObject().put("kind", "hello").put("from", myName).put("pub", b64(crypto.myPublicKey))
        client.sendPayload(endpointId, Payload.fromBytes(o.toString().toByteArray()))
    }
    private fun blast(o: JSONObject, except: String?) {
        if (o.optInt("ttl", 0) <= 0) return
        val bytes = Payload.fromBytes(o.toString().toByteArray())
        endpoints.keys.filter { it != except }.forEach { client.sendPayload(it, bytes) }
    }
    private fun addLocal(o: JSONObject) {
        val enc = o.optString("enc", "")
        val text = if (enc.isNotEmpty()) (crypto.open(unb64(enc), o.getString("from")) ?: "\uD83D\uDD12 Encrypted")
                   else o.optString("text", "")
        messages.add(Msg(o.getString("id"), o.getString("from"), o.optString("to", null), o.getString("kind"),
            text, o.optString("audio","").ifEmpty{null}?.let{unb64(it)},
            if (o.has("lat")) o.getDouble("lat") else null, if (o.has("lon")) o.getDouble("lon") else null,
            o.optLong("time", System.currentTimeMillis())))
        if (messages.size > 800) messages.removeAt(0)
    }
    private fun refresh() { peers.clear(); peers.addAll(endpoints.values) }
    private fun b64(b: ByteArray) = android.util.Base64.encodeToString(b, android.util.Base64.NO_WRAP)
    private fun unb64(s: String) = android.util.Base64.decode(s, android.util.Base64.NO_WRAP)

    private val discovery = object : EndpointDiscoveryCallback() {
        override fun onEndpointFound(id: String, info: DiscoveredEndpointInfo) {
            client.requestConnection(myName, id, connLifecycle)
        }
        override fun onEndpointLost(id: String) { endpoints.remove(id); refresh() }
    }
    private val connLifecycle = object : ConnectionLifecycleCallback() {
        override fun onConnectionInitiated(id: String, info: ConnectionInfo) {
            endpoints[id] = info.endpointName
            client.acceptConnection(id, payloadCb)   // auto-accept nearby peers
        }
        override fun onConnectionResult(id: String, res: ConnectionResolution) {
            if (res.status.isSuccess) { refresh(); hello(id) } else endpoints.remove(id)
        }
        override fun onDisconnected(id: String) { endpoints.remove(id); refresh() }
    }
    private val payloadCb = object : PayloadCallback() {
        override fun onPayloadReceived(id: String, payload: Payload) {
            val bytes = payload.asBytes() ?: return
            val o = JSONObject(String(bytes))
            if (o.getString("kind") == "hello") { crypto.remember(o.getString("from"), unb64(o.getString("pub"))); return }
            val mid = o.getString("id")
            if (seen.contains(mid)) return
            seen.add(mid)
            val to = o.optString("to", null)
            val forMe = to == null || to == myName
            if (forMe) {
                if (o.getString("kind") == "ptt") { o.optString("audio","").ifEmpty{null}?.let{ onPtt(unb64(it)) } }
                else addLocal(o)
            }
            if (to != myName) { o.put("ttl", o.getInt("ttl") - 1); blast(o, id) }
        }
        override fun onPayloadTransferUpdate(id: String, u: PayloadTransferUpdate) {}
    }
}
