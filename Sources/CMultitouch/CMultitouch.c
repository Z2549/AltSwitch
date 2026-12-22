#include "CMultitouch.h"

#include <CoreFoundation/CoreFoundation.h>
#include <dlfcn.h>
#include <stdio.h>
#include <string.h>

typedef void *MTDeviceRef;
typedef void (*MTFrameCallback)(MTDeviceRef, ASMTTouch *, int, double, int);

typedef CFMutableArrayRef (*MTDeviceCreateListFn)(void);
typedef MTDeviceRef (*MTDeviceCreateDefaultFn)(void);
typedef void (*MTRegisterCallbackFn)(MTDeviceRef, MTFrameCallback);
typedef void (*MTUnregisterCallbackFn)(MTDeviceRef, MTFrameCallback);
typedef int (*MTDeviceStartFn)(MTDeviceRef, int);
typedef int (*MTDeviceStopFn)(MTDeviceRef);

#define AS_MT_MAX_DEVICES 16

static const char *kFrameworkPath =
    "/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport";

static void *gFrameworkHandle = NULL;
static MTDeviceCreateListFn gCreateList = NULL;
static MTDeviceCreateDefaultFn gCreateDefault = NULL;
static MTRegisterCallbackFn gRegisterCallback = NULL;
static MTUnregisterCallbackFn gUnregisterCallback = NULL;
static MTDeviceStartFn gDeviceStart = NULL;
static MTDeviceStopFn gDeviceStop = NULL;

static MTDeviceRef gDevices[AS_MT_MAX_DEVICES];
static int gDeviceCount = 0;
static ASMTFrameCallback gCallback = NULL;
static void *gContext = NULL;
static char gLastError[512] = "";

static void set_error(const char *message) {
    if (message == NULL) {
        gLastError[0] = '\0';
        return;
    }
    snprintf(gLastError, sizeof(gLastError), "%s", message);
}

static void set_dlerror(const char *prefix) {
    const char *err = dlerror();
    if (err == NULL) {
        set_error(prefix);
    } else {
        snprintf(gLastError, sizeof(gLastError), "%s: %s", prefix, err);
    }
}

static bool resolve_symbols(void) {
    if (gFrameworkHandle != NULL) {
        return gRegisterCallback != NULL && gDeviceStart != NULL;
    }
    gFrameworkHandle = dlopen(kFrameworkPath, RTLD_NOW | RTLD_LOCAL);
    if (gFrameworkHandle == NULL) {
        set_dlerror("Unable to load MultitouchSupport.framework");
        return false;
    }

    gCreateList = (MTDeviceCreateListFn)dlsym(gFrameworkHandle, "MTDeviceCreateList");
    gCreateDefault = (MTDeviceCreateDefaultFn)dlsym(gFrameworkHandle, "MTDeviceCreateDefault");
    gRegisterCallback = (MTRegisterCallbackFn)dlsym(gFrameworkHandle, "MTRegisterContactFrameCallback");
    gUnregisterCallback = (MTUnregisterCallbackFn)dlsym(gFrameworkHandle, "MTUnregisterContactFrameCallback");
    gDeviceStart = (MTDeviceStartFn)dlsym(gFrameworkHandle, "MTDeviceStart");
    gDeviceStop = (MTDeviceStopFn)dlsym(gFrameworkHandle, "MTDeviceStop");

    if (gRegisterCallback == NULL || gDeviceStart == NULL) {
        set_error("MultitouchSupport.framework is missing required symbols");
        return false;
    }
    return true;
}

static bool device_already_added(MTDeviceRef device) {
    for (int i = 0; i < gDeviceCount; i++) {
        if (gDevices[i] == device) {
            return true;
        }
    }
    return false;
}

static void add_device(MTDeviceRef device) {
    if (device == NULL || gDeviceCount >= AS_MT_MAX_DEVICES || device_already_added(device)) {
        return;
    }
    gDevices[gDeviceCount++] = device;
}

static void frame_trampoline(MTDeviceRef device, ASMTTouch *touches, int count, double timestamp, int frame) {
    ASMTFrameCallback callback = gCallback;
    if (callback == NULL) {
        return;
    }
    int deviceIndex = 0;
    for (int i = 0; i < gDeviceCount; i++) {
        if (gDevices[i] == device) {
            deviceIndex = i;
            break;
        }
    }
    callback(gContext, deviceIndex, touches, count, timestamp, frame);
}

int as_mt_start(ASMTFrameCallback callback, void *context) {
    set_error(NULL);
    if (callback == NULL) {
        set_error("Frame callback must not be null");
        return -1;
    }
    if (gDeviceCount > 0) {
        gCallback = callback;
        gContext = context;
        return gDeviceCount;
    }
    if (!resolve_symbols()) {
        return -1;
    }

    if (gCreateDefault != NULL) {
        add_device(gCreateDefault());
    }
    CFMutableArrayRef list = gCreateList != NULL ? gCreateList() : NULL;
    if (list != NULL) {
        CFIndex count = CFArrayGetCount(list);
        for (CFIndex i = 0; i < count; i++) {
            MTDeviceRef device = (MTDeviceRef)CFArrayGetValueAtIndex(list, i);
            add_device(device);
        }
        CFRelease(list);
    }
    if (gDeviceCount == 0) {
        set_error("No multitouch trackpad device was found");
        return -1;
    }

    gCallback = callback;
    gContext = context;

    int started = 0;
    int results[AS_MT_MAX_DEVICES];
    for (int i = 0; i < gDeviceCount; i++) {
        gRegisterCallback(gDevices[i], frame_trampoline);
        results[i] = gDeviceStart(gDevices[i], 0);
        if (results[i] == 0) {
            started++;
        }
    }
    if (started == 0) {
        gCallback = NULL;
        gContext = NULL;
        char codes[256] = "";
        for (int i = 0; i < gDeviceCount; i++) {
            char part[48];
            snprintf(part, sizeof(part), "%s%d", i == 0 ? "" : ",", results[i]);
            strncat(codes, part, sizeof(codes) - strlen(codes) - 1);
        }
        snprintf(gLastError, sizeof(gLastError),
                 "MTDeviceStart failed for every multitouch device (devices=%d, status=[%s])",
                 gDeviceCount, codes);
        for (int i = 0; i < gDeviceCount; i++) {
            gDevices[i] = NULL;
        }
        gDeviceCount = 0;
        return -1;
    }
    return started;
}

void as_mt_stop(void) {
    gCallback = NULL;
    gContext = NULL;
    for (int i = 0; i < gDeviceCount; i++) {
        if (gUnregisterCallback != NULL) {
            gUnregisterCallback(gDevices[i], frame_trampoline);
        }
        if (gDeviceStop != NULL) {
            gDeviceStop(gDevices[i]);
        }
        // Intentionally do not call MTDeviceRelease here: devices returned by
        // MTDeviceCreateList are not owned by the caller, and releasing them
        // over-releases the underlying object (CFRelease crash on stop).
        gDevices[i] = NULL;
    }
    gDeviceCount = 0;
}

int as_mt_device_count(void) {
    return gDeviceCount;
}

bool as_mt_is_available(void) {
    if (!resolve_symbols()) {
        return false;
    }
    CFMutableArrayRef list = gCreateList != NULL ? gCreateList() : NULL;
    CFIndex count = list != NULL ? CFArrayGetCount(list) : 0;
    if (list != NULL) {
        CFRelease(list);
    }
    return count > 0 || gCreateDefault != NULL;
}

const char *as_mt_last_error(void) {
    return gLastError;
}
