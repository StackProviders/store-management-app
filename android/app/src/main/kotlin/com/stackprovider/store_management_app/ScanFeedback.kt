package com.stackprovider.store_management_app

import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioTrack
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import kotlin.math.PI
import kotlin.math.min
import kotlin.math.sin

/**
 * Scanner beeps (lib/core/widgets/scan_feedback.dart). Flutter's SystemSound
 * click is tied to Android's "Touch sounds" setting and is barely audible, so
 * scans sounded silent. The tones are synthesized once and played from static
 * AudioTracks on the media stream, like a till scanner: low latency, no audio
 * focus taken (music keeps playing), and loudness follows the media volume.
 */
class ScanFeedback(messenger: BinaryMessenger) : MethodChannel.MethodCallHandler {
    private val tracks = mutableMapOf<String, AudioTrack>()

    init {
        MethodChannel(messenger, CHANNEL).setMethodCallHandler(this)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "beep" -> result.success(play(call.argument<String>("kind") ?: "success"))
            else -> result.notImplemented()
        }
    }

    private fun play(kind: String): Boolean = try {
        val track = tracks.getOrPut(kind) { build(pattern(kind)) }
        if (track.playState == AudioTrack.PLAYSTATE_PLAYING) track.stop()
        track.reloadStaticData()
        track.play()
        true
    } catch (_: RuntimeException) {
        // No audio output available right now; the caller still vibrates.
        tracks.remove(kind)?.release()
        false
    }

    private fun build(pattern: List<Pair<Double, Int>>): AudioTrack {
        val samples = render(pattern)
        val track = AudioTrack.Builder()
            .setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_MEDIA)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build()
            )
            .setAudioFormat(
                AudioFormat.Builder()
                    .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                    .setSampleRate(SAMPLE_RATE)
                    .setChannelMask(AudioFormat.CHANNEL_OUT_MONO)
                    .build()
            )
            .setTransferMode(AudioTrack.MODE_STATIC)
            .setBufferSizeInBytes(samples.size * 2)
            .build()
        track.write(samples, 0, samples.size)
        return track
    }

    companion object {
        const val CHANNEL = "my_store/scan_feedback"
        private const val SAMPLE_RATE = 44100

        /** One short, bright beep. Pairs are (frequency Hz, duration ms); 0 Hz is silence. */
        private val SUCCESS = listOf(2700.0 to 110)

        /** Two low buzzes: the code means nothing here. */
        private val ERROR = listOf(440.0 to 120, 0.0 to 70, 440.0 to 120)

        /**
         * A falling two-tone: the code was understood and cannot be used —
         * a unit already sold, or already on the list. Pitched above [ERROR]
         * and falling, so it is told apart from both the flat refusal and the
         * bright accept without looking at the screen.
         */
        private val WARN = listOf(880.0 to 110, 0.0 to 55, 587.0 to 170)

        private fun pattern(kind: String): List<Pair<Double, Int>> = when (kind) {
            "error" -> ERROR
            "warn" -> WARN
            else -> SUCCESS
        }

        private fun render(pattern: List<Pair<Double, Int>>): ShortArray {
            val parts = pattern.map { (frequency, ms) ->
                val count = SAMPLE_RATE * ms / 1000
                // 5 ms fade in/out so the tone starts and stops without a click.
                val fade = SAMPLE_RATE * 5 / 1000
                ShortArray(count) { i ->
                    if (frequency <= 0) return@ShortArray 0
                    val envelope = min(1.0, min(i.toDouble() / fade, (count - i).toDouble() / fade))
                    (sin(2 * PI * frequency * i / SAMPLE_RATE) * envelope * 0.85 * Short.MAX_VALUE).toInt().toShort()
                }
            }
            val out = ShortArray(parts.sumOf { it.size })
            var offset = 0
            for (part in parts) {
                part.copyInto(out, offset)
                offset += part.size
            }
            return out
        }
    }
}
