// Measures StayTillDone, or any apps that already run, and prints one line of key=value medians.
//   bench run <runs> <idle seconds> <executable>   launches it fresh, once with a session and once without
//   bench watch <idle seconds> <pid>...            measures processes that already run, summed
import Darwin
import Foundation
import IOKit.pwr_mgt

func now() -> Double { Double(clock_gettime_nsec_np(CLOCK_UPTIME_RAW)) / 1e6 }

/// True while `pid` holds a power assertion named by this app.
func holds(_ pid: pid_t) -> Bool {
  var raw: Unmanaged<CFDictionary>?
  guard IOPMCopyAssertionsByProcess(&raw) == kIOReturnSuccess,
    let byPid = raw?.takeRetainedValue() as? [AnyHashable: Any]
  else { return false }
  for (key, value) in byPid where "\(key)" == "\(pid)" {
    let list = value as? [[String: Any]] ?? []
    return list.contains { ($0["AssertName"] as? String)?.hasPrefix("StayTillDone") == true }
  }
  return false
}

struct Usage {
  var footprintMB = 0.0
  var cpuMs = 0.0
  var wakeups = 0.0
}

func usage(_ pid: pid_t) -> Usage {
  var info = rusage_info_v4()
  let status = withUnsafeMutablePointer(to: &info) {
    $0.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) { proc_pid_rusage(pid, RUSAGE_INFO_V4, $0) }
  }
  guard status == 0 else { return Usage() }
  var base = mach_timebase_info()
  mach_timebase_info(&base)
  let cpu = Double(info.ri_user_time + info.ri_system_time) * Double(base.numer) / Double(base.denom) / 1e6
  return Usage(footprintMB: Double(info.ri_phys_footprint) / 1_048_576, cpuMs: cpu, wakeups: Double(info.ri_interrupt_wakeups))
}

func total(_ pids: [pid_t]) -> Usage {
  pids.map(usage).reduce(Usage()) { Usage(footprintMB: $0.footprintMB + $1.footprintMB, cpuMs: $0.cpuMs + $1.cpuMs, wakeups: $0.wakeups + $1.wakeups) }
}

/// Footprint at the end of a quiet window, and the CPU time and wakeups the window cost.
func quiet(_ pids: [pid_t], seconds: Double) -> Usage {
  let before = total(pids)
  usleep(useconds_t(seconds * 1e6))
  let after = total(pids)
  return Usage(footprintMB: after.footprintMB, cpuMs: after.cpuMs - before.cpuMs, wakeups: after.wakeups - before.wakeups)
}

func median(_ values: [Double]) -> Double { values.isEmpty ? 0 : values.sorted()[values.count / 2] }

func line(_ pairs: [(String, Double)], _ extra: String = "") {
  print(pairs.map { "\($0.0)=\(String(format: "%.2f", $0.1))" }.joined(separator: " ") + extra)
}

func launch(_ executable: String, _ arguments: [String]) throws -> Process {
  let process = Process()
  process.executableURL = URL(fileURLWithPath: executable)
  process.arguments = ["-loginItemConfigured", "YES"] + arguments
  process.standardError = FileHandle.nullDevice
  try process.run()
  return process
}

func stop(_ process: Process) {
  process.terminate()
  process.waitUntilExit()
  usleep(300_000)
}

let args = CommandLine.arguments
switch args.dropFirst().first {
case "run" where args.count == 5:
  let runs = Int(args[2]) ?? 5
  let idle = Double(args[3]) ?? 20
  var launchMs: [Double] = [], footprint: [Double] = [], cpu: [Double] = [], wakeups: [Double] = [], empty: [Double] = []
  for _ in 0..<runs {
    let started = now()
    let active = try launch(args[4], ["-autoStart", "indefinite"])
    while !holds(active.processIdentifier) && now() - started < 5000 { usleep(1000) }
    launchMs.append(now() - started)
    sleep(3)
    let window = quiet([active.processIdentifier], seconds: idle)
    footprint.append(window.footprintMB)
    cpu.append(window.cpuMs / (idle * 1000) * 100)
    wakeups.append(window.wakeups / idle)
    stop(active)
    let bare = try launch(args[4], [])
    sleep(3)
    empty.append(quiet([bare.processIdentifier], seconds: 1).footprintMB)
    stop(bare)
  }
  line([
    ("launch_to_assertion_ms", median(launchMs)), ("footprint_active_mb", median(footprint)),
    ("idle_cpu_pct", median(cpu)), ("idle_wakeups_per_s", median(wakeups)), ("footprint_empty_mb", median(empty)),
  ], " runs=\(runs)")
case "watch" where args.count >= 4:
  let idle = Double(args[2]) ?? 20
  let pids = args.dropFirst(3).compactMap { pid_t($0) }
  let window = quiet(pids, seconds: idle)
  line([
    ("footprint_active_mb", window.footprintMB), ("idle_cpu_pct", window.cpuMs / (idle * 1000) * 100),
    ("idle_wakeups_per_s", window.wakeups / idle), ("processes", Double(pids.count)),
  ])
default:
  FileHandle.standardError.write(Data("usage: bench run <runs> <idle seconds> <executable> | bench watch <idle seconds> <pid>...\n".utf8))
  exit(2)
}
