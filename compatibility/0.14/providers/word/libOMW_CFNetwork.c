#include <CoreFoundation/CoreFoundation.h>

CFReadStreamRef CFReadStreamCreateForHTTPRequest(CFAllocatorRef alloc, void *request)
{
    (void)alloc; (void)request;
    return NULL;
}

CFReadStreamRef CFReadStreamCreateForStreamedHTTPRequest(CFAllocatorRef alloc, void *requestHeaders, CFReadStreamRef requestBody)
{
    (void)alloc; (void)requestHeaders; (void)requestBody;
    return NULL;
}
