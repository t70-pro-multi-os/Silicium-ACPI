// SPDX-License-Identifier: BSD-2-Clause-Patent
// Project development ID, not a vendor-issued or standard Wi-Fi device ID.
// One shared-aperture owner, not overlapping WLAN and consys resource claims.
// Stock wifi@18000000 maps reg[0]; consys subranges lie inside this aperture.
DefinitionBlock ("", "SSDT", 2, "T70PRO", "T70WCON", 1)
{
    External (\_SB.SPM0, DeviceObj)
    External (\_SB.GPO0, DeviceObj)
    External (\_SB.WLN0, DeviceObj)
    External (\_SB.BTI0, DeviceObj)

    Scope (\_SB)
    {
        Device (WCN0)
        {
            Name (_HID, "HANA6796")
            Name (_UID, Zero)
            Name (_DEP, Package () { \_SB.SPM0, \_SB.GPO0 })
            Name (_DDN, "MT6789 shared WLAN/conninfra AXI window")
            // WFDMA masters DRAM; the stock DT has no dma-coherent (ACPI 6.5 6.2.17).
            Name (_CCA, Zero)
            // MtkConn owns this device; bit 3 clear makes Windows treat it as failed.
            Name (_STA, 0x0F)
            // Per-boot enumeration latch. The Windows owner sets a bit only
            // after the relevant hardware path is usable. D-state transitions
            // after first enumeration do not remove a live PnP device.
            Name (WRDY, Zero)
            Method (WLRD, 1, Serialized)
            {
                If (LGreater (Arg0, 0x03))
                {
                    Return (Ones)
                }

                And (Arg0, Not (WRDY), Local0)
                Or (WRDY, Arg0, WRDY)
                If (And (Local0, One))
                {
                    If (CondRefOf (\_SB.WLN0))
                    {
                        Notify (\_SB.WLN0, One) // Device Check: reevaluate _STA.
                    }
                }
                If (And (Local0, 0x02))
                {
                    If (CondRefOf (\_SB.BTI0))
                    {
                        Notify (\_SB.BTI0, One)
                    }
                }
                Return (WRDY)
            }
            Name (_CRS, ResourceTemplate ()
            {
                Memory32Fixed (ReadWrite, 0x18000000, 0x00100000)
                // CONN reset is one keyed bit in the RGU register at +0x18.
                Memory32Fixed (ReadWrite, 0x10007018, 0x00000004)
                // BTCVSD DT interrupt[0]: SPI407 + 32; level/high.
                Interrupt (ResourceConsumer, Level, ActiveHigh, Exclusive) { 439 }
                // WLAN DT interrupt[0]: SPI409 + 32; level/high.
                Interrupt (ResourceConsumer, Level, ActiveHigh, Exclusive) { 441 }
                // CONSYS BGF wake interrupt[0]: SPI410 + 32; level/high.
                Interrupt (ResourceConsumer, Level, ActiveHigh, Exclusive) { 442 }
                // Reserved UEFI handoff record for the LK consys EMI region
                // (/soc/consys emi-addr), validated against /reserved-memory.
                Memory32Fixed (ReadOnly, 0x43F7F1C0, 0x40)
            })
            // The CONN owner obtains SPM and GPIO through the SoC and GPIO
            // drivers. Own the WLAN aperture here once for all radio clients.
        }
    }
}
