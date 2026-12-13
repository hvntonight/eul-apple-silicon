import Foundation

@main enum NetworkTests {
    static func main() {
        let a = LinkSample(device: "en0", received: 4_500_000_000, sent: 40, time: 10)
        let b = LinkSample(device: "en0", received: 4_500_010_000, sent: 45, time: 15)
        precondition(a.speed(after: nil) == (0, 0))
        precondition(b.speed(after: a) == (2000, 1))
        let transfer = UInt64(UInt32.max) + 1024
        let c = LinkSample(device: a.device, received: a.received + transfer, sent: a.sent + transfer, time: a.time + 2)
        precondition(c.speed(after: a) == (Double(transfer) / 2, Double(transfer) / 2))
        precondition(b.speed(after: b) == (0, 0))
        precondition(LinkSample(device: "en1", received: 5_000_000_000, sent: 10000, time: 12).speed(after: a) == (0,0))
        precondition(LinkSample(device: "en0", received: 200, sent: 10, time: 12).speed(after: a) == (0,0))
        precondition(LinkSample.read("no-such-0") == nil)
        precondition(LinkSample.read("lo0") != nil)
        if let primary = LinkSample.primaryDevice(), let current = LinkSample.read(primary) {
            print("active:",primary, "bytes in/out:",current.received,current.sent)
        }
        print("network: first sample, delta > 4GB, time, switch, reset and real interface OK")
    }
}
