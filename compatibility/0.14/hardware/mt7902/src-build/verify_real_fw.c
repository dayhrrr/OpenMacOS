/* SPDX-License-Identifier: BSD-3-Clause-Clear */
/*
 * Parse user-supplied MT7902 firmware blobs. Firmware is never stored in git.
 *
 * Usage:
 *   verify_real_fw [patch_mcu.bin] [ram_code.bin] [bt_ram.bin]
 * Defaults: search MT7902_FW_DIR, /Library/Firmware/mediatek, ./firmware/mediatek,
 * /lib/firmware/mediatek. There is no hardcoded author workspace path.
 */
#include "mt7902_hw.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

int main(int argc, char **argv) {
    char patch_path[4096], fw_path[4096], bt_path[4096];
    const char *patch = NULL, *fw = NULL, *bt = NULL;

    if (argc > 1) {
        patch = argv[1];
    } else if (mt7902_fw_search_paths("WIFI_MT7902_patch_mcu_1_1_hdr.bin",
                                      patch_path, sizeof patch_path) == MT7902_OK) {
        patch = patch_path;
    }
    if (argc > 2) {
        fw = argv[2];
    } else if (mt7902_fw_search_paths("WIFI_RAM_CODE_MT7902_1.bin",
                                      fw_path, sizeof fw_path) == MT7902_OK) {
        fw = fw_path;
    }
    if (argc > 3) {
        bt = argv[3];
    } else if (mt7902_fw_search_paths("BT_RAM_CODE_MT7902_1_1_hdr.bin",
                                      bt_path, sizeof bt_path) == MT7902_OK) {
        bt = bt_path;
    }

    if (!patch || !fw) {
        fprintf(stderr,
                "Failed to locate MT7902 Wi-Fi firmware.\n"
                "Pass paths as arguments or set MT7902_FW_DIR to a directory that contains\n"
                "WIFI_MT7902_patch_mcu_1_1_hdr.bin and WIFI_RAM_CODE_MT7902_1.bin\n"
                "from upstream linux-firmware (not redistributed here).\n");
        return 1;
    }

    struct mt7902_fw_bundle bundle;
    memset(&bundle, 0, sizeof(bundle));

    /* Reuse the directory loader when both files share a directory via argv is optional. */
    FILE *pf = fopen(patch, "rb");
    FILE *ff = fopen(fw, "rb");
    if (!pf || !ff) {
        fprintf(stderr, "Failed to read firmware files: %s, %s\n", patch, fw);
        if (pf) fclose(pf);
        if (ff) fclose(ff);
        return 1;
    }
    fseek(pf, 0, SEEK_END); long psz = ftell(pf); rewind(pf);
    fseek(ff, 0, SEEK_END); long fsz = ftell(ff); rewind(ff);
    uint8_t *pbuf = (uint8_t *)malloc((size_t)psz);
    uint8_t *fbuf = (uint8_t *)malloc((size_t)fsz);
    if (!pbuf || !fbuf || fread(pbuf, 1, (size_t)psz, pf) != (size_t)psz ||
        fread(fbuf, 1, (size_t)fsz, ff) != (size_t)fsz) {
        fprintf(stderr, "Short read of firmware files\n");
        free(pbuf); free(fbuf); fclose(pf); fclose(ff);
        return 1;
    }
    fclose(pf);
    fclose(ff);

    struct mt7902_patch_parsed pp;
    mt7902_status_t st1 = mt7902_parse_rom_patch(pbuf, (size_t)psz, &pp);
    printf("ROM Patch parse status=%d len=%ld platform='%s' build_date='%s' hw_sw_ver=0x%08x regions=%u\n",
           st1, psz, pp.platform, pp.build_date, pp.hw_sw_ver, pp.n_regions);
    for (uint32_t i = 0; i < pp.n_regions; i++) {
        printf("  patch region[%u]: file_ofs=0x%x target=0x%08x len=%u dl_mode=0x%08x\n",
               i, pp.regions[i].file_offset, pp.regions[i].target_addr,
               pp.regions[i].len, pp.regions[i].dl_mode);
    }

    struct mt7902_fw_parsed fp;
    mt7902_status_t st2 = mt7902_parse_ram_fw(fbuf, (size_t)fsz, &fp);
    printf("RAM FW parse status=%d len=%ld chip_id=0x%02x eco=0x%02x fw_ver='%s' build_date='%s' regions=%u override=0x%08x\n",
           st2, fsz, fp.chip_id, fp.eco_code, fp.fw_ver, fp.build_date, fp.n_regions, fp.override_addr);
    uint32_t nondl = 0U;
    for (uint32_t i = 0; i < fp.n_regions; i++) {
        printf("  fw region[%u]: file_ofs=0x%x target=0x%08x len=%u dl_mode=0x%08x type=%u non_dl=%u\n",
               i, fp.regions[i].file_offset, fp.regions[i].target_addr, fp.regions[i].len,
               fp.regions[i].dl_mode, fp.regions[i].type, fp.regions[i].non_dl ? 1U : 0U);
        if (fp.regions[i].non_dl)
            nondl++;
    }
    printf("RAM FW downloadable regions=%u skipped_non_dl=%u\n", fp.n_regions - nondl, nondl);

    mt7902_status_t st3 = MT7902_OK;
    if (bt) {
        FILE *bf = fopen(bt, "rb");
        if (!bf) {
            fprintf(stderr, "Failed to read BT firmware: %s\n", bt);
            st3 = MT7902_ERR_NO_FW;
        } else {
            fseek(bf, 0, SEEK_END); long bsz = ftell(bf); rewind(bf);
            uint8_t *bbuf = (uint8_t *)malloc((size_t)bsz);
            if (!bbuf || fread(bbuf, 1, (size_t)bsz, bf) != (size_t)bsz) {
                st3 = MT7902_ERR_FW_FORMAT;
            } else {
                st3 = mt7902_parse_bt_fw(bbuf, (size_t)bsz);
                printf("BT FW parse status=%d len=%ld usb_match_acer=13d3:3594\n", st3, bsz);
            }
            free(bbuf);
            fclose(bf);
        }
    } else {
        printf("BT FW not found (optional). Expected BT_RAM_CODE_MT7902_1_1_hdr.bin\n");
    }

    free(pbuf);
    free(fbuf);
    mt7902_free_firmware(&bundle);
    return (st1 == MT7902_OK && st2 == MT7902_OK && st3 == MT7902_OK) ? 0 : 2;
}
