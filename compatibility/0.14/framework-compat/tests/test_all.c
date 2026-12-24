#include "omw_compat.h"
#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static int g_fail = 0;
static int g_pass = 0;

#define CHECK(cond, msg) do { \
    if (cond) { g_pass++; } \
    else { g_fail++; fprintf(stderr, "FAIL: %s\n", msg); } \
} while (0)

static int64_t times2(int64_t v, void *ctx) { (void)ctx; return v * 2; }

typedef struct { int64_t last; int n; int done; } sink_state;
static void on_recv(void *ctx, const void *value) {
    sink_state *s = ctx;
    s->last = *(const int64_t *)value;
    s->n++;
}
static void on_done(void *ctx, int failed) { ((sink_state *)ctx)->done = failed ? -1 : 1; }

static int g_obs = 0;
static void on_obs(void *ctx, const char *key) { (void)ctx; (void)key; g_obs++; }

int main(void) {
    /* CoreGraphics */
    omw_rect a = omw_rect_make(0, 0, 10, 10);
    omw_rect b = omw_rect_make(5, 5, 10, 10);
    CHECK(omw_rect_contains_point(a, omw_point_make(3, 3)), "rect contains");
    CHECK(omw_rect_intersects(a, b), "rect intersects");
    omw_rect u = omw_rect_union(a, b);
    CHECK(u.size.width == 15 && u.size.height == 15, "rect union");
    omw_affine t = omw_affine_translate(omw_affine_identity(), 4, 6);
    omw_point p = omw_point_apply_affine(omw_point_make(1, 1), t);
    CHECK(p.x == 5 && p.y == 7, "affine translate");
    omw_affine inv;
    CHECK(omw_affine_invert(t, &inv), "affine invert");
    omw_point q = omw_point_apply_affine(p, inv);
    CHECK(fabs(q.x - 1) < 1e-9 && fabs(q.y - 1) < 1e-9, "affine invert roundtrip");

    /* CoreAnimation */
    omw_layer *root = omw_layer_create();
    omw_layer *child = omw_layer_create();
    omw_layer_set_name(root, "root");
    omw_layer_set_name(child, "child");
    omw_layer_set_bounds(root, omw_rect_make(0, 0, 100, 100));
    omw_layer_set_position(root, omw_point_make(50, 50));
    omw_layer_set_bounds(child, omw_rect_make(0, 0, 20, 20));
    omw_layer_set_position(child, omw_point_make(10, 10));
    omw_layer_set_opacity(root, 0.5f);
    omw_layer_set_opacity(child, 0.5f);
    omw_layer_add_sublayer(root, child);
    CHECK(omw_layer_sublayer_count(root) == 1, "layer sublayers");
    CHECK(fabs(omw_layer_presentation_opacity(child) - 0.25f) < 1e-6, "nested opacity");
    omw_rect cf = omw_layer_frame(child);
    CHECK(cf.size.width == 20 && cf.size.height == 20, "layer frame size");
    omw_layer_destroy(root);

    /* CoreText */
    omw_text_layout_in tin = {"Hello world from OpenMac", 10, 40, 12};
    omw_text_layout_out tout;
    CHECK(omw_text_layout(&tin, &tout) == 0 && tout.line_count >= 2, "text wraps");
    CHECK(omw_text_advance("Hi", 10) == 10, "text advance");

    /* PDF */
    uint8_t *pdfbytes = NULL;
    size_t pdflen = 0;
    CHECK(omw_pdf_build_minimal("Hello PDF", &pdfbytes, &pdflen) == 0, "pdf build");
    omw_pdf *pdf = omw_pdf_open_mem(pdfbytes, pdflen);
    CHECK(pdf != NULL, "pdf open");
    CHECK(omw_pdf_page_count(pdf) == 1, "pdf page count");
    omw_rect box;
    CHECK(omw_pdf_page_box(pdf, 0, &box) == 0 && box.size.width == 612, "pdf mediabox");
    char *txt = omw_pdf_page_text(pdf, 0);
    CHECK(txt && strstr(txt, "Hello PDF"), "pdf text extract");
    free(txt);
    omw_pdf_close(pdf);
    free(pdfbytes);

    /* UTI */
    CHECK(omw_uttype_for_extension("png") && strcmp(omw_uttype_for_extension("png")->identifier, "public.png") == 0, "uti png");
    CHECK(omw_uttype_conforms("public.png", "public.image"), "uti conforms");
    CHECK(omw_uttype_for_mime("application/pdf") != NULL, "uti mime");

    /* EventKit */
    omw_event_store *store = omw_event_store_create();
    omw_event ev;
    memset(&ev, 0, sizeof(ev));
    strcpy(ev.title, "Standup");
    ev.start = 1000;
    ev.end = 2000;
    CHECK(omw_event_store_save(store, &ev) == 0 && ev.identifier[0], "event save");
    omw_event got[4];
    CHECK(omw_event_store_fetch(store, 0, 1500, got, 4) == 1, "event fetch");
    CHECK(omw_event_store_remove(store, ev.identifier) == 0, "event remove");
    CHECK(omw_event_store_event_count(store) == 0, "event count");
    omw_event_store_destroy(store);

    /* MapKit */
    omw_coord c = {0, 0};
    omw_mappoint mp = omw_map_point_for_coord(c);
    omw_coord back = omw_coord_for_map_point(mp);
    CHECK(fabs(back.latitude) < 1e-6 && fabs(back.longitude) < 1e-6, "map roundtrip");
    CHECK(omw_map_points_per_meter(0) > 6.0 && omw_map_points_per_meter(0) < 8.0, "map points per meter");
    omw_region rg = {{37.77, -122.42}, 0.2, 0.2};
    CHECK(omw_region_contains(rg, (omw_coord){37.77, -122.42}), "region contains");

    /* Keychain */
    omw_keychain_set_path("/tmp/omw-test-keychain.db");
    remove("/tmp/omw-test-keychain.db");
    omw_keychain_set_path("/tmp/omw-test-keychain.db");
    CHECK(omw_keychain_add("svc", "acct", "secret", 6) == 0, "keychain add");
    omw_keychain_item item;
    CHECK(omw_keychain_find("svc", "acct", &item) == 0 && item.secret_len == 6, "keychain find");
    omw_keychain_item_free(&item);
    CHECK(omw_keychain_update("svc", "acct", "next", 4) == 0, "keychain update");
    CHECK(omw_keychain_delete("svc", "acct") == 0, "keychain delete");

    /* Combine */
    sink_state ss = {0};
    omw_publisher *just = omw_just_i64(21);
    omw_publisher *mapped = omw_map_i64(just, times2, NULL);
    omw_subscription *sub = omw_sink_i64(mapped, on_recv, on_done, &ss);
    CHECK(ss.n == 1 && ss.last == 42 && ss.done == 1, "combine just+map");
    omw_subscription_cancel(sub);
    omw_publisher_release(mapped);
    omw_publisher_release(just);
    sink_state ps = {0};
    omw_publisher *pass = omw_passthrough_i64();
    omw_sink_i64(pass, on_recv, on_done, &ps);
    omw_passthrough_send(pass, 7);
    omw_passthrough_complete(pass);
    CHECK(ps.n == 1 && ps.last == 7 && ps.done == 1, "combine passthrough");
    omw_publisher_release(pass);

    /* SwiftUI layout */
    omw_view *stack = omw_view_stack(OMW_VIEW_VSTACK, 4);
    omw_view_add_child(stack, omw_view_text("Hello", 10));
    omw_view_add_child(stack, omw_view_text("World", 10));
    omw_size fit = omw_view_fitting_size(stack, omw_size_make(200, 200));
    CHECK(fit.height > 20, "swiftui vstack height");
    omw_view_layout(stack, omw_rect_make(0, 0, 200, 200));
    CHECK(omw_view_frame_rect(stack).size.width == 200, "swiftui layout width");
    omw_view_destroy(stack);

    /* Observation */
    omw_observable *ob = omw_observable_create();
    omw_observable_subscribe(ob, on_obs, NULL);
    omw_observable_set(ob, "title", "Doc");
    CHECK(strcmp(omw_observable_get(ob, "title"), "Doc") == 0 && g_obs == 1, "observation notify");
    omw_observable_destroy(ob);

    /* WAV */
    uint8_t *wav = NULL;
    size_t wavlen = 0;
    CHECK(omw_wav_build_silence(1, 8000, 16, 0.5, &wav, &wavlen) == 0, "wav build");
    omw_wav_info wi;
    CHECK(omw_wav_parse(wav, wavlen, &wi) == 0 && fabs(wi.duration - 0.5) < 0.01, "wav parse");
    free(wav);

    /* Foundation */
    char name[64];
    CHECK(omw_person_name_format("Ada", "", "Lovelace", name, sizeof(name)) == 0 &&
          strcmp(name, "Ada Lovelace") == 0, "person name");
    int done = 0;
    CHECK(omw_extension_complete(&done) == 0 && done == 1, "extension complete");

    /* Network */
    omw_nw_path path;
    CHECK(omw_nw_path_snapshot(&path) == 0 && path.satisfied, "nw path");

    /* Accessibility */
    omw_ax *win = omw_ax_create("AXWindow", "Main");
    omw_ax *btn = omw_ax_create("AXButton", "OK");
    omw_ax_set_frame(win, omw_rect_make(0, 0, 100, 100));
    omw_ax_set_frame(btn, omw_rect_make(10, 10, 20, 10));
    omw_ax_add_child(win, btn);
    CHECK(omw_ax_hit_test(win, omw_point_make(15, 12)) == btn, "ax hit button");
    omw_ax_destroy(win);

    /* WebKit history */
    omw_web_history *h = omw_web_history_create();
    omw_web_history_load(h, "https://a.example", "A");
    omw_web_history_load(h, "https://b.example", "B");
    CHECK(omw_web_history_can_go_back(h), "wk canGoBack");
    omw_web_history_go_back(h);
    CHECK(strcmp(omw_web_history_url(h), "https://a.example") == 0, "wk goBack");
    CHECK(omw_web_history_can_go_forward(h), "wk canGoForward");
    omw_web_history_destroy(h);

    /* CoreImage */
    uint8_t px[4] = {10, 20, 30, 255};
    omw_ci_invert_rgba(px, 1);
    CHECK(px[0] == 245 && px[1] == 235 && px[2] == 225, "ci invert");
    omw_ci_grayscale_rgba(px, 1);
    CHECK(px[0] == px[1] && px[1] == px[2], "ci gray");

    /* CoreVideo */
    omw_cvpixel *cv = omw_cvpixel_create(8, 4, 4);
    CHECK(cv && omw_cvpixel_bytes_per_row(cv) == 32, "cv pixel");
    CHECK(omw_cvpixel_lock(cv) == 0 && omw_cvpixel_unlock(cv) == 0, "cv lock");
    omw_cvpixel_destroy(cv);

    /* Metal */
    omw_mtl_device *dev = omw_mtl_device_create();
    omw_mtl_buffer *srcb = omw_mtl_buffer_create(dev, 8);
    omw_mtl_buffer *dstb = omw_mtl_buffer_create(dev, 8);
    memcpy(omw_mtl_buffer_contents(srcb), "abcdefg", 8);
    omw_mtl_queue *mq = omw_mtl_queue_create(dev);
    CHECK(omw_mtl_blit_copy(mq, srcb, dstb, 8) == 0 &&
          memcmp(omw_mtl_buffer_contents(dstb), "abcdefg", 8) == 0, "metal blit");
    omw_mtl_queue_destroy(mq);
    omw_mtl_buffer_destroy(srcb);
    omw_mtl_buffer_destroy(dstb);
    omw_mtl_device_destroy(dev);

    /* SceneKit */
    omw_scn_node *scene = omw_scn_node_create("root");
    omw_scn_node *cube = omw_scn_node_create("cube");
    omw_scn_node_set_position(cube, 1, 2, 3);
    omw_scn_node_add_child(scene, cube);
    omw_float x, y, z;
    omw_scn_node_position(omw_scn_child_named(scene, "cube"), &x, &y, &z);
    CHECK(x == 1 && y == 2 && z == 3, "scn position");
    omw_scn_node_destroy(scene);

    /* JavaScriptCore-lite */
    double js = 0;
    CHECK(omw_js_eval_number("6*7", &js) == 0 && js == 42, "js 6*7");
    CHECK(omw_js_eval_number("(1+2)*3", &js) == 0 && js == 9, "js parens");

    printf("%d passed, %d failed\n", g_pass, g_fail);
    return g_fail ? 1 : 0;
}
