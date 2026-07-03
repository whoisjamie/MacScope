import AppKit
import Foundation
import IOKit.ps
import OSLog

enum MacOSMetricError: Error {
    case machCallFailed(kern_return_t)
    case sysctlFailed(String)
}

actor MacOSSystemSnapshotCollector: SystemSnapshotCollecting {
    private let cpuCollector = MacOSCPUCollector()
    private let memoryCollector = MacOSMemoryCollector()
    private let swapCollector = MacOSSwapCollector()
    private let diskCollector = MacOSDiskCollector()
    private let networkCollector = MacOSNetworkCollector()
    private let batteryCollector = MacOSBatteryCollector()
    private let processCollector = MacOSProcessDiscoverer()

    func collectSnapshot() async throws -> SystemSnapshot {
        let placeholder = SystemSnapshot.placeholder()
        async let cpu = cpuCollector.collectCPUStats()
        async let memory = memoryCollector.collectMemoryStats()
        async let swap = swapCollector.collectSwapStats()
        async let disk = diskCollector.collectDiskStats()
        async let network = networkCollector.collectNetworkStats()
        async let battery = batteryCollector.collectBatteryStats()
        let thermal = SystemThermalState.from(ProcessInfo.processInfo.thermalState)
        // 20 matches the maximum of the "Show N processes" preference.
        async let processes = processCollector.sampleProcesses(limit: 20)

        return SystemSnapshot(
            capturedAt: .now,
            cpu: (try? await cpu) ?? { Logger.macScope.error("CPU collector failed"); return placeholder.cpu }(),
            memory: (try? await memory) ?? { Logger.macScope.error("Memory collector failed"); return placeholder.memory }(),
            swap: (try? await swap) ?? { Logger.macScope.error("Swap collector failed"); return SwapStats(totalBytes: 0, usedBytes: 0) }(),
            disk: (try? await disk) ?? { Logger.macScope.error("Disk collector failed"); return DiskStats(totalCapacityBytes: 0, availableBytes: 0, readBytesPerSecond: 0, writeBytesPerSecond: 0) }(),
            network: (try? await network) ?? { Logger.macScope.error("Network collector failed"); return NetworkStats(downloadBytesPerSecond: 0, uploadBytesPerSecond: 0) }(),
            battery: (try? await battery) ?? { Logger.macScope.error("Battery collector failed"); return BatteryStats(percentage: nil, isCharging: false, powerSource: .unknown) }(),
            thermalState: thermal,
            processSample: (try? await processes) ?? { Logger.macScope.error("Process collector failed"); return .empty }(),
            historySamples: []
        )
    }
}

actor MacOSCPUCollector: CPUStatsCollecting {
    private var previousSample: CPUTickSample?

    func collectCPUStats() async throws -> CPUStats {
        let current = try readTicks()
        let stats = CPUStatsCalculator.calculate(current: current, previous: previousSample)
        previousSample = current
        return stats
    }

    private func readTicks() throws -> CPUTickSample {
        var cpuCount: natural_t = 0
        var infoCount: mach_msg_type_number_t = 0
        var info: processor_info_array_t?

        let result = host_processor_info(
            mach_host_self(),
            PROCESSOR_CPU_LOAD_INFO,
            &cpuCount,
            &info,
            &infoCount
        )

        guard result == KERN_SUCCESS, let info else {
            Logger.macScope.error("host_processor_info failed: \(result)")
            throw MacOSMetricError.machCallFailed(result)
        }

        defer {
            let size = vm_size_t(Int(infoCount) * MemoryLayout<integer_t>.stride)
            vm_deallocate(mach_task_self_, vm_address_t(UInt(bitPattern: info)), size)
        }

        let statesPerCPU = Int(CPU_STATE_MAX)
        let buffer = UnsafeBufferPointer(start: info, count: Int(infoCount))
        let ticks = (0..<Int(cpuCount)).map { index in
            let offset = index * statesPerCPU
            return CPUTicks(
                user: UInt64(UInt32(bitPattern: buffer[offset + Int(CPU_STATE_USER)])),
                system: UInt64(UInt32(bitPattern: buffer[offset + Int(CPU_STATE_SYSTEM)])),
                nice: UInt64(UInt32(bitPattern: buffer[offset + Int(CPU_STATE_NICE)])),
                idle: UInt64(UInt32(bitPattern: buffer[offset + Int(CPU_STATE_IDLE)]))
            )
        }

        return CPUTickSample(perCoreTicks: ticks)
    }
}

