//
//  Z80Snapshot.swift
//  ZXLoaderSDK
//
//  A loaded .z80 as a machine-agnostic SnapshotImage (FAK-41 / LIB-09).
//

import Foundation
import FAC_Common

extension Z80Format {

    /// The loaded image, as banks plus the paging map observed in the file.
    ///
    /// A 128K file gives eight 16K RAM banks and two 16K ROM slots in one
    /// image; a 48K file gives the degenerate single 64K bank. The ROM area is
    /// zero-filled: a .z80 carries RAM only, and pretending otherwise would
    /// hide that the disassembler has no ROM for this file.
    public func snapshotImage() -> SnapshotImage? {
        if z80Version == 1 {
            return make48K(ram: ramBanks.first ?? [])
        }
        switch memory {
        case .ZX48:
            // v2/v3 store the three 16K blocks of a 48K machine in banks 8, 4 and 5.
            var ram: [UInt8] = []
            for bank in [8, 4, 5] {
                ram.append(contentsOf: padded(ramBanks[bank]))
            }
            return make48K(ram: ram)
        case .ZX128, .ZX128P2, .ZX128P3, .ZX128P2A:
            return make128K()
        default:
            return nil
        }
    }

    private func padded(_ bank: [UInt8]) -> [UInt8] {
        if bank.count == 0x4000 { return bank }
        if bank.count > 0x4000 { return Array(bank.prefix(0x4000)) }
        return bank + Array(repeating: UInt8(0), count: 0x4000 - bank.count)
    }

    private func make48K(ram: [UInt8]) -> SnapshotImage? {
        // 0x0000-0x3FFF is ROM, which the file does not contain.
        var image = Array(repeating: UInt8(0), count: 0x4000)
        image.append(contentsOf: ram.prefix(0xC000))
        if image.count < 0x10000 {
            image.append(contentsOf: Array(repeating: UInt8(0), count: 0x10000 - image.count))
        }
        return try? SnapshotImage(machine: AddressSpace.spectrum48K.id,
                                  space: .spectrum48K,
                                  banks: [image],
                                  pc: registers.registerPC,
                                  sp: registers.registerSP)
    }

    private func make128K() -> SnapshotImage? {
        // Banks 0-7 are RAM, 8 and 9 are the two ROM pages.
        var banks: [[UInt8]] = []
        for index in 3...10 {
            banks.append(padded(ramBanks[index]))
        }
        banks.append(Array(repeating: UInt8(0), count: 0x4000))
        banks.append(Array(repeating: UInt8(0), count: 0x4000))

        let setting = registers.ramBankSetting
        let paging: [Int: Int] = [
            0x0000: (setting & 0x10) != 0 ? 9 : 8,   // ROM 1 or ROM 0
            0x4000: (setting & 0x08) != 0 ? 7 : 5,   // screen shadow
            0x8000: 2,
            0xC000: Int(setting & 0x07),
        ]
        return try? SnapshotImage(machine: AddressSpace.spectrum128K.id,
                                  space: .spectrum128K,
                                  banks: banks,
                                  paging: paging,
                                  pc: registers.registerPC,
                                  sp: registers.registerSP)
    }
}
