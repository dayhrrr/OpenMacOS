#include <CoreFoundation/CoreFoundation.h>

typedef void *CFHTTPMessageRef;

CFReadStreamRef CFReadStreamCreateForHTTPRequest(CFAllocatorRef alloc, CFHTTPMessageRef request) {
    (void)request;
    static const UInt8 empty = 0;
    return CFReadStreamCreateWithBytesNoCopy(alloc, &empty, 0, kCFAllocatorNull);
}

CFReadStreamRef CFReadStreamCreateForStreamedHTTPRequest(
    CFAllocatorRef alloc,
    CFHTTPMessageRef requestHeaders,
    CFReadStreamRef requestBody
) {
    (void)requestHeaders;
    if (requestBody) {
        CFRetain(requestBody);
        return requestBody;
    }
    static const UInt8 empty = 0;
    return CFReadStreamCreateWithBytesNoCopy(alloc, &empty, 0, kCFAllocatorNull);
}
