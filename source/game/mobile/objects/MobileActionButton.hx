package game.mobile.objects;

#if TOUCH_CONTROLS
@:access(flixel.FlxCamera)
class MobileActionButton extends FlxSprite
{
	var updateWhilePaused:Bool;
	var overflowCamera:flixel.FlxCamera;

	public function new(pause:Bool, camera:flixel.FlxCamera, opacity:Float = 1)
	{
		super();
		cameras = [camera];
		scrollFactor.set();
		frames = Paths.getSparrowAtlas(pause ? "mobileUI/pause" : "mobileUI/back");
		// The final pause frame in the supplied atlas is empty.
		animation.add("idle", [0], 0, false);
		animation.add("press", [for (i in 1...(pause ? 10 : 15)) i], 24, false);
		animation.finishCallback = name -> {
			if (name == "press") animation.play("idle");
		};
		animation.play("idle");
		final portrait = Std.isOfType(FlxG.scaleMode, game.mobile.scaleModes.JopaScaleMode);
		final arrows = pause && !portrait && ClientPrefs.vSliceControls;
		// The supplied pause atlas already includes the translucent circle.
		final size = arrows ? 1.0 : (pause ? 0.72 : 0.9);
		scale.set(size, size);
		updateHitbox();
		if (arrows)
		{
			overflowCamera = camera;
			positionOverflowPause();
			FlxG.signals.gameResized.add(onPauseResize);
		}
		#if ios
		else if (portrait && pause)
		{
			positionPortraitPause();
			FlxG.signals.gameResized.add(positionPortraitPause);
		}
		#end
		else if (portrait)
			setPosition(FlxG.width / 2 + FlxG.height * 9 / 32 - width - 12, pause ? 12 : FlxG.height - height - 32);
		else setPosition(FlxG.width - width - (pause ? 6 : 32), pause ? 4 : FlxG.height - height - 32);
		alpha = opacity;
		antialiasing = true;
		if (updateWhilePaused = pause)
		{
			// The play state stops updating when the pause menu opens.
			// Advance this button on the global frame signal during that time.
			active = false;
			FlxG.signals.preUpdate.add(updatePressAnimation);
		}
	}

	#if ios
	function positionPortraitPause(?stageWidth:Int, ?stageHeight:Int):Void
	{
		// Project the landscape pause centre onto the central 9:16 viewport.
		// Keep the full press animation clear of the screen edges and cutout.
		final safe = game.mobile.utils.MobileSafeArea.getBounds(0);
		final right = FlxG.width / 2 + FlxG.height * 9 / 32;
		setPosition(Math.min(right - 57 - width / 2, safe.right - width),
			Math.max(57 - height / 2, safe.top));
		safe.put();
	}
	#end

	// V-Slice's pause circle straddles the top-right game viewport edge.
	// Flixel normally clips the controls camera to that viewport.
	@:privateAccess
	function positionOverflowPause():Void
	{
		if (overflowCamera == null || overflowCamera._scrollRect == null) return;
		final clip = overflowCamera._scrollRect;
		clip.scrollRect = null;
		clip.x = -overflowCamera.width * overflowCamera.initialZoom * FlxG.scaleMode.scale.x / 2;
		clip.y = -overflowCamera.height * overflowCamera.initialZoom * FlxG.scaleMode.scale.y / 2;
		setPosition(FlxG.width - 57 - width / 2, 57 - height / 2);
	}

	function onPauseResize(width:Int, height:Int):Void
		positionOverflowPause();

	function updatePressAnimation():Void
	{
		if (exists && animation != null && animation.name == "press")
			animation.update(FlxG.elapsed);
	}

	override function destroy():Void
	{
		#if ios
		FlxG.signals.gameResized.remove(positionPortraitPause);
		#end
		if (overflowCamera != null)
		{
			FlxG.signals.gameResized.remove(onPauseResize);
			@:privateAccess
			if (overflowCamera._scrollRect != null)
			{
				overflowCamera._scrollRect.scrollRect = new openfl.geom.Rectangle(0, 0,
					overflowCamera.width * overflowCamera.initialZoom * FlxG.scaleMode.scale.x,
					overflowCamera.height * overflowCamera.initialZoom * FlxG.scaleMode.scale.y);
				overflowCamera.onResize();
			}
			overflowCamera = null;
		}
		if (updateWhilePaused) FlxG.signals.preUpdate.remove(updatePressAnimation);
		super.destroy();
	}

	public function tapped():Bool
	{
		if (!visible || !exists) return false;
		for (touch in FlxG.touches.list)
			if ((updateWhilePaused ? touch.justPressed : touch == game.mobile.utils.SwipeUtil.tap) && touch.overlaps(this, camera))
			{
				if (!updateWhilePaused) game.mobile.haptics.HapticUtil.vibrate(0, 0.01, 0.5);
				animation.play("press", true);
				return true;
			}
		#if mobile_test
		if (FlxG.mouse.justPressed && FlxG.mouse.overlaps(this, camera))
		{
			if (!updateWhilePaused) game.mobile.haptics.HapticUtil.vibrate(0, 0.01, 0.5);
			animation.play("press", true);
			return true;
		}
		#end
		return false;
	}
}
#end
