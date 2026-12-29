// Portions adapted from ThreeFingerMinimize by vivogf (MIT License) -- see NOTICE.md and LICENSE.
#pragma once
#include <stdint.h>

// Layout of a contact frame entry from the private MultitouchSupport framework.
// The field order and sizes must match the framework exactly.
//
// Adapted from ThreeFingerMinimize by vivogf (MIT License):
// https://github.com/vivogf/ThreeFingerMinimize
typedef struct { float x, y; } MTPoint;
typedef struct { MTPoint position; MTPoint velocity; } MTVector;

typedef struct {
    int32_t frame;
    double timestamp;
    int32_t pathIndex;
    int32_t state;
    int32_t fingerID;
    int32_t handID;
    MTVector normalized;
    float zTotal;
    int32_t field9;
    float angle;
    float majorAxis;
    float minorAxis;
    MTVector absolute;
    int32_t field14;
    int32_t field15;
    float zDensity;
} MTTouch;

typedef void *MTDeviceRef;
typedef int (*MTFrameCallback)(MTDeviceRef device, const MTTouch *touches, int32_t count, double timestamp, int32_t frame);

/// Loads MultitouchSupport at runtime and registers `callback` on every trackpad.
/// Returns the number of devices started, or -1 if the framework could not be loaded.
int mt_start(MTFrameCallback callback);

/// Unregisters the callback and stops every device started by `mt_start`.
void mt_stop(void);
