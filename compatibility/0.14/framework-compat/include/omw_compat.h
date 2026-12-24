/*
 * OpenMacOS clean-room compatibility engines.
 * Public API behaviour only; no Apple binaries or copyrighted sources.
 */
#ifndef OMW_COMPAT_H
#define OMW_COMPAT_H

#include <stddef.h>
#include <stdint.h>
#include <stdbool.h>

#ifdef __cplusplus
extern "C" {
#endif

/* ---------- CoreGraphics geometry ---------- */
typedef double omw_float;
typedef struct { omw_float x, y; } omw_point;
typedef struct { omw_float width, height; } omw_size;
typedef struct { omw_point origin; omw_size size; } omw_rect;
typedef struct { omw_float a, b, c, d, tx, ty; } omw_affine;

omw_point omw_point_make(omw_float x, omw_float y);
omw_size omw_size_make(omw_float w, omw_float h);
omw_rect omw_rect_make(omw_float x, omw_float y, omw_float w, omw_float h);
omw_rect omw_rect_standardize(omw_rect r);
bool omw_rect_contains_point(omw_rect r, omw_point p);
bool omw_rect_intersects(omw_rect a, omw_rect b);
omw_rect omw_rect_intersection(omw_rect a, omw_rect b);
omw_rect omw_rect_union(omw_rect a, omw_rect b);
omw_rect omw_rect_inset(omw_rect r, omw_float dx, omw_float dy);
omw_rect omw_rect_offset(omw_rect r, omw_float dx, omw_float dy);
bool omw_rect_is_empty(omw_rect r);
omw_affine omw_affine_identity(void);
omw_affine omw_affine_translate(omw_affine t, omw_float tx, omw_float ty);
omw_affine omw_affine_scale(omw_affine t, omw_float sx, omw_float sy);
omw_affine omw_affine_rotate(omw_affine t, omw_float radians);
omw_affine omw_affine_concat(omw_affine a, omw_affine b);
bool omw_affine_invert(omw_affine t, omw_affine *out);
omw_point omw_point_apply_affine(omw_point p, omw_affine t);
omw_rect omw_rect_apply_affine(omw_rect r, omw_affine t);
bool omw_affine_is_identity(omw_affine t);

/* ---------- CoreAnimation / QuartzCore layer tree ---------- */
typedef struct omw_layer omw_layer;
omw_layer *omw_layer_create(void);
void omw_layer_destroy(omw_layer *layer);
void omw_layer_set_bounds(omw_layer *layer, omw_rect bounds);
omw_rect omw_layer_bounds(const omw_layer *layer);
void omw_layer_set_position(omw_layer *layer, omw_point position);
omw_point omw_layer_position(const omw_layer *layer);
void omw_layer_set_anchor(omw_layer *layer, omw_point anchor);
omw_point omw_layer_anchor(const omw_layer *layer);
void omw_layer_set_opacity(omw_layer *layer, float opacity);
float omw_layer_opacity(const omw_layer *layer);
float omw_layer_presentation_opacity(const omw_layer *layer);
void omw_layer_set_hidden(omw_layer *layer, bool hidden);
bool omw_layer_hidden(const omw_layer *layer);
void omw_layer_set_transform(omw_layer *layer, omw_affine t);
omw_affine omw_layer_transform(const omw_layer *layer);
omw_rect omw_layer_frame(const omw_layer *layer);
void omw_layer_add_sublayer(omw_layer *parent, omw_layer *child);
void omw_layer_remove_from_superlayer(omw_layer *layer);
omw_layer *omw_layer_superlayer(const omw_layer *layer);
size_t omw_layer_sublayer_count(const omw_layer *layer);
omw_layer *omw_layer_sublayer_at(const omw_layer *layer, size_t index);
omw_point omw_layer_convert_point_to(const omw_layer *layer, omw_point p, const omw_layer *target);
omw_layer *omw_layer_hit_test(omw_layer *layer, omw_point p);
void omw_layer_set_name(omw_layer *layer, const char *name);
const char *omw_layer_name(const omw_layer *layer);

/* ---------- CoreText-style layout ---------- */
typedef struct {
    const char *text;
    omw_float font_size;
    omw_float max_width;
    omw_float line_height;
} omw_text_layout_in;
typedef struct {
    size_t line_count;
    size_t glyph_count;
    omw_float used_width;
    omw_float used_height;
} omw_text_layout_out;
int omw_text_layout(const omw_text_layout_in *in, omw_text_layout_out *out);
omw_float omw_text_advance(const char *utf8, omw_float font_size);

/* ---------- PDF document ---------- */
typedef struct omw_pdf omw_pdf;
omw_pdf *omw_pdf_open_mem(const uint8_t *data, size_t len);
omw_pdf *omw_pdf_open_path(const char *path);
void omw_pdf_close(omw_pdf *pdf);
int omw_pdf_page_count(const omw_pdf *pdf);
int omw_pdf_page_box(const omw_pdf *pdf, int page_index, omw_rect *media);
char *omw_pdf_page_text(const omw_pdf *pdf, int page_index); /* malloc'd UTF-8 */
char *omw_pdf_document_text(const omw_pdf *pdf);
bool omw_pdf_is_encrypted(const omw_pdf *pdf);
int omw_pdf_build_minimal(const char *text, uint8_t **out, size_t *out_len);

/* ---------- Uniform Type Identifiers ---------- */
typedef struct {
    const char *identifier;
    const char *mime;
    const char *extension;
    const char *parent; /* conforms-to, or NULL */
} omw_uttype;
const omw_uttype *omw_uttype_find(const char *identifier);
const omw_uttype *omw_uttype_for_extension(const char *ext);
const omw_uttype *omw_uttype_for_mime(const char *mime);
bool omw_uttype_conforms(const char *identifier, const char *parent);
size_t omw_uttype_count(void);
const omw_uttype *omw_uttype_at(size_t index);

/* ---------- EventKit local store ---------- */
typedef struct omw_event_store omw_event_store;
typedef struct {
    char identifier[40];
    char calendar_id[40];
    char title[128];
    char location[128];
    double start; /* unix seconds */
    double end;
    bool all_day;
} omw_event;
typedef struct {
    char identifier[40];
    char title[128];
} omw_calendar;
omw_event_store *omw_event_store_create(void);
void omw_event_store_destroy(omw_event_store *store);
int omw_event_store_calendar_count(const omw_event_store *store);
int omw_event_store_get_calendar(const omw_event_store *store, int index, omw_calendar *out);
int omw_event_store_save(omw_event_store *store, omw_event *event); /* assigns identifier if empty */
int omw_event_store_remove(omw_event_store *store, const char *identifier);
int omw_event_store_fetch(const omw_event_store *store, double start, double end,
                          omw_event *out, int cap);
int omw_event_store_event_count(const omw_event_store *store);

/* ---------- MapKit math ---------- */
typedef struct { double latitude, longitude; } omw_coord;
typedef struct { double x, y; } omw_mappoint;
typedef struct { omw_coord center; omw_float lat_delta, lon_delta; } omw_region;
omw_mappoint omw_map_point_for_coord(omw_coord c);
omw_coord omw_coord_for_map_point(omw_mappoint p);
double omw_map_points_per_meter(double latitude);
double omw_meters_per_map_point(double latitude);
double omw_map_meters_between(omw_mappoint a, omw_mappoint b);
bool omw_region_contains(omw_region region, omw_coord c);

/* ---------- Keychain (file-backed generic passwords) ---------- */
typedef struct {
    char service[128];
    char account[128];
    char *secret; /* malloc'd */
    size_t secret_len;
} omw_keychain_item;
int omw_keychain_set_path(const char *path);
int omw_keychain_add(const char *service, const char *account, const void *secret, size_t len);
int omw_keychain_find(const char *service, const char *account, omw_keychain_item *out);
int omw_keychain_update(const char *service, const char *account, const void *secret, size_t len);
int omw_keychain_delete(const char *service, const char *account);
void omw_keychain_item_free(omw_keychain_item *item);

/* ---------- Combine-style runtime ---------- */
typedef struct omw_publisher omw_publisher;
typedef struct omw_subscription omw_subscription;
typedef void (*omw_receive_fn)(void *ctx, const void *value);
typedef void (*omw_complete_fn)(void *ctx, int failed);
omw_publisher *omw_just_i64(int64_t value);
omw_publisher *omw_passthrough_i64(void);
omw_publisher *omw_map_i64(omw_publisher *src, int64_t (*fn)(int64_t, void *), void *ctx);
omw_subscription *omw_sink_i64(omw_publisher *pub, omw_receive_fn recv, omw_complete_fn done, void *ctx);
void omw_passthrough_send(omw_publisher *pub, int64_t value);
void omw_passthrough_complete(omw_publisher *pub);
void omw_subscription_cancel(omw_subscription *sub);
void omw_publisher_release(omw_publisher *pub);

/* ---------- SwiftUI layout ---------- */
typedef enum {
    OMW_VIEW_TEXT = 1,
    OMW_VIEW_VSTACK,
    OMW_VIEW_HSTACK,
    OMW_VIEW_ZSTACK,
    OMW_VIEW_SPACER,
    OMW_VIEW_PADDING,
    OMW_VIEW_FRAME
} omw_view_kind;
typedef struct omw_view omw_view;
omw_view *omw_view_text(const char *text, omw_float font_size);
omw_view *omw_view_stack(omw_view_kind kind, omw_float spacing);
omw_view *omw_view_spacer(void);
omw_view *omw_view_padding(omw_view *child, omw_float pad);
omw_view *omw_view_frame(omw_view *child, omw_float w, omw_float h);
void omw_view_add_child(omw_view *parent, omw_view *child);
void omw_view_layout(omw_view *root, omw_rect bounds);
omw_size omw_view_fitting_size(omw_view *root, omw_size proposed);
omw_rect omw_view_frame_rect(const omw_view *view);
void omw_view_destroy(omw_view *view);
omw_view_kind omw_view_kind_of(const omw_view *view);
const char *omw_view_text_value(const omw_view *view);
int omw_view_child_count(const omw_view *view);
omw_view *omw_view_child_at(omw_view *view, int index);

/* SwiftUI-style State holding one integer. */
typedef struct omw_state omw_state;
omw_state *omw_state_i64(int64_t value);
int64_t omw_state_get(const omw_state *state);
void omw_state_set(omw_state *state, int64_t value);
void omw_state_destroy(omw_state *state);

/* ---------- Observation ---------- */
typedef struct omw_observable omw_observable;
typedef void (*omw_observe_fn)(void *ctx, const char *keypath);
omw_observable *omw_observable_create(void);
void omw_observable_destroy(omw_observable *obj);
int omw_observable_set(omw_observable *obj, const char *key, const char *value);
const char *omw_observable_get(const omw_observable *obj, const char *key);
int omw_observable_subscribe(omw_observable *obj, omw_observe_fn fn, void *ctx);
void omw_observable_unsubscribe_all(omw_observable *obj);

/* ---------- AVFoundation WAV ---------- */
typedef struct {
    uint16_t channels;
    uint32_t sample_rate;
    uint16_t bits_per_sample;
    uint32_t data_bytes;
    double duration;
} omw_wav_info;
int omw_wav_parse(const uint8_t *data, size_t len, omw_wav_info *out);
int omw_wav_build_silence(uint16_t channels, uint32_t rate, uint16_t bits,
                          double seconds, uint8_t **out, size_t *out_len);

/* ---------- Foundation helpers ---------- */
int omw_person_name_format(const char *given, const char *middle, const char *family,
                           char *out, size_t cap);
int omw_extension_complete(int *completed_flag);

/* ---------- Network path ---------- */
typedef struct {
    bool satisfied;
    bool expensive;
    bool constrained;
    int interface_count;
    char primary[32];
} omw_nw_path;
int omw_nw_path_snapshot(omw_nw_path *out);

/* ---------- Accessibility tree ---------- */
typedef struct omw_ax omw_ax;
omw_ax *omw_ax_create(const char *role, const char *label);
void omw_ax_destroy(omw_ax *el);
void omw_ax_add_child(omw_ax *parent, omw_ax *child);
void omw_ax_set_frame(omw_ax *el, omw_rect frame);
omw_rect omw_ax_frame(const omw_ax *el);
const char *omw_ax_role(const omw_ax *el);
const char *omw_ax_label(const omw_ax *el);
size_t omw_ax_child_count(const omw_ax *el);
omw_ax *omw_ax_child_at(const omw_ax *el, size_t i);
omw_ax *omw_ax_hit_test(omw_ax *root, omw_point p);

/* ---------- WebKit navigation history ---------- */
typedef struct omw_web_history omw_web_history;
omw_web_history *omw_web_history_create(void);
void omw_web_history_destroy(omw_web_history *h);
int omw_web_history_load(omw_web_history *h, const char *url, const char *title);
int omw_web_history_go_back(omw_web_history *h);
int omw_web_history_go_forward(omw_web_history *h);
bool omw_web_history_can_go_back(const omw_web_history *h);
bool omw_web_history_can_go_forward(const omw_web_history *h);
const char *omw_web_history_url(const omw_web_history *h);
const char *omw_web_history_title(const omw_web_history *h);
size_t omw_web_history_count(const omw_web_history *h);

/* ---------- CoreImage CPU filters ---------- */
int omw_ci_invert_rgba(uint8_t *pixels, size_t count);
int omw_ci_grayscale_rgba(uint8_t *pixels, size_t count);
int omw_ci_brightness_rgba(uint8_t *pixels, size_t count, float delta);

/* ---------- CoreVideo pixel buffers ---------- */
typedef struct omw_cvpixel omw_cvpixel;
omw_cvpixel *omw_cvpixel_create(size_t width, size_t height, size_t bytes_per_pixel);
void omw_cvpixel_destroy(omw_cvpixel *buf);
void *omw_cvpixel_base(omw_cvpixel *buf);
size_t omw_cvpixel_width(const omw_cvpixel *buf);
size_t omw_cvpixel_height(const omw_cvpixel *buf);
size_t omw_cvpixel_bytes_per_row(const omw_cvpixel *buf);
int omw_cvpixel_lock(omw_cvpixel *buf);
int omw_cvpixel_unlock(omw_cvpixel *buf);

/* ---------- Metal CPU device ---------- */
typedef struct omw_mtl_device omw_mtl_device;
typedef struct omw_mtl_buffer omw_mtl_buffer;
typedef struct omw_mtl_queue omw_mtl_queue;
omw_mtl_device *omw_mtl_device_create(void);
void omw_mtl_device_destroy(omw_mtl_device *dev);
const char *omw_mtl_device_name(const omw_mtl_device *dev);
omw_mtl_buffer *omw_mtl_buffer_create(omw_mtl_device *dev, size_t length);
void omw_mtl_buffer_destroy(omw_mtl_buffer *buf);
void *omw_mtl_buffer_contents(omw_mtl_buffer *buf);
size_t omw_mtl_buffer_length(const omw_mtl_buffer *buf);
omw_mtl_queue *omw_mtl_queue_create(omw_mtl_device *dev);
void omw_mtl_queue_destroy(omw_mtl_queue *q);
int omw_mtl_blit_copy(omw_mtl_queue *q, omw_mtl_buffer *src, omw_mtl_buffer *dst, size_t n);

/* ---------- SceneKit node tree ---------- */
typedef struct omw_scn_node omw_scn_node;
omw_scn_node *omw_scn_node_create(const char *name);
void omw_scn_node_destroy(omw_scn_node *node);
void omw_scn_node_add_child(omw_scn_node *parent, omw_scn_node *child);
void omw_scn_node_set_position(omw_scn_node *node, omw_float x, omw_float y, omw_float z);
void omw_scn_node_position(const omw_scn_node *node, omw_float *x, omw_float *y, omw_float *z);
size_t omw_scn_node_child_count(const omw_scn_node *node);
omw_scn_node *omw_scn_child_at(const omw_scn_node *node, size_t i);
omw_scn_node *omw_scn_child_named(omw_scn_node *node, const char *name);
const char *omw_scn_node_name(const omw_scn_node *node);

/* ---------- JavaScriptCore-lite (arithmetic + string concat) ---------- */
int omw_js_eval_number(const char *expr, double *out);
int omw_js_eval_string(const char *expr, char *out, size_t cap);

/* ---------- CoreGraphics bitmap context ---------- */
typedef struct omw_cgctx omw_cgctx;
omw_cgctx *omw_cg_bitmap_create(size_t width, size_t height);
void omw_cg_bitmap_destroy(omw_cgctx *ctx);
uint8_t *omw_cg_bitmap_pixels(omw_cgctx *ctx);
size_t omw_cg_bitmap_width(const omw_cgctx *ctx);
size_t omw_cg_bitmap_height(const omw_cgctx *ctx);
void omw_cg_set_rgb(omw_cgctx *ctx, float r, float g, float b);
void omw_cg_fill_rect(omw_cgctx *ctx, omw_rect r);
void omw_cg_stroke_rect(omw_cgctx *ctx, omw_rect r);
void omw_cg_draw_text(omw_cgctx *ctx, const char *text, omw_float x, omw_float y, omw_float size);

/* ---------- PDF rendering ---------- */
int omw_pdf_render_page(const omw_pdf *pdf, int page_index, omw_cgctx *ctx);

/* ---------- AVFoundation PCM playback buffer ---------- */
typedef struct omw_audio_player omw_audio_player;
omw_audio_player *omw_audio_open_wav(const uint8_t *data, size_t len);
void omw_audio_destroy(omw_audio_player *p);
int omw_audio_play(omw_audio_player *p);
void omw_audio_pause(omw_audio_player *p);
void omw_audio_stop(omw_audio_player *p);
int omw_audio_read_frames(omw_audio_player *p, int16_t *out, int frames);
double omw_audio_duration(const omw_audio_player *p);
double omw_audio_current_time(const omw_audio_player *p);

/* ---------- HTML / WebKit document ---------- */
typedef struct {
    char title[128];
    char *text; /* malloc'd visible text */
} omw_html_doc;
int omw_html_parse(const char *html, omw_html_doc *out);
void omw_html_doc_free(omw_html_doc *doc);

/* ---------- NaturalLanguage ---------- */
int omw_nl_detect_language(const char *text, char *lang_out, size_t cap);
int omw_nl_tokenize(const char *text, char *tokens_out, size_t cap);

/* ---------- DataDetection ---------- */
int omw_data_detect(const char *text, char *out, size_t cap);

/* ---------- QuickLook thumbnail ---------- */
int omw_ql_thumbnail_rgba(const char *path_or_uti, const uint8_t *data, size_t len,
                          uint8_t *rgba, size_t width, size_t height);

/* ---------- ColorSync ICC ---------- */
typedef struct {
    char magic[5];
    char color_space[5];
    uint32_t size;
    uint32_t version;
} omw_icc_info;
int omw_icc_parse(const uint8_t *data, size_t len, omw_icc_info *out);

/* ---------- CoreMotion / telephony honest hardware status ---------- */
typedef struct {
    bool available;
    double x, y, z;
} omw_accel;
int omw_motion_accelerometer(omw_accel *out);
int omw_telephony_available(void);

/* ---------- LinkPresentation ---------- */
int omw_link_metadata(const char *html, char *title, size_t tcap, char *desc, size_t dcap);

/* ---------- GameplayKit RNG ---------- */
typedef struct omw_gk_rng omw_gk_rng;
omw_gk_rng *omw_gk_rng_create(uint64_t seed);
void omw_gk_rng_destroy(omw_gk_rng *rng);
uint64_t omw_gk_rng_next(omw_gk_rng *rng);
int omw_gk_rng_int(omw_gk_rng *rng, int lo, int hi);

/* ---------- Background task token ---------- */
int omw_bgtask_begin(const char *name, uint64_t *token);
int omw_bgtask_end(uint64_t token);

/* ---------- User notifications local store ---------- */
int omw_notify_post(const char *title, const char *body);
int omw_notify_count(void);
const char *omw_notify_title_at(int index);

/* ---------- Local stores for offline frameworks ---------- */
int omw_account_add(const char *username, const char *type);
int omw_account_count(void);
const char *omw_account_username_at(int i);
int omw_contact_add(const char *given, const char *family);
int omw_contact_count(void);
const char *omw_contact_name_at(int i);
int omw_health_add_sample(const char *type, double value);
int omw_health_count(void);
int omw_home_add_accessory(const char *name);
int omw_home_count(void);
int omw_pass_add(const char *serial, const char *desc);
int omw_pass_count(void);
int omw_cloudkit_available(void);
int omw_pushkit_available(void);
int omw_storekit_available(void);
int omw_networkext_status(char *out, size_t cap);
int omw_social_compose(const char *service, const char *text);
int omw_shazam_available(void);
int omw_musickit_available(void);
int omw_translation_available(void);
int omw_fileprovider_list(const char *path, char *out, size_t cap);
int omw_multipeer_available(void);
int omw_replaykit_available(void);
int omw_screencapture_allowed(void);

/* ---------- Software window / GPU presentation ---------- */
int omw_present_layers(omw_layer *root, omw_cgctx *fb);
int omw_present_ppm_bytes(omw_cgctx *fb, uint8_t **out, size_t *len);

/* ---------- SwiftUI hosting runtime ---------- */
typedef struct omw_swiftui_host omw_swiftui_host;
omw_swiftui_host *omw_swiftui_host_create(omw_float width, omw_float height);
void omw_swiftui_host_destroy(omw_swiftui_host *h);
void omw_swiftui_host_set_root(omw_swiftui_host *h, omw_view *root);
int omw_swiftui_host_render(omw_swiftui_host *h);
omw_cgctx *omw_swiftui_host_framebuffer(omw_swiftui_host *h);
int omw_gpu_present(omw_cgctx *fb, uint8_t **ppm, size_t *len);

#ifdef __cplusplus
}
#endif

#endif /* OMW_COMPAT_H */
