import AppKit
import Foundation
import SwiftUI

struct TargetHost: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var host: String
    var alias: String = ""
    var defaultLocalHost: String = "127.0.0.1"
    var defaultRemoteHost: String = "127.0.0.1"
    var defaultAutoReconnect: Bool = true

    enum CodingKeys: String, CodingKey {
        case id, host, alias, defaultLocalHost, defaultRemoteHost, defaultAutoReconnect
    }

    init(
        id: UUID = UUID(),
        host: String,
        alias: String = "",
        defaultLocalHost: String = "127.0.0.1",
        defaultRemoteHost: String = "127.0.0.1",
        defaultAutoReconnect: Bool = true
    ) {
        self.id = id
        self.host = host.trimmingCharacters(in: .whitespacesAndNewlines)
        self.alias = alias.trimmingCharacters(in: .whitespacesAndNewlines)
        self.defaultLocalHost = defaultLocalHost.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "127.0.0.1" : defaultLocalHost.trimmingCharacters(in: .whitespacesAndNewlines)
        self.defaultRemoteHost = defaultRemoteHost.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "127.0.0.1" : defaultRemoteHost.trimmingCharacters(in: .whitespacesAndNewlines)
        self.defaultAutoReconnect = defaultAutoReconnect
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        host = try c.decode(String.self, forKey: .host).trimmingCharacters(in: .whitespacesAndNewlines)
        alias = try c.decodeIfPresent(String.self, forKey: .alias)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let lh = try c.decodeIfPresent(String.self, forKey: .defaultLocalHost)?.trimmingCharacters(in: .whitespacesAndNewlines)
        defaultLocalHost = (lh?.isEmpty == false) ? lh! : "127.0.0.1"
        let rh = try c.decodeIfPresent(String.self, forKey: .defaultRemoteHost)?.trimmingCharacters(in: .whitespacesAndNewlines)
        defaultRemoteHost = (rh?.isEmpty == false) ? rh! : "127.0.0.1"
        defaultAutoReconnect = try c.decodeIfPresent(Bool.self, forKey: .defaultAutoReconnect) ?? true
    }

    var displayName: String {
        alias.isEmpty ? host : alias
    }
}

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

struct LogEntry: Identifiable, Equatable {
    let id = UUID()
    let text: String
    let isSuccess: Bool
}

enum TunnelStatus: Equatable {
    case stopped
    case connecting
    case connected
    case error(String)

