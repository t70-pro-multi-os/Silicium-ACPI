// SPDX-License-Identifier: BSD-2-Clause-Patent
DefinitionBlock ("", "DSDT", 2, "TECLST", "T70PRO  ", 1)
{
    // The hardware-reduced FADT has no sleep control register. Sleep-type
    // values are unused with UEFI ResetSystem for S4 and S5 power-off.
    // Windows saves and restores the S4 image through the boot volume.
    Name (\_S0, Package (0x04) { Zero, Zero, Zero, Zero })
    Name (\_S4, Package (0x04) { Zero, Zero, Zero, Zero })
    Name (\_S5, Package (0x04) { Zero, Zero, Zero, Zero })

    // LK's /chosen atag,devinfo, defined by the SSDT that DevinfoAcpiDxe
    // installs only when the boot device tree carries it.
    External (\_SB.DVIF, BuffObj)

    Scope (\_SB)
    {
        // Firmware/driver contract. BootShim clears this area on every entry.
        // T70I2cPlatformDxe validates inherited clocks, pins and idle DMA, then
        // publishes readiness at ExitBootServices. Only validated inherited
        // resources are exposed; inclusion in the FV alone never sets readiness.
        OperationRegion (I2HO, SystemMemory, 0x43F7F080, 0x10)
        Field (I2HO, DWordAcc, NoLock, Preserve)
        {
            IRAD, 32,
            ICL0, 32,
            ICL6, 32,
            IREV, 32
        }

        // I2C1 extends the ready mask (bit 2) with a separate rate after MUSB.
        OperationRegion (I1HO, SystemMemory, 0x43F7F140, 4)
        Field (I1HO, DWordAcc, NoLock, Preserve) { ICL1, 32 }
        OperationRegion (PWHO, SystemMemory, 0x43F7F144, 4)
        Field (PWHO, DWordAcc, NoLock, Preserve) { PARD, 32 }

        // Retained I2C clock/pin validation. USB also uses the TOP and INFRA
        // status and gate-clear registers here for its D0 recovery.
        // Addresses and polarities match the MT6789 clock and
        // I2C board providers; the boot handoff does not prove runtime retention.
        OperationRegion (ITOP, SystemMemory, 0x10000000, 0x100)
        Field (ITOP, DWordAcc, NoLock, Preserve)
        { Offset (0x10), IAXI, 32, Offset (0xA0), MUMX, 32,
          Offset (0xA8), MUTC, 32, Offset (0xB0), IMUX, 32 }
        OperationRegion (IINF, SystemMemory, 0x10001090, 0x4C)
        Field (IINF, DWordAcc, NoLock, Preserve)
        { IFG0, 32, Offset (0x18), MUGC, 32, MUGT, 32, Offset (0x48), IFG2, 32 }
        OperationRegion (IPLL, SystemMemory, 0x1000C308, 0x48)
        Field (IPLL, DWordAcc, NoLock, Preserve)
        {
            UPC0, 32, UPC1, 32, Offset (0x0C), UPWR, 32,
            Offset (0x38), MPC0, 32, MPC1, 32,
            Offset (0x44), MPWR, 32
        }
        // MT6789 IMP I2C wrapper status and write-one clock enable aliases.
        OperationRegion (IWST, SystemMemory, 0x11E02E00, 8)
        Field (IWST, DWordAcc, NoLock, Preserve) { IWG0, 32, IWC0, 32 }
        OperationRegion (ICST, SystemMemory, 0x1101BE00, 8)
        Field (ICST, DWordAcc, NoLock, Preserve) { IWG6, 32, IWC6, 32 }
        OperationRegion (IPIO, SystemMemory, 0x10005240, 0x1D4)
        Field (IPIO, DWordAcc, NoLock, Preserve)
        { IPIN, 32, Offset (0x1C0), IPM0, 32, Offset (0x1D0), IPM6, 32 }
        OperationRegion (ICS0, SystemMemory, 0x11E00024, 2)
        Field (ICS0, WordAcc, NoLock, Preserve) { IST0, 16 }
        OperationRegion (ICS6, SystemMemory, 0x1101A024, 2)
        Field (ICS6, WordAcc, NoLock, Preserve) { IST6, 16 }
        OperationRegion (IDS0, SystemMemory, 0x10217088, 4)
        Field (IDS0, DWordAcc, NoLock, Preserve) { IDM0, 32 }
        OperationRegion (IDS6, SystemMemory, 0x10217488, 4)
        Field (IDS6, DWordAcc, NoLock, Preserve) { IDM6, 32 }

        OperationRegion (ICS1, SystemMemory, 0x11E01024, 2)
        Field (ICS1, WordAcc, NoLock, Preserve) { IST1, 16 }
        OperationRegion (IDS1, SystemMemory, 0x10217108, 4)
        Field (IDS1, DWordAcc, NoLock, Preserve) { IDM1, 32 }

        // Same 26MHz/22-bit PCW and post-divider arithmetic as ClockDxe.
        Method (IPLF, 1, NotSerialized)
        {
            If (Arg0) { Store (UPC0, Local0) Store (UPC1, Local1) Store (UPWR, Local2) }
            Else { Store (MPC0, Local0) Store (MPC1, Local1) Store (MPWR, Local2) }
            // Enabled, reset released, all divider outputs enabled, no isolation.
            If (LOr (LNotEqual (And (Local0, 0xFF800001), 0xFF800001),
                LNotEqual (And (Local2, 3), One))) { Return (Zero) }
            Store (ShiftRight (Multiply (And (Local1, 0x3FFFFF), 26000000), 14), Local3)
            If (LOr (LLess (Local3, 1500000000), LGreater (Local3, 3800000000))) { Return (Zero) }
            Store (ShiftLeft (One, And (ShiftRight (Local1, 24), 7)), Local4)
            Divide (Add (Local3, Subtract (Local4, One)), Local4, , Local3)
            Divide (Add (Local3, 50000), 100000, , Local3)
            Multiply (Local3, 100000, Local3)
            If (Arg0)
            {
                If (LOr (LNotEqual (UPC0, Local0), LOr (LNotEqual (UPC1, Local1),
                    LNotEqual (UPWR, Local2)))) { Return (Zero) }
            }
            Else
            {
                If (LOr (LNotEqual (MPC0, Local0), LOr (LNotEqual (MPC1, Local1),
                    LNotEqual (MPWR, Local2)))) { Return (Zero) }
            }
            Return (Local3)
        }
        Method (ICFR, 0, NotSerialized)
        {
            Store (IAXI, Local0) Store (IMUX, Local1)
            // AXI selectors 1..5 use MAINPLL. OSC_D4 is not qualified here.
            If (LGreater (And (Local0, 7), 5)) { Return (Zero) }
            If (And (Local0, 7)) { If (LEqual (IPLF (Zero), Zero)) { Return (Zero) } }
            If (LOr (And (Local1, 0x8000), LOr (And (IFG0, 0x1800),
                And (IFG2, 0x80000000)))) { Return (Zero) }
            Store (And (ShiftRight (Local1, 8), 3), Local2)
            If (LEqual (Local2, Zero)) { Store (26000000, Local3) }
            ElseIf (LEqual (Local2, One)) { Divide (IPLF (Zero), 32, , Local3) }
            ElseIf (LEqual (Local2, 2)) { Divide (IPLF (One), 20, , Local3) }
            Else { Return (Zero) }
            If (LOr (LNotEqual (IAXI, Local0), LNotEqual (IMUX, Local1))) { Return (Zero) }
            If (LOr (LLess (Local3, 1000000), LGreater (Local3, 1000000000))) { Return (Zero) }
            Return (Local3)
        }
        Method (IPCK, 1, NotSerialized)
        {
            If (LEqual (Arg0, Zero))
            {
                Return (LAnd (LEqual (And (IPM0, 0xFF00), 0x1100),
                    LEqual (And (IPIN, 0x0C), 0x0C)))
            }
            If (LEqual (Arg0, One))
            {
                Return (LAnd (LEqual (And (IPM6, 0xFF000000), 0x11000000),
                    LEqual (And (IPIN, 0xC000), 0xC000)))
            }
            If (LEqual (Arg0, 2))
            {
                Return (LAnd (LEqual (And (IPM0, 0xFF0000), 0x110000),
                    LEqual (And (IPIN, 0x30), 0x30)))
            }
            Return (Zero)
        }
        Method (ILCK, 1, Serialized)
        {
            If (LGreater (Arg0, 2)) { Return (Zero) }
            Store (ICFR (), Local0)
            If (LEqual (Local0, Zero)) { Return (Zero) }
            Store (Zero, Local1)
            While (LLess (Local1, 2))
            {
                // Check every upstream/endpoint clock before controller MMIO.
                If (LOr (LNotEqual (ICFR (), Local0), LNot (IPCK (Arg0)))) { Return (Zero) }
                If (LEqual (Arg0, One))
                {
                    If (And (IWG6, 4)) { Return (Zero) }
                    If (LOr (And (IST6, One), And (IDM6, One))) { Return (Zero) }
                }
                ElseIf (LEqual (Arg0, 2))
                {
                    If (And (IWG0, 2)) { Return (Zero) }
                    If (LOr (And (IST1, One), And (IDM1, One))) { Return (Zero) }
                }
                Else
                {
                    If (And (IWG0, One)) { Return (Zero) }
                    If (LOr (And (IST0, One), And (IDM0, One))) { Return (Zero) }
                }
                Increment (Local1)
                If (LLess (Local1, 2)) { Stall (10) }
            }
            If (LNotEqual (ICFR (), Local0)) { Return (Zero) }
            Return (Local0)
        }
        // Resume only after the host stopped its controller and DMA. The APDMA
        // status is independently clocked; never read the gated controller.
        // Leave shared clocks and other wrapper bits alone, even on failure.
        Method (IRES, 1, Serialized)
        {
            If (LOr (LGreater (Arg0, 2), LNotEqual (IREV, One))) { Return (Zero) }
            If (LNot (And (IRAD, ShiftLeft (One, Arg0)))) { Return (Zero) }
            Store (ICFR (), Local0)
            If (LOr (LEqual (Local0, Zero), LNot (IPCK (Arg0)))) { Return (Zero) }
            Stall (10)
            If (LOr (LNotEqual (ICFR (), Local0), LNot (IPCK (Arg0)))) { Return (Zero) }

            If (LEqual (Arg0, One))
            {
                Store (IWG6, Local1)
                If (LOr (LEqual (Local1, 0xFFFFFFFF), And (IDM6, One))) { Return (Zero) }
                If (And (Local1, 4)) { Store (4, IWC6) }
            }
            Else
            {
                Store (IWG0, Local1)
                If (LEqual (Local1, 0xFFFFFFFF)) { Return (Zero) }
                If (LEqual (Arg0, 2))
                {
                    If (And (IDM1, One)) { Return (Zero) }
                    If (And (Local1, 2)) { Store (2, IWC0) }
                }
                Else
                {
                    If (And (IDM0, One)) { Return (Zero) }
                    If (And (Local1, One)) { Store (One, IWC0) }
                }
            }

            Stall (10)
            If (LNotEqual (ILCK (Arg0), Local0)) { Return (Zero) }
            Return (Local0)
        }

        // Initial-D0 GPIO handoff, published only after board validation.
        OperationRegion (GPHO, SystemMemory, 0x43F7F090, 0x10)
        Field (GPHO, DWordAcc, NoLock, Preserve)
        {
            GRAD, 32,
            GPIN, 32,
            GIRQ, 32,
            GREV, 32
        }
        // A valid post-start report is required; BootShim clears stale state.
        OperationRegion (HXHO, SystemMemory, 0x43F7F0A0, 0x10)
        Field (HXHO, DWordAcc, NoLock, Preserve)
        {
            HRAD, 32,
            HADR, 32,
            HIRQ, 32,
            HREV, 32
        }
        OperationRegion (UFHO, SystemMemory, 0x43F7F0B0, 0x10)
        Field (UFHO, DWordAcc, NoLock, Preserve)
        {
            URAD, 32,
            UBAR, 32,
            ULUN, 32,
            UREV, 32
        }
        // GOP only publishes a validated, reserved, still-owned inherited scanout.
        OperationRegion (DFHO, SystemMemory, 0x43F7F0C0, 0x30)
        Field (DFHO, DWordAcc, NoLock, Preserve)
        {
            DRAD, 32, DREV, 32,
            DBLO, 32, DBHI, 32, DSLO, 32, DSHI, 32,
            DWID, 32, DHEI, 32, DPIT, 32, DFMT, 32,
            DRL0, 32, DRL1, 32
        }

        // MH248 provenance and inherited GPIO0 input, published by GpioPlatformDxe.
        OperationRegion (HLHO, SystemMemory, 0x43F7F0F0, 0x10)
        Field (HLHO, DWordAcc, NoLock, Preserve)
        { LRAD, 32, LPIN, 32, LFAR, 32, LREV, 32 }

        // USBPLL CON0 and power/enable. The MT6789 clock driver places the
        // USB output gate in PWR (bit 2); CON0 bit 0 belongs to the PCW.
        OperationRegion (MUPL, SystemMemory, 0x1000C3C4, 0x0C)
        Field (MUPL, DWordAcc, NoLock, Preserve)
        { MUPC, 32, MUPD, 32, MUPW, 32 }

        // MUSB boot ownership, published after the firmware host has stopped.
        OperationRegion (MHHO, SystemMemory, 0x43F7F100, 0x40)
        Field (MHHO, DWordAcc, NoLock, Preserve)
        {
            MRAD, 32, MREV, 32, MFLG, 32, MBAR, 32,
            MLEN, 32, MPHY, 32, MPLN, 32, MIRQ, 32,
            MEPS, 32, MPRT, 32, MFIF, 32, MEVT, 32,
            MPST, 32, MPCH, 32, MPSV, 32, MHPW, 32 // 0 legacy, 1 Type-C source, 2 ID-low hub, 3 Type-C-only
        }
        // Non-GPIO button state injection is supported by the Windows inbox
        // button driver. The actual KPD/PMIC provider is a separate device;
        // never fabricate one GPIO interrupt per physical button.
        // https://learn.microsoft.com/windows-hardware/drivers/gpiobtn/button-implementation
        Device (BTN0)
        {
            Name (_HID, "HANA6791")
            Name (_CID, "PNP0C40")
            Name (_UID, Zero)
            Name (_STA, 0x0F)
        }

        Device (KPD0)
        {
            Name (_HID, "HANA6790")
            Name (_UID, Zero)
            Name (_STA, 0x0F)
            Name (_CRS, ResourceTemplate ()
            {
                Memory32Fixed (ReadWrite, 0x10010000, 0x1000) // KP_DEBOUNCE/KP_EN set at D0, as stock probe
                // Stock kp@10010000: GIC SPI106, rising edge (GSIV138).
                // One controller IRQ; this does not create per-button GPIOs.
                Interrupt (ResourceConsumer, Edge, ActiveHigh, Exclusive) { 138 }
            })
            // TOPSTATUS is read through the shared PMIC PRM broker, not a
            // second PWRAP mapping. PMIC power-key IRQ/wake is a separate path.
            // Ordinary KPD IRQ assignment does not assert retained sleep power
            // or system wake; no wake flag or _PRW is fabricated here.
        }

        // SoC power manager. SPM0 is the one Windows owner of the shared SPM,
        // INFRACFG_AO, TOPCKGEN and APMIXED pages (MtkSpm). It publishes the
        // CONN power interface consumed by WCN0 (MtkConn) and the leased MFG
        // power-domain/clock/PMIC-rail interface for GPU0's driver, and is the
        // natural home for a later MD1 (modem) power-domain interface. PMIC
        // rails go through the shared PRM PMIC executor, with no second OS
        // PWRAP mapping or raw WACS2 path.
        Device (SPM0)
        {
            Name (_HID, "HANA679A")
            Name (_UID, Zero)
            Name (_STA, 0x0F)
            Name (_CRS, ResourceTemplate ()
            {
                Memory32Fixed (ReadWrite, 0x10006000, 0x1000) // SPM
                Memory32Fixed (ReadWrite, 0x10001000, 0x1000) // INFRACFG_AO
                Memory32Fixed (ReadWrite, 0x10000000, 0x1000) // TOPCKGEN
                Memory32Fixed (ReadWrite, 0x1000C000, 0x1000) // APMIXED
            })
        }

        // MT6789 video codec: VDEC, VENC, their larbs, the multimedia IOMMU,
        // SMI common and GCE (mtkvcu). The IOMMU, SMI common, larb0 and larb1
        // also carry the display's traffic; the display reaches them only
        // through the codec driver's IOMMU lease, so GPU0 lists none of them.
        // Power and clocks come from SPM0's codec lease, so SPM0 starts first.
        // The driver takes the ranges in this order. The stock interrupts are
        // level, active high; the IOMMU bank interrupts (GSIV 336 to 339) are
        // listed only with a driver that handles bank faults.
        Device (VCU0)
        {
            Name (_HID, "HANA67C8")
            Name (_UID, Zero)
            Name (_DEP, Package () { \_SB.SPM0 })
            Name (_STA, 0x0F)
            Name (_CCA, Zero)
            Name (_CRS, ResourceTemplate ()
            {
                Memory32Fixed (ReadWrite, 0x16000000, 0x40000) // VDEC: BASE, VLD, MC, MV, MISC, larb4, VDEC_SYS
                Memory32Fixed (ReadWrite, 0x16080000, 0x2000)  // VDEC_FMT RDMA, WDMA
                Memory32Fixed (ReadWrite, 0x17010000, 0x1000)  // larb7
                Memory32Fixed (ReadWrite, 0x17020000, 0x10000) // VENC_SYS
                Memory32Fixed (ReadWrite, 0x17820000, 0x20000) // VENC core
                Memory32Fixed (ReadWrite, 0x14002000, 0x1000)  // SMI common
                Memory32Fixed (ReadWrite, 0x14016000, 0x5000)  // MM IOMMU and its banks 1 to 4
                Memory32Fixed (ReadWrite, 0x10228000, 0x4000)  // GCE
                Memory32Fixed (ReadWrite, 0x14003000, 0x1000)  // larb0 (OVL0's ports)
                Memory32Fixed (ReadWrite, 0x14004000, 0x1000)  // larb1 (OVL0_2L's ports)
                Interrupt (ResourceConsumer, Level, ActiveHigh, Exclusive) { 490 } // VDEC
                Interrupt (ResourceConsumer, Level, ActiveHigh, Exclusive) { 374 } // VENC
                Interrupt (ResourceConsumer, Level, ActiveHigh, Exclusive) { 267 } // GCE
                Interrupt (ResourceConsumer, Level, ActiveHigh, Exclusive) { 335 } // MM IOMMU
            })
            // LK's eFuse words for the decoder and encoder limits, or an empty
            // buffer when the firmware installed none.
            Method (DVIN, 0, NotSerialized)
            {
                If (CondRefOf (\_SB.DVIF))
                {
                    Return (\_SB.DVIF)
                }
                Return (Buffer (Zero) {})
            }
        }

        // Mali-G57 JM GPU and the internal panel (scanout, colour, backlight
        // and power pins), both owned by one WDDM display miniport, which is
        // also the skin zone's backlight cooler. The MFG subsystem
        // configuration page is the GPU's own; the shared SPM/clock pages and
        // the PMIC rails are reached through SPM0's leased MFG power
        // interface. The GPU is powered the stock gpufreq way (opp44 390 MHz,
        // VGPU 675 mV, VSRAM_GPU 750 mV).
        // Stock DT lists five Mali IRQs; the stock JM probe requests
        // GPU/MMU/JOB. EVENT/PWR belong to other paths and are not allocated.
        Device (GPU0)
        {
            Name (_HID, "HANA678E")
            // SPM0 (MtkSpm) publishes the MFG power interface the driver needs
            // before it touches GPU MMIO.
            Name (_DEP, Package () { \_SB.SPM0 })
            Name (_UID, Zero)
            // GpuPowerDxe record (0x43F7F500), slot 0x500-0x55F. Firmware that
            // only surveyed (result 0) leaves bring-up to the Windows driver,
            // which powers MFG and checks GPU_ID itself. A failed firmware
            // attempt (result 0x80|step) is also handed over: the driver adopts
            // only a consistent stock state and otherwise fails START cleanly.
            // A firmware power-on (result 1) must have read a Mali-G57: arch
            // 9.0, product 3, so GPU_ID[31:16] & 0xFF0F is 0x9003 (0x9093).
            OperationRegion (GPHR, SystemMemory, 0x43F7F500, 0x60)
            Field (GPHR, DWordAcc, NoLock, Preserve)
            {
                GMAG, 32, GVER, 32, GRES, 32, GSTP, 32,
                Offset (0x3C), GGID, 32
            }
            Method (_STA, 0, NotSerialized)
            {
#ifdef T70_DISPLAY_ONLY
                Return (Zero)
#else
                If (LNotEqual (GMAG, 0x47303754)) { Return (Zero) }
                If (LEqual (GRES, One))
                {
                    If (LNotEqual (And (ShiftRight (GGID, 16), 0xFF0F), 0x9003)) { Return (Zero) }
                }
                Return (0x0F)
#endif
            }
            Name (_CCA, Zero)
            Name (_CLS, Package () { 0x03, 0x02, 0x00 })
            // Never empty: dxgkrnl takes an ACPI display adapter as the boot
            // display owner only when it has resources. The driver tells the
            // ranges apart by address, not by order. MMSYS config and RDMA0
            // are only read; of the colour blocks only CCORR0 and DITHER0 are
            // written. The DSI0 interrupt (stock SPI 301, GSIV 333) is level
            // triggered and is listed only with a driver that clears DSI
            // INTSTA in its ISR.
            Name (_CRS, ResourceTemplate ()
            {
                Memory32Fixed (ReadWrite, 0x13000000, 0x4000) // Mali
                Memory32Fixed (ReadWrite, 0x13FBF000, 0x1000) // MFG_TOP
                Memory32Fixed (ReadWrite, 0x14000000, 0x1000) // MMSYS config: routing, clock gates
                Memory32Fixed (ReadWrite, 0x14005000, 0x2000) // OVL0, OVL0_2L
                Memory32Fixed (ReadWrite, 0x14007000, 0x1000) // RDMA0
                Memory32Fixed (ReadWrite, 0x14009000, 0x7000) // COLOR0 .. DITHER0 (0x1400A000 unused)
                Memory32Fixed (ReadWrite, 0x14013000, 0x1000) // DSI0
                Memory32Fixed (ReadWrite, 0x1100E000, 0x1000) // DISP_PWM0
                Interrupt (ResourceConsumer, Level, ActiveHigh, Exclusive) { 428 } // GPU
                Interrupt (ResourceConsumer, Level, ActiveHigh, Exclusive) { 429 } // MMU
                Interrupt (ResourceConsumer, Level, ActiveHigh, Exclusive) { 430 } // JOB
                // The panel: edp_en, edp_rst, bl_power, avdd, vdd18, vdd33,
                // avee, vdd12 (stock panel1@0). Opened only when the display
                // first goes off, so GPU0 does not wait for GPO0 to start; a
                // closed pin keeps its last level. GPIO15 is also the enable
                // pin of the stock rt5133, which is disabled.
                GpioIo (Exclusive, PullDefault, 0, 0, IoRestrictionNoneAndPreserve,
                    "\\_SB.GPO0", 0, ResourceConsumer, , ) { 37 }
                GpioIo (Exclusive, PullDefault, 0, 0, IoRestrictionNoneAndPreserve,
                    "\\_SB.GPO0", 0, ResourceConsumer, , ) { 43 }
                GpioIo (Exclusive, PullDefault, 0, 0, IoRestrictionNoneAndPreserve,
                    "\\_SB.GPO0", 0, ResourceConsumer, , ) { 15 }
                GpioIo (Exclusive, PullDefault, 0, 0, IoRestrictionNoneAndPreserve,
                    "\\_SB.GPO0", 0, ResourceConsumer, , ) { 3 }
                GpioIo (Exclusive, PullDefault, 0, 0, IoRestrictionNoneAndPreserve,
                    "\\_SB.GPO0", 0, ResourceConsumer, , ) { 155 }
                GpioIo (Exclusive, PullDefault, 0, 0, IoRestrictionNoneAndPreserve,
                    "\\_SB.GPO0", 0, ResourceConsumer, , ) { 49 }
                GpioIo (Exclusive, PullDefault, 0, 0, IoRestrictionNoneAndPreserve,
                    "\\_SB.GPO0", 0, ResourceConsumer, , ) { 153 }
                GpioIo (Exclusive, PullDefault, 0, 0, IoRestrictionNoneAndPreserve,
                    "\\_SB.GPO0", 0, ResourceConsumer, , ) { 36 }
            })
            // The pin of each GpioIo resource above, in order: the driver
            // tells the connections apart by it.
            Method (PNLG, 0, NotSerialized)
            {
                Return (Buffer () { 37, 43, 15, 3, 155, 49, 153, 36 })
            }
            // LK's eFuse words that the GPU's DVFS needs (its segment among
            // them), or an empty buffer when the firmware installed none.
            Method (DVIN, 0, NotSerialized)
            {
                If (CondRefOf (\_SB.DVIF))
                {
                    Return (\_SB.DVIF)
                }
                Return (Buffer (Zero) {})
            }
            // The firmware scanout handoff record (48 bytes) that DISP also
            // returns, for the driver to compare with the boot display.
            Method (DFBI, 0, NotSerialized) { Return (\_SB.DISP.DFBI ()) }
            // EDID 1.4 base block of the internal panel, which has no DDC:
            // 2240x1400 at 60 Hz, 302 x 188 mm. Generated by Mu-Silicium
            // t70proPkg/Tools/panel-edid.py --asl; regenerate it, do not edit.
            Method (EDID, 0, NotSerialized)
            {
                Return (Buffer (0x80)
                {
                    /* 0000 */  0x00, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0x00,
                    /* 0008 */  0x21, 0xC1, 0x01, 0x00, 0x00, 0x00, 0x00, 0x00,
                    /* 0010 */  0x00, 0x24, 0x01, 0x04, 0xA0, 0x1E, 0x13, 0x78,
                    /* 0018 */  0x06, 0xEE, 0x91, 0xA3, 0x54, 0x4C, 0x99, 0x26,
                    /* 0020 */  0x0F, 0x50, 0x54, 0x00, 0x00, 0x00, 0x01, 0x01,
                    /* 0028 */  0x01, 0x01, 0x01, 0x01, 0x01, 0x01, 0x01, 0x01,
                    /* 0030 */  0x01, 0x01, 0x01, 0x01, 0x01, 0x01, 0xCE, 0x5A,
                    /* 0038 */  0xC0, 0x50, 0x80, 0x78, 0x0E, 0x51, 0x28, 0x08,
                    /* 0040 */  0xF8, 0x0C, 0x2E, 0xBC, 0x10, 0x00, 0x00, 0x18,
                    /* 0048 */  0x00, 0x00, 0x00, 0xFC, 0x00, 0x54, 0x37, 0x30,
                    /* 0050 */  0x20, 0x50, 0x72, 0x6F, 0x20, 0x4C, 0x43, 0x44,
                    /* 0058 */  0x0A, 0x20, 0x00, 0x00, 0x00, 0x10, 0x00, 0x00,
                    /* 0060 */  0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
                    /* 0068 */  0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x10,
                    /* 0070 */  0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
                    /* 0078 */  0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x4D
                })
            }
        }

        Device (USB0)
        {
            // This revision only binds the host that verifies the GPIO
            // output provider before enabling USB-C source power.
            Name (_HID, "HANA67AC")
            Name (_UID, Zero)
            Name (_CCA, Zero)
            // Custom UCX USB2 controller (MUSB): serial bus, USB, programming
            // interface 0x80 (not UHCI/OHCI/EHCI/xHCI).
            Name (_CLS, Package () { 0x0C, 0x03, 0x80 })
            // Mux selector and the exact shared parent PCW/post-divider.
            // The one-based encoding reserves zero for an unstable sample.
            Method (MREF, 0, NotSerialized)
            {
                Store (And (MUMX, 0x03000000), Local0)
                Store (ShiftRight (Local0, 24), Local2)
                Store (Zero, Local3)
                If (Local2)
                {
                    Store (And (UPC1, 0x073FFFFF), Local4)
                    If (LNot (IPLF (One))) { Return (Zero) }
                    // The supported VCO range fits in 21 bits after removing
                    // 0x80000 from the PCW. Keep all three post-divider bits.
                    Store (Subtract (And (Local4, 0x3FFFFF), 0x80000), Local5)
                    If (LGreater (Local5, 0x1FFFFF)) { Return (Zero) }
                    Store (Or (Local5, ShiftRight (And (Local4, 0x07000000), 3)), Local3)
                    If (LNotEqual (And (UPC1, 0x073FFFFF), Local4)) { Return (Zero) }
                }
                If (LNotEqual (And (MUMX, 0x03000000), Local0)) { Return (Zero) }
                Return (Add (Or (ShiftLeft (Local3, 8), Local2), One))
            }

            // 24 bits of parent rate, 6 bits of USBPLL PCW and 2 bits of
            // selector. The identity survives loss of USBPLL power.
            Method (MCID, 0, NotSerialized)
            {
                Store (And (MUPC, 0x073FFFFF), Local0)
                // USBPLL PCWs that round to the observed 2496 MHz.
                If (LOr (LLess (Local0, 0x17FFE1), LGreaterEqual (Local0, 0x180020))) { Return (Zero) }
                Store (MREF (), Local1)
                If (LOr (LNot (Local1), LNotEqual (And (MUPC, 0x073FFFFF), Local0))) { Return (Zero) }
                Return (Add (Local1, ShiftLeft (Subtract (Local0, 0x17FFE1), 2)))
            }

            Method (MCON, 0, NotSerialized)
            {
                // USBPLL's stock HAVE_RST_BAR flag makes CON0 bit 23
                // part of the live-clock proof.
                Return (LAnd (LEqual (And (MUPW, 7), 5),
                    LAnd (And (MUPC, 0x00800000),
                        LNot (LOr (And (MUMX, 0x80000000), And (MUGT, 2))))))
            }

            Method (MCLK, 0, Serialized)
            {
                If (LNot (MCON ())) { Return (Zero) }
                Store (MCID (), Local0)
                If (LNot (MCON ())) { Return (Zero) }
                Return (Local0)
            }

            Method (MPCK, 2, NotSerialized)
            {
                Return (LAnd (LEqual (MCID (), Arg0), LEqual (And (MUPW, 7), Arg1)))
            }

            Method (MISO, 0, NotSerialized)
            {
                Return (LAnd (LEqual (And (MUPW, 7), 2),
                    LAnd (And (MUMX, 0x80000000), And (MUGT, 2))))
            }

            // clk-common.ko mtk_pll_set_rate with the stock USBPLL
            // descriptor: CON0 PCW/post-divider, CON1 PCW_CHG, 20 us delay.
            // Only a blank dedicated PLL with its outputs isolated and both
            // USB gates closed may inherit the previous D0 rate.
            Method (MPRG, 1, NotSerialized)
            {
                Store (And (Subtract (Arg0, One), 0xFC), Local0)
                If (LEqual (Local0, 0xFC)) { Return (Zero) }
                Store (MREF (), Local1)
                If (LOr (LNot (Local1), LNotEqual (Local1, Subtract (Arg0, Local0)))) { Return (Zero) }
                Store (MUPC, Local2)
                If (LOr (And (Local2, 0x07BFFFFF), LNot (MISO ()))) { Return (Zero) }
                If (LNotEqual (MUPC, Local2)) { Return (Zero) }
                Store (Or (Local2, Add (0x17FFE1, ShiftRight (Local0, 2))), MUPC)
                If (LOr (LNot (MPCK (Arg0, 2)), LNot (MISO ()))) { Return (Zero) }
                Store (Or (MUPD, 0x80000000), MUPD)
                Stall (20)
                Return (LAnd (MPCK (Arg0, 2), MISO ()))
            }

            // clk-common.ko mtk_pll_prepare and CLK_CFG_9_CLR. MPRG can
            // restore a blank USBPLL. The shared UNIVPLL and selector are read-only.
            Method (MGON, 1, Serialized)
            {
                If (LOr (LEqual (Arg0, Zero), LGreater (Arg0, 0xFFFFFFFF))) { Return (Zero) }
                If (LNotEqual (MCID (), Arg0))
                {
                    If (LNot (MPRG (Arg0))) { Return (Zero) }
                }
                Store (MUPW, Local0)
                If (LNotEqual (And (Local0, 7), 5))
                {
                    // Begin in the fully isolated stock off state.
                    If (LOr (LNotEqual (And (Local0, 7), 2), And (MUPC, 0x00800000))) { Return (Zero) }
                    Store (Or (Local0, One), MUPW)
                    Stall (One)
                    If (LNot (MPCK (Arg0, 3))) { Return (Zero) }
                    Store (And (MUPW, 0xFFFFFFFD), MUPW)
                    Stall (One)
                    If (LNot (MPCK (Arg0, One))) { Return (Zero) }
                    Store (Or (MUPW, 4), MUPW)
                    Stall (20)
                    If (LNot (MPCK (Arg0, 5))) { Return (Zero) }
                    Store (Or (MUPC, 0x00800000), MUPC)
                    If (LNot (And (MUPC, 0x00800000))) { Return (Zero) }
                }

                If (LOr (LNot (MPCK (Arg0, 5)), LNot (And (MUPC, 0x00800000)))) { Return (Zero) }
                If (And (MUMX, 0x80000000)) { Store (0x80000000, MUTC) }
                If (And (MUMX, 0x80000000)) { Return (Zero) }
                If (LOr (LNot (MPCK (Arg0, 5)), LNot (And (MUPC, 0x00800000)))) { Return (Zero) }
                If (And (MUGT, 2)) { Store (2, MUGC) }
                Store (MCLK (), Local0)
                If (LNotEqual (Local0, Arg0)) { Return (Zero) }
                Return (Local0)
            }

            // Only the Type-C host path uses the TCPC over I2C6.
            Method (MPGO, 0, NotSerialized)
            {
                Return (LAnd (LEqual (MREV, 2), LEqual (MHPW, 2)))
            }
            // The controller and the onboard hub work without the Type-C chip.
            // An I2C6 that is late or absent must not hold USB back.
            Name (TREG, Zero)
            OperationRegion (TCIO, GenericSerialBus, Zero, 0x100)
            Field (TCIO, BufferAcc, NoLock, Preserve)
            {
                Connection (I2cSerialBusV2 (0x4E, ControllerInitiated, 400000,
                    AddressingMode7Bit, "\\_SB.I2C6", 0, ResourceConsumer, , Shared, )),
                AccessAs (BufferAcc, AttribByte),
                TVL0, 8, TVH0, 8, TDL0, 8, TDH0, 8,
                Offset (0x19), TCTL, 8, TROL, 8,
                Offset (0x1C), TPCT, 8,
                Offset (0x1D), TCCS, 8, TPWR, 8,
                Offset (0x97), TVS0, 8
            }
            Method (_REG, 2, Serialized)
            {
                If (LEqual (Arg0, 0x09)) { Store (LEqual (Arg1, One), TREG) }
            }
            Method (TCRD, 1, NotSerialized)
            {
                // AttribByte result contains status, reserved byte and data.
                If (LNotEqual (ObjectType (Arg0), 3)) { Return (0x100) }
                If (LLess (SizeOf (Arg0), 3)) { Return (0x100) }
                If (DerefOf (Index (Arg0, Zero))) { Return (0x100) }
                Return (DerefOf (Index (Arg0, 2)))
            }
            Method (TCSM, 0, NotSerialized)
            {
                Store (TCRD (TROL), Local0)
                Store (TCRD (TCCS), Local1)
                Store (TCRD (TPWR), Local2)
                Store (TCRD (TVS0), Local3)
                Store (TCRD (TCTL), Local4)
                Store (TCRD (TPCT), Local5)
                If (LGreater (Or (Or (Or (Local0, Local1), Or (Local2, Local3)),
                    Or (Local4, Local5)), 0xFF)) { Return (Zero) }
                // Report a valid VBUS-off state too. VBUS present and safe0V
                // together are inconsistent and leave the sample unknown.
                If (LOr (LNotEqual (And (Local2, 0x48), 0x08),
                    LAnd (And (Local2, 4), And (Local3, 2)))) { Return (Zero) }
                // Match UsbSampleTcpc: bits 25..27 carry VCONN, the
                // selected CC pin and BIST. Ignore orientation without VCONN.
                Store (0x01000000, Local6)
                If (And (Local5, One))
                {
                    Store (Or (0x03000000, ShiftLeft (And (Local4, 3), 26)), Local6)
                }
                Return (Or (Local6, Or (ShiftLeft (Local0, 16),
                    Or (ShiftLeft (Local1, 8), Local2))))
            }
            // A stable HUSB311 snapshot brackets the individual register
            // reads. The driver decodes the role and CC termination.
            Method (MTCV, 0, Serialized)
            {
                If (LNot (LAnd (TREG, \_SB.I2C6.IRDY ()))) { Return (Zero) }
                // HUSB311 vendor 0x2E99 and product 0x0311.
                If (LOr (LNotEqual (TCRD (TVL0), 0x99), LNotEqual (TCRD (TVH0), 0x2E))) { Return (Zero) }
                If (LOr (LNotEqual (TCRD (TDL0), 0x11), LNotEqual (TCRD (TDH0), 3))) { Return (Zero) }
                Store (TCSM (), Local0)
                If (LNot (Local0)) { Return (Zero) }
                If (LNotEqual (TCSM (), Local0)) { Return (Zero) }
                Return (Local0)
            }

            OperationRegion (UGIO, SystemMemory, 0x10005000, 0x3D4)
            Field (UGIO, DWordAcc, NoLock, Preserve)
            {
                UDR0, 32, Offset (0x020), UDR2, 32, Offset (0x030), UDR3, 32,
                Offset (0x200), UDI0, 32, Offset (0x220), UDI2, 32, Offset (0x230), UDI3, 32,
                Offset (0x300), UMD0, 32, Offset (0x310), UMD1, 32,
                Offset (0x3A0), UMA0, 32, Offset (0x3C0), UMC0, 32, Offset (0x3D0), UMD3, 32
            }
            // GPIO48 charge enable: direction, output latch, input and mode.
            // GPIO86 output latch.
            Field (UGIO, DWordAcc, NoLock, Preserve)
            {
                Offset (0x010), UDR1, 32, Offset (0x110), UDO1, 32, Offset (0x120), UDO2, 32,
                Offset (0x210), UDI1, 32, Offset (0x360), UMB0, 32
            }
            // GPIO10 ID input, GPIO4 hub 5V, GPIO86 boost, GPIO99 mux,
            // GPIO104 hub reset. Check physical levels in GPIO mode.
            Method (MRGP, 1, NotSerialized)
            {
                If (Or (Or (And (UMD0, 0xF0000), And (UMD1, 0xF00)),
                    Or (And (UMA0, 0xF000000), Or (And (UMC0, 0xF000), And (UMD3, 0xF)))))
                { Return (Zero) }
                If (LOr (LNotEqual (And (UDR0, 0x410), 0x10),
                    LOr (LNot (And (UDR2, 0x400000)), LNotEqual (And (UDR3, 0x108), 0x108))))
                { Return (Zero) }
                Store (And (UDI0, 0x410), Local0)
                Store (And (UDI2, 0x400000), Local1)
                Store (And (UDI3, 0x108), Local2)
                If (LEqual (Arg0, 3))
                {
                    // Type-C alone uses the TCPC, with the hub mux and 5V off.
                    Return (LAnd (LNot (And (Local0, 0x10)), LAnd (Local1, LNot (And (Local2, 8)))))
                }
                If (LEqual (Arg0, 2))
                {
                    // Pogo docked behind the powered onboard hub works with or
                    // without Type-C OTG boost (GPIO86) active simultaneously.
                    Return (LAnd (LNot (And (Local0, 0x400)),
                        LAnd (And (Local0, 0x10), LEqual (Local2, 0x108))))
                }
                // Type-C source keeps the same hub power and mux even when ID changes.
                Return (LAnd (And (Local0, 0x10), LAnd (LEqual (Local2, 0x108),
                    LEqual (Local1, 0x400000))))
            }
            // Return 0 for an inactive route, 1 for an active route and
            // 2 if the GPIO observations disagree.
            // The charger boost pins as the USB-C source in MtkUsb sees them:
            // GPIO48 in byte 0 and GPIO86 in byte 1, each with the mode in
            // bits 7:4, the output latch in bit 2, the direction in bit 1 and
            // the pad level in bit 0. Bit 24 marks a valid sample.
            Method (MOPS, 0, NotSerialized)
            {
                Store (Or (Or (ShiftLeft (And (UMB0, 0xF), 4), ShiftRight (And (UDI1, 0x10000), 16)),
                    Or (ShiftRight (And (UDR1, 0x10000), 15), ShiftRight (And (UDO1, 0x10000), 14))), Local0)
                Store (Or (Or (ShiftRight (And (UMA0, 0xF000000), 20), ShiftRight (And (UDI2, 0x400000), 22)),
                    Or (ShiftRight (And (UDR2, 0x400000), 21), ShiftRight (And (UDO2, 0x400000), 20))), Local1)
                Return (Or (0x01000000, Or (ShiftLeft (Local1, 8), Local0)))
            }
            // Two equal samples, or zero.
            Method (MOTP, 0, Serialized)
            {
                Store (MOPS (), Local0)
                If (LNotEqual (MOPS (), Local0)) { Return (Zero) }
                Return (Local0)
            }
            Method (MROU, 1, Serialized)
            {
                If (LGreater (Arg0, 3)) { Return (Zero) }
                Store (MRGP (Arg0), Local0)
                If (LNotEqual (MRGP (Arg0), Local0)) { Return (2) }
                Return (And (Local0, One))
            }

            Method (MHRD, 0, Serialized)
            {
                If (LAnd (LEqual (MRAD, One),
                    LOr (
                        LAnd (LEqual (MREV, One),
                            LAnd (LEqual (MFLG, 0x7F), LEqual (MHPW, Zero))),
                        LAnd (LEqual (MREV, 2),
                            LOr (
                                LAnd (LEqual (MFLG, 0x7F),
                                    LOr (LEqual (MHPW, One), LEqual (MHPW, 3))),
                                LAnd (LEqual (MFLG, 0xEF), LEqual (MHPW, 2))
                            )
                        )
                    )
                ))
                {
                    If (LAnd (LEqual (MBAR, 0x11200000), LAnd (LEqual (MLEN, 0x10000),
                        LAnd (LEqual (MPHY, 0x11F40000), LEqual (MPLN, 0x10000)))))
                    {
                        If (LAnd (LEqual (MIRQ, 160), LAnd (LEqual (MEPS, 16),
                            LAnd (LEqual (MPRT, One), LAnd (LEqual (MFIF, One), LEqual (MEVT, 0x30))))))
                        {
                            If (LAnd (LEqual (MPSV, One),
                                LAnd (LEqual (And (MPST, 0xFFFFF8FC), Zero),
                                LAnd (And (MPST, 0x100), LLessEqual (MPCH, 0x1F)))))
                            {
                                If (LNotEqual (And (MPST, 0x600), 0x600))
                                {
                                    If (LOr (And (MPST, One), LEqual (MPST, 0x100)))
                                    {
                                        If (LEqual (MRAD, One)) { Return (One) }
                                    }
                                }
                            }
                        }
                    }
                }
                Return (Zero)
            }
            // The controller is always present. Firmware writes the record only
            // for a host it left running; MtkUsb checks the record itself and
            // otherwise starts from the live clock state.
            Method (_STA, 0, NotSerialized) { Return (0x0F) }
            Name (UCRS, ResourceTemplate ()
            {
                Memory32Fixed (ReadWrite, 0x11200000, 0x10000)
                Memory32Fixed (ReadOnly, 0x43F7F100, 0x40)
                // T70 USB2 PHY, used to verify the live host data path.
                // Stock generic TPHY child owns 0x700 bytes at this base.
                Memory32Fixed (ReadWrite, 0x11F40000, 0x700)
                Interrupt (ResourceConsumer, Level, ActiveHigh, Exclusive) { 160 }
                // USB-C Type-C status uses the HUSB311 TCPC. The charger and
                // its pins belong to BAT0, while the controller and pogo path
                // remain available without I2C6 or GPO0.
                I2cSerialBusV2 (0x4E, ControllerInitiated, 400000,
                    AddressingMode7Bit, "\\_SB.I2C6", 0, ResourceConsumer, , Shared, )
            })
            Method (_CRS, 0, NotSerialized) { Return (UCRS) }
        }

        Device (DISP)
        {
            Name (_HID, "HANA678C")
            Name (_UID, Zero)
            Name (_CLS, Package () { 3, 0, 0 })
            Name (_CCA, Zero)
            Method (DRDY, 0, NotSerialized)
            {
                If (LAnd (LEqual (DRAD, One), LAnd (LEqual (DREV, One),
                    LAnd (LEqual (DFMT, One), LAnd (LEqual (DRL0, Zero), LEqual (DRL1, Zero))))))
                {
                    If (LAnd (LGreater (DWID, Zero), LAnd (LLessEqual (DWID, 4096),
                        LAnd (LGreater (DHEI, Zero), LLessEqual (DHEI, 4096)))))
                    {
                        If (LAnd (LGreaterEqual (DPIT, Multiply (DWID, 4)),
                            LAnd (LLessEqual (DPIT, 65536), LEqual (And (DPIT, 3), Zero))))
                        {
                            If (LAnd (LEqual (DSHI, Zero), LAnd (LLessEqual (DSLO, 0x04000000),
                                LGreaterEqual (DSLO, Multiply (DPIT, DHEI)))))
                            {
                                If (LAnd (LLess (DBHI, 16), LEqual (And (DBLO, 0xFFF), Zero)))
                                {
                                    If (LOr (LGreater (DBHI, Zero), LGreaterEqual (DBLO, 0x40000000)))
                                    {
                                        If (LLessEqual (Add (Add (ShiftLeft (DBHI, 32), DBLO), DSLO), 0x1000000000))
                                        { Return (One) }
                                    }
                                }
                            }
                        }
                    }
                }
                Return (Zero)
            }
            Method (_STA, 0, NotSerialized)
            {
                // GPU0 reports the internal monitor through WDDM. Keep DFBI
                // accessible to AML, exposing the legacy adapter only if
                // firmware cannot enumerate GPU0.
                If (\_SB.GPU0._STA ()) { Return (Zero) }
                If (DRDY ()) { Return (0x0F) }
                Return (Zero)
            }
            Method (DFBI, 0, Serialized)
            {
                Name (INFO, Buffer (0x30) {})
                CreateDWordField (INFO, 0, RRDY)
                CreateDWordField (INFO, 4, RREV)
                CreateDWordField (INFO, 8, RBLO)
                CreateDWordField (INFO, 12, RBHI)
                CreateDWordField (INFO, 16, RSLO)
                CreateDWordField (INFO, 20, RSHI)
                CreateDWordField (INFO, 24, RWID)
                CreateDWordField (INFO, 28, RHEI)
                CreateDWordField (INFO, 32, RPIT)
                CreateDWordField (INFO, 36, RFMT)
                Store (DRDY (), RRDY)
                Store (DREV, RREV)
                Store (DBLO, RBLO) Store (DBHI, RBHI)
                Store (DSLO, RSLO) Store (DSHI, RSHI)
                Store (DWID, RWID) Store (DHEI, RHEI)
                Store (DPIT, RPIT) Store (DFMT, RFMT)
                Return (INFO)
            }
            Name (_CRS, ResourceTemplate ()
            { Memory32Fixed (ReadOnly, 0x43F7F0C0, 0x30) })
        }

        Device (UFS0)
        {
            Name (_HID, "HANA678B")
            Name (_UID, Zero)
            Name (_CCA, Zero)
            Method (URDY, 0, NotSerialized)
            {
                If (LAnd (LEqual (UREV, One), LAnd (LEqual (URAD, One),
                    LAnd (LEqual (UBAR, 0x11270000), LEqual (ULUN, 2)))))
                { Return (One) }
                Return (Zero)
            }
            Method (_STA, 0, NotSerialized)
            {
                If (URDY ()) { Return (0x0F) }
                Return (Zero)
            }
            Name (_CRS, ResourceTemplate ()
            {
                Memory32Fixed (ReadWrite, 0x11270000, 0x2300)
                Memory32Fixed (ReadOnly, 0x43F7F0B0, 0x10)
                Interrupt (ResourceConsumer, Level, ActiveHigh, Exclusive) { 169 }
            })
        }

        // Stock /soc/mmc@11240000: MSDC1 is a custom host, not SDHCI.
        // _STA describes the fixed controller, independently of card presence.
        // The OS host driver must own card events, clocks and VMCH/VMC power;
        // this namespace does not claim that such a Windows driver is installed.
        Device (SDC1)
        {
            Name (_HID, "HANA6792")
            Name (_UID, One)
            Name (_CCA, Zero)
            Name (_RMV, Zero)
            // No _DEP on GPO0: SDCD reads GPIO7 directly from MMIO after
            // GPO0.GRDY() (UEFI handoff), so SD boot stays independent of
            // MtkGpio / inbox GPIOClx0101 before \SystemRoot mounts.
            Method (_STA, 0, NotSerialized)
            {
                If (\_SB.GPO0.GRDY ()) { Return (0x0F) }
                Return (Zero)
            }

            // MT6789 TOP_MSDC30_1_SEL and IFRAO_MSDC1/SRC. Only change
            // MSDC1 fields and write-one aliases. Keep AXI/PLLs read-only.
            OperationRegion (SCTP, SystemMemory, 0x10000000, 0x8C)
            Field (SCTP, DWordAcc, NoLock, WriteAsZeros)
            {
                Offset (0x04), SCUP, 32,
                Offset (0x80), SCMX, 32, SCMS, 32, SCCL, 32
            }
            // Read-only APMIXED_MSDCPLL (0x1000C350..0x1000C35F).
            OperationRegion (SMPL, SystemMemory, 0x1000C350, 0x10)
            Field (SMPL, DWordAcc, NoLock, Preserve)
            {
                MSC0, 32, MSC1, 32, Offset (0x0C), MSPW, 32
            }
            OperationRegion (SCIF, SystemMemory, 0x10001088, 0x10)
            Field (SCIF, DWordAcc, NoLock, WriteAsZeros)
            { SCSE, 32, SCEN, 32, Offset (0x0C), SCST, 32 }
            OperationRegion (SCTN, SystemMemory, 0x11EF0000, 8)
            Field (SCTN, DWordAcc, NoLock, WriteAsZeros)
            { SCT0, 32, SCT1, 32 }

            OperationRegion (SDGP, SystemMemory, 0x10005000, 0x3A0)
            Field (SDGP, DWordAcc, NoLock, WriteAsZeros)
            {
                SDD0, 32, Offset (0x20), SDDR, 32, Offset (0x28), SDDC, 32,
                Offset (0x200), SDIN, 32, Offset (0x300), SDM0, 32,
                Offset (0x380), SDM1, 32, Offset (0x38C), SDW1, 32,
                SDM2, 32, Offset (0x39C), SDW2, 32
            }
            OperationRegion (SDRT, SystemMemory, 0x11EA0000, 0xFC)
            Field (SDRT, DWordAcc, NoLock, WriteAsZeros)
            {
                Offset (0x30), PDRV, 32, PDVS, 32, PDVC, 32,
                Offset (0x80), PIES, 32, PISS, 32,
                Offset (0xB0), PUPD, 32, PUPS, 32, PUPC, 32,
                Offset (0xE0), PRZV, 32, PRZS, 32, PRZC, 32,
                Offset (0xF0), PROV, 32, PROS, 32, PROC, 32
            }

            // The card detect input is active high. GPIO7 must be an input
            // in GPIO mode, and the GPIO driver owns its both-edge interrupt.
            Method (SDCD, 0, Serialized)
            {
                If (LNot (\_SB.GPO0.GRDY ())) { Return (2) }
                If (LOr (And (SDD0, 0x80), And (SDM0, 0x70000000))) { Return (2) }
                Store (SDIN, Local0)
                If (LEqual (Local0, 0xFFFFFFFF)) { Return (2) }
                If (And (Local0, 0x80)) { Return (One) }
                Return (Zero)
            }

            Method (SDEL, 0, NotSerialized)
            {
                Store (PIES, Local0)
                If (LOr (LEqual (Local0, 0xFFFFFFFF), And (SDDR, 0x1F00))) { Return (Zero) }
                If (LNotEqual (And (Local0, 0x7C), 0x7C)) { Return (Zero) }
                If (LNotEqual (And (PDRV, 0x07FFFE00), 0x036DB600)) { Return (Zero) }
                If (LNotEqual (And (PUPD, 0x3F), One)) { Return (Zero) }
                If (LNotEqual (And (PRZV, 0x3F), 0x3E)) { Return (Zero) }
                Return (LEqual (And (PROV, 0x3F), One))
            }

            Method (SDPD, 0, NotSerialized)
            {
                Return (LAnd (SDEL (), LAnd (
                    LEqual (And (SDM1, 0x70000000), 0x10000000),
                    LEqual (And (SDM2, 0x77777), 0x11111))))
            }

            // Stock pinctrl default state, also used by GpioImplLib.
            // The source gate is closed for the entire electrical change.
            Method (SDPC, 0, NotSerialized)
            {
                If (LNotEqual (And (SCST, 0x10010), 0x10000)) { Return (Zero) }
                If (SDPD ()) { Return (One) }
                If (LEqual (SDDR, 0xFFFFFFFF)) { Return (Zero) }
                If (LOr (LEqual (SDM1, 0xFFFFFFFF), LEqual (SDM2, 0xFFFFFFFF))) { Return (Zero) }
                If (LOr (LEqual (PIES, 0xFFFFFFFF), LEqual (PDRV, 0xFFFFFFFF))) { Return (Zero) }
                If (LOr (LEqual (PUPD, 0xFFFFFFFF), LEqual (PRZV, 0xFFFFFFFF))) { Return (Zero) }
                If (LEqual (PROV, 0xFFFFFFFF)) { Return (Zero) }
                Store (0x1F00, SDDC)
                Store (0x7C, PISS)
                Store (0x04924800, PDVC)
                Store (0x036DB600, PDVS)
                Store (0x3E, PUPC) Store (One, PUPS)
                Store (One, PRZC) Store (0x3E, PRZS)
                Store (0x3E, PROC) Store (One, PROS)
                If (LNot (SDEL ())) { Return (Zero) }
                Store (0x90000000, SDW1)
                Store (0x99999, SDW2)
                Return (SDPD ())
            }

            Method (SDBS, 0, NotSerialized)
            {
                Store (IAXI, Local0)
                If (LOr (LEqual (Local0, 0xFFFFFFFF), LGreater (And (Local0, 7), 5))) { Return (Zero) }
                If (LAnd (And (Local0, 7), LNot (IPLF (Zero)))) { Return (Zero) }
                Return (LEqual (IAXI, Local0))
            }

            // Read-only APMIXED_MSDCPLL frequency in Hz, matching ClockImplLib.
            Method (MSPF, 0, NotSerialized)
            {
                Store (MSC0, Local0) Store (MSC1, Local1) Store (MSPW, Local2)
                If (LOr (LEqual (Local0, 0xFFFFFFFF), LOr (LNotEqual (And (Local0, One), One),
                    LNotEqual (And (Local2, 3), One)))) { Return (Zero) }
                Store (ShiftRight (Multiply (And (Local1, 0x3FFFFF), 26000000), 14), Local3)
                If (LOr (LLess (Local3, 1500000000), LGreater (Local3, 3800000000))) { Return (Zero) }
                Store (ShiftLeft (One, And (ShiftRight (Local1, 24), 7)), Local4)
                Divide (Add (Local3, Subtract (Local4, One)), Local4, , Local3)
                Divide (Add (Local3, 50000), 100000, , Local3)
                Multiply (Local3, 100000, Local3)
                If (LOr (LNotEqual (MSC0, Local0), LOr (LNotEqual (MSC1, Local1),
                    LNotEqual (MSPW, Local2)))) { Return (Zero) }
                Return (Local3)
            }

            // Validated live TOP_MSDC30_1_SEL frequency in Hz, or 0 if gated/unsupported.
            // Supported parents: mux 0 (26 MHz), mux 2 (MAINPLL/12 ~182 MHz),
            // mux 4 (MSDCPLL/2 ~192-200 MHz).
            Method (SCFR, 0, NotSerialized)
            {
                Store (SCMX, Local0)
                If (LOr (LEqual (Local0, 0xFFFFFFFF), And (Local0, 0x8000))) { Return (Zero) }
                Store (And (ShiftRight (Local0, 8), 7), Local1)
                If (LEqual (Local1, Zero)) { Store (26000000, Local2) }
                ElseIf (LEqual (Local1, 2))
                {
                    Store (IPLF (Zero), Local3)
                    If (LEqual (Local3, Zero)) { Return (Zero) }
                    Divide (Local3, 12, , Local2)
                }
                ElseIf (LEqual (Local1, 4))
                {
                    Store (MSPF (), Local3)
                    If (LEqual (Local3, Zero)) { Return (Zero) }
                    Divide (Local3, 2, , Local2)
                }
                Else { Return (Zero) }
                If (LOr (LLess (Local2, 10000000), LGreater (Local2, 200000000))) { Return (Zero) }
                If (LNotEqual (SCMX, Local0)) { Return (Zero) }
                Return (Local2)
            }

            // 0 opens HCLK. 1 isolates the source and selects the highest
            // verified live source (MSDCPLL_D2 -> MAINPLL_D6_D2 -> OSC26M).
            // 2 opens the prepared source. 3 closes source and HCLK.
            // The host ends commands/DMA and stops its card clock before 1/3.
            Method (SCOP, 1, Serialized)
            {
                If (LOr (LGreater (Arg0, 3), LNot (SDBS ()))) { Return (Zero) }
                Store (SCST, Local0)
                If (LEqual (Local0, 0xFFFFFFFF)) { Return (Zero) }
                If (LEqual (Arg0, Zero))
                {
                    If (And (Local0, 0x10)) { Store (0x10, SCEN) }
                    Store (SCST, Local0)
                    If (LNot (And (Local0, 0x10))) { Return (One) }
                    Return (Zero)
                }
                If (LEqual (Arg0, 2))
                {
                    If (LOr (And (Local0, 0x10), LOr (LNot (SCFR ()), LNot (SDPD ()))))
                    { Return (Zero) }
                    If (And (Local0, 0x10000)) { Store (0x10000, SCEN) }
                    If (LAnd (SDBS (), LAnd (LNot (And (SCST, 0x10010)), LNotEqual (SCFR (), Zero))))
                    { Return (One) }
                    Store (0x10000, SCSE)
                    Return (Zero)
                }

                If (LAnd (LEqual (Arg0, 3), LEqual (And (Local0, 0x10010), 0x10010)))
                { Return (One) }
                If (And (Local0, 0x10)) { Return (Zero) }
                If (LNot (And (Local0, 0x10000))) { Store (0x10000, SCSE) }
                Store (SCST, Local1)
                If (LNotEqual (And (Local1, 0x10010), 0x10000)) { Return (Zero) }
                If (LEqual (Arg0, 3))
                {
                    Store (0x10, SCSE)
                    Store (SCST, Local1)
                    If (LAnd (LNotEqual (Local1, 0xFFFFFFFF), LEqual (And (Local1, 0x10010), 0x10010)))
                    { Return (One) }
                    Return (Zero)
                }

                Store (Zero, Local3)
                Store (MSPF (), Local4)
                If (LNotEqual (Local4, Zero))
                {
                    Divide (Local4, 2, , Local4)
                    If (LAnd (LNot (LLess (Local4, 160000000)), LNot (LGreater (Local4, 200000000))))
                    { Store (4, Local3) }
                }
                If (LEqual (Local3, Zero))
                {
                    Store (IPLF (Zero), Local4)
                    If (LNotEqual (Local4, Zero))
                    {
                        Divide (Local4, 12, , Local4)
                        If (LAnd (LNot (LLess (Local4, 100000000)), LNot (LGreater (Local4, 200000000))))
                        { Store (2, Local3) }
                    }
                }
                Store (ShiftLeft (Local3, 8), Local4)
                Store (SCMX, Local2)
                If (LEqual (Local2, 0xFFFFFFFF)) { Return (Zero) }
                If (LNotEqual (And (Local2, 0x700), Local4))
                {
                    Store (0x700, SCCL)
                    If (Local4) { Store (Local4, SCMS) }
                    Store (0x20000000, SCUP)
                }
                If (And (Local2, 0x8000)) { Store (0x8000, SCCL) }
                If (LAnd (LEqual (And (SCMX, 0x8700), Local4),
                    LAnd (LNotEqual (SCFR (), Zero),
                    LAnd (LEqual (And (SCST, 0x10010), 0x10000), SDPC ()))))
                { Return (One) }
                Return (Zero)
            }

            // Enhanced RX and primary/secondary input delay selection for
            // the MT6789 MSDC1 top block. Called during host reset only.
            Method (SDTC, 0, Serialized)
            {
                If (LOr (LNot (SDBS ()), LOr (And (SCST, 0x10010), LNot (SCFR ()))))
                { Return (Zero) }
                // mtk-mmc.c msdc_init_hw, mt6789 (top_base, enhance_rx, data_tune):
                // EMMC_TOP_CONTROL = SDC_RX_ENH_EN | PAD_DAT_RD_RXDLY_SEL,
                // EMMC_TOP_CMD = PAD_CMD_RD_RXDLY_SEL. SDC_RX_ENH_EN (bit 15)
                // is write-trigger and is not expected to read back.
                Store (0xA000, SCT0)
                Store (0x800, SCT1)
                If (LAnd (LEqual (And (SCT0, 0x7FFF), 0x2000), LEqual (SCT1, 0x800))) { Return (One) }
                Return (Zero)
            }

            Name (_CRS, ResourceTemplate ()
            {
                Memory32Fixed (ReadWrite, 0x11240000, 0x1000)
                Interrupt (ResourceConsumer, Level, ActiveHigh, Exclusive) { 167 }
                // Card presence is sampled directly via SDCD (GPIO7 MMIO).
                // Omit GpioInt so SD boot does not depend on MtkGpio / GPIOClx0101
                // before \SystemRoot is mounted.
                Memory32Fixed (ReadWrite, 0x11EF0000, 0x1000)
            })
            Name (_DSD, Package ()
            {
                ToUUID ("daffd814-6eba-4d8c-8a91-bc9bbf4aa301"),
                Package ()
                {
                    Package () { "bus-width", 4 },
                    Package () { "max-frequency", 200000000 }
                }
            })

            // The card SDPORT enumerates in this slot. sdport.sys treats a
            // slot as removable unless this child (_ADR 8) reports _RMV 0,
            // and it refuses the paging and hibernation usage on a removable
            // slot, so Windows booted from the card would have no page file,
            // crash dump, hibernation or Fast Startup. Card removal is still
            // sampled through SDCD.
            Device (SDMM)
            {
                Name (_ADR, 8)
                Name (_RMV, Zero)
            }
        }

        // IFRAO_AUXADC gate 23 in the stock MT6789 clock binding.
        PowerResource (AXCK, 0, 0)
        {
            OperationRegion (AXRG, SystemMemory, 0x10001088, 0x10)
            Field (AXRG, DWordAcc, NoLock, WriteAsZeros)
            { AXSE, 32, AXCL, 32, Offset (0x0C), AXST, 32 }

            Method (_STA, 0, NotSerialized)
            {
                If (And (AXST, 0x0400)) { Return (Zero) }
                Return (One)
            }
            Method (_ON, 0, Serialized) { Store (0x0400, AXCL) }
            Method (_OFF, 0, Serialized) { Store (0x0400, AXSE) }
        }

        Device (NTC0)
        {
            Name (_HID, "HANA6794")
            Name (_UID, Zero)
            Name (_PR0, Package () { AXCK })

            // clk-mt6789-bus.ko, ifrao_therm (clock 4), IFRAO bank 0 bit 10.
            OperationRegion (TVRG, SystemMemory, 0x10001084, 0x14)
            Field (TVRG, DWordAcc, NoLock, WriteAsZeros)
            { TVCL, 32, Offset (0x0C), TVST, 32, AXGS, 32 }

            // SPM0 owns the INFRACFG_AO page, so NTC0 does not claim the two
            // gate status words in _CRS (Windows reports overlapping ranges
            // as a resource conflict). The driver reads them here: a buffer
            // of two DWORDs, bank 1 status (+0x94, AUXADC) then bank 0 (+0x90, LVTS).
            Method (CKST, 0, Serialized)
            {
                Name (CKBF, Buffer (8) { })
                CreateDWordField (CKBF, Zero, CKAX)
                CreateDWordField (CKBF, 4, CKLV)
                Store (AXGS, CKAX)
                Store (TVST, CKLV)
                Return (CKBF)
            }

            Method (LVON, 0, Serialized)
            {
                Store (TVST, Local0)
                If (LAnd (LNotEqual (Local0, 0xFFFFFFFF), And (Local0, 0x0400)))
                {
                    Store (0x0400, TVCL)
                }
            }
            Name (_CRS, ResourceTemplate ()
            {
                Memory32Fixed (ReadWrite, 0x11001000, 0x1000)
                Memory32Fixed (ReadOnly, 0x11C10198, 4)
                Memory32Fixed (ReadOnly, 0x1100B000, 0x1000)
                Memory32Fixed (ReadOnly, 0x11C101B4, 0x2C)
                Memory32Fixed (ReadOnly, 0x11C102F8, 8)
            })
        }

        // Skin temperature sensor: the stock ap_ntc board thermistor
        // (/thermal-ntc1), the sensor of the stock skin policy. NTC0 owns
        // the AUXADC, so this device claims no resources. MtkThermal reads
        // AUXADC channel CHAN through NTC0 and answers the skin zone's
        // temperature requests.
        Device (TSKN)
        {
            Name (_HID, "HANA679C")
            Name (_UID, Zero)
            Name (_DEP, Package () { NTC0 })
            Name (CHAN, Zero)
        }

        // /thermal-ntc2 is the LTE power amplifier thermistor. NTC0
        // serializes both channels on the shared AUXADC.
        Device (TPA1)
        {
            Name (_HID, "HANA679C")
            Name (_UID, One)
            Name (_STR, Unicode ("LTE PA temperature sensor"))
            Name (_DEP, Package () { NTC0 })
            Name (CHAN, One)
        }

        // CHAN 0x100 + stock LVTS ID. NTC0 retains all MMIO and calibration.
        Method (VDSM, 4, NotSerialized)
        {
            If (LAnd (LEqual (ObjectType (Arg0), 3),
                LAnd (LEqual (Arg0, ToUUID ("14d399cd-7a27-4b18-8fb4-7cb7b9f4e500")),
                LEqual (Arg1, Zero))))
            {
                If (LEqual (Arg2, Zero)) { Return (Buffer () { 0x05 }) }
                If (LEqual (Arg2, 2)) { Return (Arg3) }
            }
            Return (Buffer () { Zero })
        }

        Device (LV01)
        {
            Name (_HID, "HANA679C")
            Name (_UID, 2)
            Name (_STR, Unicode ("CPU little 1 temperature sensor"))
            Name (_DEP, Package () { NTC0 })
            Name (CHAN, 0x101)
        }

        Device (LV02)
        {
            Name (_HID, "HANA679C")
            Name (_UID, 3)
            Name (_STR, Unicode ("CPU little 2 temperature sensor"))
            Name (_DEP, Package () { NTC0 })
            Name (CHAN, 0x102)
        }

        Device (LV03)
        {
            Name (_HID, "HANA679C")
            Name (_UID, 4)
            Name (_STR, Unicode ("CPU little 3 temperature sensor"))
            Name (_DEP, Package () { NTC0 })
            Name (CHAN, 0x103)
        }

        Device (LV04)
        {
            Name (_HID, "HANA679C")
            Name (_UID, 5)
            Name (_STR, Unicode ("CPU little 4 temperature sensor"))
            Name (_DEP, Package () { NTC0 })
            Name (CHAN, 0x104)
        }

        Device (LV05)
        {
            Name (_HID, "HANA679C")
            Name (_UID, 6)
            Name (_STR, Unicode ("CPU big 1 temperature sensor"))
            Name (_DEP, Package () { NTC0 })
            Name (CHAN, 0x105)
        }

        Device (LV06)
        {
            Name (_HID, "HANA679C")
            Name (_UID, 7)
            Name (_STR, Unicode ("CPU big 2 temperature sensor"))
            Name (_DEP, Package () { NTC0 })
            Name (CHAN, 0x106)
        }

        Device (LV07)
        {
            Name (_HID, "HANA679C")
            Name (_UID, 8)
            Name (_STR, Unicode ("CPU big 3 temperature sensor"))
            Name (_DEP, Package () { NTC0 })
            Name (CHAN, 0x107)
        }

        Device (LV08)
        {
            Name (_HID, "HANA679C")
            Name (_UID, 9)
            Name (_STR, Unicode ("CPU big 4 temperature sensor"))
            Name (_DEP, Package () { NTC0 })
            Name (CHAN, 0x108)
        }

        Device (LV09)
        {
            Name (_HID, "HANA679C")
            Name (_UID, 10)
            Name (_STR, Unicode ("GPU 2 temperature sensor"))
            Name (_DEP, Package () { NTC0 })
            Name (CHAN, 0x109)
        }

        Device (LV10)
        {
            Name (_HID, "HANA679C")
            Name (_UID, 11)
            Name (_STR, Unicode ("GPU 1 temperature sensor"))
            Name (_DEP, Package () { NTC0 })
            Name (CHAN, 0x10A)
        }

        Device (LV11)
        {
            Name (_HID, "HANA679C")
            Name (_UID, 12)
            Name (_STR, Unicode ("SoC 1 temperature sensor"))
            Name (_DEP, Package () { NTC0 })
            Name (CHAN, 0x10B)
        }

        Device (LV12)
        {
            Name (_HID, "HANA679C")
            Name (_UID, 13)
            Name (_STR, Unicode ("SoC 2 temperature sensor"))
            Name (_DEP, Package () { NTC0 })
            Name (CHAN, 0x10C)
        }

        Device (LV13)
        {
            Name (_HID, "HANA679C")
            Name (_UID, 14)
            Name (_STR, Unicode ("Modem temperature sensor"))
            Name (_DEP, Package () { NTC0 })
            Name (CHAN, 0x10D)
        }

        // MT6366 thermal inputs use the firmware PMIC lease, no direct MMIO.
        Device (PT00)
        {
            Name (_HID, "HANA679C")
            Name (_UID, 15)
            Name (_STR, Unicode ("MT6366 PMU temperature sensor"))
            Name (CHAN, 0x200)
        }

        Device (PT01)
        {
            Name (_HID, "HANA679C")
            Name (_UID, 16)
            Name (_STR, Unicode ("MT6366 VCORE temperature sensor"))
            Name (CHAN, 0x201)
        }

        Device (PT02)
        {
            Name (_HID, "HANA679C")
            Name (_UID, 17)
            Name (_STR, Unicode ("MT6366 VPROC temperature sensor"))
            Name (CHAN, 0x202)
        }

        Device (PT03)
        {
            Name (_HID, "HANA679C")
            Name (_UID, 18)
            Name (_STR, Unicode ("MT6366 VGPU temperature sensor"))
            Name (CHAN, 0x203)
        }

        Device (HXT0)
        {
            Name (_HID, "HANA8313")
            Name (_UID, Zero)
            Name (_DEP, Package () { \_SB.I2T0, \_SB.GPO0 })
            Method (HMXR, 0, NotSerialized)
            {
                If (LAnd (\_SB.I2T0.IRDY (), \_SB.GPO0.GRDY ()))
                {
                    If (LAnd (LEqual (HREV, One), LAnd (LEqual (HRAD, One),
                        LAnd (LEqual (HADR, 0x48), LEqual (HIRQ, 9)))))
                    { Return (One) }
                }
                Return (Zero)
            }
            // Read the same reset/IRQ pad state as the board handoff producer.
            OperationRegion (HTGP, SystemMemory, 0x10005000, 0x434)
            Field (HTGP, DWordAcc, NoLock, Preserve)
            {
                HITD, 32, Offset (0x40), HRTD, 32,
                Offset (0x140), HRTL, 32,
                Offset (0x310), HITM, 32, Offset (0x430), HRTM, 32
            }
            OperationRegion (HTII, SystemMemory, 0x11EA0080, 4)
            Field (HTII, DWordAcc, NoLock, Preserve) { HITX, 32 }
            OperationRegion (HTRI, SystemMemory, 0x11E200D0, 4)
            Field (HTRI, DWordAcc, NoLock, Preserve) { HRTX, 32 }

            // I2T0 owns the bus. The client independently reads the IC state
            // over its Resource Hub connection before enabling touch input.
            Method (HMRD, 1, Serialized)
            {
                If (LOr (LEqual (Arg0, Zero), LGreater (Arg0, 0xFFFFFF))) { Return (Zero) }
                If (LNot (HMXR ())) { Return (Zero) }
                // GPIO152 reset output, driven and sampled high.
                If (LOr (And (HRTM, 0xF), LNot (And (HRTD, 0x01000000)))) { Return (Zero) }
                If (LOr (LNot (And (HRTL, 0x01000000)), LNot (And (\_SB.IPIN, 0x01000000)))) { Return (Zero) }
                If (LNot (And (HRTX, 0x00400000))) { Return (Zero) }
                // GPIO9 interrupt input. Both asserted and idle levels are valid.
                If (LOr (And (HITM, 0xF0), LOr (And (HITD, 0x0200), LNot (And (HITX, One)))))
                { Return (Zero) }
                Return (Or (ShiftLeft (Arg0, 8), One))
            }
            Method (_STA, 0, NotSerialized)
            {
                If (HMXR ()) { Return (0x0F) }
                Return (Zero)
            }
            Name (_CRS, ResourceTemplate ()
            {
                I2cSerialBusV2 (0x48, ControllerInitiated, 400000,
                    AddressingMode7Bit, "\\_SB.I2T0", 0, ResourceConsumer, , Exclusive)
                GpioInt (Edge, ActiveLow, Exclusive, PullDefault, 0,
                    "\\_SB.GPO0", 0, ResourceConsumer, , ) { 9 }
            })
        }

        Device (GPO0)
        {
            Name (_HID, "HANA678A")
            Name (_UID, Zero)
            Method (GRDY, 0, NotSerialized)
            {
                If (LAnd (LEqual (GREV, One), LAnd (LEqual (GRAD, One),
                    LAnd (LEqual (GPIN, 188), LEqual (GIRQ, 126)))))
                { Return (One) }
                Return (Zero)
            }
            Method (_STA, 0, NotSerialized)
            {
                If (GRDY ()) { Return (0x0F) }
                Return (Zero)
            }
            Name (HREG, Zero)
            Method (HLRD, 0, NotSerialized)
            {
                If (LAnd (GRDY (), LAnd (LEqual (LRAD, One),
                    LAnd (LEqual (LPIN, Zero), LAnd (LEqual (LFAR, Zero), LEqual (LREV, One))))))
                { Return (One) }
                Return (Zero)
            }
            // ActiveBoth pins asserted high, overriding GpioClx's active-low
            // default for its emulated ActiveBoth: MH248 (GPIO0) when closed and
            // the SD card detect (GPIO7, stock cd-gpios active high) with a card.
            Method (_DSM, 4, Serialized)
            {
                If (LEqual (Arg0, ToUUID ("4F248F40-D5E2-499F-834C-27758EA1CD3F")))
                {
                    If (LEqual (Arg2, Zero)) { Return (Buffer (1) { 0x03 }) }
                    If (LEqual (Arg2, One)) { Return (Package () { Zero, 7 }) }
                }
                Return (Buffer (1) { Zero })
            }
            OperationRegion (HLIO, GeneralPurposeIO, Zero, One)
            Field (HLIO, ByteAcc, NoLock, Preserve)
            {
                Connection (GpioIo (Shared, PullDefault, 0, 0, IoRestrictionInputOnly,
                    "\\_SB.GPO0", 0, ResourceConsumer, , ) { 0 }),
                HPIN, 1
            }
            Method (_REG, 2, Serialized)
            {
                If (LEqual (Arg0, 0x08))
                {
                    Store (LEqual (Arg1, One), HREG)
                    If (LAnd (HREG, HLRD ())) { Notify (\_SB.LID0, 0x80) }
                }
            }
            // Wake-capable GPIO interrupts: cover (GPIO0) and the charger
            // INT (GPIO12), so a power source change wakes the system and
            // runs ACAD._PSR as Modern Standby requires.
            Name (HAEI, ResourceTemplate ()
            {
                GpioInt (Edge, ActiveBoth, ExclusiveAndWake, PullDefault, 1000,
                    "\\_SB.GPO0", 0, ResourceConsumer, , ) { 0 }
            })
            Name (PAEI, ResourceTemplate ()
            {
                GpioInt (Edge, ActiveLow, ExclusiveAndWake, PullDefault, 0,
                    "\\_SB.GPO0", 0, ResourceConsumer, , ) { 12 }
            })
            Method (_AEI, 0, Serialized)
            {
                If (HLRD ())
                {
                    If (\_SB.ACAD.PRDY ()) { Return (ConcatenateResTemplate (HAEI, PAEI)) }
                    Return (HAEI)
                }
                If (\_SB.ACAD.PRDY ()) { Return (PAEI) }
                Return (Buffer (2) { 0x79, 0x00 })
            }
            Method (_EVT, 1, Serialized)
            {
                If (LAnd (LEqual (Arg0, Zero), LAnd (HREG, HLRD ())))
                { Notify (\_SB.LID0, 0x80) }
                // An existing charger event invalidates the sample even
                // while the I2C handoff is unavailable. ARPT never reads I2C here.
                If (LAnd (LEqual (Arg0, 12), LAnd (LEqual (\_SB.PARD, One), GRDY ())))
                { \_SB.ACAD.ARPT (2) }
            }
            Name (_CRS, ResourceTemplate ()
            {
                Memory32Fixed (ReadWrite, 0x10005000, 0x1000)
                Memory32Fixed (ReadWrite, 0x1000B000, 0x1000)
                Memory32Fixed (ReadWrite, 0x11C30000, 0x1000)
                Memory32Fixed (ReadWrite, 0x11D10000, 0x1000)
                Memory32Fixed (ReadWrite, 0x11D40000, 0x1000)
                Memory32Fixed (ReadWrite, 0x11E20000, 0x1000)
                Memory32Fixed (ReadWrite, 0x11E60000, 0x1000)
                Memory32Fixed (ReadWrite, 0x11EA0000, 0x1000)
                // GpioClx requires one shared resource per logical bank.
                Interrupt (ResourceConsumer, Level, ActiveHigh, Shared) { 276 }
                Interrupt (ResourceConsumer, Level, ActiveHigh, Shared) { 276 }
                Interrupt (ResourceConsumer, Level, ActiveHigh, Shared) { 276 }
                Interrupt (ResourceConsumer, Level, ActiveHigh, Shared) { 276 }
                Interrupt (ResourceConsumer, Level, ActiveHigh, Shared) { 276 }
                Interrupt (ResourceConsumer, Level, ActiveHigh, Shared) { 276 }
            })
        }

        Device (LID0)
        {
            Name (_HID, EisaId ("PNP0C0D"))
            Name (_UID, Zero)
            Name (_DEP, Package () { \_SB.GPO0 })
            Method (_STA, 0, NotSerialized)
            {
                If (\_SB.GPO0.HLRD ()) { Return (0x0F) }
                Return (Zero)
            }
            Method (_LID, 0, Serialized)
            {
                If (LAnd (\_SB.GPO0.HREG, \_SB.GPO0.HLRD ()))
                { If (\_SB.GPO0.HPIN) { Return (Zero) } }
                // Handler unavailable: do not invent a closed-cover event.
                Return (One)
            }
        }

        Device (I2T0)
        {
            Name (_HID, "HANA6789")
            Name (_UID, 0)
            Name (_CCA, Zero) // conservative noncoherent DMA buffers
            Method (IRDY, 0, NotSerialized)
            {
                If (LAnd (LEqual (IREV, One), LAnd (And (IRAD, 1),
                    LAnd (LGreaterEqual (ICL0, 1000000), LLessEqual (ICL0, 1000000000)))))
                { Return (One) }
                Return (Zero)
            }
            Method (ICLK, 0, NotSerialized) { Return (ICL0) }
            Method (IRCK, 0, Serialized)
            {
                If (LNot (IRDY ())) { Return (Zero) }
                Return (\_SB.ILCK (Zero))
            }
            Method (IRRS, 0, Serialized)
            {
                If (LNot (IRDY ())) { Return (Zero) }
                Return (\_SB.IRES (Zero))
            }
            Method (_STA, 0, NotSerialized)
            {
                If (IRDY ()) { Return (0x0F) }
                Return (Zero)
            }
            Name (_CRS, ResourceTemplate ()
            {
                Memory32Fixed (ReadWrite, 0x11E00000, 0x1000)
                Memory32Fixed (ReadWrite, 0x10217080, 0x80)
                Interrupt (ResourceConsumer, Level, ActiveHigh, Exclusive) { 176 }
            })
        }

        Device (I2C6)
        {
            Name (_HID, "HANA6789")
            Name (_UID, 6)
            Name (_CCA, Zero) // conservative noncoherent DMA buffers
            Method (IRDY, 0, NotSerialized)
            {
                If (LAnd (LEqual (IREV, One), LAnd (And (IRAD, 2),
                    LAnd (LGreaterEqual (ICL6, 1000000), LLessEqual (ICL6, 1000000000)))))
                { Return (One) }
                Return (Zero)
            }
            Method (ICLK, 0, NotSerialized) { Return (ICL6) }
            Method (IRCK, 0, Serialized)
            {
                If (LNot (IRDY ())) { Return (Zero) }
                Return (\_SB.ILCK (One))
            }
            Method (IRRS, 0, Serialized)
            {
                If (LNot (IRDY ())) { Return (Zero) }
                Return (\_SB.IRES (One))
            }
            Method (_STA, 0, NotSerialized)
            {
                If (IRDY ()) { Return (0x0F) }
                Return (Zero)
            }
            Name (_CRS, ResourceTemplate ()
            {
                Memory32Fixed (ReadWrite, 0x1101A000, 0x1000)
                Memory32Fixed (ReadWrite, 0x10217480, 0x80)
                Interrupt (ResourceConsumer, Level, ActiveHigh, Exclusive) { 182 }
            })
        }

        // The battery gauge is accessed through the firmware PMIC PRM broker,
        // not through direct MMIO in AML. BAT0 also owns the charger and pins.
        Device (BAT0)
        {
            Name (_HID, "HANA67AE")
            Name (_UID, Zero)
            Name (_STR, Unicode ("T70 Pro Battery"))
            // ACST reads the charger through ACAD's I2C6 operation region.
            Name (_DEP, Package () { \_SB.I2C6, \_SB.GPO0 })
            Method (_STA, 0, NotSerialized) { Return (0x0F) }
            Method (ACST, 0, NotSerialized) { Return (\_SB.ACAD.ARPT (One)) }
            // The shared SC89890H charger, followed by GPIO48 charge enable
            // and GPIO86 boost enable. Preserve resources keep pin levels
            // when the miniport closes its connections.
            Name (_CRS, ResourceTemplate ()
            {
                I2cSerialBusV2 (0x6A, ControllerInitiated, 100000,
                    AddressingMode7Bit, "\\_SB.I2C6", 0, ResourceConsumer, , Shared, )
                GpioIo (Exclusive, PullDefault, 0, 0, IoRestrictionNoneAndPreserve,
                    "\\_SB.GPO0", 0, ResourceConsumer, , ) { 48 }
                GpioIo (Exclusive, PullDefault, 0, 0, IoRestrictionNoneAndPreserve,
                    "\\_SB.GPO0", 0, ResourceConsumer, , ) { 86 }
            })
            OperationRegion (CPGP, SystemMemory, 0x10005000, 0x3D4)
            Field (CPGP, DWordAcc, NoLock, Preserve)
            {
                Offset (0x010), CDR1, 32, Offset (0x020), CDR2, 32,
                Offset (0x110), CDO1, 32, Offset (0x120), CDO2, 32,
                Offset (0x210), CDI1, 32, Offset (0x220), CDI2, 32,
                Offset (0x360), CMB0, 32, Offset (0x3A0), CMA0, 32
            }
            // GPIO48 and GPIO86 each encode mode, output latch, direction and level.
            Method (CPIS, 0, NotSerialized)
            {
                Store (Or (Or (ShiftLeft (And (CMB0, 0xF), 4), ShiftRight (And (CDI1, 0x10000), 16)),
                    Or (ShiftRight (And (CDR1, 0x10000), 15), ShiftRight (And (CDO1, 0x10000), 14))), Local0)
                Store (Or (Or (ShiftRight (And (CMA0, 0xF000000), 20), ShiftRight (And (CDI2, 0x400000), 22)),
                    Or (ShiftRight (And (CDR2, 0x400000), 21), ShiftRight (And (CDO2, 0x400000), 20))), Local1)
                Return (Or (0x01000000, Or (ShiftLeft (Local1, 8), Local0)))
            }
            Method (CPIN, 0, Serialized)
            {
                Store (CPIS (), Local0)
                If (LNotEqual (CPIS (), Local0)) { Return (Zero) }
                Return (Local0)
            }
        }

        Device (ACAD)
        {
            Name (_HID, "ACPI0003")
            Name (_PCL, Package () { \_SB })
            // Only the optional wake interrupt needs GPIO12. Reading
            // the charger requires the validated I2C bus and its handler.
            Name (_DEP, Package () { \_SB.I2C6 })
            Name (PREG, Zero)
            Name (ALST, 2)
            Name (ATIM, Zero)
            Method (PRDY, 0, NotSerialized)
            {
                If (LAnd (LEqual (PARD, One),
                    LAnd (\_SB.I2C6.IRDY (), \_SB.GPO0.GRDY ()))) { Return (One) }
                Return (Zero)
            }
            Method (_STA, 0, NotSerialized)
            {
                If (\_SB.I2C6.IRDY ()) { Return (0x0F) }
                Return (Zero)
            }
            OperationRegion (SCIO, GenericSerialBus, Zero, 0x100)
            Field (SCIO, BufferAcc, NoLock, Preserve)
            {
                // Shared with the BAT0 charger owner.
                Connection (I2cSerialBusV2 (0x6A, ControllerInitiated, 100000,
                    AddressingMode7Bit, "\\_SB.I2C6", 0, ResourceConsumer, , Shared, )),
                AccessAs (BufferAcc, AttribByte),
                Offset (0x03), AOTG, 8,
                Offset (0x0B), ASTB, 8,
                Offset (0x11), AVGD, 8,
                Offset (0x14), APID, 8
            }
            Method (_REG, 2, Serialized)
            {
                If (LEqual (Arg0, 0x09))
                {
                    // Losing the region handler changes a cached online _PSR to offline.
                    Store (LAnd (PREG, LEqual (ALST, One)), Local0)
                    Store (LEqual (Arg1, One), PREG)
                    Store (2, ALST)
                    Store (Zero, ATIM)
                    If (LOr (Local0, LAnd (PREG, \_SB.I2C6.IRDY ())))
                    {
                        Notify (ACAD, 0x80)
                    }
                }
            }
            Method (SBRD, 1, NotSerialized)
            {
                // AttribByte has one data byte. Byte 1 is reserved (ACPI 5.5.2.4.7.2).
                If (LNotEqual (ObjectType (Arg0), 3)) { Return (0x100) }
                If (LLess (SizeOf (Arg0), 3)) { Return (0x100) }
                If (DerefOf (Index (Arg0, Zero))) { Return (0x100) }
                Return (DerefOf (Index (Arg0, 2)))
            }
            Method (ISON, 2, NotSerialized)
            {
                // Source type can still be unknown during BC1.2 detection.
                // A boost is our own output and cannot be an AC input.
                If (LGreater (Arg0, 0xFF)) { Return (2) }
                If (LEqual (ShiftRight (Arg0, 5), 7)) { Return (Zero) }
                If (And (Arg0, 4)) { Return (One) }
                If (LGreater (Arg1, 0xFF)) { Return (2) }
                If (And (Arg1, 0x80)) { Return (One) }
                Return (Zero)
            }
            Method (APST, 0, Serialized)
            {
                If (LNot (LAnd (PREG, \_SB.I2C6.IRDY ()))) { Return (2) }
                Store (SBRD (APID), Local0)
                If (LGreater (Local0, 0xFF)) { Return (2) }
                // Check the charger identity first. Never read fault register 0x0C.
                Store (And (ShiftRight (Local0, 3), 7), Local0)
                If (LNot (And (ShiftRight (0x94, Local0), One))) { Return (2) }
                Store (SBRD (ASTB), Local1)
                If (LGreater (Local1, 0xFF)) { Return (2) }
                Store (SBRD (AOTG), Local2)
                If (LGreater (Local2, 0xFF)) { Return (2) }
                Store (Zero, Local3)
                If (LNot (LOr (LEqual (ShiftRight (Local1, 5), 7), And (Local1, 4))))
                {
                    Store (SBRD (AVGD), Local3)
                    If (LGreater (Local3, 0xFF)) { Return (2) }
                    Store (SBRD (AVGD), Local4)
                    If (LOr (LGreater (Local4, 0xFF),
                        And (Xor (Local3, Local4), 0x80))) { Return (2) }
                }
                // PG_STAT and OTG_CONFIG also take the split-read path.
                // Only the source, power-good and boost bits affect the answer.
                Store (SBRD (AOTG), Local4)
                Store (SBRD (ASTB), Local5)
                If (LOr (LGreater (Local4, 0xFF), LGreater (Local5, 0xFF))) { Return (2) }
                If (LOr (And (Xor (Local2, Local4), 0x20),
                    And (Xor (Local1, Local5), 0xE4))) { Return (2) }
                Store (ISON (Local1, Local3), Local6)
                // OTG_CONFIG enables the mode but does not prove the chip is
                // sourcing power. VBUS_STAT=7 is the observed boost state.
                // With no classified source, VBUS could be in transition.
                If (LAnd (Local6, LAnd (And (Local2, 0x20),
                    LEqual (ShiftRight (Local1, 5), Zero)))) { Return (2) }
                Return (Local6)
            }
            // ACST returns the raw result (including Unknown). _PSR has a
            // binary result, so bridge a brief bus error with the most recent
            // confirmed online sample. A fresh offline result takes effect
            // immediately, and errors never refresh the timestamp.
            Method (ARPT, 1, Serialized)
            {
                // The GPIO event may mean that the adapter was replaced or
                // unplugged. Forget the old reading before asking Windows
                // to reevaluate _PSR. This path does not access the bus.
                If (LEqual (Arg0, 2))
                {
                    Store (2, ALST)
                    Store (Zero, ATIM)
                    If (PREG) { Notify (ACAD, 0x80) }
                    Return (2)
                }
                Store (APST (), Local0)
                If (LNot (PREG))
                {
                    If (Arg0) { Return (2) }
                    Return (Zero)
                }
                Store (ALST, Local1)
                Store (Timer (), Local2)
                If (LLess (Local0, 2))
                {
                    Store (Local0, Local3)
                    Store (Local2, ATIM)
                }
                Else
                {
                    Store (Zero, Local3)
                    If (LAnd (LEqual (Local1, One), \_SB.I2C6.IRDY ()))
                    {
                        // AML Timer counts in 100 ns units (two seconds).
                        If (LAnd (LGreaterEqual (Local2, ATIM),
                            LLess (Subtract (Local2, ATIM), 20000000)))
                        {
                            Store (One, Local3)
                        }
                    }
                }
                Store (Local3, ALST)
                // Battery polling also covers boards without the wake pin.
                // Notify once on a confirmed change or when cached AC expires.
                // An initial unknown or the _PSR call itself never notifies.
                If (LAnd (Arg0, LNotEqual (Local1, Local3)))
                {
                    If (LOr (LLess (Local0, 2), LEqual (Local1, One)))
                    {
                        Notify (ACAD, 0x80)
                    }
                }
                If (Arg0) { Return (Local0) }
                Return (Local3)
            }
            Method (_PSR, 0, NotSerialized) { Return (ARPT (Zero)) }
        }

        Device (I2T1)
        {
            Name (_HID, "HANA6789")
            Name (_UID, 1)
            Name (_CCA, Zero) // conservative noncoherent DMA buffers
            Method (IRDY, 0, NotSerialized)
            {
                If (LAnd (LEqual (IREV, One), LAnd (And (IRAD, 4),
                    LAnd (LGreaterEqual (ICL1, 1000000), LLessEqual (ICL1, 1000000000)))))
                { Return (One) }
                Return (Zero)
            }
            Method (ICLK, 0, NotSerialized) { Return (ICL1) }
            Method (IRCK, 0, Serialized)
            {
                If (LNot (IRDY ())) { Return (Zero) }
                Return (\_SB.ILCK (2))
            }
            Method (IRRS, 0, Serialized)
            {
                If (LNot (IRDY ())) { Return (Zero) }
                Return (\_SB.IRES (2))
            }
            Method (_STA, 0, NotSerialized)
            {
                If (IRDY ()) { Return (0x0F) }
                Return (Zero)
            }
            Name (_CRS, ResourceTemplate ()
            {
                Memory32Fixed (ReadWrite, 0x11E01000, 0x1000)
                Memory32Fixed (ReadWrite, 0x10217100, 0x80)
                Interrupt (ResourceConsumer, Level, ActiveHigh, Exclusive) { 177 }
            })
        }

        // The stock domain windows use CSRAM. Table format is in USRAM
        // (+0xBFC), and the scaling-mode word in CSRAM (+0x4CC).
        Device (CPFM)
        {
            Name (_HID, "HANA6799")
            Name (_UID, Zero)
            Name (_STA, 0x0F)
            Name (_CRS, ResourceTemplate ()
            {
                Memory32Fixed (ReadWrite, 0x0011BC10, 0x120)
                Memory32Fixed (ReadWrite, 0x0011BD30, 0x120)
                Memory32Fixed (ReadOnly, 0x00114FFC, 4)
                Memory32Fixed (ReadOnly, 0x0011C0CC, 4)
            })
        }

        // Anchor of the always-on timer HAL extension (CSRT group MTKS/1).
        // No resources: the HAL owns the system timer through the CSRT; the
        // device only lets the driver package install the extension.
        Device (SYST)
        {
            Name (_HID, "HANA67D0")
            Name (_UID, Zero)
            Name (_STA, 0x0F)
        }

        // _LPI stays WFI only. Stock DT /cpus/idle-states marks cpuoff,
        // clusteroff and mcusysoff with local-timer-stop; as _LPI states
        // they would be entered whether or not HalpAlwaysOnTimer exists,
        // which is BugCheck 0x5C (0x113, 0x21) in HalProcessorIdle. The CPU
        // PEP (CPFM) offers them instead, only in a boot where the CSRT
        // always-on timer extension is active, and overrides this _LPI then.
        Device (CPU0)
        {
            Name (_HID, "ACPI0007")
            Name (_DEP, Package () { \_SB.CPFM })
            Name (_UID, 0)
            Name (_STA, 0x0F)
            Method (_LPI, 0, NotSerialized)
            {
                Return (Package ()
                {
                    Zero, Zero, One,
                    Package ()
                    {
                        One, One, One, Zero, Zero, Zero,
                        ResourceTemplate () { Register (FFixedHW, 32, 0, 0xFFFFFFFF, 3) },
                        ResourceTemplate () { Register (SystemMemory, 0, 0, 0, 0) },
                        ResourceTemplate () { Register (SystemMemory, 0, 0, 0, 0) },
                        "WFI"
                    }
                })
            }
        }
        Device (CPU1)
        {
            Name (_HID, "ACPI0007")
            Name (_DEP, Package () { \_SB.CPFM })
            Name (_UID, 1)
            Name (_STA, 0x0F)
            Method (_LPI, 0, NotSerialized)
            {
                Return (Package ()
                {
                    Zero, Zero, One,
                    Package ()
                    {
                        One, One, One, Zero, Zero, Zero,
                        ResourceTemplate () { Register (FFixedHW, 32, 0, 0xFFFFFFFF, 3) },
                        ResourceTemplate () { Register (SystemMemory, 0, 0, 0, 0) },
                        ResourceTemplate () { Register (SystemMemory, 0, 0, 0, 0) },
                        "WFI"
                    }
                })
            }
        }
        Device (CPU2)
        {
            Name (_HID, "ACPI0007")
            Name (_DEP, Package () { \_SB.CPFM })
            Name (_UID, 2)
            Name (_STA, 0x0F)
            Method (_LPI, 0, NotSerialized)
            {
                Return (Package ()
                {
                    Zero, Zero, One,
                    Package ()
                    {
                        One, One, One, Zero, Zero, Zero,
                        ResourceTemplate () { Register (FFixedHW, 32, 0, 0xFFFFFFFF, 3) },
                        ResourceTemplate () { Register (SystemMemory, 0, 0, 0, 0) },
                        ResourceTemplate () { Register (SystemMemory, 0, 0, 0, 0) },
                        "WFI"
                    }
                })
            }
        }
        Device (CPU3)
        {
            Name (_HID, "ACPI0007")
            Name (_DEP, Package () { \_SB.CPFM })
            Name (_UID, 3)
            Name (_STA, 0x0F)
            Method (_LPI, 0, NotSerialized)
            {
                Return (Package ()
                {
                    Zero, Zero, One,
                    Package ()
                    {
                        One, One, One, Zero, Zero, Zero,
                        ResourceTemplate () { Register (FFixedHW, 32, 0, 0xFFFFFFFF, 3) },
                        ResourceTemplate () { Register (SystemMemory, 0, 0, 0, 0) },
                        ResourceTemplate () { Register (SystemMemory, 0, 0, 0, 0) },
                        "WFI"
                    }
                })
            }
        }
        Device (CPU4)
        {
            Name (_HID, "ACPI0007")
            Name (_DEP, Package () { \_SB.CPFM })
            Name (_UID, 4)
            Name (_STA, 0x0F)
            Method (_LPI, 0, NotSerialized)
            {
                Return (Package ()
                {
                    Zero, Zero, One,
                    Package ()
                    {
                        One, One, One, Zero, Zero, Zero,
                        ResourceTemplate () { Register (FFixedHW, 32, 0, 0xFFFFFFFF, 3) },
                        ResourceTemplate () { Register (SystemMemory, 0, 0, 0, 0) },
                        ResourceTemplate () { Register (SystemMemory, 0, 0, 0, 0) },
                        "WFI"
                    }
                })
            }
        }
        Device (CPU5)
        {
            Name (_HID, "ACPI0007")
            Name (_DEP, Package () { \_SB.CPFM })
            Name (_UID, 5)
            Name (_STA, 0x0F)
            Method (_LPI, 0, NotSerialized)
            {
                Return (Package ()
                {
                    Zero, Zero, One,
                    Package ()
                    {
                        One, One, One, Zero, Zero, Zero,
                        ResourceTemplate () { Register (FFixedHW, 32, 0, 0xFFFFFFFF, 3) },
                        ResourceTemplate () { Register (SystemMemory, 0, 0, 0, 0) },
                        ResourceTemplate () { Register (SystemMemory, 0, 0, 0, 0) },
                        "WFI"
                    }
                })
            }
        }
        Device (CPU6)
        {
            Name (_HID, "ACPI0007")
            Name (_DEP, Package () { \_SB.CPFM })
            Name (_UID, 6)
            Name (_STA, 0x0F)
            Method (_LPI, 0, NotSerialized)
            {
                Return (Package ()
                {
                    Zero, Zero, One,
                    Package ()
                    {
                        One, One, One, Zero, Zero, Zero,
                        ResourceTemplate () { Register (FFixedHW, 32, 0, 0xFFFFFFFF, 3) },
                        ResourceTemplate () { Register (SystemMemory, 0, 0, 0, 0) },
                        ResourceTemplate () { Register (SystemMemory, 0, 0, 0, 0) },
                        "WFI"
                    }
                })
            }
        }
        Device (CPU7)
        {
            Name (_HID, "ACPI0007")
            Name (_DEP, Package () { \_SB.CPFM })
            Name (_UID, 7)
            Name (_STA, 0x0F)
            Method (_LPI, 0, NotSerialized)
            {
                Return (Package ()
                {
                    Zero, Zero, One,
                    Package ()
                    {
                        One, One, One, Zero, Zero, Zero,
                        ResourceTemplate () { Register (FFixedHW, 32, 0, 0xFFFFFFFF, 3) },
                        ResourceTemplate () { Register (SystemMemory, 0, 0, 0, 0) },
                        ResourceTemplate () { Register (SystemMemory, 0, 0, 0, 0) },
                        "WFI"
                    }
                })
            }
        }
    }

    Scope (\_TZ)
    {
        // Telemetry only. The DT's ltepa_ntc trip is passive and has
        // no cooling-device binding on this board.
        ThermalZone (LTPA)
        {
            Name (_DEP, Package () { \_SB.TPA1 })
            Method (_DSM, 4, NotSerialized)
            {
                If (LAnd (LEqual (ObjectType (Arg0), 3),
                    LAnd (LEqual (Arg0, ToUUID ("14d399cd-7a27-4b18-8fb4-7cb7b9f4e500")),
                    LEqual (Arg1, Zero))))
                {
                    If (LEqual (Arg2, Zero)) { Return (Buffer () { 0x05 }) }
                    If (LEqual (Arg2, 2)) { Return ("\\_SB.TPA1") }
                }
                Return (Buffer () { Zero })
            }
        }

        // Per-site telemetry only. SOC0 owns the shared thermal policy.
        ThermalZone (TZ01)
        {
            Name (_DEP, Package () { \_SB.LV01 })
            Method (_DSM, 4, NotSerialized)
            {
                Return (\_SB.VDSM (Arg0, Arg1, Arg2, "\\_SB.LV01"))
            }
        }

        ThermalZone (TZ02)
        {
            Name (_DEP, Package () { \_SB.LV02 })
            Method (_DSM, 4, NotSerialized)
            {
                Return (\_SB.VDSM (Arg0, Arg1, Arg2, "\\_SB.LV02"))
            }
        }

        ThermalZone (TZ03)
        {
            Name (_DEP, Package () { \_SB.LV03 })
            Method (_DSM, 4, NotSerialized)
            {
                Return (\_SB.VDSM (Arg0, Arg1, Arg2, "\\_SB.LV03"))
            }
        }

        ThermalZone (TZ04)
        {
            Name (_DEP, Package () { \_SB.LV04 })
            Method (_DSM, 4, NotSerialized)
            {
                Return (\_SB.VDSM (Arg0, Arg1, Arg2, "\\_SB.LV04"))
            }
        }

        ThermalZone (TZ05)
        {
            Name (_DEP, Package () { \_SB.LV05 })
            Method (_DSM, 4, NotSerialized)
            {
                Return (\_SB.VDSM (Arg0, Arg1, Arg2, "\\_SB.LV05"))
            }
        }

        ThermalZone (TZ06)
        {
            Name (_DEP, Package () { \_SB.LV06 })
            Method (_DSM, 4, NotSerialized)
            {
                Return (\_SB.VDSM (Arg0, Arg1, Arg2, "\\_SB.LV06"))
            }
        }

        ThermalZone (TZ07)
        {
            Name (_DEP, Package () { \_SB.LV07 })
            Method (_DSM, 4, NotSerialized)
            {
                Return (\_SB.VDSM (Arg0, Arg1, Arg2, "\\_SB.LV07"))
            }
        }

        ThermalZone (TZ08)
        {
            Name (_DEP, Package () { \_SB.LV08 })
            Method (_DSM, 4, NotSerialized)
            {
                Return (\_SB.VDSM (Arg0, Arg1, Arg2, "\\_SB.LV08"))
            }
        }

        ThermalZone (TZ09)
        {
            Name (_DEP, Package () { \_SB.LV09 })
            Method (_DSM, 4, NotSerialized)
            {
                Return (\_SB.VDSM (Arg0, Arg1, Arg2, "\\_SB.LV09"))
            }
        }

        ThermalZone (TZ10)
        {
            Name (_DEP, Package () { \_SB.LV10 })
            Method (_DSM, 4, NotSerialized)
            {
                Return (\_SB.VDSM (Arg0, Arg1, Arg2, "\\_SB.LV10"))
            }
        }

        ThermalZone (TZ11)
        {
            Name (_DEP, Package () { \_SB.LV11 })
            Method (_DSM, 4, NotSerialized)
            {
                Return (\_SB.VDSM (Arg0, Arg1, Arg2, "\\_SB.LV11"))
            }
        }

        ThermalZone (TZ12)
        {
            Name (_DEP, Package () { \_SB.LV12 })
            Method (_DSM, 4, NotSerialized)
            {
                Return (\_SB.VDSM (Arg0, Arg1, Arg2, "\\_SB.LV12"))
            }
        }

        ThermalZone (TZ13)
        {
            Name (_DEP, Package () { \_SB.LV13 })
            Method (_DSM, 4, NotSerialized)
            {
                Return (\_SB.VDSM (Arg0, Arg1, Arg2, "\\_SB.LV13"))
            }
        }

        // MT6366 die and buck telemetry. No additional cooling policy.
        ThermalZone (TP00)
        {
            Name (_DEP, Package () { \_SB.PT00 })
            Method (_DSM, 4, NotSerialized)
            {
                Return (\_SB.VDSM (Arg0, Arg1, Arg2, "\\_SB.PT00"))
            }
        }

        ThermalZone (TP01)
        {
            Name (_DEP, Package () { \_SB.PT01 })
            Method (_DSM, 4, NotSerialized)
            {
                Return (\_SB.VDSM (Arg0, Arg1, Arg2, "\\_SB.PT01"))
            }
        }

        ThermalZone (TP02)
        {
            Name (_DEP, Package () { \_SB.PT02 })
            Method (_DSM, 4, NotSerialized)
            {
                Return (\_SB.VDSM (Arg0, Arg1, Arg2, "\\_SB.PT02"))
            }
        }

        ThermalZone (TP03)
        {
            Name (_DEP, Package () { \_SB.PT03 })
            Method (_DSM, 4, NotSerialized)
            {
                Return (\_SB.VDSM (Arg0, Arg1, Arg2, "\\_SB.PT03"))
            }
        }

        ThermalZone (SOC0)
        {
            // Stock /thermal-zones/soc_max critical trip: 113500 mC.
            Name (_CRT, 3867)
            Name (_DEP, Package () { \_SB.NTC0 })
            // Passive cooling (ACPI 6.5 11.1.5) at the stock SoC control
            // point. The stock DT binds no CPU cooling device (its CPU
            // passive trips equal the critical trip); the vendor thermal
            // policy instead holds the junction at max_target_tj, 85 C,
            // while the skin is cool, and the stock GPU zones also go
            // passive at 85 C. Throttle all cores through the PEP
            // performance states from the same point.
            Name (_PSV, 3582)
            Name (_PSL, Package ()
            {
                \_SB.CPU0, \_SB.CPU1, \_SB.CPU2, \_SB.CPU3,
                \_SB.CPU4, \_SB.CPU5, \_SB.CPU6, \_SB.CPU7
            })
            Name (_TC1, 2)
            Name (_TC2, 3)
            Name (_TSP, 10)

            // Microsoft thermal extension: the same IOCTL reads the
            // hottest of the 13 retained LVTS sites in MtkThermal.
            Method (_DSM, 4, NotSerialized)
            {
                If (LAnd (LEqual (ObjectType (Arg0), 3),
                    LAnd (LEqual (Arg0, ToUUID ("14d399cd-7a27-4b18-8fb4-7cb7b9f4e500")),
                    LEqual (Arg1, Zero))))
                {
                    If (LEqual (Arg2, Zero)) { Return (Buffer () { 0x05 }) }
                    If (LEqual (Arg2, 2)) { Return ("\\_SB.NTC0") }
                }
                Return (Buffer () { Zero })
            }
        }

        // Skin zone on the ap_ntc board thermistor, with the trips of the
        // default vendor thermal policy: the skin controller holds ap_ntc
        // at target_tpcb, 56 C; the thermal HAL reports EMERGENCY at
        // 68 C and SHUTDOWN at 85 C.
        ThermalZone (SKN0)
        {
            Name (_DEP, Package () { \_SB.TSKN })
            Name (_PSV, 3292)
            Name (_HOT, 3412)
            Name (_CRT, 3582)
            Name (_PSL, Package ()
            {
                \_SB.CPU0, \_SB.CPU1, \_SB.CPU2, \_SB.CPU3,
                \_SB.CPU4, \_SB.CPU5, \_SB.CPU6, \_SB.CPU7
            })
            // The backlight, capped through the display miniport's thermal
            // cooling interface by the same passive percentage as the cores.
            // GPU0 is in this zone only: a device in several zones gets the
            // lowest of their percentages.
            Name (_TZD, Package () { \_SB.GPU0 })
            Name (_TC1, 2)
            Name (_TC2, 3)
            // The board thermistor follows SoC power with a lag of seconds.
            Name (_TSP, 50)

            Method (_DSM, 4, NotSerialized)
            {
                If (LAnd (LEqual (ObjectType (Arg0), 3),
                    LAnd (LEqual (Arg0, ToUUID ("14d399cd-7a27-4b18-8fb4-7cb7b9f4e500")),
                    LEqual (Arg1, Zero))))
                {
                    If (LEqual (Arg2, Zero)) { Return (Buffer () { 0x05 }) }
                    If (LEqual (Arg2, 2)) { Return ("\\_SB.TSKN") }
                }
                Return (Buffer () { Zero })
            }
        }
    }
}
