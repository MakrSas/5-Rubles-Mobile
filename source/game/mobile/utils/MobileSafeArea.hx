package game.mobile.utils;

import flixel.FlxG;
import flixel.math.FlxRect;

#if (ios && cpp)
// UIKit's safe-area insets, expressed as fractions of the window bounds.
@:cppFileCode('
#include <objc/runtime.h>
#include <objc/message.h>
#include <CoreGraphics/CGGeometry.h>
#include <dispatch/dispatch.h>
#include <pthread.h>
struct RublesInsets { CGFloat top, left, bottom, right; };
static id rublesSend(id obj, const char* name) {
    return obj ? ((id (*)(id, SEL))objc_msgSend)(obj, sel_registerName(name)) : nil;
}
static double rublesReadSafeFraction(int edge) {
    id app = rublesSend((id)objc_getClass("UIApplication"), "sharedApplication");
    id scenes = rublesSend(rublesSend(app, "connectedScenes"), "allObjects");
    if (!scenes) return -1;
    unsigned long count = ((unsigned long (*)(id, SEL))objc_msgSend)(scenes, sel_registerName("count"));
    id window = nil;
    for (unsigned long i = 0; i < count && !window; ++i) {
        id scene = ((id (*)(id, SEL, unsigned long))objc_msgSend)(scenes, sel_registerName("objectAtIndex:"), i);
        id windows = rublesSend(scene, "windows");
        if (!windows) continue;
        unsigned long n = ((unsigned long (*)(id, SEL))objc_msgSend)(windows, sel_registerName("count"));
        for (unsigned long j = 0; j < n; ++j) {
            id candidate = ((id (*)(id, SEL, unsigned long))objc_msgSend)(windows, sel_registerName("objectAtIndex:"), j);
            if (((bool (*)(id, SEL))objc_msgSend)(candidate, sel_registerName("isKeyWindow"))) {
                window = candidate;
                break;
            }
        }
    }
    if (!window) return -1;
    #if defined(__x86_64__)
    CGRect bounds;
    RublesInsets insets;
    ((void (*)(CGRect*, id, SEL))objc_msgSend_stret)(&bounds, window, sel_registerName("bounds"));
    ((void (*)(RublesInsets*, id, SEL))objc_msgSend_stret)(&insets, window, sel_registerName("safeAreaInsets"));
    #else
    CGRect bounds = ((CGRect (*)(id, SEL))objc_msgSend)(window, sel_registerName("bounds"));
    RublesInsets insets = ((RublesInsets (*)(id, SEL))objc_msgSend)(window, sel_registerName("safeAreaInsets"));
    #endif
    if (bounds.size.width <= 0 || bounds.size.height <= 0) return -1;
    switch (edge) {
        case 0: return insets.left / bounds.size.width;
        case 1: return insets.top / bounds.size.height;
        case 2: return insets.right / bounds.size.width;
        default: return insets.bottom / bounds.size.height;
    }
}
struct RublesSafeQuery { int edge; double value; };
static void rublesReadSafeOnMain(void* data) {
    RublesSafeQuery* query = (RublesSafeQuery*)data;
    query->value = rublesReadSafeFraction(query->edge);
}
static double rublesSafeFraction(int edge) {
    RublesSafeQuery query = { edge, -1 };
    if (pthread_main_np()) rublesReadSafeOnMain(&query);
    else dispatch_sync_f(dispatch_get_main_queue(), &query, rublesReadSafeOnMain);
    return query.value;
}
')
#end
class MobileSafeArea
{
	/** Safe rectangle in game coordinates. The caller owns the returned rect. */
	public static function getBounds(minInset:Float = 24):FlxRect
	{
		var left:Float = 0;
		var top:Float = 0;
		var right:Float = 0;
		var bottom:Float = 0;
		#if (ios && cpp)
		left = fraction(0); top = fraction(1); right = fraction(2); bottom = fraction(3);
		#elseif android
		final edges = androidFractions();
		left = edges[0]; top = edges[1]; right = edges[2]; bottom = edges[3];
		#end
		#if mobile
		final mode = FlxG.scaleMode;
		final sw = FlxG.stage.stageWidth;
		final sh = FlxG.stage.stageHeight;
		final sx = mode.scale.x > 0 ? mode.scale.x : 1;
		final sy = mode.scale.y > 0 ? mode.scale.y : 1;
		left = Math.max(minInset, (Math.max(0, left) * sw - mode.offset.x) / sx);
		top = Math.max(minInset, (Math.max(0, top) * sh - mode.offset.y) / sy);
		right = Math.max(minInset, (Math.max(0, right) * sw - (sw - mode.offset.x - mode.gameSize.x)) / sx);
		bottom = Math.max(minInset, (Math.max(0, bottom) * sh - (sh - mode.offset.y - mode.gameSize.y)) / sy);
		#end
		return FlxRect.get(left, top, Math.max(1, FlxG.width - left - right), Math.max(1, FlxG.height - top - bottom));
	}

	#if (ios && cpp)
	static function fraction(edge:Int):Float return untyped __cpp__("rublesSafeFraction({0})", edge);
	#end

	#if android
	static function androidFractions():Array<Float>
	{
		final fallback = [0.0, 0.0, 0.0, 0.0];
		try
		{
			final jni = lime.system.JNI;
			final context = jni.createStaticMethod("org/libsdl/app/SDL", "getContext", "()Landroid/content/Context;", false, true);
			final window = jni.createMemberMethod("android/app/Activity", "getWindow", "()Landroid/view/Window;", false, true);
			final decor = jni.createMemberMethod("android/view/Window", "getDecorView", "()Landroid/view/View;", false, true);
			final insets = jni.createMemberMethod("android/view/View", "getRootWindowInsets", "()Landroid/view/WindowInsets;", false, true);
			final width = jni.createMemberMethod("android/view/View", "getWidth", "()I", false, true);
			final height = jni.createMemberMethod("android/view/View", "getHeight", "()I", false, true);
			if (context == null || window == null || decor == null || insets == null || width == null || height == null) return fallback;
			final activity = context();
			if (activity == null) return fallback;
			final win = window(activity);
			if (win == null) return fallback;
			final view = decor(win);
			if (view == null) return fallback;
			final wi = insets(view);
			final w:Float = width(view);
			final h:Float = height(view);
			if (wi == null || w <= 0 || h <= 0) return fallback;
			final names = ["Left", "Top", "Right", "Bottom"];
			final cutoutMethod = jni.createMemberMethod("android/view/WindowInsets", "getDisplayCutout", "()Landroid/view/DisplayCutout;", false, true);
			final cutout = cutoutMethod == null ? null : cutoutMethod(wi);
			for (i in 0...4)
			{
				final system = jni.createMemberMethod("android/view/WindowInsets", "getSystemWindowInset" + names[i], "()I", false, true);
				final safe = cutout == null ? null : jni.createMemberMethod("android/view/DisplayCutout", "getSafeInset" + names[i], "()I", false, true);
				final a:Float = system == null ? 0 : system(wi);
				final b:Float = safe == null ? 0 : safe(cutout);
				fallback[i] = Math.max(a, b) / (i == 0 || i == 2 ? w : h);
			}
		}
		catch (_:Dynamic) {}
		return fallback;
	}
	#end
}
