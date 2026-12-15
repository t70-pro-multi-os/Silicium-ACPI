// SPDX-License-Identifier: BSD-2-Clause-Patent
DefinitionBlock ("", "SSDT", 2, "T70PRO", "T70RTC", 1)
{
    Scope (\_SB)
    {
        Device (RTC0)
        {
            Name (_HID, "ACPI000E")
            Name (_UID, Zero)
            Name (PRON, Zero)

            // MtkPmicRtcRuntime publishes this slot after qualifying the stock RTC.
            OperationRegion (RHOF, SystemMemory, 0x43F7F880, 0x18)
            Field (RHOF, DWordAcc, NoLock, Preserve)
            {
                RSIG, 32,
                RLEN, 32
            }
            Field (RHOF, QWordAcc, NoLock, Preserve)
            {
                Offset (0x08),
                RBAS, 64,
                RIRQ, 64
            }

            // The PRMT registers the same runtime-data buffer for this handler.
            OperationRegion (RBUF, SystemMemory, RBAS, 0x20)
            Field (RBUF, DWordAcc, NoLock, Preserve)
            {
                Offset (0x08),
                RCMD, 32
            }
            Field (RBUF, ByteAcc, NoLock, Preserve)
            {
                Offset (0x10),
                RTIM, 128
            }

            OperationRegion (PRMR, PlatformRtMechanism, Zero, One)
            Field (PRMR, BufferAcc, NoLock, Preserve)
            {
                PRMF, 8
            }

            Method (_REG, 2, NotSerialized)
            {
                If (LEqual (Arg0, 0x0B))
                {
                    Store (Arg1, PRON)
                }
            }

            Method (_STA, 0, NotSerialized)
            {
                If (LOr (LNotEqual (RSIG, 0x54523754), LNotEqual (RLEN, 0x20)))
                {
                    Return (Zero)
                }
                Local0 = RBAS
                If (LOr (LEqual (Local0, Zero), And (Local0, 0x03)))
                {
                    Return (Zero)
                }
                Return (0x0F)
            }

            // PWK0 is present only after firmware qualifies the PMIC route.
            Method (RARD, 0, NotSerialized)
            {
                If (LAnd (LEqual (_STA (), 0x0F), LEqual (RIRQ, One)))
                {
                    Return (One)
                }
                Return (Zero)
            }

            // Calendar at one-second resolution.
            Name (_GCP, 0x04)

            // Serialize both public methods over the shared parameter buffer.
            Method (RCAL, 2, Serialized)
            {
                If (LOr (LEqual (_STA (), Zero), LNotEqual (PRON, One)))
                {
                    Return (0xFFFFFFFF)
                }

                Store (Arg1, RTIM)
                Store (Arg0, RCMD)
                Local0 = Buffer (26) {}
                CreateField (Local0, 0x50, 0x80, PGID)
                PGID = ToUUID ("427d2c9e-4a99-472f-8e75-4fdac0db3486")
                Local1 = (PRMF = Local0)
                If (LNotEqual (ObjectType (Local1), 3))
                {
                    Return (0xFFFFFFFF)
                }
                If (LNotEqual (SizeOf (Local1), 26))
                {
                    Return (0xFFFFFFFF)
                }
                If (LOr (DerefOf (Local1 [Zero]), ToInteger (Mid (Local1, One, 0x08))))
                {
                    Return (0xFFFFFFFF)
                }

                If (LEqual (Arg0, One))
                {
                    Return (RTIM)
                }
                Return (Zero)
            }

            Method (_GRT, 0, NotSerialized)
            {
                Local0 = RCAL (One, Buffer (16) {})
                If (LEqual (ObjectType (Local0), 3))
                {
                    Return (Local0)
                }
                Return (Buffer (16) {})
            }

            Method (_SRT, 1, NotSerialized)
            {
                If (LOr (LNotEqual (ObjectType (Arg0), 3), LNotEqual (SizeOf (Arg0), 16)))
                {
                    Return (0xFFFFFFFF)
                }
                Return (RCAL (0x02, Arg0))
            }
        }
    }
}
