# T70 Pro ACPI

Use [MT6789](../../../Silicon/MediaTek/MT6789) for SoC tables and controller
definitions. Keep stock MMIO and interrupt descriptors in its Resources
directory. Include each fragment at the descriptor position consumed by the
driver. For example, both USB profiles use the same controller, PHY and IRQ
descriptors.

Keep ACPI device bindings, peripheral selection, pin mux, panel and sensor
wiring, LK handoff addresses, and thermal policy here. The board tables assign
silicon resources to devices and set their startup and power dependencies.
PowerManager.asi checks the T70 Pro DVFSRC handoff. LvtsZones.asi sets the
T70 Pro passive cooling thresholds.
