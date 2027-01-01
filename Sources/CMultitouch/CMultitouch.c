// Thin loader for the private MultitouchSupport framework.
// Adapted from ThreeFingerMinimize by vivogf (MIT License), Copyright (c) 2026 vivogf:
// https://github.com/vivogf/ThreeFingerMinimize -- see NOTICE.md and LICENSE.
#include "CMultitouch.h"
#include <CoreFoundation/CoreFoundation.h>
#include <dlfcn.h>

typedef CFMutableArrayRef (*CreateListFn)(void);
typedef void (*RegisterFn)(MTDeviceRef, MTFrameCallback);
typedef void (*StartFn)(MTDeviceRef, int);
typedef void (*StopFn)(MTDeviceRef);

static CreateListFn createList;
static RegisterFn registerCallback;
static RegisterFn unregisterCallback;
static StartFn startDevice;
static StopFn stopDevice;

static CFMutableArrayRef devices;
static MTFrameCallback activeCallback;

static int load(void) {
    if (createList) return 1;
    void *h = dlopen("/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport", RTLD_NOW);
    if (!h) return 0;
    createList = (CreateListFn)dlsym(h, "MTDeviceCreateList");
    registerCallback = (RegisterFn)dlsym(h, "MTRegisterContactFrameCallback");
    unregisterCallback = (RegisterFn)dlsym(h, "MTUnregisterContactFrameCallback");
    startDevice = (StartFn)dlsym(h, "MTDeviceStart");
    stopDevice = (StopFn)dlsym(h, "MTDeviceStop");
    if (!createList || !registerCallback || !startDevice) {
        // Reset every pointer and drop the handle so a later retry starts clean.
        createList = NULL;
        registerCallback = NULL;
        unregisterCallback = NULL;
        startDevice = NULL;
        stopDevice = NULL;
        dlclose(h);
        return 0;
    }
    return 1;
}

int mt_start(MTFrameCallback callback) {
    if (!load()) return -1;
    mt_stop();
    devices = createList();
    if (!devices) return 0;
    activeCallback = callback;
    CFIndex n = CFArrayGetCount(devices);
    for (CFIndex i = 0; i < n; i++) {
        MTDeviceRef dev = (MTDeviceRef)CFArrayGetValueAtIndex(devices, i);
        registerCallback(dev, callback);
        startDevice(dev, 0);
    }
    return (int)n;
}

void mt_stop(void) {
    if (!devices) return;
    CFIndex n = CFArrayGetCount(devices);
    for (CFIndex i = 0; i < n; i++) {
        MTDeviceRef dev = (MTDeviceRef)CFArrayGetValueAtIndex(devices, i);
        if (unregisterCallback && activeCallback) unregisterCallback(dev, activeCallback);
        if (stopDevice) stopDevice(dev);
    }
    CFRelease(devices);
    devices = NULL;
    activeCallback = NULL;
}
