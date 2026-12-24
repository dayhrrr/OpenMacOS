#import <Foundation/Foundation.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

/* MetricKit */
@interface MXMetricManager : NSObject
+ (instancetype)sharedManager;
- (NSArray *)pastPayloads;
- (NSArray *)pastDiagnosticPayloads;
- (void)addSubscriber:(id)subscriber;
- (void)removeSubscriber:(id)subscriber;
@end
@interface MXDiagnostic : NSObject
- (NSData *)JSONRepresentation;
@end
@interface MXCrashDiagnostic : MXDiagnostic @end
@interface MXHangDiagnostic : MXDiagnostic @end
@interface MXCPUExceptionDiagnostic : MXDiagnostic @end
@interface MXDiskWriteExceptionDiagnostic : MXDiagnostic @end

/* SQLite3 */
typedef struct sqlite3 sqlite3;
typedef struct sqlite3_stmt sqlite3_stmt;
extern int sqlite3_open_v2(const char *filename, sqlite3 **ppDb, int flags, const char *zVfs);
extern int sqlite3_exec(sqlite3 *, const char *sql, int (*cb)(void*,int,char**,char**), void *, char **errmsg);
extern int sqlite3_prepare_v2(sqlite3 *, const char *zSql, int nByte, sqlite3_stmt **ppStmt, const char **pzTail);
extern int sqlite3_step(sqlite3_stmt *);
extern int sqlite3_column_int(sqlite3_stmt *, int iCol);
extern const unsigned char *sqlite3_column_text(sqlite3_stmt *, int iCol);
extern int sqlite3_finalize(sqlite3_stmt *);
extern int sqlite3_close_v2(sqlite3 *);

/* libxml2 */
extern void xmlInitParser(void);
extern void *xmlReadMemory(const char *buffer, int size, const char *URL, const char *encoding, int options);
extern void *xmlDocGetRootElement(void *doc);
extern void xmlFreeDoc(void *doc);

/* libSystem companion */
extern void *bsearch_b(const void *key, const void *base, size_t nel, size_t width, int (^compar)(const void *, const void *));
extern int iswascii(int wc);
extern int fesetround(int round);
extern void sys_icache_invalidate(void *start, size_t len);
extern const int sys_nerr;
/* vm_page_mask declared by mach/vm_page_size.h */

/* Accelerate companion */
typedef struct { void *data; unsigned long height, width; size_t rowBytes; } vBuf;
extern long vImagePremultiplyData_RGBA8888(const vBuf *src, const vBuf *dest, uint32_t flags);
extern long vImageUnpremultiplyData_RGBA8888(const vBuf *src, const vBuf *dest, uint32_t flags);
typedef struct { uint32_t s[4]; } vU128;
typedef struct { uint32_t s[8]; } vU256;
extern void vU128FullMultiply(const vU128 *a, const vU128 *b, vU256 *r);
extern void vU256Add(const vU256 *a, const vU256 *b, vU256 *r);

/* WebKit constants */
extern NSString * const WebActionNavigationTypeKey;
extern NSString * const WebElementLinkURLKey;

/* CoreML */
@interface MLDictionaryFeatureProvider : NSObject
- (instancetype)initWithDictionary:(NSDictionary *)d error:(NSError **)e;
- (id)featureValueForName:(NSString *)name;
@end

