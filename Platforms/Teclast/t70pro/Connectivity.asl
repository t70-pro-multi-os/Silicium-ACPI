// SPDX-License-Identifier: BSD-2-Clause-Patent
// Project development ID, not a vendor-issued or standard Wi-Fi device ID.
// One shared-aperture owner, not overlapping WLAN and consys resource claims.
// Stock wifi@18000000 maps reg[0]; consys subranges lie inside this aperture.
DefinitionBlock ("", "SSDT", 2, "T70PRO", "T70WCON", 1)
{
    External (\_SB.SPM0, DeviceObj)
    External (\_SB.GPO0, DeviceObj)

    Scope (\_SB)
    {
        Device (WCN0)
        {
            Name (_HID, "HANA6796")
            Name (_UID, Zero)
            Name (_DEP, Package () { \_SB.SPM0, \_SB.GPO0 })
            Name (_DDN, "MT6789 Connectivity")
            // WFDMA masters DRAM; the stock DT has no dma-coherent (ACPI 6.5 6.2.17).
            Name (_CCA, Zero)
            // MtkConn owns this device; bit 3 clear makes Windows treat it as failed.
            Name (_STA, 0x0F)
            // Radios the Windows owner can serve: bit 0 WLN0, bit 1 BTI0, set
            // by WLRD and cleared by WLCL. Bits 4 and 5 mark a withdrawal that
            // the radio's _STA has not reported yet. A D-state transition is
            // no withdrawal: it must not remove a live PnP device.
            Name (WRDY, Zero)
            Name (_CRS, ResourceTemplate ()
            {
#include "../../../Silicon/MediaTek/MT6789/Resources/Connectivity.asi"
                // Reserved UEFI handoff record for the LK consys EMI region
                // (/soc/consys emi-addr), validated against /reserved-memory.
                Memory32Fixed (ReadOnly, 0x43F7F1C0, 0x40)
            })
            // The CONN owner obtains SPM and GPIO through the SoC and GPIO
            // drivers. Own the WLAN aperture here once for all radio clients.
        }
    }
}
