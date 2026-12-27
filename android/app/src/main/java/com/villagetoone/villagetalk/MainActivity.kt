package com.villagetoone.villagetalk

import android.Manifest
import android.content.Context
import android.content.Intent
import android.media.MediaPlayer
import android.media.MediaRecorder
import android.net.Uri
import android.os.Build
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import java.io.File

// Premium palette, matched to the iPhone app
val Ink = Color(0xFF0A0E14); val Surface = Color(0xFF14181F); val Elevated = Color(0xFF1C2230)
val TextC = Color(0xFFECF1F9); val Dim = Color(0xFF8A93A3); val Accent = Color(0xFF6B94FA); val Online = Color(0xFF5CD08F)
val Hair = Color(0x12FFFFFF)

class MainActivity : ComponentActivity() {
    private lateinit var mesh: Mesh
    private var player: MediaPlayer? = null
    private var recorder: MediaRecorder? = null
    private lateinit var clip: File

    private val perms = registerForActivityResult(ActivityResultContracts.RequestMultiplePermissions()) { mesh.start() }

    override fun onCreate(s: Bundle?) {
        super.onCreate(s)
        clip = File(cacheDir, "clip.m4a")
        val prefs = getSharedPreferences("vt", Context.MODE_PRIVATE)
        setContent {
            var name by remember { mutableStateOf(prefs.getString("name", "") ?: "") }
            if (name.isBlank()) Onboard { name = it; prefs.edit().putString("name", it).apply(); begin(it) }
            else { LaunchedEffect(Unit) { begin(name) }; HomeUI(mesh) }
        }
    }
    private fun begin(name: String) {
        if (!::mesh.isInitialized) {
            mesh = Mesh(this, name, Crypto(this))
            mesh.onPtt = { playBytes(it) }
        }
        val need = mutableListOf(Manifest.permission.RECORD_AUDIO)
        if (Build.VERSION.SDK_INT >= 31) need += listOf(Manifest.permission.BLUETOOTH_ADVERTISE, Manifest.permission.BLUETOOTH_CONNECT, Manifest.permission.BLUETOOTH_SCAN)
        if (Build.VERSION.SDK_INT >= 32) need += Manifest.permission.NEARBY_WIFI_DEVICES
        need += listOf(Manifest.permission.ACCESS_FINE_LOCATION, Manifest.permission.ACCESS_COARSE_LOCATION)
        perms.launch(need.toTypedArray())
    }
    fun startRec() { try {
        recorder = (if (Build.VERSION.SDK_INT >= 31) MediaRecorder(this) else MediaRecorder()).apply {
            setAudioSource(MediaRecorder.AudioSource.MIC); setOutputFormat(MediaRecorder.OutputFormat.MPEG_4)
            setAudioEncoder(MediaRecorder.AudioEncoder.AAC); setAudioEncodingBitRate(24000); setAudioSamplingRate(16000)
            setOutputFile(clip.absolutePath); prepare(); start() }
    } catch (e: Exception) {} }
    fun stopRec(): ByteArray? { return try { recorder?.stop(); recorder?.release(); recorder = null
        if (clip.length() > 1500) clip.readBytes() else null } catch (e: Exception) { null } }
    fun playBytes(b: ByteArray) { try { val f = File(cacheDir, "play.m4a"); f.writeBytes(b)
        player?.release(); player = MediaPlayer().apply { setDataSource(f.absolutePath); prepare(); start() } } catch (e: Exception) {} }
    fun dial(num: String) { startActivity(Intent(Intent.ACTION_DIAL, Uri.parse("tel:$num"))) }
}

@Composable fun bg() = Modifier.background(Brush.verticalGradient(listOf(Ink, Color(0xFF0C1220), Ink)))

