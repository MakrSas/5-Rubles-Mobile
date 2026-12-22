package game.mobile.scaleModes;

import flixel.FlxG;
import flixel.system.scaleModes.RatioScaleMode;

#if ios
@:cppFileCode('extern "C" void RublesSetPortrait(int portrait);')
#end
class JopaScaleMode extends RatioScaleMode
{
	override function updateGameSize(width:Int, height:Int):Void
	{
		// Match the central 9:16 region of tiktok.frag, including on tall phones.
		// Keep the full chart visible while UIKit/Android is rotating.
		if (width >= height)
		{
			super.updateGameSize(width, height);
			return;
		}
		final factor = Math.min(height / FlxG.height, width / (FlxG.height * 9 / 16));
		gameSize.set(FlxG.width * factor, FlxG.height * factor);
	}

	#if android
	static var previousOrientation:Int = 6;
	#end

	public static function setPortrait(enabled:Bool):Void
	{
		#if ios
		untyped __cpp__("RublesSetPortrait({0})", enabled);
		#elseif android
		final jni = lime.system.JNI;
		final activity = jni.createStaticMethod("org/libsdl/app/SDL", "getContext", "()Landroid/content/Context;")();
		if (activity == null) return;
		if (enabled)
			previousOrientation = jni.createMemberMethod("android/app/Activity", "getRequestedOrientation", "()I")(activity);
		jni.createMemberMethod("android/app/Activity", "setRequestedOrientation", "(I)V")(activity, enabled ? 1 : previousOrientation);
		#end
	}
}
