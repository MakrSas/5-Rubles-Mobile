package game.mobile.scaleModes;

import flixel.FlxG;
import flixel.system.scaleModes.RatioScaleMode;

// Mobile X-axis path from FunkinCrew/Funkin 94ee0f2 FullScreenScaleMode.
// BaseScaleMode restores initialWidth and initialHeight before every measure.
class WideScaleMode extends RatioScaleMode
{
	override function updateGameSize(width:Int, height:Int):Void
	{
		final logicalWidth = Math.ceil(height * FlxG.initialWidth / FlxG.initialHeight);
		if (height <= 0 || width <= logicalWidth)
		{
			super.updateGameSize(width, height);
			return;
		}

		final scaleX = logicalWidth / FlxG.initialWidth;
		final maxWidth = FlxG.initialHeight * 20 / 9;
		gameSize.set(Math.min(width, maxWidth * scaleX), height);
		@:privateAccess FlxG.width = Math.ceil(Math.min(width / scaleX, maxWidth));
	}

	override function updateScaleOffset():Void
	{
		super.updateScaleOffset();
		if (FlxG.width > FlxG.initialWidth)
			scale.x = Math.ceil(gameSize.y * FlxG.initialWidth / FlxG.initialHeight) / FlxG.initialWidth;
	}
}
