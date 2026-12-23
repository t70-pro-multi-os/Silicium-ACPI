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
            Name (_DDN, "MT6789 modem (CCIF, DPMAIF, MD1 watchdog)")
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
                // ccifdriver@10209000 reg[0..1]: AP CCIF, then MD CCIF (SRAM reset).
                Memory32Fixed (ReadWrite, 0x10209000, 0x1000)
                Memory32Fixed (ReadWrite, 0x1020A000, 0x1000)
                // dpmaif@10014000 reg[0..3] in stock order (dpmaif probe):
                // AO UL/DL, PD UL/DL, PD MD misc, PD SRAM.
                Memory32Fixed (ReadWrite, 0x10014000, 0x1000)
                Memory32Fixed (ReadWrite, 0x1022D000, 0x1000)
                Memory32Fixed (ReadWrite, 0x1022C000, 0x1000)
                Memory32Fixed (ReadWrite, 0x1022E000, 0x1000)
                // mddriver reg[0]: MD L2SRAM/debug window (EPON at +0x24), read only.
                Memory32Fixed (ReadOnly, 0x0D0CF000, 0x1000)
                // UEFI handoff record for the LK MD_SYS1 ranges and CCCI tags.
                Memory32Fixed (ReadOnly, 0x43F7F180, 0x40)
                Memory32Fixed (ReadOnly, 0x43F7F300, 0x40)
                // ccifdriver interrupts[0..1]: SPI226/227 + 32, level/high.
                Interrupt (ResourceConsumer, Level, ActiveHigh, Exclusive) { 258 }
                Interrupt (ResourceConsumer, Level, ActiveHigh, Exclusive) { 259 }
                // dpmaif interrupt: SPI241 + 32, level/high.
                Interrupt (ResourceConsumer, Level, ActiveHigh, Exclusive) { 273 }
                // mddriver interrupts[0]: MD WDT, SPI110 + 32, edge/rising.
                Interrupt (ResourceConsumer, Edge, ActiveHigh, Exclusive) { 142 }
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
