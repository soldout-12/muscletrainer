package com.hiroshi.muscletrainer

import android.content.Context
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.system.Os
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMethodCodec
import java.io.File
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

internal object AiVault {
    private const val CHANNEL = "com.hiroshi.muscletrainer/aiVault"
    private const val ALIAS = "muscletrainer.ai.v1"
    private const val PROVIDER = "AndroidKeyStore"
    private const val TRANSFORM = "AES/GCM/NoPadding"
    private const val MAX_BYTES = 1024 * 1024
    private const val IV_BYTES = 12
    private const val TAG_BYTES = 16

    fun register(context: Context, messenger: BinaryMessenger) {
        // Keep Keystore operations and disk sync off the platform UI thread.
        MethodChannel(
            messenger, CHANNEL, StandardMethodCodec.INSTANCE, messenger.makeBackgroundTaskQueue()
        ).setMethodCallHandler { call, result ->
            try {
                val file = File(context.noBackupFilesDir, "ai.v1")
                val tmp = File(context.noBackupFilesDir, "ai.v1.tmp")
                synchronized(this) {
                    when (call.method) {
                        "read" -> result.success(read(file))
                        "write" -> {
                            write(file, tmp, call.arguments as String)
                            result.success(null)
                        }
                        "clear" -> {
                            check(tmp.delete() || !tmp.exists())
                            check(file.delete() || !file.exists())
                            store().run {
                                if (containsAlias(ALIAS)) deleteEntry(ALIAS)
                            }
                            result.success(null)
                        }
                        else -> result.notImplemented()
                    }
                }
            } catch (_: Exception) {
                result.error("VAULT_ERROR", "Secure storage unavailable", null)
            }
        }
    }

    private fun store() = KeyStore.getInstance(PROVIDER).apply { load(null) }

    private fun createKey(): SecretKey {
        val spec = KeyGenParameterSpec.Builder(
            ALIAS, KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT
        ).setKeySize(256)
            .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
            .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
            .build()
        return KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, PROVIDER).run {
            init(spec)
            generateKey()
        }
    }

    private fun write(file: File, tmp: File, value: String) {
        val bytes = value.toByteArray(Charsets.UTF_8)
        try {
            require(bytes.size in 1..MAX_BYTES)
            val key = store().getKey(ALIAS, null) as? SecretKey ?: createKey()
            val cipher = Cipher.getInstance(TRANSFORM)
            cipher.init(Cipher.ENCRYPT_MODE, key)
            val iv = cipher.iv
            check(iv.size == IV_BYTES)
            val sealed = cipher.doFinal(bytes)
            tmp.outputStream().use {
                it.write(iv)
                it.write(sealed)
                it.fd.sync()
            }
            // Atomically replace the previous ciphertext only after the full write.
            Os.rename(tmp.path, file.path)
        } finally {
            bytes.fill(0)
            tmp.delete()
        }
    }

    private fun read(file: File): String? {
        if (!file.exists()) return null
        val overhead = IV_BYTES + TAG_BYTES
        check(file.length() in (overhead + 1L)..(overhead + MAX_BYTES.toLong()))
        val data = file.readBytes()
        val key = store().getKey(ALIAS, null) as SecretKey
        val cipher = Cipher.getInstance(TRANSFORM)
        cipher.init(Cipher.DECRYPT_MODE, key, GCMParameterSpec(TAG_BYTES * 8, data, 0, IV_BYTES))
        val bytes = cipher.doFinal(data, IV_BYTES, data.size - IV_BYTES)
        return try {
            String(bytes, Charsets.UTF_8)
        } finally {
            bytes.fill(0)
        }
    }
}
