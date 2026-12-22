// SPDX-License-Identifier: BSD-2-Clause-Patent
// Project development ID, not a vendor-issued or standard Wi-Fi device ID.
// Station function of stock /soc/wifi@18000000 (mediatek,wifi), owned by MtkWlan.
// The aperture, WLAN interrupt and consys EMI stay with WCN0; MtkWlan leases
// them from MtkConn, so this device claims no resources of its own.
DefinitionBlock ("", "SSDT", 2, "T70PRO", "T70WLAN", 1)
{
    External (\_SB.WCN0, DeviceObj)
    External (\_SB.WCN0.WRDY, IntObj)

    Scope (\_SB)
    {
        Device (WLN0)
        {
            Name (_HID, "HANA67B0")
            Name (_UID, Zero)
            // The WLAN lease exists only while WCN0 has started CONN.
            Name (_DEP, Package () { \_SB.WCN0 })
            Name (_DDN, "MT6789 Wi-Fi station")
            // MtkWlan owns this device; bit 3 clear makes Windows treat it as failed.
            Method (_STA, 0, NotSerialized)
            {
                If (And (\_SB.WCN0.WRDY, 0x10))
                {
                    // WLCL withdrew the radio. Report it absent once even if
                    // WLRD already followed, or Windows never sees it leave.
                    XOr (\_SB.WCN0.WRDY, 0x10, \_SB.WCN0.WRDY)
                    If (And (\_SB.WCN0.WRDY, One)) { Notify (\_SB.WLN0, One) }
                    Return (Zero)
                }
                If (And (\_SB.WCN0.WRDY, One))
                {
                    Return (0x0F)
                }
                Return (Zero)
            }
            // The stock wifi node has no dma-coherent. MtkWlan up to 0.1.0.11
            // allocates WFDMA memory through this device's DMA adapter.
            Name (_CCA, Zero)
        }
    }
}
