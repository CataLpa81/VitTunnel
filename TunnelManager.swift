import AppKit
import Foundation
import SwiftUI

struct TunnelConfig: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var name: String
    var sshHost: String
    var localHost: String = "127.0.0.1"
    var localPort: Int
    var remoteHost: String = "127.0.0.1"
    var remotePort: Int
    var autoReconnect: Bool = true

    enum CodingKeys: String, CodingKey {
        case id, name, sshHost, localHost, localPort, remoteHost, remotePort, autoReconnect
    }

    init(
        id: UUID = UUID(),
        name: String,
        sshHost: String,
        localHost: String = "127.0.0.1",
        localPort: Int,
        remoteHost: String = "127.0.0.1",
        remotePort: Int,
        autoReconnect: Bool = true
    ) {
        self.id = id
        self.name = name
        self.sshHost = sshHost
        self.localHost = localHost
        self.localPort = localPort
        self.remoteHost = remoteHost
        self.remotePort = remotePort
        self.autoReconnect = autoReconnect
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        name = try c.decode(String.self, forKey: .name)
        sshHost = try c.decode(String.self, forKey: .sshHost)
        let lh = try c.decodeIfPresent(String.self, forKey: .localHost)?.trimmingCharacters(in: .whitespacesAndNewlines)
        localHost = (lh?.isEmpty == false) ? lh! : "127.0.0.1"
        localPort = try c.decode(Int.self, forKey: .localPort)
        let rh = try c.decodeIfPresent(String.self, forKey: .remoteHost)?.trimmingCharacters(in: .whitespacesAndNewlines)
        remoteHost = (rh?.isEmpty == false) ? rh! : "127.0.0.1"
        remotePort = try c.decode(Int.self, forKey: .remotePort)
        autoReconnect = try c.decodeIfPresent(Bool.self, forKey: .autoReconnect) ?? true
    }
}

enum TunnelStatus: Equatable {
    case stopped
    case connecting
    case connected
    case error(String)

    var label: String {
        switch self {
        case .stopped: return "已停止"
        case .connecting: return "连接中…"
        case .connected: return "已连接"
        case .error: return "异常"
        }
    }

    var isActive: Bool {
        switch self {
        case .connecting, .connected: return true
        default: return false
        }
    }

    var color: Color {
        switch self {
        case .stopped: return .secondary
        case .connecting: return .orange
        case .connected: return .green
        case .error: return .red
        }
    }
}

@MainActor
final class TunnelManager: ObservableObject {
    @Published var tunnels: [TunnelConfig] = []
    @Published var statuses: [UUID: TunnelStatus] = [:]
    @Published var logs: [String] = []

    private var processes: [UUID: Process] = [:]
    private var terminatingProcesses: [UUID: [Process]] = [:]
    private var pendingStartTasks: [UUID: Task<Void, Never>] = [:]
    private var reconnectTasks: [UUID: Task<Void, Never>] = [:]
    private var verifyTasks: [UUID: Task<Void, Never>] = [:]
    private var retryAttempts: [UUID: Int] = [:]
    private var manualStop: Set<UUID> = []

    private static let logDateFormatter: DateFormatter = {
        let df = DateFormatter()
        df.dateFormat = "HH:mm:ss"
        return df
    }()

    private let configURL: URL
    private let socketURL: URL
    private var controlServer: ControlServer?

