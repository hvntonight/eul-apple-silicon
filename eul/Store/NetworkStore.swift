//
//  NetworkStore.swift
//  eul
//
//  Created by Gao Sun on 2020/8/9.
//  Copyright © 2020 Gao Sun. All rights reserved.
//

import Foundation
import SystemConfiguration
import SharedLibrary

class NetworkStore: ObservableObject, Refreshable {
    private var last: LinkSample?
    private var nextPortListUpdate: TimeInterval = 0
    @Published var ports = [Info.NetworkPort]()
    @Published var currentActivePort: Info.NetworkPort?

    @Published var inSpeedInByte: Double = 0
    @Published var outSpeedInByte: Double = 0

    var config: EulComponentConfig {
        SharedStore.componentConfig[EulComponent.Network]
    }

    var inSpeed: String {
        ByteUnit(inSpeedInByte).readable + "/s"
    }

    var outSpeed: String {
        ByteUnit(outSpeedInByte).readable + "/s"
    }

    var autoPortDesscription: String {
        guard let currentActivePort = currentActivePort else {
            return "network.port.auto".localized()
        }

        return "\("network.port.auto".localized()) (\(currentActivePort.device))"
    }

    func reset() {
        last = nil
        nextPortListUpdate = 0
    }

    @objc func refresh() {
        let now = ProcessInfo.processInfo.systemUptime
        if now >= nextPortListUpdate {
            nextPortListUpdate = now + 60
            let interfaces = SCNetworkInterfaceCopyAll() as? [SCNetworkInterface] ?? []
            let available = interfaces.compactMap { interface -> Info.NetworkPort? in
                guard let name = SCNetworkInterfaceGetBSDName(interface) as String? else { return nil }
                return Info.NetworkPort(port: SCNetworkInterfaceGetLocalizedDisplayName(interface) as String?, device: name)
            }
            if available != ports { ports = available }
        }
        let primary = LinkSample.primaryDevice()
        if primary != currentActivePort?.device {
            currentActivePort = primary.map { Info.NetworkPort(port: nil, device: $0) }
        }
        let current = (config.networkPortSelection.nilIfEmpty ?? primary).flatMap(LinkSample.read)
        let (down, up) = current?.speed(after: last) ?? (0, 0)
        last = current
        if inSpeedInByte != down { inSpeedInByte = down }
        if outSpeedInByte != up { outSpeedInByte = up }
    }

    init() {
        initObserver(for: .NetworkShouldRefresh)
    }
}