package com.villagetoone.villagetalk

import android.content.Context
import org.bouncycastle.crypto.agreement.X25519Agreement
import org.bouncycastle.crypto.generators.X25519KeyPairGenerator
import org.bouncycastle.crypto.params.*
import java.security.SecureRandom
import javax.crypto.Cipher
import javax.crypto.spec.GCMParameterSpec
import javax.crypto.spec.SecretKeySpec
import java.security.MessageDigest

/** End-to-end encryption for private messages: X25519 shared secret + AES-GCM.
 *  Relays carry sealed bytes they cannot open. "Everyone nearby" messages stay clear. */
class Crypto(ctx: Context) {
    private val priv: X25519PrivateKeyParameters
    val myPublicKey: ByteArray
    private val peers = HashMap<String, X25519PublicKeyParameters>()
    private val prefs = ctx.getSharedPreferences("vt", Context.MODE_PRIVATE)

    init {
        val saved = prefs.getString("priv", null)
        priv = if (saved != null) X25519PrivateKeyParameters(android.util.Base64.decode(saved, 0), 0)
        else {
            val g = X25519KeyPairGenerator(); g.init(X25519KeyGenerationParameters(SecureRandom()))
            val kp = g.generateKeyPair(); val p = kp.private as X25519PrivateKeyParameters
            prefs.edit().putString("priv", android.util.Base64.encodeToString(p.encoded, 0)).apply(); p
        }
        myPublicKey = priv.generatePublicKey().encoded
    }

    fun remember(name: String, pub: ByteArray) { peers[name] = X25519PublicKeyParameters(pub, 0) }
    fun knows(name: String) = peers.containsKey(name)

    private fun key(pub: X25519PublicKeyParameters): SecretKeySpec {
        val secret = ByteArray(32); X25519Agreement().apply { init(priv) }.calculateAgreement(pub, secret, 0)
        val md = MessageDigest.getInstance("SHA-256"); md.update(secret); md.update("villagetalk".toByteArray())
        return SecretKeySpec(md.digest(), "AES")
    }
    fun seal(text: String, to: String): ByteArray? {
        val pub = peers[to] ?: return null
        val iv = ByteArray(12); SecureRandom().nextBytes(iv)
        val c = Cipher.getInstance("AES/GCM/NoPadding"); c.init(Cipher.ENCRYPT_MODE, key(pub), GCMParameterSpec(128, iv))
        return iv + c.doFinal(text.toByteArray())
    }
    fun open(data: ByteArray, from: String): String? {
        val pub = peers[from] ?: return null
        return try {
            val c = Cipher.getInstance("AES/GCM/NoPadding")
            c.init(Cipher.DECRYPT_MODE, key(pub), GCMParameterSpec(128, data.copyOfRange(0, 12)))
            String(c.doFinal(data.copyOfRange(12, data.size)))
        } catch (e: Exception) { null }
    }
}
