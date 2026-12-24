#include "mt7902_hw.h"
#include <stdio.h>
#include <stdlib.h>

static uint8_t *slurp(const char *path, size_t *out_len) {
    FILE *f = fopen(path, "rb");
    if (!f) return NULL;
    fseek(f, 0, SEEK_END);
    long sz = ftell(f);
    fseek(f, 0, SEEK_SET);
    uint8_t *buf = (uint8_t *)malloc((size_t)sz);
    if (!buf) { fclose(f); return NULL; }
    *out_len = fread(buf, 1, (size_t)sz, f);
    fclose(f);
    return buf;
}

/* Usage: verify_real_fw [patch_mcu.bin] [ram_code.bin]
 * Defaults: $MT7902_FW_DIR/{WIFI_MT7902_patch_mcu_1_1_hdr.bin,WIFI_RAM_CODE_MT7902_1.bin}
 * (firmware blobs come from upstream linux-firmware and are not in this repository), else the
 * original author path under /workspace/openmacos-work/parallel-mt7902/out/Library/Firmware/mediatek/. */
int main(int argc, char **argv) {
    static char patch_buf[4096], fw_buf[4096];
    const char *fw_dir = getenv("MT7902_FW_DIR");
    const char *patch_path = "/workspace/openmacos-work/parallel-mt7902/out/Library/Firmware/mediatek/WIFI_MT7902_patch_mcu_1_1_hdr.bin";
    const char *fw_path    = "/workspace/openmacos-work/parallel-mt7902/out/Library/Firmware/mediatek/WIFI_RAM_CODE_MT7902_1.bin";
    if (fw_dir && *fw_dir) {
        snprintf(patch_buf, sizeof patch_buf, "%s/WIFI_MT7902_patch_mcu_1_1_hdr.bin", fw_dir);
        snprintf(fw_buf, sizeof fw_buf, "%s/WIFI_RAM_CODE_MT7902_1.bin", fw_dir);
        patch_path = patch_buf;
        fw_path = fw_buf;
    }
    if (argc > 1) patch_path = argv[1];
    if (argc > 2) fw_path = argv[2];
    size_t plen = 0, flen = 0;
    uint8_t *pbuf = slurp(patch_path, &plen);
    uint8_t *fbuf = slurp(fw_path, &flen);
    if (!pbuf || !fbuf) { fprintf(stderr, "Failed to read firmware files: %s, %s\n(pass paths as arguments or set MT7902_FW_DIR)\n", patch_path, fw_path); return 1; }

    struct mt7902_patch_parsed pp;
    mt7902_status_t st1 = mt7902_parse_rom_patch(pbuf, plen, &pp);
    printf("ROM Patch parse status=%d len=%zu platform='%s' build_date='%s' hw_sw_ver=0x%08x regions=%u\n",
           st1, plen, pp.platform, pp.build_date, pp.hw_sw_ver, pp.n_regions);
    for (uint32_t i = 0; i < pp.n_regions; i++) {
        printf("  patch region[%u]: file_ofs=0x%x target=0x%08x len=%u dl_mode=0x%08x\n",
               i, pp.regions[i].file_offset, pp.regions[i].target_addr, pp.regions[i].len, pp.regions[i].dl_mode);
    }

    struct mt7902_fw_parsed fp;
    mt7902_status_t st2 = mt7902_parse_ram_fw(fbuf, flen, &fp);
    printf("RAM FW parse status=%d len=%zu chip_id=0x%02x eco=0x%02x fw_ver='%s' build_date='%s' regions=%u override=0x%08x\n",
           st2, flen, fp.chip_id, fp.eco_code, fp.fw_ver, fp.build_date, fp.n_regions, fp.override_addr);
    for (uint32_t i = 0; i < fp.n_regions; i++) {
        printf("  fw region[%u]: file_ofs=0x%x target=0x%08x len=%u dl_mode=0x%08x type=%u\n",
               i, fp.regions[i].file_offset, fp.regions[i].target_addr, fp.regions[i].len, fp.regions[i].dl_mode, fp.regions[i].type);
    }

    free(pbuf);
    free(fbuf);
    return (st1 == MT7902_OK && st2 == MT7902_OK) ? 0 : 2;
}
