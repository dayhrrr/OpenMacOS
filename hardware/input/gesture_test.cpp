// Host tests for the recovered Acer touchpad gesture translator.
#include "PDTouchpadGestures.h"
#include <cstdio>
#include <cstdlib>

static int g_fails = 0;
static void expect(bool cond, const char *msg) {
    if (!cond) {
        std::fprintf(stderr, "FAIL %s\n", msg);
        g_fails++;
    } else {
        std::printf("PASS %s\n", msg);
    }
}

static PDTPFrame one(unsigned id, int x, int y, unsigned long long t) {
    PDTPFrame f{};
    f.count = 1;
    f.timeNS = t;
    f.contacts[0] = {id, x, y};
    return f;
}

static PDTPOutput step1(PDTPState *s, unsigned id, int x, int y, unsigned long long t) {
    PDTPFrame f = one(id, x, y, t);
    return pdTouchpadStep(s, &f);
}

int main() {
    PDTPState s{};
    auto o = step1(&s, 1, 1000, 1000, 10);
    expect(o.dx == 0 && o.dy == 0, "first contact anchors");

    o = step1(&s, 1, 1000 + 6554, 1000 + 6554, 20);
    expect(o.dx > 0 && o.dy > 0, "single finger right and down");

    s = {};
    step1(&s, 1, 20000, 20000, 10);
    o = step1(&s, 1, 20000 - 6554, 20000 - 6554, 20);
    expect(o.dx < 0 && o.dy < 0, "single finger left and up");

    o = step1(&s, 1, 20000 - 6554, 20000 - 6554, 30);
    expect(o.dx == 0 && o.dy == 0, "stationary frame no motion");

    PDTPFrame two{};
    two.count = 2;
    two.timeNS = 40;
    two.contacts[0] = {1, 10000, 10000};
    two.contacts[1] = {2, 20000, 10000};
    o = pdTouchpadStep(&s, &two);
    expect(o.dx == 0 && o.dy == 0 && o.scrollV == 0, "second finger anchors, no cursor jump");

    two.timeNS = 50;
    two.contacts[0].y = 8000;
    two.contacts[1].y = 8000;
    o = pdTouchpadStep(&s, &two);
    expect(o.dx == 0 && o.dy == 0 && o.scrollV != 0, "two finger vertical scroll");

    two.timeNS = 60;
    two.contacts[0].x = 12000;
    two.contacts[1].x = 22000;
    o = pdTouchpadStep(&s, &two);
    expect(o.scrollH != 0 && o.dx == 0, "two finger horizontal scroll");

    two.timeNS = 70;
    two.contacts[0] = {2, 22000, 8000};
    two.contacts[1] = {1, 12000, 8000};
    o = pdTouchpadStep(&s, &two);
    expect(o.dx == 0 && o.scrollH == 0, "contact slot reorder stable");

    two.timeNS = 80;
    two.contacts[0].id = 9;
    o = pdTouchpadStep(&s, &two);
    expect(o.dx == 0 && o.scrollV == 0, "finger identity change anchors");

    o = step1(&s, 1, 12000, 8000, 90);
    expect(o.dx == 0, "lifting one finger anchors");

    PDTPFrame none{};
    none.timeNS = 100;
    o = pdTouchpadStep(&s, &none);
    expect(s.count == 0, "lifting all clears state");

    o = step1(&s, 3, 5000, 5000, 110);
    expect(o.dx == 0, "recontact anchors");

    o = step1(&s, 3, 8000, 5000, 110 + 200000000ULL);
    expect(o.dx == 0, "simulated resume gap anchors");

    o = step1(&s, 3, 8000 + 3000, 5000, 110 + 200000000ULL + 10);
    expect(o.dx > 0, "motion after simulated resume");

    o = step1(&s, 3, 8000 + 3000 + 20000, 5000, 110 + 200000000ULL + 20);
    expect(o.dx == 0, "large coordinate discontinuity rejected");

    PDTPFrame bad = one(3, 70000, 0, 400);
    o = pdTouchpadStep(&s, &bad);
    expect(s.count == 0, "out of range frame resets");

    s = {};
    step1(&s, 1, 1000, 1000, 1);
    two.count = 2;
    two.timeNS = 2;
    two.contacts[0] = {1, 1000, 1000};
    two.contacts[1] = {1, 2000, 1000};
    o = pdTouchpadStep(&s, &two);
    expect(s.count == 0, "duplicate contact IDs rejected");

    PDTPFrame three{};
    three.count = 3;
    three.invalid = false;
    three.timeNS = 3;
    o = pdTouchpadStep(&s, &three);
    expect(s.count == 0, "three contacts rejected for gestures");

    s = {};
    step1(&s, 1, 1000, 1000, 1);
    PDTPFrame cancel = one(1, 1500, 1000, 2);
    cancel.invalid = true;
    pdTouchpadStep(&s, &cancel);
    expect(s.count == 0, "cancel resets state");

    s = {};
    step1(&s, 1, 1000, 1000, 50);
    o = step1(&s, 1, 2000, 1000, 40);
    expect(o.dx == 0, "backwards timestamps reanchor");

    s = {};
    step1(&s, 1, 0, 0, 1);
    int acc = 0;
    for (int i = 1; i <= 20; i++) {
        o = step1(&s, 1, i * 100, 0, 1 + (unsigned long long)i);
        acc += o.dx;
    }
    expect(acc > 0, "subpixel accumulation");

    if (g_fails) {
        std::fprintf(stderr, "%d gesture tests failed\n", g_fails);
        return 1;
    }
    std::printf("21/21 synthetic gesture tests passed\n");
    return 0;
}
