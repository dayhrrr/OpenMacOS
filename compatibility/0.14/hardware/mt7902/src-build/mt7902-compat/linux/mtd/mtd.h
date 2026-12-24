/* Stub <linux/mtd/mtd.h> for PCIe-only MT7902 (no MTD flash on x86_64 laptop) */
#ifndef _PD_MT7902_MTD_STUB_H
#define _PD_MT7902_MTD_STUB_H
#include <linux/err.h>
struct mtd_info { int dummy; };
static inline struct mtd_info *get_mtd_device_nm(const char *name) { (void)name; return ERR_PTR(-ENODEV); }
static inline void put_mtd_device(struct mtd_info *mtd) { (void)mtd; }
static inline int mtd_read(struct mtd_info *mtd, loff_t from, size_t len, size_t *retlen, u_char *buf) {
    (void)mtd; (void)from; (void)len; (void)buf; if (retlen) *retlen = 0; return -ENODEV;
}
#endif
