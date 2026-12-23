package com.vinhhung.vinhhung_app

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.speech.RecognizerIntent
import androidx.activity.result.contract.ActivityResultContracts
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

// Giữ FragmentActivity cho đăng nhập sinh trắc học. Android hiển thị giao
// diện nhận dạng, chỉ trả văn bản về ô soạn khi người dùng xác nhận.
class MainActivity : FlutterFragmentActivity() {
    private var pending: MethodChannel.Result? = null
    private var voiceChannel: MethodChannel? = null
    private val dictation = registerForActivityResult(
        ActivityResultContracts.StartActivityForResult()
    ) { response ->
        val reply = pending
        pending = null
        val text = response.data?.getStringArrayListExtra(RecognizerIntent.EXTRA_RESULTS)
            ?.firstOrNull { it.isNotBlank() }?.trim()
        when {
            response.resultCode == Activity.RESULT_CANCELED -> reply?.success(null)
            response.resultCode != Activity.RESULT_OK || text.isNullOrEmpty() ->
                reply?.error("no_speech", "No transcription", null)
            else -> reply?.success(text)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "vkv/voice_question")
        voiceChannel = channel
        channel.setMethodCallHandler { call, result ->
            when {
                call.method != "dictate" -> result.notImplemented()
                pending != null -> result.error("busy", "Already listening", null)
                else -> {
                    val speech = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
                        putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
                        putExtra(RecognizerIntent.EXTRA_LANGUAGE, "vi-VN")
                        putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 1)
                        putExtra(RecognizerIntent.EXTRA_PREFER_OFFLINE, true)
                        putExtra(RecognizerIntent.EXTRA_PROMPT, "Nói câu hỏi bằng tiếng Việt")
                    }
                    pending = result
                    try {
                        dictation.launch(speech)
                    } catch (e: ActivityNotFoundException) {
                        pending = null
                        result.error("unsupported", "No speech recognizer", null)
                    } catch (e: SecurityException) {
                        pending = null
                        result.error("denied", "Microphone unavailable", null)
                    } catch (e: RuntimeException) {
                        pending = null
                        result.error("unavailable", "Cannot listen", null)
                    }
                }
            }
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        voiceChannel?.setMethodCallHandler(null)
        voiceChannel = null
        pending = null
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
