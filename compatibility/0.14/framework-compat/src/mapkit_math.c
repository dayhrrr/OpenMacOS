#include "omw_compat.h"
#include <math.h>

/* Public MapKit world size: 2^28 map points span the equator. */
static const double kWorld = 268435456.0;
static const double kEarthCircumference = 40075016.685578488;

omw_mappoint omw_map_point_for_coord(omw_coord c) {
    omw_mappoint p;
    p.x = (c.longitude + 180.0) / 360.0 * kWorld;
    double lat = c.latitude;
    if (lat > 85.05112878) lat = 85.05112878;
    if (lat < -85.05112878) lat = -85.05112878;
    double s = sin(lat * M_PI / 180.0);
    p.y = (0.5 - log((1 + s) / (1 - s)) / (4 * M_PI)) * kWorld;
    return p;
}

omw_coord omw_coord_for_map_point(omw_mappoint p) {
    omw_coord c;
    c.longitude = p.x / kWorld * 360.0 - 180.0;
    double n = M_PI - 2.0 * M_PI * p.y / kWorld;
    c.latitude = 180.0 / M_PI * atan(0.5 * (exp(n) - exp(-n)));
    return c;
}

double omw_meters_per_map_point(double latitude) {
    double m = cos(latitude * M_PI / 180.0);
    if (m < 0.01) m = 0.01;
    return (kEarthCircumference * m) / kWorld;
}

double omw_map_points_per_meter(double latitude) {
    return 1.0 / omw_meters_per_map_point(latitude);
}

double omw_map_meters_between(omw_mappoint a, omw_mappoint b) {
    omw_coord ca = omw_coord_for_map_point(a);
    omw_coord cb = omw_coord_for_map_point(b);
    double lat = (ca.latitude + cb.latitude) * 0.5;
    double dx = (a.x - b.x) * omw_meters_per_map_point(lat);
    double dy = (a.y - b.y) * omw_meters_per_map_point(lat);
    return sqrt(dx * dx + dy * dy);
}

bool omw_region_contains(omw_region region, omw_coord c) {
    double dlat = fabs(c.latitude - region.center.latitude);
    double dlon = fabs(c.longitude - region.center.longitude);
    if (dlon > 180) dlon = 360 - dlon;
    return dlat <= region.lat_delta * 0.5 && dlon <= region.lon_delta * 0.5;
}
