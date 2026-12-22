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
            OperationRegion (RHOF, SystemMemory, 0x43F7F880, 0x20)
            Field (RHOF, DWordAcc, NoLock, Preserve)
            {
                RSIG, 32,
                RLEN, 32,
                Offset (0x18),
                TABI, 32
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
                RCMD, 32,
                RSTP, 32,
                RVAL, 32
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
                If (LOr (LEqual (Local0, Zero), And (Local0, 0x0FFF)))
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

            Method (RTAD, 0, NotSerialized)
            {
                If (LAnd (RARD (), LEqual (TABI, One))) { Return (One) }
                Return (Zero)
            }

            Method (_GCP, 0, NotSerialized)
            {
                // Calendar at one-second resolution, plus one qualified timer.
                If (LEqual (RCAL (20, Zero), One)) { Return (0x05) }
                Return (0x04)
            }

            // All calendar and timer PRM buffer accesses use this method lock.
            Method (RCAL, 2, Serialized)
            {
                If (LOr (LEqual (_STA (), Zero), LNotEqual (PRON, One)))
                {
                    Return (0xFFFFFFFF)
                }

                If (LGreater (Arg0, 0x02))
                {
                    // Command 20 verifies the runtime ABI even if RHOF survived a warm boot.
                    If (LOr (LNot (RTAD ()), LAnd (LNotEqual (Arg0, 20),
                        LOr (LLess (Arg0, 13), LGreater (Arg0, 18)))))
                    {
                        Return (0xFFFFFFFF)
                    }
                    Store (Buffer (16) {}, RTIM)
                    Store (Arg1, RVAL)
                }
                Else
                {
                    Store (Arg1, RTIM)
                }
                Store (Arg0, RCMD)
                // One (MTK_RTC_STEP_FIRST) keeps each call short. The firmware
                // clears it with the last one.
                Store (One, RSTP)
                Local0 = Buffer (26) {}
                CreateField (Local0, 0x50, 0x80, PGID)
                PGID = ToUUID ("6731b020-ba75-4daf-a88a-7be25ca4feaa")
                Store (Timer (), Local2)
                While (One)
                {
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
                    If (LEqual (RSTP, Zero)) { Break }
                    // The firmware ends a commit after stock's one second. This
                    // also bounds the wait for other PMIC clients (five seconds).
                    If (LGreater (Subtract (Timer (), Local2), 50000000))
                    {
                        Return (0xFFFFFFFF)
                    }
                    Sleep (1)
                }

                If (LEqual (Arg0, One))
                {
                    Return (RTIM)
                }
                If (LOr (LEqual (Arg0, 20), LOr (LEqual (Arg0, 14),
                    LOr (LEqual (Arg0, 16), LEqual (Arg0, 17)))))
                {
                    Return (RVAL)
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

            Method (RTMR, 3, NotSerialized)
            {
                If (LOr (LNotEqual (ObjectType (Arg1), One), LNotEqual (ObjectType (Arg2), One)))
                {
                    Return (0xFFFFFFFF)
                }
                If (LOr (LNotEqual (Arg1, Zero), LGreater (Arg2, 0xFFFFFFFF)))
                {
                    Return (0xFFFFFFFF)
                }
                If (LNotEqual (RCAL (20, Zero), One)) { Return (0xFFFFFFFF) }
                Return (RCAL (Arg0, Arg2))
            }

            Method (_STV, 2, NotSerialized)
            {
                Return (And (LNotEqual (RTMR (13, Arg0, Arg1), Zero), One))
            }

            Method (_TIV, 1, NotSerialized)
            {
                Return (RTMR (14, Arg0, Zero))
            }

            Method (_STP, 2, NotSerialized)
            {
                Return (And (LNotEqual (RTMR (15, Arg0, Arg1), Zero), One))
            }

            Method (_TIP, 1, NotSerialized)
            {
                Return (RTMR (16, Arg0, Zero))
            }

            Method (_GWS, 1, NotSerialized)
            {
                Local0 = RTMR (17, Arg0, Zero)
                // Only the expired and caused-wake bits are defined.
                If (LGreater (Local0, 3)) { Return (Zero) }
                Return (Local0)
            }

            Method (_CWS, 1, NotSerialized)
            {
                Return (And (LNotEqual (RTMR (18, Arg0, Zero), Zero), One))
            }
        }
    }
}
