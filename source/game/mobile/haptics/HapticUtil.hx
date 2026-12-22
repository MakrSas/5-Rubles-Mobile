package game.mobile.haptics;

#if ALLOW_HAPTICS
import extension.haptics.Haptic;
#end

/** V-Slice's haptic presets and mode filtering. */
class HapticUtil
{
	public static inline final DEFAULT_PERIOD:Float = 0.1;
	public static inline final DEFAULT_DURATION:Float = 0.1;
	public static inline final DEFAULT_AMPLITUDE:Float = 0.5;
	public static inline final DEFAULT_SHARPNESS:Float = 1;

	public static function vibrate(period:Float = DEFAULT_PERIOD, duration:Float = DEFAULT_DURATION,
		amplitude:Float = DEFAULT_AMPLITUDE, sharpness:Float = DEFAULT_SHARPNESS, notes:Bool = false):Void
	{
		#if ALLOW_HAPTICS
		final prefs = ClientPrefs;
		if (prefs.hapticsMode == "None" || (!notes && prefs.hapticsMode == "Notes Only")) return;
		final strength = Math.max(0, Math.min(1, amplitude * prefs.hapticsIntensity));
		if (strength <= 0 || duration <= 0) return;
		if (period > 0)
		{
			final count = Math.ceil(duration / (period / 2));
			Haptic.vibratePattern(
				[for (_ in 0...count) period / 2],
				[for (_ in 0...count) strength],
				[for (_ in 0...count) sharpness]);
		}
		else Haptic.vibrateOneShot(duration, strength, sharpness);
		#end
	}
}