    init() {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let dir = appSupport.appendingPathComponent("TunnelManager", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        self.configURL = dir.appendingPathComponent("tunnels.json")
        self.socketURL = dir.appendingPathComponent("control.sock")
        load()
        let srv = ControlServer(socketPath: socketURL.path, manager: self)
        srv.start()
        self.controlServer = srv
    }

    var activeCount: Int {
        statuses.values.filter {
            if case .connected = $0 { return true }
            return false
        }.count
    }

    func load() {
        if let data = try? Data(contentsOf: configURL),
           let decoded = try? JSONDecoder().decode([TunnelConfig].self, from: data) {
            tunnels = decoded
        } else {
            tunnels = [
                TunnelConfig(
                    name: "PoliPop Inspector",
                    sshHost: "32.189.219.105",
                    localPort: 18620,
                    remoteHost: "127.0.0.1",
                    remotePort: 18620,
                    autoReconnect: true
                )
            ]
            save()
        }
        for t in tunnels where statuses[t.id] == nil {
            statuses[t.id] = .stopped
        }
    }

    func save() {
        if let data = try? JSONEncoder().encode(tunnels) {
            try? data.write(to: configURL, options: .atomic)
        }
    }

    func addOrUpdate(_ config: TunnelConfig) {
        if let idx = tunnels.firstIndex(where: { $0.id == config.id }) {
            let wasRunning = statuses[config.id]?.isActive == true
                || processes[config.id]?.isRunning == true
                || pendingStartTasks[config.id] != nil
            if wasRunning || reconnectTasks[config.id] != nil {
                stop(id: config.id)
            }
            tunnels[idx] = config
            if wasRunning {
                start(id: config.id)
            }
        } else {
            tunnels.append(config)
            statuses[config.id] = .stopped
        }
        save()
    }

    func delete(id: UUID) {
        stop(id: id)
        tunnels.removeAll { $0.id == id }
        statuses.removeValue(forKey: id)
        save()
    }

    func toggle(id: UUID) {
        if statuses[id]?.isActive == true {
            stop(id: id)
        } else {
            start(id: id)
        }
    }

    func startAll() {
        for t in tunnels where statuses[t.id]?.isActive != true {
            start(id: t.id)
        }
    }

    func stopAll() {
        for t in tunnels {
            stop(id: t.id)
        }
    }

    func start(id: UUID, isReconnect: Bool = false) {
        guard tunnels.contains(where: { $0.id == id }) else { return }
        manualStop.remove(id)
        if !isReconnect {
            retryAttempts[id] = 0
        }
        reconnectTasks[id]?.cancel()
        reconnectTasks[id] = nil
        verifyTasks[id]?.cancel()
        verifyTasks[id] = nil
        pendingStartTasks[id]?.cancel()
        pendingStartTasks[id] = nil

        if let existing = processes[id], existing.isRunning {
            return
        }

        let lingering = (terminatingProcesses[id] ?? []).filter { $0.isRunning }
        if !lingering.isEmpty {
            statuses[id] = .connecting
            pendingStartTasks[id] = Task { [weak self] in
                guard let self else { return }
                for _ in 0..<40 {
                    if Task.isCancelled || self.manualStop.contains(id) { return }
                    if !lingering.contains(where: { $0.isRunning }) { break }
                    try? await Task.sleep(nanoseconds: 50_000_000)
                }
                let stuck = lingering.filter { $0.isRunning }
                if !stuck.isEmpty {
                    for p in stuck {
                        kill(p.processIdentifier, SIGKILL)
                    }
                    for _ in 0..<10 {
                        if Task.isCancelled || self.manualStop.contains(id) { return }
                        if !stuck.contains(where: { $0.isRunning }) { break }
                        try? await Task.sleep(nanoseconds: 50_000_000)
                    }
                }
                self.terminatingProcesses[id]?.removeAll { !$0.isRunning }
                if self.terminatingProcesses[id]?.isEmpty == true {
                    self.terminatingProcesses.removeValue(forKey: id)
                }
                self.pendingStartTasks[id] = nil
                guard !Task.isCancelled && !self.manualStop.contains(id) else { return }
                self.launchProcess(id: id)
            }
            return
        }

        terminatingProcesses.removeValue(forKey: id)
        launchProcess(id: id)
    }

    private func launchProcess(id: UUID) {
        guard let config = tunnels.first(where: { $0.id == id }) else { return }
        if let existing = processes[id], existing.isRunning {
            return
        }

        statuses[id] = .connecting
        appendLog("[\(config.name)] 启动隧道 \(config.localHost):\(config.localPort) -> \(config.sshHost) -> \(config.remoteHost):\(config.remotePort)")

        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/ssh")
        proc.arguments = [
            "-N",
            "-T",
            "-o", "ExitOnForwardFailure=yes",
            "-o", "ServerAliveInterval=15",
            "-o", "ServerAliveCountMax=3",
            "-o", "BatchMode=yes",
            "-o", "ConnectTimeout=10",
            "-L", "\(config.localHost):\(config.localPort):\(config.remoteHost):\(config.remotePort)",
            config.sshHost
        ]

        let stderrPipe = Pipe()
        proc.standardError = stderrPipe
        proc.standardOutput = FileHandle.nullDevice

        var stderrBuffer = ""
        stderrPipe.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let data = handle.availableData
            guard !data.isEmpty, let text = String(data: data, encoding: .utf8) else { return }
            Task { @MainActor in
                stderrBuffer += text
                if stderrBuffer.count > 4096 {
                    stderrBuffer = String(stderrBuffer.suffix(4096))
                }
                for line in text.split(separator: "\n") {
                    self?.appendLog("[\(config.name)] \(line)")
                }
            }
        }

        proc.terminationHandler = { [weak self] finishedProc in
            stderrPipe.fileHandleForReading.readabilityHandler = nil
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.terminatingProcesses[id]?.removeAll { $0 === finishedProc }
                if self.terminatingProcesses[id]?.isEmpty == true {
                    self.terminatingProcesses.removeValue(forKey: id)
                }

                // Ignore exit events from superseded or already-stopped processes
                guard self.processes[id] === finishedProc else { return }

                self.processes.removeValue(forKey: id)
                self.verifyTasks[id]?.cancel()
                self.verifyTasks[id] = nil

                if self.manualStop.contains(id) {
                    self.retryAttempts[id] = 0
                    self.statuses[id] = .stopped
                    self.appendLog("[\(config.name)] 已停止")
                    return
                }

                let code = finishedProc.terminationStatus
                let reason = stderrBuffer.trimmingCharacters(in: .whitespacesAndNewlines)
                let msg = reason.isEmpty ? "SSH 退出 (code \(code))" : reason.components(separatedBy: .newlines).last ?? reason

                let lower = reason.lowercased()
                let isPortConflict = lower.contains("address already in use")
                    || lower.contains("cannot assign requested address")
                    || lower.contains("could not request local forwarding")

                if isPortConflict {
                    let conflictMsg = "本地端口 \(config.localPort) 已被占用，已停止自动重连"
                    self.statuses[id] = .error(conflictMsg)
                    self.appendLog("[\(config.name)] \(conflictMsg)")
                    return
                }

                self.statuses[id] = .error(msg)
                self.appendLog("[\(config.name)] 断开: \(msg)")

                if let latest = self.tunnels.first(where: { $0.id == id }), latest.autoReconnect {
                    let attempt = self.retryAttempts[id] ?? 0
                    let delay = min(30, 3 * (1 << min(attempt, 4)))
                    self.retryAttempts[id] = attempt + 1
                    self.appendLog("[\(latest.name)] \(delay) 秒后自动重连（第 \(attempt + 1) 次）…")
                    self.reconnectTasks[id] = Task {
                        try? await Task.sleep(nanoseconds: UInt64(delay) * 1_000_000_000)
                        if !Task.isCancelled && !self.manualStop.contains(id) {
                            self.start(id: id, isReconnect: true)
                        }
                    }
                }
            }
        }

