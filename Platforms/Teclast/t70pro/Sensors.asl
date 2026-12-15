// SPDX-License-Identifier: BSD-2-Clause-Patent
// Project development ID, not a MediaTek or standardized sensor ID.
// Sensor hub on the stock /soc/scp@10500000 (mediatek,scp), owned by
// MtkSensors. The accelerometer, gyroscope, magnetometer and light/proximity
// chips sit on SCP-private buses; the AP talks only to the hub over mailbox 2
// and the LK scp_share memory.
DefinitionBlock ("", "SSDT", 2, "T70PRO", "T70SENS", 1)
{
    Scope (\_SB)
    {
        Device (SNS0)
        {
            Name (_HID, "HANA67A0")
            Name (_UID, Zero)
            Name (_S0W, 3)
            Name (_DDN, "MT6789 SCP sensor hub")
            // The SCP writes the shared rings in DRAM; the stock scp node has
            // no dma-coherent (ACPI 6.5 6.2.17).
            Name (_CCA, Zero)

            // ScpBootDxe record (MtkScpHandoff.h), slot 0x6C0-0x6FF of the
            // boot handoff page. Firmware writes the signature last, after
            // the SCP acknowledged its start-up; until then the hub is not
            // running and the device is absent.
            OperationRegion (SCPH, SystemMemory, 0x43F7F6C0, 0x40)
            Field (SCPH, DWordAcc, NoLock, Preserve)
            {
                SSIG, 32,
                SVER, 16,
                SBYT, 16,
                SFLG, 32,
                Offset (0x14),
                SSHB, 32,
                SSHN, 32,
                SDTB, 32,
                SDTN, 32,
                SAXB, 32,
                SAXN, 32
            }

            // A payload window must lie inside the published scp_share
            // memory and be word aligned (ring headers are 32-bit words).
            Method (SWIN, 2, NotSerialized)
            {
                If (LOr (LEqual (Arg0, Zero), And (Arg0, 0x03))) { Return (Zero) }
                If (LLess (Arg0, SSHB)) { Return (Zero) }
                If (LGreater (Add (Arg0, Arg1), Add (SSHB, SSHN))) { Return (Zero) }
                Return (One)
            }

            Method (_STA, 0, NotSerialized)
            {
                If (LNotEqual (SSIG, 0x48504353)) { Return (Zero) }
                If (LOr (LNotEqual (SVER, One), LNotEqual (SBYT, 0x40))) { Return (Zero) }
                // Table, calibration, MPU, release, READY, sync, running and
                // sleep-off steps all completed.
                If (LNotEqual (And (SFLG, 0xFF), 0xFF)) { Return (Zero) }
                If (LOr (LNotEqual (SDTN, 0x00100000), LNotEqual (SAXN, 0x00013200))) { Return (Zero) }
                // EMI MPU region 7 needs 64 KiB units; the SCP uses 32-bit
                // addresses.
                If (LOr (LEqual (SSHB, Zero), And (SSHB, 0xFFFF))) { Return (Zero) }
                If (LOr (LEqual (SSHN, Zero), And (SSHN, 0xFFFF))) { Return (Zero) }
                If (LGreater (Add (SSHB, SSHN), 0x100000000)) { Return (Zero) }
                // The SCP writes into scp_share: it must not cover the boot
                // handoff page 0x43F7F000-0x43F7FFFF, which holds this record.
                If (LAnd (LLess (SSHB, 0x43F80000), LGreater (Add (SSHB, SSHN), 0x43F7F000))) { Return (Zero) }
                If (LNot (SWIN (SDTB, SDTN))) { Return (Zero) }
                If (LNot (SWIN (SAXB, SAXN))) { Return (Zero) }
                Return (0x0F)
            }

            // Order is fixed: MtkSensors takes the four windows and the
            // interrupt by position.
            Method (_CRS, 0, Serialized)
            {
                Name (RBUF, ResourceTemplate ()
                {
                    // Stock reg "scp_cfgreg"; the mailbox receive path writes
                    // its SPM clear register at +0x94.
                    Memory32Fixed (ReadWrite, 0x10724000, 0x1000)
                    // Stock "mbox2_base" (0x100), "mbox2_set" (+0x100) and
                    // "mbox2_clr" (+0x10C): IPI 29-32 and 41-42.
                    Memory32Fixed (ReadWrite, 0x107FD000, 0x110)
                    // scp-mem-tbl id 2: sensor data rings.
                    Memory32Fixed (ReadWrite, 0x00000000, 0x00100000, SDAT)
                    // scp-mem-tbl ids 8-12: super data, list, debug, custom
                    // write and custom read, contiguous.
                    Memory32Fixed (ReadWrite, 0x00000000, 0x00013200, SAUX)
                    // Stock interrupt "mbox2": SPI470 + 32 = GSIV502, flags 4:
                    // level/high.
                    Interrupt (ResourceConsumer, Level, ActiveHigh, ExclusiveAndWake) { 502 }
                })
                CreateDWordField (RBUF, SDAT._BAS, DBAS)
                CreateDWordField (RBUF, SAUX._BAS, ABAS)
                Store (SDTB, DBAS)
                Store (SAXB, ABAS)
                Return (RBUF)
            }
        }
    }
}
