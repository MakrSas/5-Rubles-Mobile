package game.mobile.scaleModes;

import flixel.FlxG;
import flixel.system.scaleModes.BaseScaleMode;

class JopaScaleMode extends BaseScaleMode
{
	override function updateGameSize(width:Int, height:Int):Void
	{
		gameSize.x = FlxG.width * 3;
		gameSize.y = FlxG.height * 3;
	}
}
