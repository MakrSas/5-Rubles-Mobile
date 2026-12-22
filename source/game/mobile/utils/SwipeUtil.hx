package game.mobile.utils;

import flixel.FlxG;
import flixel.input.FlxPointer;

/** One gesture per contact, owned by the menu where the finger went down. */
@:keep
class SwipeUtil
{
	public static final touchMode = #if mobile true #else false #end;
	public static var tap(default, null):FlxPointer;
	public static var dx(default, null):Int = 0;
	public static var dy(default, null):Int = 0;
	public static var wheel(get, never):Float;
	static function get_wheel():Float return FlxG.mouse.wheel * (ClientPrefs.invertMenuScroll ? -1 : 1);

	#if TOUCH_CONTROLS
	static var owner:Dynamic;
	static var cancelled:Dynamic;
	static var id:Int;
	static var polled:Bool;

	// Called after input updates, including while PlayState is paused.
	public static function beginFrame()
	{
		if (!polled) owner = cancelled = null;
		polled = false;
		tap = null;
		dx = dy = 0;
	}
	#end

	public static function poll(menu:Dynamic):Void
	{
		#if TOUCH_CONTROLS
		if (!polled)
		{
			polled = true;
			// A held gameplay note or the finger that opened pause belongs
			// to the previous screen. Only count contacts begun in this menu.
			if (cancelled == menu)
			{
				for (contact in FlxG.touches.list)
					if (contact.pressed) return;
				cancelled = null;
				return;
			}
			cancelled = null;
			var t:flixel.input.touch.FlxTouch = null;
			for (contact in FlxG.touches.list)
			{
				if (!contact.pressed && !contact.justReleased) continue;
				if (!contact.newContact && (owner != menu || id != contact.touchPointID)) continue;
				if (t != null)
				{
					cancelled = menu;
					owner = null;
					return;
				}
				t = contact;
			}
			if (t == null)
			{
				owner = null;
				return;
			}
			owner = menu;
			id = t.touchPointID;
			final horizontal = t.screenX - t.contactX;
			final vertical = t.screenY - t.contactY;
			// A short drag or a swipe that returns to the origin never confirms.
			if (!t.justReleased) return;
			owner = null;
			if (t.maxDistanceSquared <= 16 * 16) tap = t;
			else if (Math.abs(horizontal) >= 36 && Math.abs(horizontal) > Math.abs(vertical))
				dx = (horizontal < 0 ? -1 : 1) * (ClientPrefs.invertMenuScroll ? -1 : 1);
			else if (Math.abs(vertical) >= 36)
				dy = (vertical < 0 ? -1 : 1) * (ClientPrefs.invertMenuScroll ? -1 : 1);
			return;
		}
		// A second menu updating during the same frame cannot reuse the release.
		tap = null;
		dx = dy = 0;
		#end
	}

	public static function hit(sprite:flixel.FlxObject):Bool
	{
		return tap != null && sprite != null && sprite.exists && sprite.visible && sprite.alive
			&& tap.overlaps(sprite, sprite.camera);
	}
}