@Composable fun Onboard(done: (String) -> Unit) {
    var t by remember { mutableStateOf("") }
    Column(Modifier.fillMaxSize().then(bg()).padding(28.dp), horizontalAlignment = Alignment.CenterHorizontally) {
        Spacer(Modifier.weight(1f))
        Icon(Icons.Filled.Podcasts, null, tint = Accent, modifier = Modifier.size(72.dp))
        Spacer(Modifier.height(18.dp))
        Text("Village Talk", color = TextC, fontSize = 36.sp, fontWeight = FontWeight.SemiBold)
        Spacer(Modifier.height(8.dp))
        Text("Talk and message the people around you —\nno internet, no SIM, nothing to pay.",
            color = Dim, textAlign = TextAlign.Center, fontSize = 15.sp, lineHeight = 21.sp)
        Spacer(Modifier.height(28.dp))
        OutlinedTextField(t, { t = it }, singleLine = true,
            placeholder = { Text("Your name", color = Dim) },
            colors = OutlinedTextFieldDefaults.colors(focusedTextColor = TextC, unfocusedTextColor = TextC,
                focusedContainerColor = Surface, unfocusedContainerColor = Surface,
                focusedBorderColor = Accent, unfocusedBorderColor = Hair),
            shape = RoundedCornerShape(26.dp), modifier = Modifier.fillMaxWidth())
        Spacer(Modifier.height(14.dp))
        Button({ if (t.isNotBlank()) done(t.trim()) }, enabled = t.isNotBlank(),
            colors = ButtonDefaults.buttonColors(containerColor = Accent, disabledContainerColor = Elevated),
            shape = RoundedCornerShape(26.dp), modifier = Modifier.fillMaxWidth().height(54.dp)) {
            Text("Enter", fontSize = 17.sp, fontWeight = FontWeight.SemiBold) }
        Spacer(Modifier.weight(1f))
        Row(verticalAlignment = Alignment.CenterVertically) {
            Icon(Icons.Filled.Lock, null, tint = Dim, modifier = Modifier.size(14.dp)); Spacer(Modifier.width(6.dp))
            Text("End-to-end encrypted", color = Dim, fontSize = 12.sp) }
    }
}

@Composable fun HomeUI(mesh: Mesh) {
    val act = androidx.compose.ui.platform.LocalContext.current as MainActivity
    var tab by remember { mutableStateOf(0) }
    Scaffold(containerColor = Ink, bottomBar = { Nav(tab) { tab = it } }) { pad ->
        Box(Modifier.padding(pad).fillMaxSize().then(bg())) {
            when (tab) {
                0 -> Chat(mesh, act); 1 -> Walkie(mesh, act); 2 -> Phone(act); else -> Nearby(mesh)
            }
        }
    }
}

@Composable fun Nav(tab: Int, pick: (Int) -> Unit) {
    val items = listOf(Icons.Filled.Forum to "Chat", Icons.Filled.SettingsInputAntenna to "Talk",
        Icons.Filled.Call to "Call", Icons.Filled.Groups to "Nearby")
    NavigationBar(containerColor = Surface) {
        items.forEachIndexed { i, (ic, label) ->
            NavigationBarItem(selected = tab == i, onClick = { pick(i) },
                icon = { Icon(ic, null) }, label = { Text(label, fontSize = 10.sp) },
                colors = NavigationBarItemDefaults.colors(selectedIconColor = Accent, selectedTextColor = Accent,
                    unselectedIconColor = Dim, unselectedTextColor = Dim, indicatorColor = Elevated))
        }
    }
}

@Composable fun Header(title: String, sub: String, on: Boolean) {
    Column(Modifier.padding(start = 18.dp, top = 14.dp, bottom = 10.dp)) {
        Text(title, color = TextC, fontSize = 22.sp, fontWeight = FontWeight.SemiBold)
        Row(verticalAlignment = Alignment.CenterVertically) {
            Box(Modifier.size(8.dp).background(if (on) Online else Dim, CircleShape)); Spacer(Modifier.width(6.dp))
            Text(sub, color = Dim, fontSize = 12.sp) }
    }
}

