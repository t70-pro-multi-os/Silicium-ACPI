// SPDX-License-Identifier: BSD-2-Clause-Patent
// Install after Connectivity, RadioWlan and RadioBtif so that both the
// producer state and the ACPI targets are already defined at load time.
DefinitionBlock ("", "SSDT", 2, "T70PRO", "T70WRDY", 1)
{
    External (\_SB.WCN0, DeviceObj)
    External (\_SB.WCN0.WRDY, IntObj)
    External (\_SB.WLN0, DeviceObj)
    External (\_SB.BTI0, DeviceObj)

    Scope (\_SB.WCN0)
    {
        // Device Check for the radios in Arg0: reevaluate _STA.
        Method (WCHK, 1, NotSerialized)
        {
            If (And (Arg0, One))
            {
                If (CondRefOf (\_SB.WLN0))
                {
                    Notify (\_SB.WLN0, One)
                }
            }
            If (And (Arg0, 0x02))
            {
                If (CondRefOf (\_SB.BTI0))
                {
                    Notify (\_SB.BTI0, One)
                }
            }
        }

        // The owner can serve the radios in Arg0. Returns all it serves.
        Method (WLRD, 1, Serialized)
        {
            If (LGreater (Arg0, 0x03))
            {
                Return (Ones)
            }
            And (Arg0, Not (WRDY), Local0)
            Or (WRDY, Arg0, WRDY)
            WCHK (Local0)
            Return (And (WRDY, 0x03))
        }

        // The owner can no longer serve the radios in Arg0: Windows removes
        // them, and a later WLRD brings each back as a new device.
        Method (WLCL, 1, Serialized)
        {
            If (LGreater (Arg0, 0x03))
            {
                Return (Ones)
            }
            And (Arg0, WRDY, Local0)
            Or (And (WRDY, Not (Local0)), ShiftLeft (Local0, 4), WRDY)
            WCHK (Local0)
            Return (And (WRDY, 0x03))
        }
    }
}
