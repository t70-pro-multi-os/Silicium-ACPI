// SPDX-License-Identifier: BSD-2-Clause-Patent
// Firmware-emulated TPM 2.0 (Mu-Silicium Platforms/Teclast/t70proPkg/EmuTpmPkg).
// The TPM engine runs in non-secure firmware through PRM handlers. It works
// as a TPM 2.0 but is not isolated from the OS, so it is not a security
// boundary. Addresses, mailbox offsets and handler GUIDs repeat
// EmuTpm/Layout.h; EmuTpmPkg/Tests/check-layout.py keeps them in step.
DefinitionBlock ("", "SSDT", 2, "T70PRO", "T70TPM", 1)
{
    Scope (\_SB)
    {
        Device (TPM)
        {
            Name (_HID, "MSFT0101")
            Name (_CID, "MSFT0101")
            Name (_UID, Zero)
            Name (_STR, Unicode ("Firmware TPM 2.0 (emulated, not isolated)"))
            Name (_CRS, ResourceTemplate ()
            {
                // Start method 2 control area, command and response buffers.
                Memory32Fixed (ReadWrite, 0x43F5F000, 0x3000)
            })

            // Mailbox page shared with EmuTpmRuntimeDxe.
            OperationRegion (TMBX, SystemMemory, 0x43F62000, 0x40)
            Field (TMBX, DWordAcc, NoLock, Preserve)
            {
                MSIG, 32, // signature, "ETMB" once the engine is up
                MVER, 32, // layout version
                PREQ, 32, // pending PPI operation
                PPAR, 32, // its parameter
                PLST, 32, // last PPI operation run by firmware
                PRSP, 32, // its response
                MMOR, 32, // MOR control
                MNTF, 32, // set by firmware after it commits the NV image
                MSTA, 32  // engine state
            }

            OperationRegion (PRMR, PlatformRtMechanism, Zero, One)
            Field (PRMR, BufferAcc, NoLock, Preserve)
            {
                PRMF, 8
            }

            // Present once the engine has started, also in failure mode so
            // the OS sees the TPM report it.
            Method (_STA, 0, NotSerialized)
            {
                If (LAnd (LEqual (MSIG, 0x424D5445), LEqual (MVER, One)))
                {
                    If (LOr (LEqual (MSTA, One), LEqual (MSTA, 0x02)))
                    {
                        Return (0x0F)
                    }
                }

                Return (Zero)
            }

            // Run the PRM handler whose GUID is Arg0. Zero on success. After a
            // commit, tell the NV store helper to save the image.
            Method (PRMC, 1, Serialized)
            {
                Local0 = Buffer (26) {}
                CreateByteField (Local0, 0x09, PCMD)
                CreateField (Local0, 0x50, 0x80, PGID)
                PCMD = Zero // run the handler
                PGID = Arg0
                Local1 = (PRMF = Local0)
                If (MNTF)
                {
                    MNTF = Zero
                    Notify (\_SB.TPMS, 0x80)
                }

                // Byte 0: PRM status; bytes 1-8: the handler's EFI_STATUS.
                If (LOr (LNotEqual (DerefOf (Local1 [Zero]), Zero),
                         LNotEqual (ToInteger (Mid (Local1, One, 0x08)), Zero)))
                {
                    Return (One)
                }

                Return (Zero)
            }

            // Physical presence operations the firmware runs at the next boot,
            // without a confirmation prompt: clear (5, 14, 21, 22), set PCR
            // banks (23) and change EPS (24).
            Method (PPOK, 1, Serialized)
            {
                Switch (ToInteger (Arg0))
                {
                    Case (Package () { Zero, 0x05, 0x0E, 0x15, 0x16, 0x17, 0x18 })
                    {
                        Return (One)
                    }
                }

                Return (Zero)
            }

            // Queue PPI operation Arg0 with parameter Arg1 for the next boot.
            Method (PPIS, 2, Serialized)
            {
                If (LNot (PPOK (Arg0)))
                {
                    Return (One) // not implemented
                }

                PREQ = Arg0
                PPAR = Arg1
                If (PRMC (ToUUID ("9488426a-ddd2-4799-a513-bf7cb1f98652")))
                {
                    Return (0x02) // general failure
                }

                Return (Zero)
            }

            Method (_DSM, 4, Serialized)
            {
                // Microsoft TPM 2.0 start method 2: run the command placed in
                // the control area.
                If (LEqual (Arg0, ToUUID ("6bbf6cab-5463-4714-b7cd-f0203c0368d4")))
                {
                    If (LEqual (Arg2, Zero))
                    {
                        Return (Buffer (One) { 0x03 })
                    }

                    If (LEqual (Arg2, One))
                    {
                        Return (PRMC (ToUUID ("1503a67c-19a3-4a57-b3c3-c5daa3ce1071")))
                    }

                    Return (One)
                }

                // TCG Physical Presence Interface 1.3.
                If (LEqual (Arg0, ToUUID ("3dddfaa6-361b-4eb4-a424-8d10089d1653")))
                {
                    Switch (ToInteger (Arg2))
                    {
                        Case (Zero)
                        {
                            Return (Buffer (0x02) { 0xFF, 0x01 }) // functions 0-8
                        }
                        Case (One)
                        {
                            Return ("1.3")
                        }
                        Case (0x02)
                        {
                            Return (PPIS (DerefOf (Arg3 [Zero]), Zero))
                        }
                        Case (0x03)
                        {
                            If (LEqual (Arg1, One))
                            {
                                Local0 = Package (0x02) { Zero, Zero }
                                Local0 [One] = PREQ
                                Return (Local0)
                            }

                            Local0 = Package (0x03) { Zero, Zero, Zero }
                            Local0 [One] = PREQ
                            Local0 [0x02] = PPAR
                            Return (Local0)
                        }
                        Case (0x04)
                        {
                            Return (0x02) // reboot
                        }
                        Case (0x05)
                        {
                            Local0 = Package (0x03) { Zero, Zero, Zero }
                            Local0 [One] = PLST
                            Local0 [0x02] = PRSP
                            Return (Local0)
                        }
                        Case (0x06)
                        {
                            Return (0x03) // language not implemented
                        }
                        Case (0x07)
                        {
                            Local1 = Zero
                            If (LGreater (SizeOf (Arg3), One))
                            {
                                Local1 = DerefOf (Arg3 [One])
                            }

                            Return (PPIS (DerefOf (Arg3 [Zero]), Local1))
                        }
                        Case (0x08)
                        {
                            If (PPOK (DerefOf (Arg3 [Zero])))
                            {
                                Return (0x04) // allowed, no presence prompt
                            }

                            Return (Zero) // not implemented
                        }
                    }

                    Return (Buffer (One) { Zero })
                }

                // TCG Platform Reset Attack Mitigation (MOR).
                If (LEqual (Arg0, ToUUID ("376054ed-cc13-4675-901c-4756d7f2d45d")))
                {
                    If (LEqual (Arg2, Zero))
                    {
                        Return (Buffer (One) { 0x03 })
                    }

                    If (LEqual (Arg2, One))
                    {
                        MMOR = DerefOf (Arg3 [Zero])
                        Return (PRMC (ToUUID ("9488426a-ddd2-4799-a513-bf7cb1f98652")))
                    }

                    Return (One)
                }

                Return (Buffer (One) { Zero })
            }
        }

        // Saves the RAM copies of the TPM's NV image to the ESP. Its Windows
        // driver reads only these two slots; Notify 0x80 follows a commit.
        Device (TPMS)
        {
            Name (_HID, "HANA67C0")
            Name (_UID, Zero)
            Name (_DDN, "Firmware TPM NV store")
            Name (_CRS, ResourceTemplate ()
            {
                Memory32Fixed (ReadOnly, 0x43F63000, 0x12000)
            })

            Method (_STA, 0, NotSerialized)
            {
                Return (\_SB.TPM._STA ())
            }
        }
    }
}