struct MacOSMemoryCollector: MemoryStatsCollecting {
    func collectMemoryStats() async throws -> MemoryStats {
        var stats = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.stride / MemoryLayout<integer_t>.stride)

        let result = withUnsafeMutablePointer(to: &stats) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { rebound in
                host_statistics64(mach_host_self(), HOST_VM_INFO64, rebound, &count)
            }
        }

        guard result == KERN_SUCCESS else {
            Logger.macScope.error("host_statistics64 failed: \(result)")
            throw MacOSMetricError.machCallFailed(result)
        }

        var pageSize: vm_size_t = 0
        host_page_size(mach_host_self(), &pageSize)
        let pageBytes = UInt64(pageSize)
        let total = ProcessInfo.processInfo.physicalMemory
        let free = UInt64(stats.free_count) * pageBytes
        let inactive = UInt64(stats.inactive_count) * pageBytes
        let speculative = UInt64(stats.speculative_count) * pageBytes
        let available = min(total, free + inactive + speculative)
        let compressed = UInt64(stats.compressor_page_count) * pageBytes
        let wired = UInt64(stats.wire_count) * pageBytes
        let usageRatio = total > 0 ? Double(total - available) / Double(total) : 0

        return MemoryStats(
            totalBytes: total,
            availableBytes: available,
            compressedBytes: compressed,
            wiredBytes: wired,
            freeBytes: free,
            pressure: readKernelPressure() ?? MemoryStatsCalculator.pressure(forUsageRatio: usageRatio)
        )
    }

    /// Reads the kernel's own memory pressure level; more accurate than any
    /// usage-ratio heuristic because macOS compresses and reclaims aggressively.
    private func readKernelPressure() -> MemoryPressure? {
        var level: Int32 = 0
        var size = MemoryLayout<Int32>.stride
        guard sysctlbyname("kern.memorystatus_vm_pressure_level", &level, &size, nil, 0) == 0 else {
            return nil
        }
        let pressure = MemoryStatsCalculator.pressure(fromSysctlLevel: level)
        return pressure == .unknown ? nil : pressure
    }
}

struct MacOSSwapCollector: SwapStatsCollecting {
    func collectSwapStats() async throws -> SwapStats {
        var usage = xsw_usage()
        var size = MemoryLayout<xsw_usage>.stride

        let result = sysctlbyname("vm.swapusage", &usage, &size, nil, 0)
        guard result == 0 else {
            Logger.macScope.error("sysctl vm.swapusage failed: \(result)")
            throw MacOSMetricError.sysctlFailed("vm.swapusage")
        }

        return SwapStats(
            totalBytes: UInt64(usage.xsu_total),
            usedBytes: UInt64(usage.xsu_used)
        )
    }
}

