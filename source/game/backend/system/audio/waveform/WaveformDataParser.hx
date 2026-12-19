package game.backend.system.audio.waveform;

import openfl.Vector;
import lime.utils.ArrayBufferView.ArrayBufferIO;

class WaveformDataParser
{
	static final INT16_MAX:Int = 32767;
	static final INT16_MIN:Int = -32768;

	static final INT8_MAX:Int = 127;
	static final INT8_MIN:Int = -128;

	/** Read a Freeplay peak table produced by build-freeplay-waveforms.py. */
	public static function fromPeakTable(bytes:haxe.io.Bytes, sourceSize:Int):Null<WaveformData>
	{
		if (bytes == null || bytes.length < 60 || bytes.getString(0, 4) != "RFW1") return null;
		var rate = bytes.getInt32(4);
		var channels = bytes.getInt32(8);
		var bits = bytes.getInt32(12);
		var samplesPerPoint = bytes.getInt32(16);
		var count = bytes.getInt32(20);
		if (rate <= 0 || channels <= 0 || channels > 8 || bits != 16 || samplesPerPoint != 256
			|| count <= 0 || bytes.getInt32(24) != sourceSize
			|| count > Std.int((bytes.length - 60) / (channels * 4))
			|| bytes.length != 60 + count * channels * 4) return null;
		var data = new Vector<Int>(count * channels * 2);
		for (i in 0...count * channels * 2)
		{
			var sample = bytes.getUInt16(60 + i * 2);
			data[i] = sample >= 32768 ? sample - 65536 : sample;
		}
		return new WaveformData(null, channels, rate, samplesPerPoint, bits, count, data);
	}

	public static function interpretFlxSound(sound:flixel.sound.FlxSound):Null<WaveformData>
	{
		if (sound == null)
			return null;

		// Method 1. This only works if the sound has been played before.
		@:privateAccess
		var soundBuffer:Null<lime.media.AudioBuffer> = try sound._channel.__sound.__buffer catch(e) null;

		if (soundBuffer == null)
		{
			// Method 2. This works if the sound has not been played before.
			@:privateAccess
			soundBuffer = sound?._sound?.__buffer;

			if (soundBuffer == null)
			{
				trace('[WAVEFORM] Failed to interpret FlxSound: ${sound}');
				return null;
			}
			else
			{
				// trace('[WAVEFORM] Method 2 worked.');
			}
		}
		else
		{
			// trace('[WAVEFORM] Method 1 worked.');
		}

		return interpretAudioBuffer(soundBuffer);
	}

	public static function interpretAudioBuffer(soundBuffer:lime.media.AudioBuffer):Null<WaveformData>
	{
		if (soundBuffer == null || soundBuffer.data == null) return null;
		var sampleRate = soundBuffer.sampleRate;
		var channels = soundBuffer.channels;
		var bitsPerSample = soundBuffer.bitsPerSample;
		if (channels <= 0 || sampleRate <= 0 || (bitsPerSample != 16 && bitsPerSample != 8)) return null;
		var samplesPerPoint:Int = 256;
		var bytesPerSample = bitsPerSample >> 3;
		var bytes = soundBuffer.data;
		var buffer = bytes.buffer;
		var byteOffset = bytes.byteOffset;
		var sampleCount = Std.int(bytes.byteLength / (channels * bytesPerSample));
		var pointCount = Std.int(Math.ceil(sampleCount / samplesPerPoint));
		// The native parser stores one min/max pair per channel per 256 samples.
		// Allocate the result once and read the PCM view directly.
		var outputData = new Vector<Int>(pointCount * channels * 2);
		for (point in 0...pointCount)
		{
			var first = point * samplesPerPoint;
			var last = Std.int(Math.min(first + samplesPerPoint, sampleCount));
			for (channel in 0...channels)
			{
				var minimum = bitsPerSample == 16 ? INT16_MAX : INT8_MAX;
				var maximum = bitsPerSample == 16 ? INT16_MIN : INT8_MIN;
				var offset = byteOffset + (first * channels + channel) * bytesPerSample;
				var end = byteOffset + (last * channels + channel) * bytesPerSample;
				var stride = channels * bytesPerSample;
				while (offset < end)
				{
					// Eight-bit PCM is unsigned. Sixteen-bit PCM is signed little-endian.
					var sample = bitsPerSample == 16
						? ArrayBufferIO.getInt16(buffer, offset)
						: (ArrayBufferIO.getUint8(buffer, offset) : Int) - 128;
					if (sample < minimum) minimum = sample;
					if (sample > maximum) maximum = sample;
					offset += stride;
				}
				var out = (point * channels + channel) * 2;
				outputData[out] = minimum;
				outputData[out + 1] = maximum;
			}
		}
		return new WaveformData(null, channels, sampleRate, samplesPerPoint, bitsPerSample, pointCount, outputData);
	}
}
