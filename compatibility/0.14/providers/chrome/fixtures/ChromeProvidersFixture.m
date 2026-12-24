/* Native verification fixture for OpenMac Chrome 158 compatibility providers. */
#import <Foundation/Foundation.h>
#import <AppKit/AppKit.h>
#import <CoreMedia/CMSampleBuffer.h>
#include <stdint.h>
#include <stdio.h>

extern int SACScreenLockEnabled(void);
extern int SACScreenSaverIsRunning(void);
extern uint32_t OpenMacHIServicesCompatVersion(void);
extern CFTypeID AXUIElementGetTypeID(void);

typedef struct {
    double   mSampleRate;
    uint32_t mFormatID;
    uint32_t mFormatFlags;
    uint32_t mBytesPerPacket;
    uint32_t mFramesPerPacket;
    uint32_t mBytesPerFrame;
    uint32_t mChannelsPerFrame;
    uint32_t mBitsPerChannel;
    uint32_t mReserved;
} FixtureASBD;

extern int32_t CMAudioFormatDescriptionCreate(
    CFAllocatorRef allocator,
    const FixtureASBD *asbd,
    size_t layoutSize,
    const void *layout,
    size_t magicCookieSize,
    const void *magicCookie,
    CFDictionaryRef extensions,
    const void **outDesc);
extern const FixtureASBD *CMAudioFormatDescriptionGetStreamBasicDescription(const void *desc);

int main(void) {
    @autoreleasepool {
        int locked = SACScreenLockEnabled();
        int saver = SACScreenSaverIsRunning();
        uint32_t hiVer = OpenMacHIServicesCompatVersion();
        CFTypeID axTid = AXUIElementGetTypeID();

        Class remoteViewCls = NSClassFromString(@"NSRemoteView");
        id remoteView = remoteViewCls ? [[remoteViewCls alloc] init] : nil;

        FixtureASBD inAsbd = {
            .mSampleRate = 48000.0,
            .mFormatID = 0x6C70636DU, /* 'lpcm' */
            .mFormatFlags = 9,
            .mBytesPerPacket = 8,
            .mFramesPerPacket = 1,
            .mBytesPerFrame = 8,
            .mChannelsPerFrame = 2,
            .mBitsPerChannel = 32,
            .mReserved = 0,
        };
        const void *afd = NULL;
        int32_t status = CMAudioFormatDescriptionCreate(NULL, &inAsbd, 0, NULL, 0, NULL, NULL, &afd);
        const FixtureASBD *outAsbd = afd ? CMAudioFormatDescriptionGetStreamBasicDescription(afd) : NULL;

        if (locked != 0 || saver != 0 || hiVer != 1 || axTid == 0 || !remoteView || status != 0 || !outAsbd) {
            fprintf(stderr, "OPENMAC_CHROME_FIXTURE FAIL locked=%d saver=%d hiVer=%u axTid=%lu remoteView=%p cmStatus=%d outAsbd=%p\n",
                    locked, saver, hiVer, (unsigned long)axTid, remoteView, status, outAsbd);
            return 1;
        }
        if (outAsbd->mSampleRate != 48000.0 || outAsbd->mChannelsPerFrame != 2 || outAsbd->mBitsPerChannel != 32) {
            fprintf(stderr, "OPENMAC_CHROME_FIXTURE FAIL ASBD mismatch\n");
            return 2;
        }
        [remoteView release];
        printf("OPENMAC_CHROME_FIXTURE PASS\n");
        return 0;
    }
}
