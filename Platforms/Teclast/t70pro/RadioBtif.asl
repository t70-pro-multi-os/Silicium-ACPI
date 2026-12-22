// SPDX-License-Identifier: BSD-2-Clause-Patent
// Project-assigned development ID, not a MediaTek or standardized Bluetooth ID.
// Description of stock /soc/btif@1100c000 (mediatek,btif), owned by MtkBtif.
// Stock status is absent (enabled by DT default).
DefinitionBlock ("", "SSDT", 2, "T70PRO", "T70BTIF", 1)
{
    External (\_SB.WCN0, DeviceObj)
    External (\_SB.WCN0.WRDY, IntObj)

    Scope (\_SB)
    {
        Device (BTI0)
        {
            Name (_HID, "HANA6795")
            Name (_UID, Zero)
            Name (_DEP, Package () { \_SB.WCN0 })
            Name (_DDN, "MediaTek BTIF controller")
            // Windows must not start BTIF before WCN0 can lease the
            // clock. WLRD sets bit 1 and sends this device a Device Check
            // only after the CONN driver has finished its startup.
            Method (_STA, 0, NotSerialized)
            {
                If (And (\_SB.WCN0.WRDY, 0x20))
                {
                    // Withdrawn by WLCL: absent once, as in WLN0._STA.
                    XOr (\_SB.WCN0.WRDY, 0x20, \_SB.WCN0.WRDY)
                    If (And (\_SB.WCN0.WRDY, 0x02)) { Notify (\_SB.BTI0, One) }
                    Return (Zero)
                }
                If (And (\_SB.WCN0.WRDY, 0x02)) { Return (0x0F) }
                Return (Zero)
            }
            // APDMA VFF buffers are not hardware coherent (stock btif node has
            // no dma-coherent); keep WDF common buffers uncached.
            Name (_CCA, Zero)
            Name (_CRS, ResourceTemplate ()
            {
                Memory32Fixed (ReadWrite, 0x1100C000, 0x1000)
                // Stock BTIF reg indices 1 and 2, directly mapped by btif_drv.
                Memory32Fixed (ReadWrite, 0x10217B00, 0x80)
                Memory32Fixed (ReadWrite, 0x10217B80, 0x80)
                // Stock GIC SPI190 + 32 = GSIV222, flags4: level/high.
                Interrupt (ResourceConsumer, Level, ActiveHigh, Exclusive) { 222 }
                // Stock IRQ indices 1 and 2: SPI184/185 + 32, flags4.
                Interrupt (ResourceConsumer, Level, ActiveHigh, Exclusive) { 216 }
                Interrupt (ResourceConsumer, Level, ActiveHigh, Exclusive) { 217 }
            })
            // Stock btif_drv maps reg/IRQ indices 1 and 2 itself, rather than
            // requesting DMAengine channels. Preserve descriptor order without
            // assigning unverified TX/RX labels. Do not also assign the enclosing
            // APDMA 0x10217000/0x1000 window to another ACPI resource owner.
            // Register/IRQ ownership is not a functional Bluetooth driver:
            // no clock, power, reset or radio init occurs here.
        }

        // /thermal-zones/consys uses the live WMT session. No duplicate
        // MMIO, clock or IRQ claim. Radio-off samples are unavailable.
        Device (CNTS)
        {
            Name (_HID, "HANA679C")
            Name (_UID, 19)
            Name (_STR, Unicode ("MT6789 connectivity temperature sensor"))
            Name (_DEP, Package () { BTI0 })
            Name (CHAN, 0x300)
        }
    }

    Scope (\_TZ)
    {
        ThermalZone (TCNS)
        {
            Name (_DEP, Package () { \_SB.CNTS })
            Method (_DSM, 4, NotSerialized)
            {
                If (LAnd (LEqual (ObjectType (Arg0), 3),
                    LAnd (LEqual (Arg0, ToUUID ("14d399cd-7a27-4b18-8fb4-7cb7b9f4e500")),
                    LEqual (Arg1, Zero))))
                {
                    If (LEqual (Arg2, Zero)) { Return (Buffer () { 0x05 }) }
                    If (LEqual (Arg2, 2)) { Return ("\\_SB.CNTS") }
                }
                Return (Buffer () { Zero })
            }
        }
    }
}