@Composable fun Chat(mesh: Mesh, act: MainActivity) {
    var t by remember { mutableStateOf("") }
    Column(Modifier.fillMaxSize()) {
        Header("Village Talk", if (mesh.peers.isEmpty()) "No one nearby yet" else "${mesh.peers.size} nearby", mesh.peers.isNotEmpty())
        LazyColumn(Modifier.weight(1f).fillMaxWidth().padding(horizontal = 14.dp), reverseLayout = false) {
            items(mesh.messages) { m -> Bubble(m, m.from == mesh.myName, act) }
        }
        Row(Modifier.padding(12.dp), verticalAlignment = Alignment.CenterVertically) {
            OutlinedTextField(t, { t = it }, placeholder = { Text("Message", color = Dim) }, singleLine = true,
                colors = OutlinedTextFieldDefaults.colors(focusedTextColor = TextC, unfocusedTextColor = TextC,
                    focusedContainerColor = Surface, unfocusedContainerColor = Surface, focusedBorderColor = Accent, unfocusedBorderColor = Hair),
                shape = RoundedCornerShape(24.dp), modifier = Modifier.weight(1f))
            Spacer(Modifier.width(8.dp))
            if (t.isBlank()) {
                var rec by remember { mutableStateOf(false) }
                Box(Modifier.size(48.dp).background(if (rec) Color.Red else Accent, CircleShape)
                    .pointerInput(Unit) { detectTapGestures(onPress = { rec = true; act.startRec(); tryAwaitRelease(); rec = false; act.stopRec()?.let { mesh.send(kind = "voice", audio = it) } }) },
                    contentAlignment = Alignment.Center) { Icon(Icons.Filled.Mic, null, tint = Color.White) }
            } else {
                Box(Modifier.size(48.dp).background(Accent, CircleShape).clickable { mesh.send(text = t); t = "" },
                    contentAlignment = Alignment.Center) { Icon(Icons.Filled.ArrowUpward, null, tint = Color.White) }
            }
        }
    }
}

@Composable fun Bubble(m: Msg, mine: Boolean, act: MainActivity) {
    Row(Modifier.fillMaxWidth().padding(vertical = 4.dp), horizontalArrangement = if (mine) Arrangement.End else Arrangement.Start) {
        Column(Modifier.widthIn(max = 280.dp)
            .background(if (mine) Accent else Elevated, RoundedCornerShape(18.dp)).padding(horizontal = 14.dp, vertical = 9.dp)) {
            if (!mine) Text(m.from, color = if (mine) Color.White else Accent, fontSize = 12.sp, fontWeight = FontWeight.SemiBold)
            when (m.kind) {
                "voice" -> Row(Modifier.clickable { m.audio?.let { act.playBytes(it) } }, verticalAlignment = Alignment.CenterVertically) {
                    Icon(Icons.Filled.GraphicEq, null, tint = if (mine) Color.White else TextC, modifier = Modifier.size(18.dp))
                    Spacer(Modifier.width(6.dp)); Text("Voice note", color = if (mine) Color.White else TextC) }
                "location" -> Row(Modifier.clickable { act.dial("") /*noop*/ }, verticalAlignment = Alignment.CenterVertically) {
                    Icon(Icons.Filled.LocationOn, null, tint = if (mine) Color.White else TextC, modifier = Modifier.size(18.dp))
                    Spacer(Modifier.width(6.dp)); Text(String.format("%.4f, %.4f", m.lat ?: 0.0, m.lon ?: 0.0), color = if (mine) Color.White else TextC) }
                else -> Text(m.text, color = if (mine) Color.White else TextC, fontSize = 16.sp)
            }
        }
    }
}

