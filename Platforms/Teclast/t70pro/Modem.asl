// SPDX-License-Identifier: BSD-2-Clause-Patent
// Project development ID, not a vendor-issued or standardized WWAN ID.
// The MT6789 modem host interfaces as one function: the stock mddriver,
// ccifdriver and dpmaif nodes are driven together by the CCCI stack (CCIF
// control rings and handshake, DPMAIF data path, MD1 watchdog), so one
// Windows function owns all of them. MD1 power, clock gates and resets are
// leased from SPM0; the modem image is loaded by the bootloader and found
// through the UEFI handoff record.
DefinitionBlock ("", "SSDT", 2, "T70PRO", "T70MDM", 1)
{
    External (\_SB.SPM0, DeviceObj)
    External (\_TZ.LTPA, ThermalZoneObj)

    Scope (\_SB)
    {
        Device (MDM0)
        {
            Name (_HID, "HANA67B8")
            Name (_UID, Zero)
            Name (_DDN, "MT6789 LTE Modem")
            Name (_DEP, Package () { \_SB.SPM0 })
            // DPMAIF masters DRAM; the stock DT has no dma-coherent.
            Name (_CCA, Zero)
#ifdef T70_DISABLE_MODEM
            // Recovery image: Windows must not start the LTE driver.
            Name (_STA, Zero)
#else
            Name (_STA, 0x0F)
#endif
            Name (_CRS, ResourceTemplate ()
            {
#include "../../../Silicon/MediaTek/MT6789/Resources/ModemMmio.asi"
                // UEFI handoff record for the LK MD_SYS1 ranges and CCCI tags.
                Memory32Fixed (ReadOnly, 0x43F7F180, 0x40)
                Memory32Fixed (ReadOnly, 0x43F7F300, 0x40)
#include "../../../Silicon/MediaTek/MT6789/Resources/ModemInterrupts.asi"
            })
        }
    }

#ifndef T70_DISABLE_MODEM
    // DT ltepa_ntc passive trip 113500 mC. Only the modem is a cooling
    // client here. Use the board thermistor's five-second sample cadence.
    Scope (\_TZ.LTPA)
    {
        Name (_TZD, Package () { \_SB.MDM0 })
        Name (_PSV, 3867)
        Name (_TC1, 2)
        Name (_TC2, 3)
        Name (_TSP, 50)
    }
#endif
}
