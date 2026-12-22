package game.mobile.haptics;

/** Tracks player receptor states using V-Slice's note and hold vibration rules. */
class NoteVibrationsHandler
{
	static inline final IDLE = 0;
	static inline final PRESSED = 1;
	static inline final CONFIRM = 2;
	static inline final HOLD = 3;

	var statuses:Array<Int> = [IDLE, IDLE, IDLE, IDLE];
	var queued:Bool = false;

	public function new() {}

	public function press(direction:Int):Void
	{
		if (direction < 0) return;
		statuses[direction] = PRESSED;
		queueConfirm();
	}

	public function release(direction:Int):Void
	{
		if (direction >= 0) statuses[direction] = IDLE;
	}

	public function confirm(direction:Int, hold:Bool, last:Bool):Void
	{
		if (direction < 0) return;
		statuses[direction] = hold ? HOLD : CONFIRM;
		if (!hold) queueConfirm();
		if (hold && last)
		{
			tryHoldNoteVibration(true);
			statuses[direction] = PRESSED;
		}
	}

	function queueConfirm():Void
	{
		if (queued) return;
		queued = true;
		FlxG.signals.postUpdate.addOnce(tryNoteVibration);
	}

	function tryNoteVibration():Void
	{
		queued = false;
		var amplitude = 0.0;
		for (status in statuses) if (status == CONFIRM) amplitude += 0.25;
		if (amplitude > 0) HapticUtil.vibrate(0, 0.01, Math.min(1, amplitude) * 2.5, 1, true);
	}

	public function tryHoldNoteVibration(last:Bool = false):Void
	{
		var amplitude = 0.0;
		for (status in statuses) if (status == HOLD) amplitude += 1 / (last ? 4 : 10);
		if (amplitude > 0) HapticUtil.vibrate(0, 0.01, Math.min(1, amplitude) * 2.5, 1, true);
	}

	public function reset():Void
	{
		FlxG.signals.postUpdate.remove(tryNoteVibration);
		queued = false;
		statuses = [IDLE, IDLE, IDLE, IDLE];
	}
}
