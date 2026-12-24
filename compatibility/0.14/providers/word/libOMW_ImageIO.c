#include <CoreFoundation/CoreFoundation.h>

typedef void *CGImageSourceRef;
extern CGImageSourceRef CGImageSourceCreateWithData(CFDataRef data, CFDictionaryRef options);

CGImageSourceRef CGImageSourceCreateIncremental(CFDictionaryRef options)
{
    CFDataRef empty = CFDataCreate(kCFAllocatorDefault, NULL, 0);
    CGImageSourceRef src = CGImageSourceCreateWithData(empty, options);
    if (empty) CFRelease(empty);
    return src;
}

void CGImageSourceUpdateData(CGImageSourceRef isrc, CFDataRef data, Boolean final)
{
    (void)isrc; (void)data; (void)final;
}
