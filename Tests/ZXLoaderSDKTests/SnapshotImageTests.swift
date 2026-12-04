//
//  SnapshotImageTests.swift
//  ZXLoaderSDKTests
//
//  FAK-41 / LIB-09: a .z80 becomes a SnapshotImage with its banks and paging.
//

import XCTest
import FAC_Common
@testable import ZXLoaderSDK

final class SnapshotImageTests: XCTestCase {

    /// 30-byte v1 header, then the 48K of RAM that starts at 0x4000.
    private func makeV1(ram: [UInt8]) -> [UInt8] {
        var bytes = [UInt8](repeating: 0, count: 30)
        bytes[6] = 0x34   // PC 0x1234
        bytes[7] = 0x12
        bytes[8] = 0x78   // SP 0x5678
        bytes[9] = 0x56
        bytes.append(contentsOf: ram)
        return bytes
    }

    /// v2 header (30) + extension length and header (2 + 23), then blocks of
    /// `length 0xFFFF, page, 16384 bytes`.
    private func makeV2(hardware: UInt8, ramBankSetting: UInt8, blocks: [(page: UInt8, data: [UInt8])]) -> [UInt8] {
        // The v1 header's PC must be 0 for the loader to look for a v2 header.
        var bytes = [UInt8](repeating: 0, count: 55)   // 30 header + 2 length + 23 extension
        bytes[8] = 0x78   // SP 0x5678
        bytes[9] = 0x56
        bytes[30] = 23    // extension length
        bytes[31] = 0
        bytes[32] = 0x34  // PC 0x1234
        bytes[33] = 0x12
        bytes[34] = hardware
        bytes[35] = ramBankSetting
        for block in blocks {
            bytes.append(contentsOf: [0xFF, 0xFF, block.page])
            bytes.append(contentsOf: block.data)
        }
        return bytes
    }

    private func ram(_ value: UInt8) -> [UInt8] {
        [UInt8](repeating: value, count: 0x4000)
    }

    func testV1FortyEightKIsOneFlatBank() throws {
        var ram48 = [UInt8](repeating: 0, count: 0xC000)
        ram48[0] = 0xAA          // 0x4000
        ram48[0x3FFF] = 0xBB     // 0x7FFF

        let image = try XCTUnwrap(Z80Format(data: makeV1(ram: ram48)).snapshotImage())

        XCTAssertEqual(image.machine, "spectrum48k")
        XCTAssertTrue(image.space.isFlat)
        XCTAssertEqual(image.banks.count, 1)
        XCTAssertEqual(image.banks[0].count, 0x10000)
        XCTAssertEqual(image.banks[0][0x0000], 0, "ROM is not in a .z80")
        XCTAssertEqual(image.banks[0][0x4000], 0xAA)
        XCTAssertEqual(image.banks[0][0x7FFF], 0xBB)
        XCTAssertEqual(image.pc, 0x1234)
        XCTAssertEqual(image.sp, 0x5678)
    }

    func testV2FortyEightKIsOneFlatBank() throws {
        let bytes = makeV2(hardware: 0, ramBankSetting: 0, blocks: [
            (8, ram(0x11)),   // 0x4000
            (4, ram(0x22)),   // 0x8000
            (5, ram(0x33)),   // 0xC000
        ])

        let image = try XCTUnwrap(Z80Format(data: bytes).snapshotImage())

        XCTAssertEqual(image.banks.count, 1)
        XCTAssertEqual(image.banks[0].count, 0x10000)
        XCTAssertEqual(image.banks[0][0x4000], 0x11)
        XCTAssertEqual(image.banks[0][0x8000], 0x22)
        XCTAssertEqual(image.banks[0][0xC000], 0x33)
    }

    func testV2OneHundredTwentyEightKGivesEightRamBanksPlusTwoRomPages() throws {
        let blocks = (3...10).map { (page: UInt8($0), data: ram(UInt8($0))) }
        let bytes = makeV2(hardware: 3, ramBankSetting: 0x0F, blocks: blocks)

        let image = try XCTUnwrap(Z80Format(data: bytes).snapshotImage())

        XCTAssertEqual(image.machine, "spectrum128k")
        XCTAssertEqual(image.space, .spectrum128K)
        XCTAssertEqual(image.banks.count, 10, "8 RAM banks and 2 ROM pages")
        XCTAssertEqual(image.banks[0][0], 3)
        XCTAssertEqual(image.banks[7][0], 10)

        // Paging byte 0x0F: bank 7 at 0xC000, screen shadow on, ROM 0.
        XCTAssertEqual(image.bank(atWindow: 0x0000), 8)
        XCTAssertEqual(image.bank(atWindow: 0x4000), 7)
        XCTAssertEqual(image.bank(atWindow: 0x8000), 2)
        XCTAssertEqual(image.bank(atWindow: 0xC000), 7)
    }

    func testV2OneHundredTwentyEightKHonoursRomOne() throws {
        let blocks = (3...10).map { (page: UInt8($0), data: ram(UInt8($0))) }
        let bytes = makeV2(hardware: 3, ramBankSetting: 0x14, blocks: blocks)   // ROM 1, bank 4

        let image = try XCTUnwrap(Z80Format(data: bytes).snapshotImage())

        XCTAssertEqual(image.bank(atWindow: 0x0000), 9)
        XCTAssertEqual(image.bank(atWindow: 0x4000), 5)
        XCTAssertEqual(image.bank(atWindow: 0xC000), 4)
    }
}
