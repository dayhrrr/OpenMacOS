/* SPDX-License-Identifier: BSD-3-Clause-Clear */
#include <sys/bus.h>

void pd_lkpi_init_hardware(void);

HAIKU_FBSD_WLAN_DRIVERS_GLUE(mt7902);
HAIKU_DRIVER_REQUIREMENTS(FBSD_TASKQUEUES | FBSD_WLAN);
NO_HAIKU_FBSD_MII_DRIVER();
NO_HAIKU_REENABLE_INTERRUPTS();

int
HAIKU_CHECK_DISABLE_INTERRUPTS(device_t dev)
{
	return 1;
}

void
__haiku_init_hardware(void)
{
	pd_lkpi_init_hardware();
}