@Composable fun Walkie(mesh: Mesh, act: MainActivity) {
    var rec by remember { mutableStateOf(false) }
    Column(Modifier.fillMaxSize(), horizontalAlignment = Alignment.CenterHorizontally) {
        Header("Walkie-talkie", if (mesh.peers.isEmpty()) "Waiting for someone nearby" else "Live with ${mesh.peers.size}", mesh.peers.isNotEmpty())
        Spacer(Modifier.weight(1f))
        Box(Modifier.size(190.dp).background(if (rec) Color(0xFFE2567B) else Accent, CircleShape)
            .pointerInput(Unit) { detectTapGestures(onPress = { rec = true; act.startRec(); tryAwaitRelease(); rec = false; act.stopRec()?.let { mesh.send(kind = "ptt", audio = it) } }) },
            contentAlignment = Alignment.Center) {
            Column(horizontalAlignment = Alignment.CenterHorizontally) {
                Icon(Icons.Filled.Mic, null, tint = Color.White, modifier = Modifier.size(52.dp))
                Text(if (rec) "Release to send" else "Hold to talk", color = Color.White, fontWeight = FontWeight.SemiBold) }
        }
        Spacer(Modifier.weight(1f))
        mesh.lastPtt.value?.let { Text("Last heard from ${it.from}", color = Dim, fontSize = 13.sp) }
        Spacer(Modifier.height(40.dp))
    }
}

@Composable fun Phone(act: MainActivity) {
    var n by remember { mutableStateOf("") }
    val keys = listOf("1","2","3","4","5","6","7","8","9","+","0","⌫")
    Column(Modifier.fillMaxSize(), horizontalAlignment = Alignment.CenterHorizontally) {
        Header("Call a number", "On your own phone plan", false)
        Spacer(Modifier.weight(0.5f))
        Text(if (n.isEmpty()) " " else n, color = TextC, fontSize = 32.sp, fontWeight = FontWeight.SemiBold)
        Text("Free if your plan includes the call", color = Dim, fontSize = 12.sp)
        Spacer(Modifier.height(18.dp))
        Column(horizontalAlignment = Alignment.CenterHorizontally) {
            keys.chunked(3).forEach { row ->
                Row {
                    row.forEach { k ->
                        Box(Modifier.padding(10.dp).size(70.dp).background(Surface, CircleShape)
                            .clickable { if (k == "⌫") { if (n.isNotEmpty()) n = n.dropLast(1) } else n += k },
                            contentAlignment = Alignment.Center) { Text(k, color = TextC, fontSize = 26.sp) }
                    }
                }
            }
        }
        Spacer(Modifier.height(18.dp))
        Box(Modifier.size(70.dp).background(Online, CircleShape)
            .clickable(enabled = n.filter { it.isDigit() }.length >= 3) { act.dial(n.filter { "+0123456789".contains(it) }) },
            contentAlignment = Alignment.Center) { Icon(Icons.Filled.Call, null, tint = Color.White) }
        Spacer(Modifier.weight(1f))
    }
}

@Composable fun Nearby(mesh: Mesh) {
    Column(Modifier.fillMaxSize().padding(horizontal = 16.dp)) {
        Header("Nearby", "${mesh.peers.size} connected", mesh.peers.isNotEmpty())
        Column(Modifier.fillMaxWidth().background(Surface, RoundedCornerShape(20.dp)).border(1.dp, Hair, RoundedCornerShape(20.dp)).padding(18.dp)) {
            Text("Connected now", color = TextC, fontSize = 16.sp, fontWeight = FontWeight.SemiBold)
            Spacer(Modifier.height(10.dp))
            if (mesh.peers.isEmpty()) Text("No one yet. Ask a friend to open Village Talk close to you.", color = Dim, fontSize = 14.sp)
            else mesh.peers.forEach { Row(Modifier.padding(vertical = 4.dp), verticalAlignment = Alignment.CenterVertically) {
                Box(Modifier.size(8.dp).background(Online, CircleShape)); Spacer(Modifier.width(8.dp)); Text(it, color = TextC) } }
        }
        Spacer(Modifier.height(14.dp))
        Column(Modifier.fillMaxWidth().background(Surface, RoundedCornerShape(20.dp)).border(1.dp, Hair, RoundedCornerShape(20.dp)).padding(18.dp)) {
            Text("How it reaches far", color = Accent, fontSize = 15.sp, fontWeight = FontWeight.SemiBold)
            Spacer(Modifier.height(6.dp))
            Text("Phones talk directly over Bluetooth and Wi-Fi. Each phone quietly passes messages on, so the more people nearby have Village Talk, the farther a message travels.",
                color = Dim, fontSize = 14.sp, lineHeight = 20.sp)
        }
    }
}