actor MacOSDiskCollector: DiskStatsCollecting {
    private var previousIO: DiskIOSample?

    func collectDiskStats() async throws -> DiskStats {
        let capacityValues = try FileManager.default.url(for: .documentDirectory, in: .userDomainMask, appropriateFor: nil, create: false)
            .resourceValues(forKeys: [.volumeTotalCapacityKey, .volumeAvailableCapacityForImportantUsageKey, .volumeAvailableCapacityKey])

        let total = UInt64(max(capacityValues.volumeTotalCapacity ?? 0, 0))
        let availableValue = capacityValues.volumeAvailableCapacityForImportantUsage
            ?? Int64(capacityValues.volumeAvailableCapacity ?? 0)
        let available = UInt64(max(availableValue, 0))
        let currentIO = readAggregateDiskIO()
        let rates = currentIO.rates(since: previousIO)
        previousIO = currentIO

        return DiskStats(
            totalCapacityBytes: total,
            availableBytes: available,
            readBytesPerSecond: rates.readBytesPerSecond,
            writeBytesPerSecond: rates.writeBytesPerSecond
        )
    }

    private func readAggregateDiskIO() -> DiskIOSample {
        var iterator: io_iterator_t = 0
        let matching = IOServiceMatching("IOBlockStorageDriver")
        guard IOServiceGetMatchingServices(kIOMainPortDefault, matching, &iterator) == KERN_SUCCESS else {
            Logger.macScope.error("IOServiceGetMatchingServices failed for IOBlockStorageDriver")
            return DiskIOSample(capturedAt: .now, readBytes: 0, writeBytes: 0)
        }

        defer {
            IOObjectRelease(iterator)
        }

        var readBytes: UInt64 = 0
        var writeBytes: UInt64 = 0

        while true {
            let service = IOIteratorNext(iterator)
            if service == 0 { break }
            defer { IOObjectRelease(service) }

            if let statistics = IORegistryEntryCreateCFProperty(service, "Statistics" as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() as? [String: Any] {
                readBytes += unsignedValue(from: statistics["Bytes (Read)"])
                writeBytes += unsignedValue(from: statistics["Bytes (Write)"])
            }
        }

        return DiskIOSample(capturedAt: .now, readBytes: readBytes, writeBytes: writeBytes)
    }

    private func unsignedValue(from value: Any?) -> UInt64 {
        if let value = value as? UInt64 { return value }
        if let value = value as? UInt32 { return UInt64(value) }
        if let value = value as? Int64 { return UInt64(max(value, 0)) }
        if let value = value as? Int { return UInt64(max(value, 0)) }
        return 0
    }
}

private struct DiskIOSample: Sendable {
    let capturedAt: Date
    let readBytes: UInt64
    let writeBytes: UInt64

    func rates(since previous: DiskIOSample?) -> (readBytesPerSecond: UInt64, writeBytesPerSecond: UInt64) {
        guard let previous else { return (0, 0) }
        let elapsed = capturedAt.timeIntervalSince(previous.capturedAt)
        guard elapsed > 0 else { return (0, 0) }
        return (
            UInt64(Double(readBytes.saturatingSubtract(previous.readBytes)) / elapsed),
            UInt64(Double(writeBytes.saturatingSubtract(previous.writeBytes)) / elapsed)
        )
    }
}

actor MacOSNetworkCollector: NetworkStatsCollecting {
    private var previousSample: NetworkCounterSample?

    func collectNetworkStats() async throws -> NetworkStats {
        let current = readCounters()
        let rates = current.rates(since: previousSample)
        previousSample = current

        return NetworkStats(
            downloadBytesPerSecond: rates.downloadBytesPerSecond,
            uploadBytesPerSecond: rates.uploadBytesPerSecond
        )
    }

    private func readCounters() -> NetworkCounterSample {
        var interfaces: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&interfaces) == 0, let interfaces else {
            Logger.macScope.error("getifaddrs failed")
            return NetworkCounterSample(capturedAt: .now, receivedBytes: 0, sentBytes: 0)
        }

        defer {
            freeifaddrs(interfaces)
        }

        var received: UInt64 = 0
        var sent: UInt64 = 0
        var cursor: UnsafeMutablePointer<ifaddrs>? = interfaces

        while let current = cursor {
            let interface = current.pointee
            let flags = Int32(interface.ifa_flags)
            let isUp = (flags & IFF_UP) != 0
            let isLoopback = (flags & IFF_LOOPBACK) != 0

            if isUp, !isLoopback, interface.ifa_addr?.pointee.sa_family == UInt8(AF_LINK), let data = interface.ifa_data {
                let networkData = data.assumingMemoryBound(to: if_data.self).pointee
                received += UInt64(networkData.ifi_ibytes)
                sent += UInt64(networkData.ifi_obytes)
            }

            cursor = interface.ifa_next
        }

        return NetworkCounterSample(capturedAt: .now, receivedBytes: received, sentBytes: sent)
    }
}

private struct NetworkCounterSample: Sendable {
    let capturedAt: Date
    let receivedBytes: UInt64
    let sentBytes: UInt64

    func rates(since previous: NetworkCounterSample?) -> (downloadBytesPerSecond: UInt64, uploadBytesPerSecond: UInt64) {
        guard let previous else { return (0, 0) }
        let elapsed = capturedAt.timeIntervalSince(previous.capturedAt)
        guard elapsed > 0 else { return (0, 0) }
        return (
            UInt64(Double(receivedBytes.saturatingSubtract(previous.receivedBytes)) / elapsed),
            UInt64(Double(sentBytes.saturatingSubtract(previous.sentBytes)) / elapsed)
        )
    }
}

