// SPDX-License-Identifier: BSD-2-Clause-Patent
// Install after Connectivity, RadioWlan and RadioBtif so that both the
// producer latch and the ACPI targets are already defined at load time.
DefinitionBlock ("", "SSDT", 2, "T70PRO", "T70WRDY", 1)
{
    External (\_SB.WCN0, DeviceObj)
    External (\_SB.WCN0.WRDY, IntObj)
    External (\_SB.WLN0, DeviceObj)
    External (\_SB.BTI0, DeviceObj)

    Scope (\_SB.WCN0)
    {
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
    }
}
