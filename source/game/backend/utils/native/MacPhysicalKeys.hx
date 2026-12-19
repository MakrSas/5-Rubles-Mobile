package game.backend.utils.native;

#if (mac && cpp)
// SDL2 carries the physical scancode alongside the layout-dependent keycode.
// Normalize only key events. Text input continues through SDL_TEXTINPUT.
@:cppFileCode('
#include <dlfcn.h>
#include <stdint.h>
#include <stddef.h>
#include <stdio.h>

struct RublesSDLKeysym {
    int32_t scancode;
    int32_t sym;
    uint16_t mod;
    uint32_t unused;
};
struct RublesSDLKeyboardEvent {
    uint32_t type, timestamp, windowID;
    uint8_t state, repeat, padding2, padding3;
    RublesSDLKeysym keysym;
};
static_assert(offsetof(RublesSDLKeyboardEvent, keysym) == 16, "SDL2 keyboard ABI");
typedef int (*RublesSDLEventFilter)(void*, void*);
static RublesSDLEventFilter rublesPreviousFilter = nullptr;
static void* rublesPreviousFilterData = nullptr;
static void* rublesSDLHandle = nullptr;

static int rublesUSKeycode(int scan) {
    if (scan >= 4 && scan <= 29) return 97 + scan - 4;
    if (scan >= 30 && scan <= 38) return 49 + scan - 30;
    if (scan == 39) return 48;
    switch (scan) {
        case 45: return 45;
        case 46: return 61;
        case 47: return 91;
        case 48: return 93;
        case 49: return 92;
        case 51: return 59;
        case 52: return 39;
        case 53: return 96;
        case 54: return 44;
        case 55: return 46;
        case 56: return 47;
        default: return 0;
    }
}
static int rublesPhysicalKeyFilter(void* data, void* event) {
    if (rublesPreviousFilter && !rublesPreviousFilter(rublesPreviousFilterData, event)) return 0;
    if (!event) return 1;
    RublesSDLKeyboardEvent* key = (RublesSDLKeyboardEvent*)event;
    if (key->type == 0x300 || key->type == 0x301) {
        int physical = rublesUSKeycode(key->keysym.scancode);
        if (physical) key->keysym.sym = physical;
    }
    return 1;
}
static bool rublesInstallPhysicalKeys(const char* limePath) {
    if (rublesSDLHandle) return true;
    void* handle = dlopen(limePath, RTLD_LAZY | RTLD_LOCAL);
    if (!handle) return false;
    typedef int (*GetFilter)(RublesSDLEventFilter*, void**);
    typedef void (*SetFilter)(RublesSDLEventFilter, void*);
    GetFilter getFilter = (GetFilter)dlsym(handle, "SDL_GetEventFilter");
    SetFilter setFilter = (SetFilter)dlsym(handle, "SDL_SetEventFilter");
    if (!getFilter || !setFilter) {
        dlclose(handle);
        return false;
    }
    getFilter(&rublesPreviousFilter, &rublesPreviousFilterData);
    setFilter(rublesPhysicalKeyFilter, nullptr);
    rublesSDLHandle = handle;
    return true;
}
')
class MacPhysicalKeys
{
    public static function install():Bool
    {
        final limePath = haxe.io.Path.directory(Sys.programPath()) + "/lime.ndll";
        return untyped __cpp__("rublesInstallPhysicalKeys({0}.utf8_str())", limePath);
    }
}
#end
