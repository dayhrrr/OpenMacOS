/* Clean-room MapKit: real map-point math, annotation storage, region tests.
 * No Apple Maps tiles or search services.
 */
#import <Foundation/Foundation.h>
#import <AppKit/AppKit.h>
#include "omw_compat.h"

typedef struct {
    double latitude;
    double longitude;
} CLLocationCoordinate2D;

NSString * const MKErrorDomain = @"MKErrorDomain";
NSString * const MKMapViewDefaultAnnotationViewReuseIdentifier = @"MKMapViewDefaultAnnotationViewReuseIdentifier";
NSString * const MKMapViewDefaultClusterAnnotationViewReuseIdentifier = @"MKMapViewDefaultClusterAnnotationViewReuseIdentifier";

double MKMapPointsPerMeterAtLatitude(double latitude) { return omw_map_points_per_meter(latitude); }
double MKMetersPerMapPointAtLatitude(double latitude) { return omw_meters_per_map_point(latitude); }

@interface MKPointAnnotation : NSObject
@property (copy) NSString *title;
@property (copy) NSString *subtitle;
@property CLLocationCoordinate2D coordinate;
@end
@implementation MKPointAnnotation
@end

@interface MKPlacemark : NSObject
@property (copy) NSString *title;
@property CLLocationCoordinate2D coordinate;
- (instancetype)initWithCoordinate:(CLLocationCoordinate2D)c addressDictionary:(NSDictionary *)d;
@end
@implementation MKPlacemark
- (instancetype)initWithCoordinate:(CLLocationCoordinate2D)c addressDictionary:(NSDictionary *)d {
    self = [super init];
    if (self) { _coordinate = c; (void)d; }
    return self;
}
@end

@interface MKMapItem : NSObject
@property (copy) NSString *name;
@property (strong) MKPlacemark *placemark;
+ (MKMapItem *)mapItemForCurrentLocation;
@end
@implementation MKMapItem
+ (MKMapItem *)mapItemForCurrentLocation { return [[self alloc] init]; }
+ (BOOL)openMapsWithItems:(NSArray *)items launchOptions:(NSDictionary *)opts {
    (void)items; (void)opts; return NO;
}
@end

@interface MKMapView : NSView {
    NSMutableArray *_annotations;
    BOOL _zoomEnabled;
    BOOL _scrollEnabled;
}
@property (weak) id delegate;
@property BOOL zoomEnabled;
@property BOOL scrollEnabled;
@property NSUInteger mapType;
- (void)addAnnotation:(id<NSObject>)annotation;
- (void)removeAnnotation:(id)annotation;
- (NSArray *)annotations;
@end

@implementation MKMapView
- (instancetype)initWithFrame:(NSRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        _annotations = [NSMutableArray array];
        _zoomEnabled = YES;
        _scrollEnabled = YES;
    }
    return self;
}
- (instancetype)init { return [self initWithFrame:NSZeroRect]; }
- (NSArray *)annotations { return [_annotations copy]; }
- (void)addAnnotation:(id)annotation { if (annotation) [_annotations addObject:annotation]; }
- (void)addAnnotations:(NSArray *)anns { if (anns) [_annotations addObjectsFromArray:anns]; }
- (void)removeAnnotation:(id)annotation { if (annotation) [_annotations removeObject:annotation]; }
- (void)removeAnnotations:(NSArray *)anns { if (anns) [_annotations removeObjectsInArray:anns]; }
@end

@interface MKUserLocation : NSObject
@property (copy) NSString *title;
@end
@implementation MKUserLocation
- (instancetype)init { self = [super init]; if (self) _title = @"Current Location"; return self; }
@end

@interface MKLocalSearchRequest : NSObject
@property (copy) NSString *naturalLanguageQuery;
@end
@implementation MKLocalSearchRequest
@end

@interface MKLocalSearch : NSObject
@property (readonly, getter=isSearching) BOOL searching;
@end
@implementation MKLocalSearch
- (instancetype)initWithRequest:(MKLocalSearchRequest *)req { (void)req; return [self init]; }
- (void)startWithCompletionHandler:(void (^)(id, NSError *))handler {
    if (handler) handler(nil, [NSError errorWithDomain:MKErrorDomain code:1
        userInfo:@{NSLocalizedDescriptionKey: @"Apple Maps search is unavailable; local MapKit math still works"}]);
}
- (void)cancel {}
@end