    var label: String {
        switch self {
        case .stopped: return L10n.shared.t("status.stopped")
        case .connecting: return L10n.shared.t("status.connecting")
        case .connected: return L10n.shared.t("status.connected")
        case .error: return L10n.shared.t("status.error")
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
    @Published var hosts: [TargetHost] = []
    @Published var selectedHostID: UUID?
    @Published var tunnels: [TunnelConfig] = []
    @Published var statuses: [UUID: TunnelStatus] = [:]
    @Published var logs: [LogEntry] = []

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
    private let hostsURL: URL
    private let socketURL: URL
    private var controlServer: ControlServer?

    init() {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let dir = appSupport.appendingPathComponent("TunnelManager", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        self.configURL = dir.appendingPathComponent("tunnels.json")
        self.hostsURL = dir.appendingPathComponent("hosts.json")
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

    var selectedHost: TargetHost? {
        if let id = selectedHostID, let found = hosts.first(where: { $0.id == id }) {
            return found
        }
        return hosts.first
    }

    static func defaultTunnelName(localPort: Int, remotePort: Int) -> String {
        if localPort == remotePort {
            return L10n.shared.fmt("port.default_name", localPort)
        }
        return L10n.shared.fmt("port.default_mapped_name", localPort, remotePort)
    }

    func tunnels(for host: TargetHost) -> [TunnelConfig] {
        let key = host.host.trimmingCharacters(in: .whitespacesAndNewlines)
        return tunnels.filter { $0.sshHost.trimmingCharacters(in: .whitespacesAndNewlines) == key }
    }

    func activeCount(for host: TargetHost) -> Int {
        tunnels(for: host).filter {
            if case .connected = (statuses[$0.id] ?? .stopped) { return true }
            return false
        }.count
    }

    func hostStatus(for host: TargetHost) -> TunnelStatus {
        let list = tunnels(for: host)
        var hasConnecting = false
        var firstError: String?
        for t in list {
            switch statuses[t.id] ?? .stopped {
            case .connected:
                return .connected
            case .connecting:
                hasConnecting = true
            case let .error(msg):
                if firstError == nil { firstError = msg }
            case .stopped:
                break
            }
        }
        if hasConnecting { return .connecting }
        if let err = firstError { return .error(err) }
        return .stopped
    }

    func load() {
        var needsSaveTunnels = false
        var needsSaveHosts = false

        if let data = try? Data(contentsOf: configURL),
           let decoded = try? JSONDecoder().decode([TunnelConfig].self, from: data) {
            tunnels = decoded
        } else {
            tunnels = []
            needsSaveTunnels = true
        }

        if let data = try? Data(contentsOf: hostsURL),
           let decoded = try? JSONDecoder().decode([TargetHost].self, from: data) {
            hosts = decoded
        } else {
            hosts = []
            needsSaveHosts = true
        }

        // Sync any sshHost present in tunnels into hosts so every tunnel has a tab
        for t in tunnels {
            let trimmed = t.sshHost.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            if !hosts.contains(where: { $0.host == trimmed }) {
                hosts.append(
                    TargetHost(
                        host: trimmed,
                        defaultLocalHost: t.localHost,
                        defaultRemoteHost: t.remoteHost,
                        defaultAutoReconnect: t.autoReconnect
                    )
                )
                needsSaveHosts = true
            }
        }

        for t in tunnels where statuses[t.id] == nil {
            statuses[t.id] = .stopped
        }

        if selectedHostID == nil || !hosts.contains(where: { $0.id == selectedHostID }) {
            selectedHostID = hosts.first?.id
        }

        if needsSaveTunnels { save() }
        if needsSaveHosts { saveHosts() }
    }

    func save() {
        if let data = try? JSONEncoder().encode(tunnels) {
            try? data.write(to: configURL, options: .atomic)
        }
    }

    func saveHosts() {
        if let data = try? JSONEncoder().encode(hosts) {
            try? data.write(to: hostsURL, options: .atomic)
        }
    }

    @discardableResult
    func ensureHostExists(
        sshHost: String,
        defaultLocalHost: String = "127.0.0.1",
        defaultRemoteHost: String = "127.0.0.1",
        defaultAutoReconnect: Bool = true
    ) -> TargetHost {
        let trimmed = sshHost.trimmingCharacters(in: .whitespacesAndNewlines)
        if let existing = hosts.first(where: { $0.host == trimmed }) {
            return existing
        }
        let created = TargetHost(
            host: trimmed,
            defaultLocalHost: defaultLocalHost,
            defaultRemoteHost: defaultRemoteHost,
            defaultAutoReconnect: defaultAutoReconnect
        )
        hosts.append(created)
        if selectedHostID == nil {
            selectedHostID = created.id
        }
        saveHosts()
        return created
    }

    @discardableResult
    func addOrUpdateHost(_ target: TargetHost) -> TargetHost {
        let normalized = TargetHost(
            id: target.id,
            host: target.host,
            alias: target.alias,
            defaultLocalHost: target.defaultLocalHost,
            defaultRemoteHost: target.defaultRemoteHost,
            defaultAutoReconnect: target.defaultAutoReconnect
        )

        if let idx = hosts.firstIndex(where: { $0.id == normalized.id }) {
            let oldHost = hosts[idx].host
            hosts[idx] = normalized
            if oldHost != normalized.host {
                var tunnelsChanged = false
                for i in tunnels.indices where tunnels[i].sshHost.trimmingCharacters(in: .whitespacesAndNewlines) == oldHost {
                    let id = tunnels[i].id
                    let wasRunning = statuses[id]?.isActive == true
                        || processes[id]?.isRunning == true
                        || pendingStartTasks[id] != nil
                    if wasRunning || reconnectTasks[id] != nil {
                        stop(id: id)
                    }
                    tunnels[i].sshHost = normalized.host
                    tunnelsChanged = true
                    if wasRunning {
                        start(id: id)
                    }
                }
                if tunnelsChanged {
                    save()
                }
            }
            saveHosts()
            selectedHostID = normalized.id
            return normalized
        } else if let existingIdx = hosts.firstIndex(where: { $0.host == normalized.host }) {
            var updated = hosts[existingIdx]
            if !normalized.alias.isEmpty {
                updated.alias = normalized.alias
            }
            updated.defaultLocalHost = normalized.defaultLocalHost
            updated.defaultRemoteHost = normalized.defaultRemoteHost
            updated.defaultAutoReconnect = normalized.defaultAutoReconnect
            hosts[existingIdx] = updated
            saveHosts()
            selectedHostID = updated.id
            return updated
        } else {
            hosts.append(normalized)
            saveHosts()
            selectedHostID = normalized.id
            return normalized
        }
    }

    func deleteHost(id: UUID) {
        guard let idx = hosts.firstIndex(where: { $0.id == id }) else { return }
        let removedHost = hosts.remove(at: idx)
        let matchingIDs = tunnels(for: removedHost).map(\.id)
        for tid in matchingIDs {
            stop(id: tid)
            statuses.removeValue(forKey: tid)
        }
        if !matchingIDs.isEmpty {
            let idSet = Set(matchingIDs)
            tunnels.removeAll { idSet.contains($0.id) }
            save()
        }
        if selectedHostID == id {
            if idx < hosts.count {
                selectedHostID = hosts[idx].id
            } else {
                selectedHostID = hosts.last?.id
            }
        }
        saveHosts()
    }

    func addOrUpdate(_ config: TunnelConfig) {
        var normalized = config
        normalized.sshHost = config.sshHost.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedName = config.name.trimmingCharacters(in: .whitespacesAndNewlines)
        normalized.name = trimmedName.isEmpty
            ? Self.defaultTunnelName(localPort: config.localPort, remotePort: config.remotePort)
            : trimmedName

        let targetHost = ensureHostExists(
            sshHost: normalized.sshHost,
            defaultLocalHost: normalized.localHost,
            defaultRemoteHost: normalized.remoteHost,
            defaultAutoReconnect: normalized.autoReconnect
        )

        if let idx = tunnels.firstIndex(where: { $0.id == normalized.id }) {
            let wasRunning = statuses[normalized.id]?.isActive == true
                || processes[normalized.id]?.isRunning == true
                || pendingStartTasks[normalized.id] != nil
            if wasRunning || reconnectTasks[normalized.id] != nil {
                stop(id: normalized.id)
            }
            tunnels[idx] = normalized
            if wasRunning {
                start(id: normalized.id)
            }
        } else {
            tunnels.append(normalized)
            statuses[normalized.id] = .stopped
        }
        selectedHostID = targetHost.id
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

    func startAll(for host: TargetHost) {
        for t in tunnels(for: host) where statuses[t.id]?.isActive != true {
            start(id: t.id)
        }
    }

    func stopAll(for host: TargetHost) {
        for t in tunnels(for: host) {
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
        appendLog("[\(config.name)] \(L10n.shared.fmt("log.starting", config.localHost, config.localPort, config.sshHost, config.remoteHost, config.remotePort))")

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
                    self.appendLog("[\(config.name)] \(L10n.shared.t("log.stopped"))")
                    return
                }

                let code = finishedProc.terminationStatus
                let reason = stderrBuffer.trimmingCharacters(in: .whitespacesAndNewlines)
                let msg = reason.isEmpty ? L10n.shared.fmt("log.ssh_exited", code) : reason.components(separatedBy: .newlines).last ?? reason

                let lower = reason.lowercased()
                let isPortConflict = lower.contains("address already in use")
                    || lower.contains("cannot assign requested address")
                    || lower.contains("could not request local forwarding")

                if isPortConflict {
                    let conflictMsg = L10n.shared.fmt("log.port_conflict", config.localPort)
                    self.statuses[id] = .error(conflictMsg)
                    self.appendLog("[\(config.name)] \(conflictMsg)")
                    return
                }

                self.statuses[id] = .error(msg)
                self.appendLog("[\(config.name)] \(L10n.shared.fmt("log.disconnected", msg))")

                if let latest = self.tunnels.first(where: { $0.id == id }), latest.autoReconnect {
                    let attempt = self.retryAttempts[id] ?? 0
                    let delay = min(30, 3 * (1 << min(attempt, 4)))
                    self.retryAttempts[id] = attempt + 1
                    self.appendLog("[\(latest.name)] \(L10n.shared.fmt("log.reconnecting", delay, attempt + 1))")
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
                            self.appendLog("[\(config.name)] \(L10n.shared.fmt("log.ready", config.localHost, config.localPort))", isSuccess: true)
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
            appendLog("[\(config.name)] \(L10n.shared.fmt("log.launch_failed", error.localizedDescription))")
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
            appendLog("[\(config.name)] \(L10n.shared.t("log.stopped"))")
        }
    }

    func shutdown() {
        stopAll()
        controlServer?.stop()
    }

    func openInBrowser(config: TunnelConfig) {
        if let url = URL(string: browserURLString(for: config)) {
            NSWorkspace.shared.open(url)
        }
    }

    func browserURLString(for config: TunnelConfig) -> String {
        let host = config.localHost.isEmpty ? "127.0.0.1" : config.localHost
        return "http://\(host):\(config.localPort)"
    }

    func sshCommand(for config: TunnelConfig) -> String {
        "ssh -N -L \(config.localHost):\(config.localPort):\(config.remoteHost):\(config.remotePort) \(config.sshHost)"
    }

    func copyToClipboard(_ text: String) {
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(text, forType: .string)
    }

    @discardableResult
    func addAndOptionallyStart(_ config: TunnelConfig, startImmediately: Bool) -> TunnelConfig {
        addOrUpdate(config)
        if startImmediately {
            start(id: config.id)
        }
        return config
    }

    func handleControlRequest(_ req: [String: Any]) -> [String: Any] {
        let cmd = (req["cmd"] as? String ?? "").lowercased()
        switch cmd {
        case "status":
            let rows = tunnels.map { serializeTunnel($0) }
            let hostRows = hosts.map { h -> [String: Any] in
                [
                    "id": h.id.uuidString,
                    "host": h.host,
                    "alias": h.alias,
                    "defaultLocalHost": h.defaultLocalHost,
                    "defaultRemoteHost": h.defaultRemoteHost,
                    "defaultAutoReconnect": h.defaultAutoReconnect,
                    "tunnel_count": tunnels(for: h).count,
                    "active_count": activeCount(for: h),
                ]
            }
            return ["ok": true, "active_count": activeCount, "hosts": hostRows, "tunnels": rows]

        case "add":
            let sshHost = (req["sshHost"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let port = req["port"] as? Int
            let localPortOpt = (req["localPort"] as? Int) ?? port
            let remotePortOpt = (req["remotePort"] as? Int) ?? localPortOpt
            guard !sshHost.isEmpty,
                  let localPort = localPortOpt, (1...65535).contains(localPort),
                  let remotePort = remotePortOpt, (1...65535).contains(remotePort) else {
                return ["ok": false, "error": "Missing or invalid sshHost, port/localPort, or remotePort"]
            }
            let rawName = (req["name"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let name = rawName.isEmpty ? Self.defaultTunnelName(localPort: localPort, remotePort: remotePort) : rawName
            let existingHost = hosts.first(where: { $0.host == sshHost })
            let localHost = ((req["localHost"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)).flatMap { $0.isEmpty ? nil : $0 } ?? existingHost?.defaultLocalHost ?? "127.0.0.1"
            let remoteHost = ((req["remoteHost"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)).flatMap { $0.isEmpty ? nil : $0 } ?? existingHost?.defaultRemoteHost ?? "127.0.0.1"
            let autoReconnect = req["autoReconnect"] as? Bool ?? existingHost?.defaultAutoReconnect ?? true
            let existing = tunnels.first(where: {
                $0.sshHost.trimmingCharacters(in: .whitespacesAndNewlines) == sshHost
                    && $0.name.caseInsensitiveCompare(name) == .orderedSame
            }) ?? tunnels.first(where: { $0.name.caseInsensitiveCompare(name) == .orderedSame })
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

    private func appendLog(_ line: String, isSuccess: Bool = false) {
        let formatted = "\(Self.logDateFormatter.string(from: Date()))  \(line)"
        logs.append(LogEntry(text: formatted, isSuccess: isSuccess))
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
