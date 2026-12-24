/* SPDX-License-Identifier: BSD-3-Clause-Clear */
/*
 * PureDarwin fbsdkpi / linuxkpi (Linux 6.14/7.0) compatibility pre-include
 * for upstream openwrt/mt76 (MT7902, Linux 7.0/7.1 mac80211).
 */
#ifndef _PD_MT7902_PRE_H
#define _PD_MT7902_PRE_H

#include <linux/kconfig.h>
#include <linux/ctype.h>
#include <linux/delay.h>
#include <linux/interrupt.h>
#include <linux/kthread.h>
#include <linux/pci.h>
#include <linux/skbuff.h>
#include <net/mac80211.h>

#ifndef RFSTOPPED
#define RFSTOPPED (1 << 17)
#endif

#ifndef EREMOTEIO
#define EREMOTEIO EIO
#endif

#ifndef L1_CACHE_ALIGN
#define L1_CACHE_ALIGN(x) (((x) + 63UL) & ~63UL)
#endif

#ifndef isalpha
static inline int isalpha(int c) {
    return (c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z');
}
#endif

#ifndef IEEE80211_DEFAULT_AIRTIME_WEIGHT
#define IEEE80211_DEFAULT_AIRTIME_WEIGHT 256
#endif

#ifndef NL80211_IFTYPE_NAN_DATA
#define NL80211_IFTYPE_NAN_DATA 13
#endif

#ifndef CFG80211_NAN_SCHED_NUM_TIME_SLOTS
#define CFG80211_NAN_SCHED_NUM_TIME_SLOTS 32
#endif

#ifndef CFG80211_NAN_MAX_PEER_MAPS
#define CFG80211_NAN_MAX_PEER_MAPS 4
#endif

#ifndef NL80211_EXT_FEATURE_SECURE_NAN
#define NL80211_EXT_FEATURE_SECURE_NAN 75
#endif

#ifndef ENVIRON_ANY
#define ENVIRON_ANY ' '
#endif

#ifndef IEEE80211_HT_PARAM_CHA_SEC_NONE
#define IEEE80211_HT_PARAM_CHA_SEC_NONE  0x00
#define IEEE80211_HT_PARAM_CHA_SEC_ABOVE 0x01
#define IEEE80211_HT_PARAM_CHA_SEC_BELOW 0x03
#endif

#ifndef kthread_should_park
static inline bool kthread_should_park(void) { return false; }
static inline void kthread_parkme(void) { }
static inline int  kthread_park(struct task_struct *k) { (void)k; return 0; }
static inline void kthread_unpark(struct task_struct *k) { (void)k; }
#endif

static inline int __skb_pad(struct sk_buff *skb, int pad, bool free_on_error) {
    int ntail = skb->data_len + pad - (skb->end - skb->tail);
    if (ntail <= 0) {
        memset(skb_tail_pointer(skb), 0, pad);
        return 0;
    }
    if (pskb_expand_head(skb, 0, ntail, GFP_ATOMIC) != 0) {
        if (free_on_error)
            kfree_skb(skb);
        return -ENOMEM;
    }
    memset(skb_tail_pointer(skb), 0, pad);
    return 0;
}

static inline bool ieee80211_txq_aql_pending(struct ieee80211_hw *hw, struct ieee80211_txq *txq) {
    (void)hw; (void)txq;
    return false;
}

/* PCI power / wakeup / iomap helpers */
static inline void __iomem *pcim_iomap_region(struct pci_dev *pdev, int bar, const char *name) {
    int ret = pcim_iomap_regions(pdev, 1 << bar, name);
    if (ret)
        return IOMEM_ERR_PTR(ret);
    return pcim_iomap_table(pdev)[bar];
}

static inline int pci_enable_device_mem(struct pci_dev *pdev) {
    return pci_enable_device(pdev);
}

static inline int device_init_wakeup(struct device *dev, bool enable) {
    (void)dev; (void)enable;
    return 0;
}

/* Linux 6.16+ cfg80211_chandef_primary helper */
static inline int cfg80211_chandef_primary(const struct cfg80211_chan_def *c,
                                           enum nl80211_chan_width width,
                                           u16 *punctured) {
    (void)width;
    if (punctured)
        *punctured = 0;
    return c && c->chan ? c->chan->center_freq : 0;
}

/* LED trigger stubs (unused on PureDarwin) */
#ifndef IEEE80211_TPT_LEDTRIG_FL_RADIO
#define IEEE80211_TPT_LEDTRIG_FL_RADIO (1 << 0)
struct ieee80211_tpt_blink {
    int throughput;
    int blink_time;
};
static inline const char *ieee80211_create_tpt_led_trigger(struct ieee80211_hw *hw,
    unsigned int flags, const struct ieee80211_tpt_blink *blink_table, unsigned int blink_table_len) {
    (void)hw; (void)flags; (void)blink_table; (void)blink_table_len;
    return NULL;
}
#endif

/* hwmon-sysfs stubs (unused when CONFIG_HWMON is disabled) */
#ifndef SENSOR_DEVICE_ATTR_RO
struct sensor_device_attribute {
    struct device_attribute dev_attr;
    int index;
};
#define to_sensor_dev_attr(_dev_attr)     container_of(_dev_attr, struct sensor_device_attribute, dev_attr)
#define SENSOR_DEVICE_ATTR_RO(_name, _func, _index)     struct sensor_device_attribute sensor_dev_attr_##_name = {         .dev_attr = __ATTR(_name, 0444, _func##_show, NULL),         .index = _index,     }
#endif

#ifndef ATTRIBUTE_GROUPS
#define ATTRIBUTE_GROUPS(_name)     static const struct attribute_group _name##_group = { .attrs = _name##_attrs };     static const struct attribute_group *_name##_groups[] = { &_name##_group, NULL }
#endif

/* DeviceTree / nvmem stubs (unused on x86_64 PCIe MT7902 laptops) */
struct nvmem_cell;
struct device_node;
struct property;
static inline struct nvmem_cell *of_nvmem_cell_get(struct device_node *np, const char *id) {
    (void)np; (void)id; return ERR_PTR(-ENODEV);
}
static inline void *nvmem_cell_read(struct nvmem_cell *cell, size_t *len) {
    (void)cell; if (len) *len = 0; return ERR_PTR(-ENODEV);
}
static inline void nvmem_cell_put(struct nvmem_cell *cell) { (void)cell; }
static inline int of_get_mac_address(struct device_node *np, u8 *addr) {
    (void)np; (void)addr; return -ENODEV;
}
static inline const char *of_prop_next_string(struct property *prop, const char *cur) {
    (void)prop; (void)cur; return NULL;
}


/* LED & hwmon & workqueue Linux 6.13+ helpers */
static inline int led_classdev_register(struct device *parent, struct led_classdev *cdev) {
    (void)parent; (void)cdev; return 0;
}
static inline void led_classdev_unregister(struct led_classdev *cdev) {
    (void)cdev;
}
static inline struct device *devm_hwmon_device_register_with_groups(
    struct device *dev, const char *name, void *drvdata, const struct attribute_group **groups) {
    (void)dev; (void)name; (void)drvdata; (void)groups; return NULL;
}
static inline bool disable_work_sync(struct work_struct *work) {
    return cancel_work_sync(work);
}
static inline bool enable_delayed_work(struct delayed_work *dwork) { (void)dwork; return true; }
static inline bool disable_delayed_work_sync(struct delayed_work *dwork) {
    return cancel_delayed_work_sync(dwork);
}

#undef CONFIG_NET_MEDIATEK_SOC_WED
#undef CONFIG_MT76_NPU
#undef CONFIG_MT76_LEDS
#undef CONFIG_OF
#undef CONFIG_DEBUG_FS
#undef CONFIG_HWMON

#endif
