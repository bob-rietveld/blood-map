// Light or dark for the whole app, whatever the Mac itself uses. BloodKit can only ask for it per window, from
// the window's own code; here any thread may ask, and every window follows, also one that opens later.
#include <dispatch/dispatch.h>
#include <objc/message.h>
#include <objc/runtime.h>
#include <stdint.h>

static void blood_map_looks_on_main(void *context) {
    uintptr_t mode = (uintptr_t)context;
    Class app_class = objc_getClass("NSApplication");
    Class look_class = objc_getClass("NSAppearance");
    Class text_class = objc_getClass("NSString");
    if (!app_class || !look_class || !text_class) return;
    id app = ((id (*)(Class, SEL))objc_msgSend)(app_class, sel_registerName("sharedApplication"));
    id look = 0; // none of its own: it follows the Mac
    if (mode) {
        // The values of NSAppearanceNameAqua and NSAppearanceNameDarkAqua.
        id name = ((id (*)(Class, SEL, const char *))objc_msgSend)(text_class, sel_registerName("stringWithUTF8String:"),
            mode == 1 ? "NSAppearanceNameAqua" : "NSAppearanceNameDarkAqua");
        look = ((id (*)(Class, SEL, id))objc_msgSend)(look_class, sel_registerName("appearanceNamed:"), name);
        if (!look) return;
    }
    ((void (*)(id, SEL, id))objc_msgSend)(app, sel_registerName("setAppearance:"), look);
}

// 0 follows the Mac, 1 is light, 2 is dark.
void blood_map_looks(uint32_t mode) {
    dispatch_async_f(dispatch_get_main_queue(), (void *)(uintptr_t)mode, blood_map_looks_on_main);
}