        do {
            try proc.run()
            processes[id] = proc
            // Check local port readiness shortly after launch
            verifyTasks[id] = Task {
                for _ in 0..<20 {
                    if Task.isCancelled { return }
                    if !proc.isRunning || self.processes[id] !== proc { return }
                    if Self.isPortOpen(port: config.localPort) {
                        if !Task.isCancelled && self.processes[id] === proc {
                            self.retryAttempts[id] = 0
                            self.statuses[id] = .connected
                            self.appendLog("[\(config.name)] 隧道已就绪 http://\(config.localHost):\(config.localPort)")
                        }
                        return
                    }
                    try? await Task.sleep(nanoseconds: 250_000_000)
                }
                if proc.isRunning && !Task.isCancelled && self.processes[id] === proc {
                    self.retryAttempts[id] = 0
                    self.statuses[id] = .connected
                }
            }
        } catch {
            statuses[id] = .error(error.localizedDescription)
            appendLog("[\(config.name)] 启动失败: \(error.localizedDescription)")
        }
    }

    func stop(id: UUID) {
        let wasActive = statuses[id]?.isActive == true
            || processes[id] != nil
            || reconnectTasks[id] != nil
            || pendingStartTasks[id] != nil
        manualStop.insert(id)
        retryAttempts[id] = 0
        pendingStartTasks[id]?.cancel()
        pendingStartTasks[id] = nil
        reconnectTasks[id]?.cancel()
        reconnectTasks[id] = nil
        verifyTasks[id]?.cancel()
        verifyTasks[id] = nil
        if let proc = processes.removeValue(forKey: id), proc.isRunning {
            proc.terminate()
            terminatingProcesses[id, default: []].append(proc)
        }
        statuses[id] = .stopped
        if wasActive, let config = tunnels.first(where: { $0.id == id }) {
            appendLog("[\(config.name)] 已停止")
        }
    }

    func shutdown() {
        stopAll()
        controlServer?.stop()
    }

    func openInBrowser(config: TunnelConfig) {
        let host = config.localHost.isEmpty ? "127.0.0.1" : config.localHost
        if let url = URL(string: "http://\(host):\(config.localPort)") {
            NSWorkspace.shared.open(url)
        }
    }

    func handleControlRequest(_ req: [String: Any]) -> [String: Any] {
        let cmd = (req["cmd"] as? String ?? "").lowercased()
        switch cmd {
        case "status":
            let rows = tunnels.map { serializeTunnel($0) }
            return ["ok": true, "active_count": activeCount, "tunnels": rows]

        case "add":
            guard let name = (req["name"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty,
                  let sshHost = (req["sshHost"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines), !sshHost.isEmpty,
                  let localPort = req["localPort"] as? Int, (1...65535).contains(localPort),
                  let remotePort = req["remotePort"] as? Int, (1...65535).contains(remotePort) else {
                return ["ok": false, "error": "Missing or invalid name, sshHost, localPort, or remotePort"]
            }
            let localHost = ((req["localHost"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)).flatMap { $0.isEmpty ? nil : $0 } ?? "127.0.0.1"
            let remoteHost = ((req["remoteHost"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)).flatMap { $0.isEmpty ? nil : $0 } ?? "127.0.0.1"
            let autoReconnect = req["autoReconnect"] as? Bool ?? true
            let existing = tunnels.first(where: { $0.name.caseInsensitiveCompare(name) == .orderedSame })
            let cfg = TunnelConfig(
                id: existing?.id ?? UUID(),
                name: name,
                sshHost: sshHost,
                localHost: localHost,
                localPort: localPort,
                remoteHost: remoteHost,
                remotePort: remotePort,
                autoReconnect: autoReconnect
            )
            addOrUpdate(cfg)
            if req["start"] as? Bool == true {
                start(id: cfg.id)
            }
            return ["ok": true, "tunnel": serializeTunnel(cfg)]

        case "start":
            let target = (req["target"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            if target.lowercased() == "all" {
                startAll()
                return ["ok": true, "tunnels": tunnels.map { serializeTunnel($0) }]
            }
            guard let t = findTunnel(target) else {
                return ["ok": false, "error": "Tunnel not found: \(target)"]
            }
            start(id: t.id)
            return ["ok": true, "tunnel": serializeTunnel(t)]

        case "stop":
            let target = (req["target"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            if target.lowercased() == "all" {
                stopAll()
                return ["ok": true, "tunnels": tunnels.map { serializeTunnel($0) }]
            }
            guard let t = findTunnel(target) else {
                return ["ok": false, "error": "Tunnel not found: \(target)"]
            }
            stop(id: t.id)
            return ["ok": true, "tunnel": serializeTunnel(t)]

        case "remove":
            let target = (req["target"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard let t = findTunnel(target) else {
                return ["ok": false, "error": "Tunnel not found: \(target)"]
            }
            delete(id: t.id)
            return ["ok": true, "removed": t.name]

        default:
            return ["ok": false, "error": "Unknown cmd: \(cmd)"]
        }
    }

    private func findTunnel(_ target: String) -> TunnelConfig? {
        if let uuid = UUID(uuidString: target) {
            return tunnels.first { $0.id == uuid }
        }
        return tunnels.first { $0.name.caseInsensitiveCompare(target) == .orderedSame }
    }

    private func serializeTunnel(_ t: TunnelConfig) -> [String: Any] {
        let st = statuses[t.id] ?? .stopped
        var errStr: Any = NSNull()
        if case let .error(msg) = st { errStr = msg }
        return [
            "id": t.id.uuidString,
            "name": t.name,
            "sshHost": t.sshHost,
            "localHost": t.localHost,
            "localPort": t.localPort,
            "remoteHost": t.remoteHost,
            "remotePort": t.remotePort,
            "autoReconnect": t.autoReconnect,
            "status": st.label,
            "active": st.isActive,
            "connected": st == .connected,
            "error": errStr,
        ]
    }

    private func appendLog(_ line: String) {
        logs.append("\(Self.logDateFormatter.string(from: Date()))  \(line)")
        if logs.count > 200 {
            logs.removeFirst(logs.count - 200)
        }
    }

    private nonisolated static func isPortOpen(port: Int) -> Bool {
        let fd = socket(AF_INET, SOCK_STREAM, 0)
        guard fd >= 0 else { return false }
        defer { close(fd) }
        var addr = sockaddr_in()
        addr.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        addr.sin_family = sa_family_t(AF_INET)
        addr.sin_port = in_port_t(UInt16(port).bigEndian)
        addr.sin_addr.s_addr = inet_addr("127.0.0.1")
        let res = withUnsafePointer(to: &addr) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                connect(fd, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
            }
        }
        return res == 0
    }
}