struct MacOSBatteryCollector: BatteryStatsCollecting {
    func collectBatteryStats() async throws -> BatteryStats {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let sources = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef],
              let firstSource = sources.first,
              let description = IOPSGetPowerSourceDescription(info, firstSource)?.takeUnretainedValue() as? [String: Any] else {
            Logger.macScope.error("IOPSCopyPowerSourcesInfo failed or no power sources")
            return BatteryStats(percentage: nil, isCharging: false, powerSource: .unknown)
        }

        let current = numericValue(description[kIOPSCurrentCapacityKey])
        let maxCapacity = numericValue(description[kIOPSMaxCapacityKey])
        let percentage: Double? = if let current, let maxCapacity, maxCapacity > 0 {
            current / maxCapacity
        } else {
            nil
        }
        let state = description[kIOPSPowerSourceStateKey] as? String
        let isCharging = (description[kIOPSIsChargingKey] as? Bool) ?? false
        let cycleCount = description["CycleCount"] as? Int
        let timeToEmpty = description[kIOPSTimeToEmptyKey] as? Int

        var condition: BatteryCondition = .unknown
        if let health = description["BatteryHealth"] as? String {
            switch health {
            case "Good": condition = .normal
            case "Fair", "Poor": condition = .serviceRecommended
            default: condition = .unknown
            }
        }

        return BatteryStats(
            percentage: percentage,
            isCharging: isCharging,
            powerSource: powerSource(from: state),
            cycleCount: cycleCount,
            condition: condition,
            timeToEmpty: timeToEmpty
        )
    }

    private func numericValue(_ value: Any?) -> Double? {
        if let value = value as? Double { return value }
        if let value = value as? Int { return Double(value) }
        if let value = value as? NSNumber { return value.doubleValue }
        return nil
    }

    private func powerSource(from state: String?) -> PowerSource {
        switch state {
        case kIOPSACPowerValue:
            return .powerAdapter
        case kIOPSBatteryPowerValue:
            return .battery
        case "UPS Power":
            return .ups
        default:
            return .unknown
        }
    }
}

