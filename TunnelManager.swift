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

    var stateKey: String {
        switch self {
        case .stopped: return "stopped"
        case .connecting: return "connecting"
        case .connected: return "connected"
        case .error: return "error"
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

    var isCLIInstalled: Bool {
        let linkURL = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".local/bin/vittunnel")
        guard let dest = try? FileManager.default.destinationOfSymbolicLink(atPath: linkURL.path) else {
            return false
        }
        return dest == bundledCLIURL.path
    }

    private var bundledCLIURL: URL {
        Bundle.main.bundleURL.appendingPathComponent("Contents/Resources/bin/vittunnel")
    }

    func installCLI() -> (ok: Bool, message: String) {
        let fm = FileManager.default
        let cliBinary = bundledCLIURL
        guard fm.fileExists(atPath: cliBinary.path) else {
            return (false, "Bundled CLI not found at \(cliBinary.path)")
        }
        let binDir = fm.homeDirectoryForCurrentUser.appendingPathComponent(".local/bin", isDirectory: true)
        let linkURL = binDir.appendingPathComponent("vittunnel")
        do {
            try fm.createDirectory(at: binDir, withIntermediateDirectories: true)
            if fm.fileExists(atPath: linkURL.path) || (try? fm.attributesOfItem(atPath: linkURL.path)) != nil {
                try fm.removeItem(at: linkURL)
            }
            try fm.createSymbolicLink(atPath: linkURL.path, withDestinationPath: cliBinary.path)
            return (true, "~/.local/bin/vittunnel")
        } catch {
            return (false, error.localizedDescription)
        }
    }

    func handleControlRequest(_ req: [String: Any]) async -> [String: Any] {
        let cmd = (req["cmd"] as? String ?? "").lowercased()
        switch cmd {
        case "status":
            let hostFilterRaw = (req["host"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let filteredHosts: [TargetHost]
            let filteredTunnels: [TunnelConfig]
            if hostFilterRaw.isEmpty {
                filteredHosts = hosts
                filteredTunnels = tunnels
            } else if let matchedHost = findHost(hostFilterRaw) {
                filteredHosts = [matchedHost]
                filteredTunnels = tunnels(for: matchedHost)
            } else {
                filteredHosts = []
                filteredTunnels = tunnels.filter { $0.sshHost.caseInsensitiveCompare(hostFilterRaw) == .orderedSame }
            }
            let rows = filteredTunnels.map { serializeTunnel($0) }
            let hostRows = filteredHosts.map { serializeHost($0) }
            let active = filteredTunnels.filter { (statuses[$0.id] ?? .stopped) == .connected }.count
            return ["ok": true, "active_count": active, "hosts": hostRows, "tunnels": rows]

        case "up", "add":
            let isUp = (cmd == "up")
            let rawHostInput = ((req["sshHost"] as? String) ?? (req["host"] as? String) ?? "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            guard !rawHostInput.isEmpty else {
                return ["ok": false, "error": "Missing sshHost / host"]
            }

            let resolvedTargetHost = findHost(rawHostInput)
            let sshHost = resolvedTargetHost?.host ?? rawHostInput

            guard let (localPort, remotePort) = parsePorts(from: req) else {
                return ["ok": false, "error": "Missing or invalid port / localPort / remotePort (1-65535)"]
            }

            let rawName = (req["name"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let name = rawName.isEmpty ? Self.defaultTunnelName(localPort: localPort, remotePort: remotePort) : rawName
            let localHost = ((req["localHost"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines))
                .flatMap { $0.isEmpty ? nil : $0 } ?? resolvedTargetHost?.defaultLocalHost ?? "127.0.0.1"
            let remoteHost = ((req["remoteHost"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines))
                .flatMap { $0.isEmpty ? nil : $0 } ?? resolvedTargetHost?.defaultRemoteHost ?? "127.0.0.1"
            let autoReconnect = req["autoReconnect"] as? Bool ?? resolvedTargetHost?.defaultAutoReconnect ?? true

            // Deduplicate strictly within the same sshHost to prevent cross-host overwrites
            let existing = tunnels.first(where: {
                $0.sshHost.trimmingCharacters(in: .whitespacesAndNewlines) == sshHost
                    && $0.localPort == localPort
                    && $0.remotePort == remotePort
            }) ?? (rawName.isEmpty ? nil : tunnels.first(where: {
                $0.sshHost.trimmingCharacters(in: .whitespacesAndNewlines) == sshHost
                    && $0.name.caseInsensitiveCompare(name) == .orderedSame
            }))

            let finalName = rawName.isEmpty ? (existing?.name ?? name) : name
            let cfg = TunnelConfig(
                id: existing?.id ?? UUID(),
                name: finalName,
                sshHost: sshHost,
                localHost: localHost,
                localPort: localPort,
                remoteHost: remoteHost,
                remotePort: remotePort,
                autoReconnect: autoReconnect
            )
            addOrUpdate(cfg)

            let shouldStart = (req["start"] as? Bool) ?? isUp
            let shouldWait = (req["wait"] as? Bool) ?? isUp
            let shouldOpen = (req["open"] as? Bool) ?? false
            let timeout = parseTimeout(from: req)

            if shouldStart {
                start(id: cfg.id)
                if shouldWait {
                    let (connected, errMsg) = await waitForTunnel(id: cfg.id, timeoutSeconds: timeout)
                    let latest = tunnels.first(where: { $0.id == cfg.id }) ?? cfg
                    if connected && shouldOpen {
                        openInBrowser(config: latest)
                    }
                    var resp: [String: Any] = ["ok": connected, "tunnel": serializeTunnel(latest)]
                    if let errMsg { resp["error"] = errMsg }
                    return resp
                } else if shouldOpen {
                    openInBrowser(config: cfg)
                }
            }
            return ["ok": true, "tunnel": serializeTunnel(cfg)]

        case "start":
            let target = (req["target"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let hostInput = (req["host"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let portInput = parseSinglePort(req["port"])
            let shouldWait = (req["wait"] as? Bool) ?? false
            let shouldOpen = (req["open"] as? Bool) ?? false
            let timeout = parseTimeout(from: req)

            if target.lowercased() == "all" && hostInput.isEmpty {
                startAll()
                if shouldWait {
                    for t in tunnels {
                        _ = await waitForTunnel(id: t.id, timeoutSeconds: timeout)
                    }
                }
                return ["ok": true, "tunnels": tunnels.map { serializeTunnel($0) }]
            }

            if !hostInput.isEmpty && (target.isEmpty || target.lowercased() == "all") && portInput == nil {
                guard let matchedHost = findHost(hostInput) else {
                    return ["ok": false, "error": "Host not found: \(hostInput)"]
                }
                startAll(for: matchedHost)
                let list = tunnels(for: matchedHost)
                if shouldWait {
                    for t in list {
                        _ = await waitForTunnel(id: t.id, timeoutSeconds: timeout)
                    }
                }
                return ["ok": true, "host": serializeHost(matchedHost), "tunnels": list.map { serializeTunnel($0) }]
            }

            guard let t = findTunnel(target: target, hostInput: hostInput, port: portInput) else {
                return ["ok": false, "error": "Tunnel not found"]
            }
            start(id: t.id)
            if shouldWait {
                let (connected, errMsg) = await waitForTunnel(id: t.id, timeoutSeconds: timeout)
                if connected && shouldOpen {
                    openInBrowser(config: t)
                }
                var resp: [String: Any] = ["ok": connected, "tunnel": serializeTunnel(t)]
                if let errMsg { resp["error"] = errMsg }
                return resp
            }
            if shouldOpen {
                openInBrowser(config: t)
            }
            return ["ok": true, "tunnel": serializeTunnel(t)]

        case "stop":
            let target = (req["target"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let hostInput = (req["host"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let portInput = parseSinglePort(req["port"])

            if target.lowercased() == "all" && hostInput.isEmpty {
                stopAll()
                return ["ok": true, "tunnels": tunnels.map { serializeTunnel($0) }]
            }
            if !hostInput.isEmpty && (target.isEmpty || target.lowercased() == "all") && portInput == nil {
                guard let matchedHost = findHost(hostInput) else {
                    return ["ok": false, "error": "Host not found: \(hostInput)"]
                }
                stopAll(for: matchedHost)
                return ["ok": true, "host": serializeHost(matchedHost), "tunnels": tunnels(for: matchedHost).map { serializeTunnel($0) }]
            }
            guard let t = findTunnel(target: target, hostInput: hostInput, port: portInput) else {
                return ["ok": false, "error": "Tunnel not found"]
            }
            stop(id: t.id)
            return ["ok": true, "tunnel": serializeTunnel(t)]

        case "remove":
            let target = (req["target"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let hostInput = (req["host"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let portInput = parseSinglePort(req["port"])
            guard let t = findTunnel(target: target, hostInput: hostInput, port: portInput) else {
                return ["ok": false, "error": "Tunnel not found"]
            }
            delete(id: t.id)
            return ["ok": true, "removed": t.name, "id": t.id.uuidString]

        case "open":
            let target = (req["target"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let hostInput = (req["host"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let portInput = parseSinglePort(req["port"])
            guard let t = findTunnel(target: target, hostInput: hostInput, port: portInput) else {
                return ["ok": false, "error": "Tunnel not found"]
            }
            openInBrowser(config: t)
            return ["ok": true, "url": browserURLString(for: t), "tunnel": serializeTunnel(t)]

        case "logs":
            if req["clear"] as? Bool == true {
                logs.removeAll()
                return ["ok": true, "logs": []]
            }
            let tail = max(1, min(200, (req["tail"] as? Int) ?? 50))
            let slice = logs.suffix(tail).map(\.text)
            return ["ok": true, "count": slice.count, "logs": slice]

        case "host_list":
            return ["ok": true, "hosts": hosts.map { serializeHost($0) }]

        case "host_add":
            let sshHost = (req["host"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !sshHost.isEmpty else {
                return ["ok": false, "error": "Missing host"]
            }
            let alias = (req["alias"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let localHost = ((req["defaultLocalHost"] as? String) ?? (req["localHost"] as? String) ?? "127.0.0.1")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            let remoteHost = ((req["defaultRemoteHost"] as? String) ?? (req["remoteHost"] as? String) ?? "127.0.0.1")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            let autoReconnect = (req["defaultAutoReconnect"] as? Bool) ?? (req["autoReconnect"] as? Bool) ?? true
            let saved = addOrUpdateHost(TargetHost(
                host: sshHost,
                alias: alias,
                defaultLocalHost: localHost.isEmpty ? "127.0.0.1" : localHost,
                defaultRemoteHost: remoteHost.isEmpty ? "127.0.0.1" : remoteHost,
                defaultAutoReconnect: autoReconnect
            ))
            return ["ok": true, "host": serializeHost(saved)]

        case "host_remove":
            let target = (req["target"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard let matched = findHost(target) else {
                return ["ok": false, "error": "Host not found: \(target)"]
            }
            let removedCount = tunnels(for: matched).count
            deleteHost(id: matched.id)
            return ["ok": true, "removed": matched.host, "removed_tunnels": removedCount]

        default:
            return ["ok": false, "error": "Unknown cmd: \(cmd)"]
        }
    }

    private func waitForTunnel(id: UUID, timeoutSeconds: Double) async -> (Bool, String?) {
        let deadline = Date().addingTimeInterval(timeoutSeconds)
        while Date() < deadline {
            let st = statuses[id] ?? .stopped
            switch st {
            case .connected:
                return (true, nil)
            case let .error(msg):
                return (false, msg)
            case .stopped:
                return (false, "Tunnel stopped")
            case .connecting:
                try? await Task.sleep(nanoseconds: 100_000_000)
            }
        }
        let finalStatus = statuses[id] ?? .stopped
        if case .connected = finalStatus { return (true, nil) }
        if case let .error(msg) = finalStatus { return (false, msg) }
        return (false, "Timed out waiting for tunnel to connect (\(Int(timeoutSeconds))s)")
    }

    private func parseTimeout(from req: [String: Any]) -> Double {
        let raw: Double
        if let d = req["timeout"] as? Double {
            raw = d
        } else if let i = req["timeout"] as? Int {
            raw = Double(i)
        } else {
            raw = 10.0
        }
        return max(1.0, min(30.0, raw))
    }

    private func parseSinglePort(_ value: Any?) -> Int? {
        if let i = value as? Int, (1...65535).contains(i) { return i }
        if let s = value as? String, let i = Int(s.trimmingCharacters(in: .whitespacesAndNewlines)), (1...65535).contains(i) {
            return i
        }
        return nil
    }

    private func parsePorts(from req: [String: Any]) -> (Int, Int)? {
        if let portSpec = req["port"] as? String {
            let trimmed = portSpec.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.contains(":") {
                let parts = trimmed.split(separator: ":", maxSplits: 1).map {
                    String($0).trimmingCharacters(in: .whitespacesAndNewlines)
                }
                if parts.count == 2,
                   let lp = Int(parts[0]), (1...65535).contains(lp),
                   let rp = Int(parts[1]), (1...65535).contains(rp) {
                    return (lp, rp)
                }
                return nil
            } else if let p = Int(trimmed), (1...65535).contains(p) {
                return (p, p)
            }
        }
        let portInt = parseSinglePort(req["port"])
        let lp = parseSinglePort(req["localPort"]) ?? portInt
        let rp = parseSinglePort(req["remotePort"]) ?? lp
        guard let local = lp, let remote = rp else { return nil }
        return (local, remote)
    }

    private func findHost(_ input: String) -> TargetHost? {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        if let uuid = UUID(uuidString: trimmed), let byID = hosts.first(where: { $0.id == uuid }) {
            return byID
        }
        if let exactHost = hosts.first(where: { $0.host.caseInsensitiveCompare(trimmed) == .orderedSame }) {
            return exactHost
        }
        return hosts.first(where: { !$0.alias.isEmpty && $0.alias.caseInsensitiveCompare(trimmed) == .orderedSame })
    }

    private func findTunnel(target: String, hostInput: String, port: Int?) -> TunnelConfig? {
        let trimmedTarget = target.trimmingCharacters(in: .whitespacesAndNewlines)
        if let uuid = UUID(uuidString: trimmedTarget) {
            return tunnels.first { $0.id == uuid }
        }

        let resolvedHost = findHost(hostInput)?.host ?? hostInput.trimmingCharacters(in: .whitespacesAndNewlines)
        let pool: [TunnelConfig]
        if resolvedHost.isEmpty {
            pool = tunnels
        } else {
            pool = tunnels.filter { $0.sshHost.caseInsensitiveCompare(resolvedHost) == .orderedSame }
        }

        if let p = port {
            if let byLocal = pool.first(where: { $0.localPort == p }) { return byLocal }
            if let byRemote = pool.first(where: { $0.remotePort == p }) { return byRemote }
        }

        if !trimmedTarget.isEmpty {
            if let byName = pool.first(where: { $0.name.caseInsensitiveCompare(trimmedTarget) == .orderedSame }) {
                return byName
            }
            if let targetPort = Int(trimmedTarget), (1...65535).contains(targetPort) {
                if let byLocal = pool.first(where: { $0.localPort == targetPort }) { return byLocal }
                if let byRemote = pool.first(where: { $0.remotePort == targetPort }) { return byRemote }
            }
        }
        return nil
    }

    private func serializeHost(_ h: TargetHost) -> [String: Any] {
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

    private func serializeTunnel(_ t: TunnelConfig) -> [String: Any] {
        let st = statuses[t.id] ?? .stopped
        var errStr: Any = NSNull()
        if case let .error(msg) = st { errStr = msg }
        let matchedHost = hosts.first(where: { $0.host == t.sshHost.trimmingCharacters(in: .whitespacesAndNewlines) })
        return [
            "id": t.id.uuidString,
            "name": t.name,
            "sshHost": t.sshHost,
            "hostAlias": matchedHost?.alias ?? "",
            "localHost": t.localHost,
            "localPort": t.localPort,
            "remoteHost": t.remoteHost,
            "remotePort": t.remotePort,
            "url": browserURLString(for: t),
            "sshCommand": sshCommand(for: t),
            "autoReconnect": t.autoReconnect,
            "state": st.stateKey,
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
