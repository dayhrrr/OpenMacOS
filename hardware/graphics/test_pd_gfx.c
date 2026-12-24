/* SPDX-License-Identifier: BSD-3-Clause-Clear */
#include "pd_gfx.h"
#include <assert.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static void test_pci_match(void) {
    struct pd_pci_id acer = { 0x1002, 0x1506, 0x1025, 0x1654 };
    struct pd_pci_id other = { 0x1002, 0x164e, 0x1025, 0x1654 };
    assert(pd_gfx_is_radeon_610m(&acer));
    assert(pd_gfx_is_acer_a315_24p_gpu(&acer));
    assert(!pd_gfx_is_radeon_610m(&other));
    printf("[PASS] test_pci_match (1002:1506 Radeon 610M, Acer 1025:1654)\n");
}

static void test_classify(void) {
    assert(pd_gfx_classify(true, true, true, false) == PD_GFX_PATH_AMDGPU);
    assert(pd_gfx_classify(true, false, false, false) == PD_GFX_PATH_AMDGPU_NOFW);
    assert(pd_gfx_classify(false, false, false, true) == PD_GFX_PATH_LLVMPIPE);
    assert(pd_gfx_classify(false, false, false, false) == PD_GFX_PATH_UEFI_GOP);
    assert(strcmp(pd_gfx_path_name(PD_GFX_PATH_AMDGPU), "amdgpu") == 0);
    printf("[PASS] test_classify (amdgpu / missing firmware / llvmpipe / GOP)\n");
}

static void test_damage_present(void) {
    uint32_t front[16 * 8];
    uint32_t back[16 * 8];
    memset(front, 0, sizeof(front));
    struct pd_compositor c;
    assert(pd_compositor_init(&c, 16, 8, front, back) == 0);
    pd_compositor_fill(&c, 0xff112233U);
    uint32_t copied = pd_compositor_present(&c);
    assert(copied == 16U * 8U);
    assert(front[0] == 0xff112233U);

    uint32_t tile[4] = { 1, 2, 3, 4 };
    pd_compositor_blit(&c, tile, 2, 2, 2, 2, 2);
    copied = pd_compositor_present(&c);
    assert(copied == 4U); /* only the 2x2 damage rect is copied */
    assert(front[2 * 16 + 2] == 1U);
    assert(front[3 * 16 + 3] == 4U);
    assert(front[0] == 0xff112233U); /* undamaged pixels stay put */
    assert(pd_compositor_present(&c) == 0U); /* empty damage is a no-op */
    printf("[PASS] test_damage_present (full fill then 2x2 damage copy)\n");
}

int main(void) {
    test_pci_match();
    test_classify();
    test_damage_present();
    printf("ALL 3 GRAPHICS HOST TEST SUITES PASSED!\n");
    return 0;
}
