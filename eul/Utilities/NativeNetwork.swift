import Darwin
import Foundation
import SystemConfiguration

// if_data64 avoids the 4 GiB wraparound of the AF_LINK getifaddrs counters.
struct LinkSample {
    let device: String
    let received, sent: UInt64
    let time: TimeInterval

    static func primaryDevice() -> String? {
        for key in ["State:/Network/Global/IPv4", "State:/Network/Global/IPv6"] {
            if let state = SCDynamicStoreCopyValue(nil, key as CFString) as? [String: Any],
               let name = state["PrimaryInterface"] as? String { return name }
        }
        return nil
    }

    static func read(_ name: String) -> LinkSample? {
        let index = if_nametoindex(name)
        guard index != 0 else { return nil }
        var mib = [CTL_NET, PF_LINK, NETLINK_GENERIC, IFMIB_IFDATA, Int32(index), IFDATA_GENERAL]
        var info = ifmibdata()
        var size = MemoryLayout<ifmibdata>.size
        guard sysctl(&mib, 6, &info, &size, nil, 0) == 0, size == MemoryLayout<ifmibdata>.size else { return nil }
        return LinkSample(device: name, received: info.ifmd_data.ifi_ibytes,
                          sent: info.ifmd_data.ifi_obytes, time: ProcessInfo.processInfo.systemUptime)
    }

    func speed(after last: LinkSample?) -> (Double, Double) {
        guard let last, device == last.device, time > last.time,
              received >= last.received, sent >= last.sent else { return (0, 0) }
        let dt = time - last.time
        return (Double(received - last.received) / dt, Double(sent - last.sent) / dt)
    }
}
