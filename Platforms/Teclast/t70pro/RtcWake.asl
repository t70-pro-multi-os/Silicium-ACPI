// SPDX-License-Identifier: BSD-2-Clause-Patent
// The GPIO188 PMIC interrupt is consumed by the Windows RTC event path.
// The route is advertised only after GPO0 and RTC0 publish their readiness.
DefinitionBlock ("", "SSDT", 2, "T70PRO", "T70PWK", 1)
{
    External (\_SB.GPO0, DeviceObj)
    External (\_SB.GPO0.GRDY, MethodObj)
    External (\_SB.KPD0, DeviceObj)
    External (\_SB.RTC0, DeviceObj)
    External (\_SB.RTC0._STA, MethodObj)
    External (\_SB.RTC0.RARD, MethodObj)

    Scope (\_SB)
    {
        Device (PWK0)
        {
            Name (_HID, "HANA67C9")
            Name (_UID, Zero)
            Name (_DEP, Package () { \_SB.GPO0, \_SB.KPD0 })

            // PWK0 can arm its GPIO interrupt from D3hot during S0 idle.
            Name (_S0W, 3)
            Name (NGEN, Zero)

            Name (_CRS, ResourceTemplate ()
            {
                GpioInt (Level, ActiveHigh, ExclusiveAndWake, PullDefault, 0,
                    "\\_SB.GPO0", 0, ResourceConsumer, , ) { 188 }
            })

            // Require the exact published-ready values. RARD is supplied by
            // RTC0 when its PMIC-route handoff has been qualified.
            Method (_STA, 0, NotSerialized)
            {
                If (LAnd (LEqual (\_SB.GPO0.GRDY (), One),
                    LAnd (LEqual (\_SB.RTC0._STA (), 0x0F),
                          LEqual (\_SB.RTC0.RARD (), One))))
                {
                    Return (0x0F)
                }
                Return (Zero)
            }

            // A timed-out IOCTL can retry the same boot-local generation.
            // Zero resets NGEN after S4/Fast Startup when firmware restarts at 1.
            Method (PNTF, 1, Serialized)
            {
                If (LNotEqual (ObjectType (Arg0), One)) { Return (0xFFFFFFFF) }
                If (LGreater (Arg0, 0x7FFFFFFF))
                {
                    Return (0xFFFFFFFF)
                }
                If (LNotEqual (_STA (), 0x0F)) { Return (0xFFFFFFFF) }
                If (LEqual (Arg0, Zero))
                {
                    Store (Zero, NGEN)
                    Return (Zero)
                }
                If (LGreater (Arg0, NGEN))
                {
                    Notify (\_SB.RTC0, 0x02)
                    Store (Arg0, NGEN)
                }
                Return (Zero)
            }
        }
    }
}
