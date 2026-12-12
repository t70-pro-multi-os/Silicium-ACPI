// SPDX-License-Identifier: BSD-2-Clause-Patent
// Project-assigned development ID, not a MediaTek vendor ID.
// AFE and its stock amplifier control connections.
DefinitionBlock ("", "SSDT", 2, "T70PRO", "T70AUDIO", 1)
{
    External (\_SB.I2T1, DeviceObj)
    External (\_SB.I2T1.IRDY, MethodObj)
    Scope (\_SB)
    {
        Device (AFE0)
        {
            Name (_HID, "HANA6793")
            Name (_UID, Zero)
            // Stock DT/kernel use noncoherent DMA policy; do not advertise
            // automatic hardware cache coherency to the ARM OS.
            Name (_CCA, Zero)
            Name (AFRS, ResourceTemplate ()
            {
                Memory32Fixed (ReadWrite, 0x11210000, 0x00002000)
                // Stock GIC SPI 234 + 32 = GSI 266, flags 4: level/high.
                Interrupt (ResourceConsumer, Level, ActiveHigh, Exclusive) { 266 }
            })
            // Keep resource order identical to the stock channel tuple.
            Name (AMPS, ResourceTemplate ()
            {
                I2cSerialBusV2 (0x34, ControllerInitiated, 400000, AddressingMode7Bit,
                    "\\_SB.I2T1", 0, ResourceConsumer, , Exclusive, )
                I2cSerialBusV2 (0x35, ControllerInitiated, 400000, AddressingMode7Bit,
                    "\\_SB.I2T1", 0, ResourceConsumer, , Exclusive, )
            })
            // USB-C analog headset switches, the stock accdet node's
            // headset-lr-en-gpio (GPIO46) and headset-mic-sw-gpio (GPIO47):
            // outputs, low at boot. The driver sets GPIO46 on an audio
            // accessory and GPIO47 when the microphone contact then reads
            // 399 mV or less, as stock does. It opens them only when it needs
            // them, so AFE0 does not wait for GPO0 to start.
            Name (HSLN, ResourceTemplate ()
            {
                GpioIo (Exclusive, PullDefault, 0, 0, IoRestrictionOutputOnly,
                    "\\_SB.GPO0", 0, ResourceConsumer, , ) { 46 }
                GpioIo (Exclusive, PullDefault, 0, 0, IoRestrictionOutputOnly,
                    "\\_SB.GPO0", 0, ResourceConsumer, , ) { 47 }
            })
            Method (_DEP, 0, NotSerialized)
            {
                If (\_SB.I2T1.IRDY ()) { Return (Package () { \_SB.I2T1 }) }
                Return (Package () {})
            }
            Method (_CRS, 0, Serialized)
            {
                If (\_SB.I2T1.IRDY ())
                {
                    Return (ConcatenateResTemplate (ConcatenateResTemplate (AFRS, AMPS), HSLN))
                }
                Return (ConcatenateResTemplate (AFRS, HSLN))
            }
        }
    }
}
