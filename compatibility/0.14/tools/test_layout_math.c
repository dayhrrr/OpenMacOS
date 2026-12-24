/* Host-side checks for the Word r38 layout formulas. Runs on Linux gcc. */
#include <math.h>
#include <stdio.h>

static int fails = 0;
static void expect(int cond, const char *msg) {
    if (cond) printf("PASS %s\n", msg);
    else { printf("FAIL %s\n", msg); fails++; }
}

static int is_cell_sentinel(double d) { return !isfinite(d) || d >= 9000.0; }

int main(void) {
    /* PureDarwin -[NSCell cellSize] returns this IEEE value. */
    double sentinel = 10000.0;
    expect(is_cell_sentinel(sentinel), "10000 is treated as sentinel");
    expect(!is_cell_sentinel(22.0), "22pt control height is not sentinel");

    /* NSSplitView ratio = available / sum(widths). sum==0 => Inf/NaN. */
    double sum = 0.0;
    double available = 800.0;
    double ratio = available / sum;
    expect(!isfinite(ratio), "zero-width split produces non-finite ratio");
    double even = floor((available - 1.0) / 2.0);
    expect(even > 2.0 && isfinite(even), "even distribute fallback is finite");

    /* NaN frames must be rejected. */
    double nanw = ratio * 10.0;
    expect(!isfinite(nanw), "NaN width stays non-finite without sanitizer");

    printf("%s fails=%d\n", fails ? "LAYOUT_MATH_FAIL" : "LAYOUT_MATH_OK", fails);
    return fails ? 1 : 0;
}
