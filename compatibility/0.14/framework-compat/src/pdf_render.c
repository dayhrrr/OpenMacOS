#include "omw_compat.h"
#include <stdlib.h>
#include <string.h>

int omw_pdf_render_page(const omw_pdf *pdf, int page_index, omw_cgctx *ctx) {
    if (!pdf || !ctx) return -1;
    omw_rect box;
    if (omw_pdf_page_box(pdf, page_index, &box) != 0) return -1;
    omw_cg_set_rgb(ctx, 1, 1, 1);
    omw_cg_fill_rect(ctx, omw_rect_make(0, 0, (omw_float)omw_cg_bitmap_width(ctx),
                                        (omw_float)omw_cg_bitmap_height(ctx)));
    omw_cg_set_rgb(ctx, 0, 0, 0);
    omw_cg_stroke_rect(ctx, omw_rect_make(2, 2, (omw_float)omw_cg_bitmap_width(ctx) - 4,
                                          (omw_float)omw_cg_bitmap_height(ctx) - 4));
    char *text = omw_pdf_page_text(pdf, page_index);
    if (text) {
        omw_cg_draw_text(ctx, text, 12, 20, 14);
        free(text);
    }
    (void)box;
    return 0;
}
