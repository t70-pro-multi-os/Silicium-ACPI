/* SPDX-License-Identifier: BSD-2-Clause-Patent */
#ifndef MT6789_SYSTEM_TIMER_H
#define MT6789_SYSTEM_TIMER_H

/* MT6789 always-on system timer (systimer@10017000). */
#define SYST_BASE               0x10017000ULL
#define SYST_SIZE               0x1000
#define SYST_GSIV               (32 + 265)
#define SYST_IRQ_LEVEL_HIGH     0
#define SYST_FREQUENCY          13000000

#endif