actor MacOSProcessDiscoverer: ProcessDiscovering {
    private var previousSample: [Int32: ProcessTimingSample] = [:]
    private let processorCount = max(ProcessInfo.processInfo.processorCount, 1)

    func sampleProcesses(limit: Int) async throws -> ProcessSample {
        let rawProcesses = readProcesses()
        let now = Date()
        let all = rawProcesses.map { raw -> ProcessStats in
            let previous = previousSample[raw.pid]
            let current = ProcessTimingSample(capturedAt: now, totalCPUTimeNanoseconds: raw.totalCPUTimeNanoseconds)
            let cpuRatio = current.cpuUsageRatio(since: previous, processorCount: processorCount)

            return raw.asProcessStats(cpuUsageRatio: cpuRatio)
        }

        previousSample = Dictionary(uniqueKeysWithValues: rawProcesses.map {
            ($0.pid, ProcessTimingSample(capturedAt: now, totalCPUTimeNanoseconds: $0.totalCPUTimeNanoseconds))
        })

        return ProcessSample(
            topCPU: Array(all.sorted { $0.cpuUsageRatio > $1.cpuUsageRatio }.prefix(limit)),
            topMemory: Array(all.sorted { $0.residentMemoryBytes > $1.residentMemoryBytes }.prefix(limit)),
            toolGroups: DeveloperToolGroup.aggregate(from: all)
        )
    }

    private func readProcesses() -> [RawProcessSample] {
        let byteCount = proc_listpids(UInt32(PROC_ALL_PIDS), 0, nil, 0)
        guard byteCount > 0 else {
            Logger.macScope.error("proc_listpids returned 0 bytes")
            return []
        }

        let pidCount = Int(byteCount) / MemoryLayout<pid_t>.stride
        var pids = [pid_t](repeating: 0, count: pidCount)
        let bytesWritten = proc_listpids(UInt32(PROC_ALL_PIDS), 0, &pids, Int32(byteCount))
        let count = max(0, Int(bytesWritten) / MemoryLayout<pid_t>.stride)

        // One lookup table per pass; per-pid runningApplications scans are O(n·m).
        let runningApps = Dictionary(
            NSWorkspace.shared.runningApplications.map { ($0.processIdentifier, $0) },
            uniquingKeysWith: { first, _ in first }
        )

        return pids.prefix(count).compactMap { pid in
            guard pid > 0 else { return nil }
            return readProcess(pid: pid, runningApp: runningApps[pid])
        }
    }

    private func readProcess(pid: pid_t, runningApp: NSRunningApplication?) -> RawProcessSample? {
        var taskInfo = proc_taskinfo()
        let taskInfoSize = MemoryLayout<proc_taskinfo>.stride
        let taskResult = proc_pidinfo(pid, PROC_PIDTASKINFO, 0, &taskInfo, Int32(taskInfoSize))
        guard taskResult == Int32(taskInfoSize) else { return nil }

        let path = processPath(pid: pid)
        let name = displayName(pid: pid, path: path, runningApp: runningApp)
        let bundleID = runningApp?.bundleIdentifier ?? bundleIdentifier(fromPath: path)

        return RawProcessSample(
            pid: pid,
            name: name,
            bundleIdentifier: bundleID,
            path: path,
            residentMemoryBytes: UInt64(taskInfo.pti_resident_size),
            totalCPUTimeNanoseconds: UInt64(taskInfo.pti_total_user + taskInfo.pti_total_system)
        )
    }

    /// Prefers the user-facing app name, then the executable filename from the full
    /// path (proc_name truncates to 16 characters), then the kernel short name.
    private func displayName(pid: pid_t, path: String?, runningApp: NSRunningApplication?) -> String {
        if let localizedName = runningApp?.localizedName, !localizedName.isEmpty {
            return localizedName
        }

        if let path, let executable = path.split(separator: "/").last, !executable.isEmpty {
            return String(executable)
        }

        var nameBuffer = [CChar](repeating: 0, count: Int(MAXCOMLEN + 1))
        proc_name(pid, &nameBuffer, UInt32(nameBuffer.count))
        return string(from: nameBuffer)
    }

    private func processPath(pid: pid_t) -> String? {
        var pathBuffer = [CChar](repeating: 0, count: 4_096)
        let result = proc_pidpath(pid, &pathBuffer, UInt32(pathBuffer.count))
        guard result > 0 else { return nil }
        return string(from: pathBuffer)
    }

    private func bundleIdentifier(fromPath path: String?) -> String? {
        guard let path, path.hasSuffix(".app") else { return nil }
        return Bundle(path: path)?.bundleIdentifier
    }

    private func string(from buffer: [CChar]) -> String {
        let bytes = buffer.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }
        return String(decoding: bytes, as: UTF8.self)
    }
}

private struct RawProcessSample: Sendable {
    let pid: pid_t
    let name: String
    let bundleIdentifier: String?
    let path: String?
    let residentMemoryBytes: UInt64
    let totalCPUTimeNanoseconds: UInt64

    func asProcessStats(cpuUsageRatio: Double) -> ProcessStats {
        ProcessStats(
            pid: pid,
            name: name,
            bundleIdentifier: bundleIdentifier,
            path: path,
            cpuUsageRatio: cpuUsageRatio,
            residentMemoryBytes: residentMemoryBytes,
            developerTool: DeveloperTool.classify(name: name, bundleIdentifier: bundleIdentifier, path: path)
        )
    }
}

private struct ProcessTimingSample: Sendable {
    let capturedAt: Date
    let totalCPUTimeNanoseconds: UInt64

    func cpuUsageRatio(since previous: ProcessTimingSample?, processorCount: Int) -> Double {
        guard let previous else { return 0 }
        let elapsed = capturedAt.timeIntervalSince(previous.capturedAt)
        guard elapsed > 0 else { return 0 }

        let cpuSeconds = Double(totalCPUTimeNanoseconds.saturatingSubtract(previous.totalCPUTimeNanoseconds)) / 1_000_000_000
        return cpuSeconds / elapsed / Double(max(processorCount, 1))
    }
}
