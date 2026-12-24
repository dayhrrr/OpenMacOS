/* Clean-room EventKit with a local in-memory calendar store.
 * Authorization is granted for the local store; there is no Apple CalendarAgent.
 */
#import <Foundation/Foundation.h>
#include "omw_compat.h"

NSString * const EKEventStoreChangedNotification = @"EKEventStoreChangedNotification";
NSString * const EKErrorDomain = @"EKErrorDomain";

@interface EKSource : NSObject
@property (readonly) NSString *title;
@property (readonly) NSString *sourceIdentifier;
@end
@implementation EKSource
- (NSString *)title { return @"OpenMac Local"; }
- (NSString *)sourceIdentifier { return @"OpenMac.Local"; }
@end

@interface EKCalendar : NSObject
@property (copy) NSString *title;
@property (copy) NSString *calendarIdentifier;
@property (strong) EKSource *source;
@end
@implementation EKCalendar
@end

@interface EKEvent : NSObject
@property (copy) NSString *title;
@property (copy) NSString *location;
@property (strong) NSDate *startDate;
@property (strong) NSDate *endDate;
@property (getter=isAllDay) BOOL allDay;
@property (strong) EKCalendar *calendar;
@property (copy) NSString *eventIdentifier;
+ (instancetype)eventWithEventStore:(id)store;
@end
@implementation EKEvent
+ (instancetype)eventWithEventStore:(id)store { (void)store; return [[self alloc] init]; }
@end

@interface EKAlarm : NSObject
@property NSTimeInterval relativeOffset;
+ (instancetype)alarmWithRelativeOffset:(NSTimeInterval)offset;
@end
@implementation EKAlarm
+ (instancetype)alarmWithRelativeOffset:(NSTimeInterval)offset {
    EKAlarm *a = [[self alloc] init];
    a.relativeOffset = offset;
    return a;
}
@end

@interface EKEventStore : NSObject {
    omw_event_store *_store;
    EKSource *_source;
    EKCalendar *_calendar;
}
- (NSArray *)calendarsForEntityType:(NSUInteger)t;
- (NSArray *)eventsMatchingPredicate:(NSPredicate *)p;
- (NSPredicate *)predicateForEventsWithStartDate:(NSDate *)s endDate:(NSDate *)e calendars:(NSArray *)c;
- (BOOL)saveEvent:(EKEvent *)event span:(NSInteger)span error:(NSError **)err;
- (BOOL)removeEvent:(EKEvent *)event span:(NSInteger)span error:(NSError **)err;
@end

@implementation EKEventStore
- (instancetype)init {
    self = [super init];
    if (self) {
        _store = omw_event_store_create();
        _source = [[EKSource alloc] init];
        _calendar = [[EKCalendar alloc] init];
        omw_calendar c;
        omw_event_store_get_calendar(_store, 0, &c);
        _calendar.title = [NSString stringWithUTF8String:c.title];
        _calendar.calendarIdentifier = [NSString stringWithUTF8String:c.identifier];
        _calendar.source = _source;
    }
    return self;
}
- (void)dealloc {
    omw_event_store_destroy(_store);
}
+ (NSInteger)authorizationStatusForEntityType:(NSUInteger)t {
    (void)t;
    return 3; /* EKAuthorizationStatusAuthorized */
}
- (void)requestAccessToEntityType:(NSUInteger)t completion:(void (^)(BOOL, NSError *))completion {
    (void)t;
    if (completion) completion(YES, nil);
}
- (void)requestFullAccessToEventsWithCompletion:(void (^)(BOOL, NSError *))completion {
    if (completion) completion(YES, nil);
}
- (void)requestFullAccessToRemindersWithCompletion:(void (^)(BOOL, NSError *))completion {
    if (completion) completion(YES, nil);
}
- (NSArray *)sources { return @[ _source ]; }
- (NSArray *)calendarsForEntityType:(NSUInteger)t { (void)t; return @[ _calendar ]; }
- (EKCalendar *)defaultCalendarForNewEvents { return _calendar; }
- (NSPredicate *)predicateForEventsWithStartDate:(NSDate *)s endDate:(NSDate *)e calendars:(NSArray *)c {
    return [NSPredicate predicateWithBlock:^BOOL(EKEvent *ev, NSDictionary *b) {
        (void)b;
        if (s && [ev.endDate compare:s] == NSOrderedAscending) return NO;
        if (e && [ev.startDate compare:e] == NSOrderedDescending) return NO;
        if (c.count && ev.calendar && ![c containsObject:ev.calendar]) return NO;
        return YES;
    }];
}
- (NSArray *)eventsMatchingPredicate:(NSPredicate *)p {
    NSMutableArray *out = [NSMutableArray array];
    omw_event buf[256];
    int n = omw_event_store_fetch(_store, -1e18, 1e18, buf, 256);
    for (int i = 0; i < n; i++) {
        EKEvent *ev = [EKEvent eventWithEventStore:self];
        ev.title = [NSString stringWithUTF8String:buf[i].title];
        ev.location = [NSString stringWithUTF8String:buf[i].location];
        ev.startDate = [NSDate dateWithTimeIntervalSince1970:buf[i].start];
        ev.endDate = [NSDate dateWithTimeIntervalSince1970:buf[i].end];
        ev.allDay = buf[i].all_day;
        ev.eventIdentifier = [NSString stringWithUTF8String:buf[i].identifier];
        ev.calendar = _calendar;
        if (!p || [p evaluateWithObject:ev]) [out addObject:ev];
    }
    return out;
}
- (BOOL)saveEvent:(EKEvent *)event span:(NSInteger)span error:(NSError **)err {
    (void)span;
    if (!event.startDate || !event.endDate) {
        if (err) *err = [NSError errorWithDomain:EKErrorDomain code:1 userInfo:@{NSLocalizedDescriptionKey: @"missing dates"}];
        return NO;
    }
    omw_event rec;
    memset(&rec, 0, sizeof(rec));
    if (event.eventIdentifier) strncpy(rec.identifier, event.eventIdentifier.UTF8String, 39);
    if (event.title) strncpy(rec.title, event.title.UTF8String, 127);
    if (event.location) strncpy(rec.location, event.location.UTF8String, 127);
    rec.start = event.startDate.timeIntervalSince1970;
    rec.end = event.endDate.timeIntervalSince1970;
    rec.all_day = event.allDay;
    if (omw_event_store_save(_store, &rec) != 0) {
        if (err) *err = [NSError errorWithDomain:EKErrorDomain code:2 userInfo:@{}];
        return NO;
    }
    event.eventIdentifier = [NSString stringWithUTF8String:rec.identifier];
    event.calendar = event.calendar ?: _calendar;
    [[NSNotificationCenter defaultCenter] postNotificationName:EKEventStoreChangedNotification object:self];
    return YES;
}
- (BOOL)removeEvent:(EKEvent *)event span:(NSInteger)span error:(NSError **)err {
    (void)span;
    if (!event.eventIdentifier || omw_event_store_remove(_store, event.eventIdentifier.UTF8String) != 0) {
        if (err) *err = [NSError errorWithDomain:EKErrorDomain code:3 userInfo:@{}];
        return NO;
    }
    [[NSNotificationCenter defaultCenter] postNotificationName:EKEventStoreChangedNotification object:self];
    return YES;
}
@end
