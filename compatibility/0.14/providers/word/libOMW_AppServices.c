#include <CoreFoundation/CoreFoundation.h>
#include <stdint.h>

int32_t PMCopyPPDData(void *printer, CFDataRef *ppdData)
{ (void)printer; if (ppdData) *ppdData = NULL; return -30873; }
int32_t PMGetCollate(void *printSettings, Boolean *collate)
{ (void)printSettings; if (collate) *collate = false; return 0; }
int32_t PMGetPageFormatExtendedData(void *pageFormat, uint32_t dataID, uint32_t *size, void *theData)
{ (void)pageFormat; (void)dataID; (void)theData; if (size) *size = 0; return -30873; }
int32_t PMPrinterCopyDescriptionURL(void *printer, CFStringRef descriptionType, CFURLRef *fileURL)
{ (void)printer; (void)descriptionType; if (fileURL) *fileURL = NULL; return -30873; }
