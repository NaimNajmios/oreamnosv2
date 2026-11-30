package com.najmi.oreamnos

import android.app.ActivityManager
import android.content.Context
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.StatFs
import android.util.Log
import com.google.ai.edge.litertlm.Backend
import com.google.ai.edge.litertlm.Content
import com.google.ai.edge.litertlm.Contents
import com.google.ai.edge.litertlm.ConversationConfig
import com.google.ai.edge.litertlm.Engine
import com.google.ai.edge.litertlm.EngineConfig
import com.google.ai.edge.litertlm.SamplerConfig
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicBoolean

/**
 * On-device multimodal extraction with LiteRT-LM (Gemma E2B).
 *
 * Runs off the Flutter UI thread. Only an image path and the prompt cross the
 * channel; image bytes never leave the device. Inference sessions are reused
 * while the model path is unchanged and released on [shutdown].
 */
class GemmaVisionRunner(private val context: Context) {
    private val tag = "GemmaVision"
    private val mainHandler = Handler(Looper.getMainLooper())
    private val executor = Executors.newSingleThreadExecutor { runnable ->
        Thread(runnable, "oreamnos-gemma-vision").apply { isDaemon = true }
    }
    private val cancellations = ConcurrentHashMap<String, AtomicBoolean>()

    @Volatile
    private var engine: Engine? = null

    @Volatile
    private var activeModelPath: String? = null

    fun attach(channel: MethodChannel) {
        channel.setMethodCallHandler { call, result -> onMethodCall(call, result) }
    }

    fun shutdown() {
        cancellations.values.forEach { it.set(true) }
        cancellations.clear()
        executor.shutdownNow()
        releaseEngine()
    }

    private fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "info" -> result.success(deviceInfo())
            "extract" -> {
                val imagePath = call.argument<String>("imagePath")
                val modelPath = call.argument<String>("modelPath")
                val prompt = call.argument<String>("prompt")
                val requestId = call.argument<String>("requestId")
                if (imagePath == null || modelPath == null || prompt == null || requestId == null) {
                    result.error("BAD_ARGS", "Missing image, model, prompt or request id.", null)
                    return
                }
                val cancelled = AtomicBoolean(false)
                cancellations[requestId] = cancelled
                executor.execute {
                    val started = System.currentTimeMillis()
                    try {
                        if (cancelled.get()) throw RunnerFailure("CANCELLED", "Scan cancelled.")
                        val text = runInference(imagePath, modelPath, prompt, cancelled)
                        mainHandler.post {
                            result.success(
                                mapOf<String, Any>(
                                    "text" to text,
                                    "engine" to "litertlm-gemma-e2b",
                                    "elapsedMs" to (System.currentTimeMillis() - started),
                                ),
                            )
                        }
                    } catch (e: RunnerFailure) {
                        mainHandler.post { result.error(e.code, e.message, null) }
                    } catch (t: Throwable) {
                        Log.e(tag, "On-device vision failed", t)
                        mainHandler.post {
                            result.error("INFERENCE_FAILED", "On-device vision failed.", null)
                        }
                    } finally {
                        cancellations.remove(requestId)
                    }
                }
            }
            "cancel" -> {
                val requestId = call.argument<String>("requestId")
                if (requestId != null) cancellations[requestId]?.set(true)
                result.success(null)
            }
            "release" -> {
                executor.execute {
                    releaseEngine()
                    mainHandler.post { result.success(null) }
                }
            }
            else -> result.notImplemented()
        }
    }

    private fun deviceInfo(): Map<String, Any> {
        val isArm64 = Build.SUPPORTED_ABIS.any { it.contains("arm64") }
        val memory = context.getSystemService(Context.ACTIVITY_SERVICE) as? ActivityManager
        val memInfo = ActivityManager.MemoryInfo()
        memory?.getMemoryInfo(memInfo)
        val totalMemoryGb = memInfo.totalMem / (1024L * 1024L * 1024L)
        val freeStorageBytes = try {
            StatFs(context.filesDir.path).availableBytes
        } catch (_: Throwable) {
            0L
        }
        val info = HashMap<String, Any>()
        info["isAndroid"] = true
        info["isArm64"] = isArm64
        info["supported"] = isArm64
        info["totalMemoryGb"] = totalMemoryGb
        info["freeStorageBytes"] = freeStorageBytes
        if (!isArm64) {
            info["reason"] = "On-device AI vision requires a 64-bit ARM device."
        }
        return info
    }

    private fun runInference(
        imagePath: String,
        modelPath: String,
        prompt: String,
        cancelled: AtomicBoolean,
    ): String {
        if (!File(modelPath).exists()) throw RunnerFailure("MODEL_MISSING", "Model file missing.")
        if (!File(imagePath).exists()) throw RunnerFailure("INVALID_OUTPUT", "Image missing.")

        val conversation = ensureEngine(modelPath, cancelled).createConversation(
            ConversationConfig(
                systemInstruction = Contents.of(
                    "You are a concise assistant. Follow the user's output format exactly.",
                ),
                samplerConfig = SamplerConfig(topK = 64, topP = 0.95, temperature = 0.0),
                maxOutputToken = 2048,
            ),
        )
        try {
            val message = conversation.sendMessage(
                Contents.of(Content.ImageFile(imagePath), Content.Text(prompt)),
            )
            if (cancelled.get()) throw RunnerFailure("CANCELLED", "Scan cancelled.")
            // LiteRT-LM 0.18 returns a Message with typed Contents, not a
            // flat `text` property. Only the Text parts carry the answer.
            val text = message.contents.contents
                .filterIsInstance<Content.Text>()
                .joinToString("\n") { it.text }
                .trim()
            if (text.isEmpty()) throw RunnerFailure("INVALID_OUTPUT", "Model returned no text.")
            return text
        } finally {
            try {
                conversation.close()
            } catch (_: Throwable) {
            }
        }
    }

    @Synchronized
    private fun ensureEngine(modelPath: String, cancelled: AtomicBoolean): Engine {
        val current = engine
        if (current != null && activeModelPath == modelPath) return current
        releaseEngine()

        val config = EngineConfig(
            modelPath = modelPath,
            backend = Backend.CPU(),
            visionBackend = Backend.CPU(),
            cacheDir = context.cacheDir.path,
        )
        val created = try {
            Engine(config).also { it.initialize() }
        } catch (t: Throwable) {
            Log.e(tag, "Could not initialize LiteRT-LM", t)
            throw RunnerFailure("INFERENCE_FAILED", "Could not initialize on-device vision.")
        }
        if (cancelled.get()) {
            try {
                created.close()
            } catch (_: Throwable) {
            }
            throw RunnerFailure("CANCELLED", "Scan cancelled.")
        }
        engine = created
        activeModelPath = modelPath
        return created
    }

    @Synchronized
    private fun releaseEngine() {
        try {
            engine?.close()
        } catch (_: Throwable) {
        }
        engine = null
        activeModelPath = null
    }

    private class RunnerFailure(val code: String, message: String) : Exception(message)
}
