#ifndef _PD_MT7902_NETLINK_H
#define _PD_MT7902_NETLINK_H
#include <sys/types.h>
struct nlattr {
    uint16_t nla_len;
    uint16_t nla_type;
};
#define NLA_ALIGNTO 4
#define NLA_ALIGN(len) (((len) + NLA_ALIGNTO - 1) & ~(NLA_ALIGNTO - 1))
#define NLA_HDRLEN ((int)NLA_ALIGN(sizeof(struct nlattr)))
#endif
