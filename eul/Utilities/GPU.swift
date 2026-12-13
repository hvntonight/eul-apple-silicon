//
//  GPU.swift
//  eul
//
//  Created by Gao Sun on 2021/1/23.
//  Copyright © 2021 Gao Sun. All rights reserved.
//

import Foundation
import IOKit

struct GPU: Identifiable {
    var deviceId: String
    var model: String?
    var vendor: String?

    var id: String {
        deviceId
    }
}

extension GPU {
    struct Statistic {
        var pciMatch: String
        var usagePercentage: Int
        var temperature: Double?
        var coreClock: Int?
        var memoryClock: Int?
    }
}

extension GPU {
    // Apple Silicon has an integrated AGX GPU, not a PCI device.
    private static let agx = "apple-agx"

    static func getGPUs() -> [GPU]? {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOAccelerator"))
        guard service != 0 else { return nil }
        defer { IOObjectRelease(service) }
        let model = IORegistryEntryCreateCFProperty(service, "model" as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() as? String
        return [GPU(deviceId: agx, model: model ?? "Apple GPU", vendor: "Apple")]
    }

    static func getInfo() -> [Statistic]? {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOAccelerator"))
        guard service != 0 else { return nil }
        defer { IOObjectRelease(service) }
        guard let stats = IORegistryEntryCreateCFProperty(service, "PerformanceStatistics" as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() as? [String: Any],
              let load = stats["Device Utilization %"] as? Int ?? stats["GPU Activity(%)"] as? Int,
              (0...100).contains(load) else { return nil }
        return [Statistic(pciMatch: agx, usagePercentage: load, temperature: SmcControl.shared.gpuProximityTemperature, coreClock: nil, memoryClock: nil)]
    }
}
