package game.backend.utils.native;

#if (mac && cpp)
// SDL2 creates its invisible cursor by decoding an embedded GIF in ImageIO.
// Use an empty native image instead, avoiding the macOS 27 ImageIO crash.
@:cppFileCode('
#include <objc/runtime.h>
#include <objc/message.h>
#include <CoreGraphics/CGGeometry.h>

static id rublesTransparentCursor(id self, SEL command) {
    static id cursor = nil;
    if (!cursor) {
        typedef id (*Send)(id, SEL);
        id image = ((Send)objc_msgSend)((id)objc_getClass("NSImage"), sel_registerName("alloc"));
        image = ((id (*)(id, SEL, CGSize))objc_msgSend)(image, sel_registerName("initWithSize:"), CGSizeMake(16, 16));
        ((void (*)(id, SEL))objc_msgSend)(image, sel_registerName("lockFocus"));
        ((void (*)(id, SEL))objc_msgSend)(image, sel_registerName("unlockFocus"));
        id obj = ((Send)objc_msgSend)((id)objc_getClass("NSCursor"), sel_registerName("alloc"));
        cursor = ((id (*)(id, SEL, id, CGPoint))objc_msgSend)(obj, sel_registerName("initWithImage:hotSpot:"), image, CGPointMake(0, 0));
        ((void (*)(id, SEL))objc_msgSend)(image, sel_registerName("release"));
    }
    return cursor;
}

static bool rublesInstallCursorFix() {
    Class cls = objc_getClass("NSCursor");
    SEL selector = sel_registerName("invisibleCursor");
    if (!cls) return false;
    class_replaceMethod(object_getClass((id)cls), selector, (IMP)rublesTransparentCursor, "@@:");
    return true;
}
')
class MacCursorFix
{
    public static function install():Bool
        return untyped __cpp__("rublesInstallCursorFix()");
}
#end
