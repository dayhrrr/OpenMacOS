/* OpenMac Chrome reference provider: CoreMedia Audio Format Description APIs.
 *
 * NOTE: PureDarwin 2026.12 (root.ext4) ALREADY exports a real CoreFoundation-backed
 * CMAudioFormatDescriptionCreate and CMAudioFormatDescriptionGetStreamBasicDescription
 * in /System/Library/Frameworks/CoreMedia.framework/Versions/A/CoreMedia.
 *
 * This standalone reference implementation is provided for legacy OpenMac 0.11-0.13
 * bases that lacked _CMAudioFormatDescriptionGetStreamBasicDescription. It uses the
 * exact 40-byte macOS AudioStreamBasicDescription ABI layout.
 */
#include <CoreFoundation/CoreFoundation.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

typedef int32_t OSStatus;
typedef uint32_t FourCharCode;

/* Exact macOS CoreAudioTypes AudioStreamBasicDescription (40 bytes on x86_64) */
typedef struct OpenMacAudioStreamBasicDescription {
    double   mSampleRate;
    uint32_t mFormatID;
    uint32_t mFormatFlags;
    uint32_t mBytesPerPacket;
    uint32_t mFramesPerPacket;
    uint32_t mBytesPerFrame;
    uint32_t mChannelsPerFrame;
    uint32_t mBitsPerChannel;
    uint32_t mReserved;
} OpenMacAudioStreamBasicDescription;

_Static_assert(sizeof(OpenMacAudioStreamBasicDescription) == 40,
               "AudioStreamBasicDescription must be 40 bytes");

typedef struct OpenMacAudioFormatDesc {
    uint32_t magic;
    uint32_t mediaSubType;
    OpenMacAudioStreamBasicDescription asbd;
    void *magicCookie;
    size_t magicCookieSize;
    CFDictionaryRef extensions;
} OpenMacAudioFormatDesc;

#define OPENMAC_AFD_MAGIC 0x4F4D4146U /* 'OMAF' */

__attribute__((visibility("default")))
OSStatus OpenMac_CMAudioFormatDescriptionCreate(
    CFAllocatorRef allocator,
    const OpenMacAudioStreamBasicDescription *asbd,
    size_t layoutSize,
    const void *layout,
    size_t magicCookieSize,
    const void *magicCookie,
    CFDictionaryRef extensions,
    const void **formatDescriptionOut)
{
    (void)allocator;
    (void)layoutSize;
    (void)layout;
    if (!asbd || !formatDescriptionOut) {
        return -12710; /* kCMFormatDescriptionError_InvalidParameter */
    }
    OpenMacAudioFormatDesc *desc = (OpenMacAudioFormatDesc *)calloc(1, sizeof(*desc));
    if (!desc) {
        return -12711; /* kCMFormatDescriptionError_AllocationFailed */
    }
    desc->magic = OPENMAC_AFD_MAGIC;
    desc->mediaSubType = asbd->mFormatID;
    desc->asbd = *asbd;
    if (magicCookie && magicCookieSize > 0) {
        desc->magicCookie = malloc(magicCookieSize);
        if (desc->magicCookie) {
            memcpy(desc->magicCookie, magicCookie, magicCookieSize);
            desc->magicCookieSize = magicCookieSize;
        }
    }
    if (extensions) {
        desc->extensions = CFDictionaryCreateCopy(kCFAllocatorDefault, extensions);
    }
    *formatDescriptionOut = desc;
    return 0;
}

__attribute__((visibility("default")))
const OpenMacAudioStreamBasicDescription *
OpenMac_CMAudioFormatDescriptionGetStreamBasicDescription(const void *desc)
{
    if (!desc) {
        return NULL;
    }
    const OpenMacAudioFormatDesc *afd = (const OpenMacAudioFormatDesc *)desc;
    if (afd->magic != OPENMAC_AFD_MAGIC) {
        return NULL;
    }
    return &afd->asbd;
}
