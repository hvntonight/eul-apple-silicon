import Darwin
import Foundation

// Measure deltas rather than a single instantaneous %CPU, including the 5 s polls.
let pid = Int32(CommandLine.arguments[1])!
let seconds = Int(CommandLine.arguments[2])!
var timebase = mach_timebase_info_data_t()
mach_timebase_info(&timebase)
func snapshot() -> rusage_info_v4 {
    var r = rusage_info_v4()
    let status = withUnsafeMutablePointer(to: &r) {
        $0.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) {
            proc_pid_rusage(pid, RUSAGE_INFO_V4, $0)
        }
    }
    guard status == 0 else { perror("proc_pid_rusage"); exit(1) }
    return r
}
let start = snapshot()
let t0 = mach_absolute_time()
var points = [start]
for _ in 0..<seconds { sleep(1); points.append(snapshot()) }
let elapsed = Double(mach_absolute_time() - t0)
let end = points.last!
let ticks = (end.ri_user_time - start.ri_user_time) + (end.ri_system_time - start.ri_system_time)
let wall = elapsed * Double(timebase.numer) / Double(timebase.denom) / 1e9
let footprint = points.map { Double($0.ri_phys_footprint) / 1048576 }
let rss = points.map { Double($0.ri_resident_size) / 1048576 }
let report: [String: Any] = [
    "pid": pid, "seconds": wall, "samples": points.count, "oneCorePercent": 100 * Double(ticks) / elapsed,
    "cpuTimeSeconds": Double(ticks) * Double(timebase.numer) / Double(timebase.denom) / 1e9,
    "physicalMiBMean": footprint.reduce(0,+) / Double(points.count), "physicalMiBMin": footprint.min()!,
    "physicalMiBMax": footprint.max()!, "rssMiBMean": rss.reduce(0,+) / Double(points.count),
    "bytesWritten": end.ri_diskio_byteswritten - start.ri_diskio_byteswritten,
    "idleWakeups": end.ri_pkg_idle_wkups - start.ri_pkg_idle_wkups
]
print(String(decoding: try JSONSerialization.data(withJSONObject:report,options:[.sortedKeys]),as: UTF8.self))
