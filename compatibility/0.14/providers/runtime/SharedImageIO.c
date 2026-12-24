#include <CoreFoundation/CoreFoundation.h>
#include <stdint.h>

typedef struct CGImageSource *CGImageSourceRef;
extern CGImageSourceRef CGImageSourceCreateWithData(CFDataRef data, CFDictionaryRef options);

CGImageSourceRef CGImageSourceCreateIncremental(CFDictionaryRef options) {
    CFDataRef empty = CFDataCreate(kCFAllocatorDefault, NULL, 0);
    if (!empty) return NULL;
    CGImageSourceRef src = CGImageSourceCreateWithData(empty, options);
    CFRelease(empty);
    return src;
}

void CGImageSourceUpdateData(CGImageSourceRef isrc, CFDataRef data, bool final) {
    (void)isrc;
    (void)data;
    (void)final;
}
