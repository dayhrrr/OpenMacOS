/* File-backed generic-password keychain. Not Apple's securityd. */
#include "omw_compat.h"
#include <CoreFoundation/CoreFoundation.h>
#include <stdlib.h>
#include <string.h>

enum { errSecSuccess = 0, errSecItemNotFound = -25300, errSecDuplicateItem = -25299, errSecParam = -50 };

int SecItemAdd(CFDictionaryRef attributes, CFTypeRef *result) {
    (void)result;
    if (!attributes) return errSecParam;
    CFStringRef svc = CFDictionaryGetValue(attributes, CFSTR("svce"));
    CFStringRef acct = CFDictionaryGetValue(attributes, CFSTR("acct"));
    CFDataRef data = CFDictionaryGetValue(attributes, CFSTR("v_Data"));
    if (!svc || !acct || !data) return errSecParam;
    char s[128], a[128];
    if (!CFStringGetCString(svc, s, sizeof(s), kCFStringEncodingUTF8)) return errSecParam;
    if (!CFStringGetCString(acct, a, sizeof(a), kCFStringEncodingUTF8)) return errSecParam;
    int rc = omw_keychain_add(s, a, CFDataGetBytePtr(data), (size_t)CFDataGetLength(data));
    if (rc == -2) return errSecDuplicateItem;
    return rc == 0 ? errSecSuccess : errSecParam;
}

int SecItemCopyMatching(CFDictionaryRef query, CFTypeRef *result) {
    if (!query || !result) return errSecParam;
    CFStringRef svc = CFDictionaryGetValue(query, CFSTR("svce"));
    CFStringRef acct = CFDictionaryGetValue(query, CFSTR("acct"));
    if (!svc || !acct) return errSecParam;
    char s[128], a[128];
    CFStringGetCString(svc, s, sizeof(s), kCFStringEncodingUTF8);
    CFStringGetCString(acct, a, sizeof(a), kCFStringEncodingUTF8);
    omw_keychain_item item;
    if (omw_keychain_find(s, a, &item) != 0) return errSecItemNotFound;
    *result = CFDataCreate(kCFAllocatorDefault, (const UInt8 *)item.secret, (CFIndex)item.secret_len);
    omw_keychain_item_free(&item);
    return errSecSuccess;
}

int SecItemUpdate(CFDictionaryRef query, CFDictionaryRef attributes) {
    if (!query || !attributes) return errSecParam;
    CFStringRef svc = CFDictionaryGetValue(query, CFSTR("svce"));
    CFStringRef acct = CFDictionaryGetValue(query, CFSTR("acct"));
    CFDataRef data = CFDictionaryGetValue(attributes, CFSTR("v_Data"));
    if (!svc || !acct || !data) return errSecParam;
    char s[128], a[128];
    CFStringGetCString(svc, s, sizeof(s), kCFStringEncodingUTF8);
    CFStringGetCString(acct, a, sizeof(a), kCFStringEncodingUTF8);
    return omw_keychain_update(s, a, CFDataGetBytePtr(data), (size_t)CFDataGetLength(data)) == 0
        ? errSecSuccess : errSecItemNotFound;
}

int SecItemDelete(CFDictionaryRef query) {
    if (!query) return errSecParam;
    CFStringRef svc = CFDictionaryGetValue(query, CFSTR("svce"));
    CFStringRef acct = CFDictionaryGetValue(query, CFSTR("acct"));
    if (!svc || !acct) return errSecParam;
    char s[128], a[128];
    CFStringGetCString(svc, s, sizeof(s), kCFStringEncodingUTF8);
    CFStringGetCString(acct, a, sizeof(a), kCFStringEncodingUTF8);
    return omw_keychain_delete(s, a) == 0 ? errSecSuccess : errSecItemNotFound;
}
