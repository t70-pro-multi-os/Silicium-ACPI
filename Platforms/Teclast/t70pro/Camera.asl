// SPDX-License-Identifier: BSD-2-Clause-Patent
// Project-assigned development IDs, not MediaTek or standardized camera IDs.
// Camera sensor buses, the camera hub and the capture endpoints.
DefinitionBlock ("", "SSDT", 2, "T70PRO", "T70CAM", 1)
{
    External (\_SB.GPO0, DeviceObj)
    External (\_SB.SPM0, DeviceObj)
#ifdef T70_CAMERA_MAIN_ISP
    External (\_SB.VCU0, DeviceObj)
#endif
    External (\_SB.ICFR, MethodObj)
    External (\_SB.DVIF, BuffObj)

    Scope (\_SB)
    {
        // The camera buses are not handed off by the boot firmware. All sit
        // behind the IMP_IIC_WRAP_EN gates (stock clk-mt6789-impen: STA +0xE00,
        // write-one CLR +0xE04; I2C2 bit 0, I2C4 bit 1, I2C8 bit 2) and share the I2C/APDMA
        // parent clocks that ICFR qualifies.
        OperationRegion (CWEN, SystemMemory, 0x11EB4E00, 8)
        Field (CWEN, DWordAcc, NoLock, Preserve) { CWGT, 32, CWCL, 32 }
        // Controller START (+0x24) and APDMA channel EN (+0x08).
        OperationRegion (CST2, SystemMemory, 0x11EB0024, 2)
        Field (CST2, WordAcc, NoLock, Preserve) { CIS2, 16 }
        OperationRegion (CST4, SystemMemory, 0x11EB1024, 2)
        Field (CST4, WordAcc, NoLock, Preserve) { CIS4, 16 }
        OperationRegion (CST8, SystemMemory, 0x11EB2024, 2)
        Field (CST8, WordAcc, NoLock, Preserve) { CIS8, 16 }
        OperationRegion (CDM2, SystemMemory, 0x10217188, 4)
        Field (CDM2, DWordAcc, NoLock, Preserve) { CID2, 32 }
        OperationRegion (CDM4, SystemMemory, 0x10217308, 4)
        Field (CDM4, DWordAcc, NoLock, Preserve) { CID4, 32 }
        OperationRegion (CDM8, SystemMemory, 0x10217608, 4)
        Field (CDM8, DWordAcc, NoLock, Preserve) { CID8, 32 }

        // Arg0: 0 = I2C4, 1 = I2C8, 2 = I2C2. Source rate when the wrapper gate is open
        // and the controller and its DMA channel are idle, otherwise zero.
        // The controller is read only after its gate has been seen open.
        Method (CICK, 1, Serialized)
        {
            If (LGreater (Arg0, 2)) { Return (Zero) }
            Store (\_SB.ICFR (), Local0)
            If (LEqual (Local0, Zero)) { Return (Zero) }
            Store (Zero, Local1)
            While (LLess (Local1, 2))
            {
                If (LNotEqual (\_SB.ICFR (), Local0)) { Return (Zero) }
                Store (CWGT, Local2)
                If (LEqual (Local2, 0xFFFFFFFF)) { Return (Zero) }
                If (LEqual (Arg0, 2))
                {
                    If (And (Local2, One)) { Return (Zero) }
                    If (LOr (And (CIS2, One), And (CID2, One))) { Return (Zero) }
                }
                ElseIf (Arg0)
                {
                    If (And (Local2, 4)) { Return (Zero) }
                    If (LOr (And (CIS8, One), And (CID8, One))) { Return (Zero) }
                }
                Else
                {
                    If (And (Local2, 2)) { Return (Zero) }
                    If (LOr (And (CIS4, One), And (CID4, One))) { Return (Zero) }
                }
                Increment (Local1)
                If (LLess (Local1, 2)) { Stall (10) }
            }
            If (LNotEqual (\_SB.ICFR (), Local0)) { Return (Zero) }
            Return (Local0)
        }
        // Open this controller's wrapper gate. Only with stable parent clocks
        // and an idle DMA channel; the gated controller itself is not read.
        // Other wrapper bits and shared clocks are left alone, even on failure.
        Method (CRES, 1, Serialized)
        {
            If (LGreater (Arg0, 2)) { Return (Zero) }
            Store (\_SB.ICFR (), Local0)
            If (LEqual (Local0, Zero)) { Return (Zero) }
            Stall (10)
            If (LNotEqual (\_SB.ICFR (), Local0)) { Return (Zero) }
            Store (CWGT, Local1)
            If (LEqual (Local1, 0xFFFFFFFF)) { Return (Zero) }
            If (LEqual (Arg0, 2))
            {
                If (And (CID2, One)) { Return (Zero) }
                If (And (Local1, One)) { Store (One, CWCL) }
            }
            ElseIf (Arg0)
            {
                If (And (CID8, One)) { Return (Zero) }
                If (And (Local1, 4)) { Store (4, CWCL) }
            }
            Else
            {
                If (And (CID4, One)) { Return (Zero) }
                If (And (Local1, 2)) { Store (2, CWCL) }
            }
            Stall (10)
            If (LNotEqual (CICK (Arg0), Local0)) { Return (Zero) }
            Return (Local0)
        }

        // Stock /soc/i2c@11eb0000 (alias i2c2): auxiliary slot bus.
        Device (I2C2)
        {
            Name (_HID, "HANA6789")
            Name (_UID, 2)
            Name (_CCA, Zero) // conservative noncoherent DMA buffers
            // SpbCx muxes SCL/SDA through the GPIO controller on target open.
            Name (_DEP, Package () { \_SB.GPO0 })
            Method (IRDY, 0, NotSerialized)
            {
                If (\_SB.ICFR ()) { Return (One) }
                Return (Zero)
            }
            Method (IRCK, 0, Serialized) { Return (CICK (2)) }
            Method (IRRS, 0, Serialized) { Return (CRES (2)) }
            Method (_STA, 0, NotSerialized)
            {
                If (IRDY ()) { Return (0x0F) }
                Return (Zero)
            }
            Name (_CRS, ResourceTemplate ()
            {
                Memory32Fixed (ReadWrite, 0x11EB0000, 0x1000)
                Memory32Fixed (ReadWrite, 0x10217180, 0x80)
                // Stock GIC SPI146 + 32 = GSIV178, flags4: level/high.
                Interrupt (ResourceConsumer, Level, ActiveHigh, Exclusive) { 178 }
                // SCL2/SDA2 are mux function 1 of GPIO134/135. Keep the
                // inherited pulls and drive.
                // MsftFunctionConfig (Exclusive, PullDefault, 1, "\\_SB.GPO0", 0, ResourceConsumer, ) { 134, 135 }
                VendorLong ()  // Length = 0x31
                {
                    0x00, 0x60, 0x44, 0xD5, 0xF3, 0x1F, 0x11, 0x60,
                    0x4A, 0xB8, 0xB0, 0x9C, 0x2D, 0x23, 0x30, 0xDD,
                    0x2F, 0x8D, 0x1D, 0x00, 0x01, 0x10, 0x00, 0x00,
                    0x01, 0x00, 0x12, 0x00, 0x00, 0x16, 0x00, 0x20,
                    0x00, 0x00, 0x00, 0x86, 0x00, 0x87, 0x00, 0x5C,
                    0x5F, 0x53, 0x42, 0x2E, 0x47, 0x50, 0x4F, 0x30,
                    0x00
                }
            })
        }

        // Stock /soc/i2c@11eb1000 (alias i2c4): front sensor bus.
        Device (I2C4)
        {
            Name (_HID, "HANA6789")
            Name (_UID, 4)
            Name (_CCA, Zero) // conservative noncoherent DMA buffers
            // SpbCx muxes SCL/SDA through the GPIO controller on target open.
            Name (_DEP, Package () { \_SB.GPO0 })
            Method (IRDY, 0, NotSerialized)
            {
                If (\_SB.ICFR ()) { Return (One) }
                Return (Zero)
            }
            Method (IRCK, 0, Serialized) { Return (CICK (Zero)) }
            Method (IRRS, 0, Serialized) { Return (CRES (Zero)) }
            Method (_STA, 0, NotSerialized)
            {
                If (IRDY ()) { Return (0x0F) }
                Return (Zero)
            }
            Name (_CRS, ResourceTemplate ()
            {
                Memory32Fixed (ReadWrite, 0x11EB1000, 0x1000)
                Memory32Fixed (ReadWrite, 0x10217300, 0x80)
                // Stock GIC SPI148 + 32 = GSIV180, flags4: level/high.
                Interrupt (ResourceConsumer, Level, ActiveHigh, Exclusive) { 180 }
                // SCL4/SDA4 are mux function 1 of GPIO138/139. Keep the
                // inherited pulls and drive.
                // MsftFunctionConfig (Exclusive, PullDefault, 1, "\\_SB.GPO0", 0, ResourceConsumer, ) { 138, 139 }
                VendorLong ()  // Length = 0x31
                {
                    0x00, 0x60, 0x44, 0xD5, 0xF3, 0x1F, 0x11, 0x60,
                    0x4A, 0xB8, 0xB0, 0x9C, 0x2D, 0x23, 0x30, 0xDD,
                    0x2F, 0x8D, 0x1D, 0x00, 0x01, 0x10, 0x00, 0x00,
                    0x01, 0x00, 0x12, 0x00, 0x00, 0x16, 0x00, 0x20,
                    0x00, 0x00, 0x00, 0x8A, 0x00, 0x8B, 0x00, 0x5C,
                    0x5F, 0x53, 0x42, 0x2E, 0x47, 0x50, 0x4F, 0x30,
                    0x00
                }
            })
        }

        // Stock /soc/i2c@11eb2000 (alias i2c8): rear sensor bus.
        Device (I2C8)
        {
            Name (_HID, "HANA6789")
            Name (_UID, 8)
            Name (_CCA, Zero) // conservative noncoherent DMA buffers
            Name (_DEP, Package () { \_SB.GPO0 })
            Method (IRDY, 0, NotSerialized)
            {
                If (\_SB.ICFR ()) { Return (One) }
                Return (Zero)
            }
            Method (IRCK, 0, Serialized) { Return (CICK (One)) }
            Method (IRRS, 0, Serialized) { Return (CRES (One)) }
            Method (_STA, 0, NotSerialized)
            {
                If (IRDY ()) { Return (0x0F) }
                Return (Zero)
            }
            Name (_CRS, ResourceTemplate ()
            {
                Memory32Fixed (ReadWrite, 0x11EB2000, 0x1000)
                Memory32Fixed (ReadWrite, 0x10217600, 0x80)
                // Stock GIC SPI152 + 32 = GSIV184, flags4: level/high.
                Interrupt (ResourceConsumer, Level, ActiveHigh, Exclusive) { 184 }
                // SCL8/SDA8 are mux function 1 of GPIO146/147.
                // MsftFunctionConfig (Exclusive, PullDefault, 1, "\\_SB.GPO0", 0, ResourceConsumer, ) { 146, 147 }
                VendorLong ()  // Length = 0x31
                {
                    0x00, 0x60, 0x44, 0xD5, 0xF3, 0x1F, 0x11, 0x60,
                    0x4A, 0xB8, 0xB0, 0x9C, 0x2D, 0x23, 0x30, 0xDD,
                    0x2F, 0x8D, 0x1D, 0x00, 0x01, 0x10, 0x00, 0x00,
                    0x01, 0x00, 0x12, 0x00, 0x00, 0x16, 0x00, 0x20,
                    0x00, 0x00, 0x00, 0x92, 0x00, 0x93, 0x00, 0x5C,
                    0x5F, 0x53, 0x42, 0x2E, 0x47, 0x50, 0x4F, 0x30,
                    0x00
                }
            })
        }

        // Primary ISP resources have one source for CISP, CIRS and the native
        // CAMS owner. The native profile consumes this template in CAMS._CRS.
        Name (IPRM, ResourceTemplate ()
        {
            // CAM A, its inner register bank, RAWA clocks and larb16.
            Memory32Fixed (ReadWrite, 0x1A030000, 0x8000)
            Memory32Fixed (ReadWrite, 0x1A038000, 0x8000)
            Memory32Fixed (ReadWrite, 0x1A04F000, 0x1000)
            Memory32Fixed (ReadWrite, 0x1A00F000, 0x1000)
            // CAM B, its inner register bank, RAWB clocks and larb17.
            Memory32Fixed (ReadWrite, 0x1A050000, 0x8000)
            Memory32Fixed (ReadWrite, 0x1A058000, 0x8000)
            Memory32Fixed (ReadWrite, 0x1A06F000, 0x1000)
            Memory32Fixed (ReadWrite, 0x1A010000, 0x1000)
            // Stock SPI352/353, level/high, translate to GSIV384/385.
            Interrupt (ResourceConsumer, Level, ActiveHigh, Exclusive) { 384 }
            Interrupt (ResourceConsumer, Level, ActiveHigh, Exclusive) { 385 }
        })

        // Legacy firmware keeps its resource-container reservation. The
        // native profile publishes these resources only on CAMS.
#ifndef T70_CAMERA_MAIN_ISP
        Device (CISP)
        {
            Name (_HID, EisaId ("PNP0C02"))
            Name (_UID, "T70CameraIsp")
            Method (_CRS, 0, NotSerialized) { Return (\_SB.IPRM) }
        }
#endif

        // The hub owns the camera SoC block, sensor slots, shared rails,
        // clocks and flash. The hub consumes _CRS in descriptor order.
        Device (CAMS)
        {
            // This ID selects the hub contract with the rear auxiliary resources.
#ifdef T70_CAMERA_MAIN_ISP
            Name (_HID, "HANA67D1")
#else
            Name (_HID, "HANA67AF")
#endif
            Name (_UID, Zero)
            Name (_DDN, "MT6789 camera hub")
            // CAMSV writes DRAM through larb13; the stock nodes have no
            // dma-coherent.
            Name (_CCA, Zero)
#ifdef T70_CAMERA_MAIN_ISP
            // CAM A/B bank 2 uses the IOMMU context owned by VCU0.
            Name (_DEP, Package () { \_SB.GPO0, \_SB.I2C4, \_SB.I2C8, \_SB.SPM0, \_SB.I2C2, \_SB.VCU0 })
#else
            Name (_DEP, Package () { \_SB.GPO0, \_SB.I2C4, \_SB.I2C8, \_SB.SPM0, \_SB.I2C2 })
#endif
            Name (_STA, 0x0F)
            // Discovery is byte-identical in both profiles. In native mode the
            // template is also concatenated into CAMS._CRS as the actual owner.
            Method (CIRS, 0, NotSerialized) { Return (\_SB.IPRM) }
            // LK devinfo provides one termination trim word for each CSI port.
            // Expose just those three camera calibration words.
            Method (CTRM, 0, Serialized)
            {
                If (LNot (CondRefOf (\_SB.DVIF))) { Return (Buffer (Zero) {}) }
                If (LNotEqual (SizeOf (\_SB.DVIF), 884)) { Return (Buffer (Zero) {}) }
                If (LNotEqual (ToInteger (Mid (\_SB.DVIF, Zero, 4)), 220))
                {
                    Return (Buffer (Zero) {})
                }
                Return (Mid (\_SB.DVIF, 0x1A8, 12))
            }
            Name (C2ON, Zero)
            // The hub publishes a successful probe and clears it on hardware release.
            Method (C2PR, 1, Serialized)
            {
                If (LNotEqual (ObjectType (Arg0), One)) { Return (0xFF) }
                If (LGreater (Arg0, One)) { Return (0xFF) }
                If (LNotEqual (Arg0, C2ON))
                {
                    Store (Arg0, C2ON)
                    Notify (\_SB.CAM2, 0x01)
                }
                Return (C2ON)
            }
            // Keep the original hub primary list and non-MMIO tail as single
            // sources. Concatenation preserves the legacy raw descriptor bytes.
            Name (HCRS, ResourceTemplate ()
            {
                // 0: camsys_main clock gates (/syscon@1a000000).
                Memory32Fixed (ReadWrite, 0x1A000000, 0x1000)
                // 1: smi-larb13@1a001000.
                Memory32Fixed (ReadWrite, 0x1A001000, 0x1000)
                // 2: seninf1..6 (seninf1@1a004000 .. seninf6@1a009000).
                Memory32Fixed (ReadWrite, 0x1A004000, 0x6000)
                // 3: cam-smi-4x1-sub-comm0@1a00d000.
                Memory32Fixed (ReadWrite, 0x1A00D000, 0x1000)
                // 4: CSI receiver analog PHYs (stock seninf SENINF_MAP_BASE_ANA).
                Memory32Fixed (ReadWrite, 0x11C80000, 0xC000)
                // 5: camsv4_legacy@1a094000, the larger IMGO FIFO.
                Memory32Fixed (ReadWrite, 0x1A094000, 0x1000)
                // 6: camsv4_legacy SPI361 + 32 = GSIV393, flags4: level/high.
                Interrupt (ResourceConsumer, Level, ActiveHigh, Exclusive) { 393 }
            })
            Name (XCRS, ResourceTemplate ()
            {
                // 7..8: rear sensor on I2C8 at either strap address.
                I2cSerialBusV2 (0x36, ControllerInitiated, 400000, AddressingMode7Bit,
                    "\\_SB.I2C8", 0, ResourceConsumer, , Exclusive, )
                I2cSerialBusV2 (0x10, ControllerInitiated, 400000, AddressingMode7Bit,
                    "\\_SB.I2C8", 0, ResourceConsumer, , Exclusive, )
                // 9..11: front sensor on I2C4 at any of its strap addresses.
                I2cSerialBusV2 (0x21, ControllerInitiated, 400000, AddressingMode7Bit,
                    "\\_SB.I2C4", 0, ResourceConsumer, , Exclusive, )
                I2cSerialBusV2 (0x36, ControllerInitiated, 400000, AddressingMode7Bit,
                    "\\_SB.I2C4", 0, ResourceConsumer, , Exclusive, )
                I2cSerialBusV2 (0x10, ControllerInitiated, 400000, AddressingMode7Bit,
                    "\\_SB.I2C4", 0, ResourceConsumer, , Exclusive, )
                // 12..15: rails shared by both slots (stock cam0/cam1 pinctrl
                // vcama, vcamd, vcamio, vcamaf).
                GpioIo (Exclusive, PullNone, 0, 0, IoRestrictionOutputOnly,
                    "\\_SB.GPO0", 0, ResourceConsumer, , ) { 157 }
                GpioIo (Exclusive, PullNone, 0, 0, IoRestrictionOutputOnly,
                    "\\_SB.GPO0", 0, ResourceConsumer, , ) { 158 }
                GpioIo (Exclusive, PullNone, 0, 0, IoRestrictionOutputOnly,
                    "\\_SB.GPO0", 0, ResourceConsumer, , ) { 159 }
                GpioIo (Exclusive, PullNone, 0, 0, IoRestrictionOutputOnly,
                    "\\_SB.GPO0", 0, ResourceConsumer, , ) { 156 }
                // 16..17: rear (cam0) power-down and reset.
                GpioIo (Exclusive, PullNone, 0, 0, IoRestrictionOutputOnly,
                    "\\_SB.GPO0", 0, ResourceConsumer, , ) { 19 }
                GpioIo (Exclusive, PullNone, 0, 0, IoRestrictionOutputOnly,
                    "\\_SB.GPO0", 0, ResourceConsumer, , ) { 20 }
                // 18..19: front (cam1) power-down and reset.
                GpioIo (Exclusive, PullNone, 0, 0, IoRestrictionOutputOnly,
                    "\\_SB.GPO0", 0, ResourceConsumer, , ) { 17 }
                GpioIo (Exclusive, PullNone, 0, 0, IoRestrictionOutputOnly,
                    "\\_SB.GPO0", 0, ResourceConsumer, , ) { 16 }
                // 20: flash driver HWEN (stock flashlights_cp2155 hwen pinctrl).
                GpioIo (Exclusive, PullNone, 0, 0, IoRestrictionOutputOnly,
                    "\\_SB.GPO0", 0, ResourceConsumer, , ) { 154 }
                // 21: rear MCLK, CMMCLK2 = mux function 1 of GPIO128. Vendor
                // byte 0x80 | drive 1 (4 mA).
                // MsftFunctionConfig (Exclusive, PullNone, 1, "\\_SB.GPO0", 0, ResourceConsumer, RawDataBuffer () { 0x81 }) { 128 }
                VendorLong ()  // Length = 0x30
                {
                    0x00, 0x60, 0x44, 0xD5, 0xF3, 0x1F, 0x11, 0x60,
                    0x4A, 0xB8, 0xB0, 0x9C, 0x2D, 0x23, 0x30, 0xDD,
                    0x2F, 0x8D, 0x1C, 0x00, 0x01, 0x10, 0x00, 0x03,
                    0x01, 0x00, 0x12, 0x00, 0x00, 0x14, 0x00, 0x1E,
                    0x00, 0x01, 0x00, 0x80, 0x00, 0x5C, 0x5F, 0x53,
                    0x42, 0x2E, 0x47, 0x50, 0x4F, 0x30, 0x00, 0x81
                }
                // 22: front MCLK, CMMCLK0 = mux function 1 of GPIO126.
                // MsftFunctionConfig (Exclusive, PullNone, 1, "\\_SB.GPO0", 0, ResourceConsumer, RawDataBuffer () { 0x81 }) { 126 }
                VendorLong ()  // Length = 0x30
                {
                    0x00, 0x60, 0x44, 0xD5, 0xF3, 0x1F, 0x11, 0x60,
                    0x4A, 0xB8, 0xB0, 0x9C, 0x2D, 0x23, 0x30, 0xDD,
                    0x2F, 0x8D, 0x1C, 0x00, 0x01, 0x10, 0x00, 0x03,
                    0x01, 0x00, 0x12, 0x00, 0x00, 0x14, 0x00, 0x1E,
                    0x00, 0x01, 0x00, 0x7E, 0x00, 0x5C, 0x5F, 0x53,
                    0x42, 0x2E, 0x47, 0x50, 0x4F, 0x30, 0x00, 0x81
                }
                // 23..24: optional rear actuator. Stock lens HAL selects
                // DW9714AF or CN3969PAF from the detected image sensor.
                I2cSerialBusV2 (0x0C, ControllerInitiated, 400000, AddressingMode7Bit,
                    "\\_SB.I2C8", 0, ResourceConsumer, , Exclusive, )
                I2cSerialBusV2 (0x0E, ControllerInitiated, 400000, AddressingMode7Bit,
                    "\\_SB.I2C8", 0, ResourceConsumer, , Exclusive, )
                // 25..26: GC6153 and GC030A probe addresses on I2C2.
                I2cSerialBusV2 (0x40, ControllerInitiated, 100000, AddressingMode7Bit,
                    "\\_SB.I2C2", 0, ResourceConsumer, , Exclusive, )
                I2cSerialBusV2 (0x21, ControllerInitiated, 400000, AddressingMode7Bit,
                    "\\_SB.I2C2", 0, ResourceConsumer, , Exclusive, )
                // 27..30: auxiliary PDN, reset, AVDD and DVDD. GPIO159 supplies
                // the shared DOVDD through the existing hub connection.
                GpioIo (Exclusive, PullNone, 0, 0, IoRestrictionOutputOnly,
                    "\\_SB.GPO0", 0, ResourceConsumer, , ) { 21 }
                GpioIo (Exclusive, PullNone, 0, 0, IoRestrictionOutputOnly,
                    "\\_SB.GPO0", 0, ResourceConsumer, , ) { 22 }
                GpioIo (Exclusive, PullNone, 0, 0, IoRestrictionOutputOnly,
                    "\\_SB.GPO0", 0, ResourceConsumer, , ) { 150 }
                GpioIo (Exclusive, PullNone, 0, 0, IoRestrictionOutputOnly,
                    "\\_SB.GPO0", 0, ResourceConsumer, , ) { 151 }
                // 31: auxiliary MCLK, CMMCLK3 = mux function 1 of GPIO129.
                // MsftFunctionConfig (Exclusive, PullNone, 1, "\\_SB.GPO0", 0, ResourceConsumer, RawDataBuffer () { 0x81 }) { 129 }
                VendorLong ()  // Length = 0x30
                {
                    0x00, 0x60, 0x44, 0xD5, 0xF3, 0x1F, 0x11, 0x60,
                    0x4A, 0xB8, 0xB0, 0x9C, 0x2D, 0x23, 0x30, 0xDD,
                    0x2F, 0x8D, 0x1C, 0x00, 0x01, 0x10, 0x00, 0x03,
                    0x01, 0x00, 0x12, 0x00, 0x00, 0x14, 0x00, 0x1E,
                    0x00, 0x01, 0x00, 0x81, 0x00, 0x5C, 0x5F, 0x53,
                    0x42, 0x2E, 0x47, 0x50, 0x4F, 0x30, 0x00, 0x81
                }
            })
#ifdef T70_CAMERA_MAIN_ISP
            // CAM A's SMI common1 is distinct from common0 at 0x1A00D000,
            // which remains in HCRS. The stock CAM1 -> larb16 -> common1
            // phandle chain resolves this window to 0x1A00C000/0x1000.
            Name (NCRS, ResourceTemplate ()
            {
                Memory32Fixed (ReadWrite, 0x1A00C000, 0x1000)
            })
            Method (_CRS, 0, NotSerialized)
            {
                ConcatenateResTemplate (HCRS, \_SB.IPRM, Local0)
                ConcatenateResTemplate (Local0, NCRS, Local1)
                ConcatenateResTemplate (Local1, XCRS, Local2)
                Return (Local2)
            }
#else
            Method (_CRS, 0, NotSerialized)
            {
                ConcatenateResTemplate (HCRS, XCRS, Local0)
                Return (Local0)
            }
#endif
        }

        // Capture endpoints. Windows Frame Server corrects CAM0 and CAM1
        // using the capture INF's FSSensorOrientation values. Keep _PLD
        // Rotation at zero so applications do not rotate those frames again.
        // https://learn.microsoft.com/windows-hardware/drivers/stream/camera-device-orientation
        Device (CAM0)
        {
            Name (_HID, "HANA67A9")
            Name (_UID, Zero)
            Name (_DDN, "Rear camera")
            Name (_DEP, Package () { \_SB.CAMS })
            Name (_STA, 0x0F)
            // Stock cam0 MAIN: back panel.
            Name (_PLD, Package (One)
            {
                ToPLD (
                    PLD_Revision           = 0x2,
                    PLD_IgnoreColor        = 0x1,
                    PLD_UserVisible        = 0x1,
                    PLD_Panel              = "BACK",
                    PLD_VerticalPosition   = "CENTER",
                    PLD_HorizontalPosition = "CENTER",
                    PLD_Shape              = "UNKNOWN",
                    PLD_Rotation           = 0x0,
                    PLD_VerticalOffset     = 0xFFFF,
                    PLD_HorizontalOffset   = 0xFFFF)
            })
        }

        Device (CAM1)
        {
            Name (_HID, "HANA67AA")
            Name (_UID, Zero)
            Name (_DDN, "Front camera")
            Name (_DEP, Package () { \_SB.CAMS })
            Name (_STA, 0x0F)
            // Stock cam1 SUB: front (display) panel.
            Name (_PLD, Package (One)
            {
                ToPLD (
                    PLD_Revision           = 0x2,
                    PLD_IgnoreColor        = 0x1,
                    PLD_UserVisible        = 0x1,
                    PLD_Panel              = "FRONT",
                    PLD_VerticalPosition   = "CENTER",
                    PLD_HorizontalPosition = "CENTER",
                    PLD_Shape              = "UNKNOWN",
                    PLD_Rotation           = 0x0,
                    PLD_VerticalOffset     = 0xFFFF,
                    PLD_HorizontalOffset   = 0xFFFF)
            })
        }

        Device (CAM2)
        {
            Name (_HID, "HANA67B1")
            Name (_UID, Zero)
            Name (_DDN, "Rear auxiliary camera")
            Name (_DEP, Package () { \_SB.CAMS })
            Method (_STA, 0, NotSerialized)
            {
                If (\_SB.CAMS.C2ON) { Return (0x0F) }
                Return (Zero)
            }
            // Fixed rear location. Describe the auxiliary frame as delivered
            // under the Windows camera _PLD rotation convention above.
            Name (_PLD, Package (One)
            {
                ToPLD (
                    PLD_Revision           = 0x2,
                    PLD_IgnoreColor        = 0x1,
                    PLD_UserVisible        = 0x1,
                    PLD_Panel              = "BACK",
                    PLD_VerticalPosition   = "CENTER",
                    PLD_HorizontalPosition = "CENTER",
                    PLD_Shape              = "UNKNOWN",
                    PLD_Rotation           = 0x0,
                    PLD_VerticalOffset     = 0xFFFF,
                    PLD_HorizontalOffset   = 0xFFFF)
            })
        }
    }
}
