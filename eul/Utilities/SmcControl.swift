//
//  SmcControl.swift
//  eul
//
//  Created by Gao Sun on 2020/6/27.
//  Copyright © 2020 Gao Sun. All rights reserved.
//

import Foundation
import SharedLibrary
import SwiftyJSON

class SmcControl: Refreshable {
    static var shared = SmcControl()

    private var cpuKeys = [SMCKey]()
    private var gpuKeys = [SMCKey]()
    private var opened = false
    private(set) var cpuDieTemperature: Double?
    var fans: [FanData] = []
    var tempUnit: TemperatureUnit = .celius

    // Only cache keys whose reported type matches an Apple Silicon Float.
    private static func floatKeys(_ names: [String]) -> [SMCKey] {
        names.compactMap { name in
            let code = FourCharCode(fromString: name)
            guard let info = try? SMCKit.keyInformation(code), info == DataTypes.FLT else { return nil }
            return SMCKey(code: code, info: info)
        }
    }

    private func temperature(_ keys: [SMCKey]) -> Double? {
        let values = keys.compactMap { key -> Double? in
            guard let bytes = try? SMCKit.readData(key) else { return nil }
            let value = Double(withUnsafeBytes(of: bytes) { $0.loadUnaligned(as: Float.self) })
            return value.isFinite && (1...125).contains(value) ? value : nil
        }
        guard !values.isEmpty else { return nil }
        let celsius = values.reduce(0, +) / Double(values.count)
        switch tempUnit {
        case .celius: return celsius
        case .fahrenheit: return TemperatureUnit.toFahrenheit(celsius)
        case .kelvin: return TemperatureUnit.toKelvin(celsius)
        }
    }

    var gpuProximityTemperature: Double? { temperature(gpuKeys) }

    var isFanValid: Bool {
        fans.count > 0
    }

    func formatTemp(_ value: Double) -> String {
        value.formatTemp(unit: tempUnit)
    }

    init() {
        do {
            try SMCKit.open()
            opened = true
            cpuKeys = Self.floatKeys(["Tp01", "Tp05", "Tp09", "Tp0D", "Te05", "Te0L", "Te0P"])
            gpuKeys = Self.floatKeys(["Tg0f", "Tg0j", "Tg0b"])
            fans = try (0..<min(10, SMCKit.fanCount())).map { FanData(
                id: $0,
                minSpeed: try? SMCKit.fanMinSpeed($0),
                maxSpeed: try? SMCKit.fanMaxSpeed($0)
            ) }
        } catch {
            print("SMC init error", error)
        }
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    func subscribe() {
        initObserver(for: .SMCShouldRefresh)
    }

    func close() {
        if opened { SMCKit.close(); opened = false }
    }

    @objc func refresh() {
        cpuDieTemperature = temperature(cpuKeys)
        fans = fans.map {
            FanData(
                id: $0.id,
                currentSpeed: try? SMCKit.fanCurrentSpeed($0.id),
                minSpeed: $0.minSpeed,
                maxSpeed: $0.maxSpeed
            )
        }
        NotificationCenter.default.post(name: .StoreShouldRefresh, object: nil)
    }
}

extension TemperatureUnit {
    var description: String {
        switch self {
        case .celius:
            return "temp.celsius".localized()
        case .fahrenheit:
            return "temp.fahrenheit".localized()
        case .kelvin:
            return "temp.kelvin".localized()
        }
    }
}

extension Fan: JSONCodabble {
    init?(json: JSON) {
        guard
            let id = json["id"].int,
            let name = json["name"].string,
            let minSpeed = json["id"].int,
            let maxSpeed = json["id"].int
        else {
            return nil
        }
        self.id = id
        self.name = name
        self.minSpeed = minSpeed
        self.maxSpeed = maxSpeed
    }

    var json: JSON {
        JSON([
            "id": id,
            "name": name,
            "minSpeed": minSpeed,
            "maxSpeed": maxSpeed,
        ])
    }
}

extension Double {
    var temperatureString: String {
        SmcControl.shared.formatTemp(self)
    }
}
