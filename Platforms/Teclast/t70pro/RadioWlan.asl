// SPDX-License-Identifier: BSD-2-Clause-Patent
// Project development ID, not a vendor-issued or standard Wi-Fi device ID.
// Station function of stock /soc/wifi@18000000 (mediatek,wifi), owned by MtkWlan.
// The aperture, WLAN interrupt and consys EMI stay with WCN0; MtkWlan leases
// them from MtkConn, so this device claims no resources of its own.
DefinitionBlock ("", "SSDT", 2, "T70PRO", "T70WLAN", 1)
{
    External (\_SB.WCN0, DeviceObj)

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
            Name (_STA, 0x0F)
            // WFDMA rings and buffers are allocated through this device's DMA
            // adapter; the stock wifi node has no dma-coherent.
            Name (_CCA, Zero)
        }
    }
}
