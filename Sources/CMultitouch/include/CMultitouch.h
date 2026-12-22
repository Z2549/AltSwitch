#ifndef CMultitouch_h
#define CMultitouch_h

#include <stdbool.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

/// Mirrors the private MultitouchSupport.framework `MTTouch` layout (arm64/x86_64).
/// The struct definition follows the MIT-licensed OpenMultitouchSupport project
/// (https://github.com/Kyome22/OpenMultitouchSupport, Copyright (c) 2019 TakutoNakamura).
typedef struct {
    float x;
    float y;
} ASMTPoint;

typedef struct {
    ASMTPoint position;
    ASMTPoint velocity;
} ASMTVector;

typedef struct {
    int frame;
    double timestamp;
    int identifier;
    int state;
    int fingerId;
    int handId;
    ASMTVector normalized;
    float total;
    float pressure;
    float angle;
    float majorAxis;
    float minorAxis;
    ASMTVector absolutePosition;
    int field14;
    int field15;
    float density;
} ASMTTouch;

/// `deviceIndex` is the zero-based index of the trackpad that produced the frame.
typedef void (*ASMTFrameCallback)(
    void *context,
    int deviceIndex,
    const ASMTTouch *touches,
    int count,
    double timestamp,
    int frame
);

/// Starts listening on every available multitouch device.
/// Returns the number of devices started, or -1 on failure.
int as_mt_start(ASMTFrameCallback callback, void *context);

/// Stops listening and releases all devices. Safe to call repeatedly.
void as_mt_stop(void);

/// Number of devices started by the last successful `as_mt_start`.
int as_mt_device_count(void);

/// Whether the private framework could be loaded and exposes the required symbols.
bool as_mt_is_available(void);

/// Human readable description of the last failure (empty when none).
const char *as_mt_last_error(void);

#ifdef __cplusplus
}
#endif

#endif /* CMultitouch_h */