int main(void)
{
    @autoreleasepool {
        /* 1. MetricKit */
        MXMetricManager *mgr = [MXMetricManager sharedManager];
        if (!mgr || [[mgr pastPayloads] count] != 0 || [[mgr pastDiagnosticPayloads] count] != 0) {
            fprintf(stderr, "FAIL MetricKit\n"); return 1;
        }
        [mgr addSubscriber:mgr];
        [mgr removeSubscriber:mgr];
        MXCrashDiagnostic *cd = [[[MXCrashDiagnostic alloc] init] autorelease];
        if (!cd || ![cd JSONRepresentation]) { fprintf(stderr, "FAIL MXCrashDiagnostic\n"); return 1; }
        printf("OPENMAC_WORD_FIXTURE MetricKit PASS\n");

        /* 2. SQLite3 */
        sqlite3 *db = NULL;
        if (sqlite3_open_v2(":memory:", &db, 6 /* READWRITE|CREATE */, NULL) != 0 || !db) {
            fprintf(stderr, "FAIL sqlite3_open_v2\n"); return 2;
        }
        if (sqlite3_exec(db, "CREATE TABLE t(id INT, v TEXT); INSERT INTO t VALUES(42, 'word');", NULL, NULL, NULL) != 0) {
            fprintf(stderr, "FAIL sqlite3_exec\n"); return 2;
        }
        sqlite3_stmt *st = NULL;
        if (sqlite3_prepare_v2(db, "SELECT id, v FROM t;", -1, &st, NULL) != 0 || sqlite3_step(st) != 100) {
            fprintf(stderr, "FAIL sqlite3_step\n"); return 2;
        }
        int idVal = sqlite3_column_int(st, 0);
        const char *txt = (const char *)sqlite3_column_text(st, 1);
        if (idVal != 42 || !txt || strcmp(txt, "word") != 0) {
            fprintf(stderr, "FAIL sqlite3_column\n"); return 2;
        }
        sqlite3_finalize(st);
        sqlite3_close_v2(db);
        printf("OPENMAC_WORD_FIXTURE SQLite3 PASS\n");

        /* 3. libxml2 */
        xmlInitParser();
        const char *xml = "<document><p>Hello Word</p></document>";
        void *doc = xmlReadMemory(xml, (int)strlen(xml), "test.xml", NULL, 0);
        if (!doc || !xmlDocGetRootElement(doc)) { fprintf(stderr, "FAIL libxml2\n"); return 3; }
        xmlFreeDoc(doc);
        printf("OPENMAC_WORD_FIXTURE libxml2 PASS\n");

        /* 4. libSystem companion */
        int arr[4] = {10, 20, 30, 40};
        int key = 30;
        int *found = (int *)bsearch_b(&key, arr, 4, sizeof(int), ^int(const void *a, const void *b) {
            return *(const int *)a - *(const int *)b;
        });
        if (!found || *found != 30 || !iswascii('A') || iswascii(0x200) || vm_page_mask != 4095 || sys_nerr < 50) {
            fprintf(stderr, "FAIL libSystem\n"); return 4;
        }
        sys_icache_invalidate(arr, sizeof(arr));
        printf("OPENMAC_WORD_FIXTURE libSystem PASS\n");

        /* 5. Accelerate companion */
        uint8_t px[4] = {200, 100, 50, 128}, outPx[4] = {0};
        vBuf sb = {px, 1, 1, 4}, dbuf = {outPx, 1, 1, 4};
        if (vImagePremultiplyData_RGBA8888(&sb, &dbuf, 0) != 0 || outPx[0] < 99 || outPx[0] > 101) {
            fprintf(stderr, "FAIL vImage\n"); return 5;
        }
        vU128 a = {{3, 0, 0, 0}}, b = {{7, 0, 0, 0}};
        vU256 prod = {{0}};
        vU128FullMultiply(&a, &b, &prod);
        if (prod.s[0] != 21) { fprintf(stderr, "FAIL vU128\n"); return 5; }
        printf("OPENMAC_WORD_FIXTURE Accelerate PASS\n");

        /* 6. WebKit + CoreML */
        if (![WebActionNavigationTypeKey isEqualToString:@"WebActionNavigationTypeKey"] ||
            ![WebElementLinkURLKey isEqualToString:@"WebElementLinkURLKey"]) {
            fprintf(stderr, "FAIL WebKit\n"); return 6;
        }
        MLDictionaryFeatureProvider *fp = [[[MLDictionaryFeatureProvider alloc] initWithDictionary:@{@"k": @"v"} error:nil] autorelease];
        if (![[fp featureValueForName:@"k"] isEqualToString:@"v"]) {
            fprintf(stderr, "FAIL CoreML\n"); return 6;
        }
        printf("OPENMAC_WORD_FIXTURE WebKit+CoreML PASS\n");
    }
    printf("OPENMAC_WORD_FIXTURE ALL PASS\n");
    return 0;
}
