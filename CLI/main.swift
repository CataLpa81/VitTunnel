import Foundation

private let cliVersion = "1.0.0"

private var socketPath: String {
    let home = FileManager.default.homeDirectoryForCurrentUser
    return home
        .appendingPathComponent("Library/Application Support/TunnelManager/control.sock")
        .path
}

private let helpText = """
VitTunnel CLI v\(cliVersion) — manage macOS SSH tunnels (JSON output for AI agents & scripts)

USAGE:
  vittunnel up <host> <port|local:remote> [options]     Add/update, start, and wait until connected
  vittunnel status [--host <host>]                      Show all hosts and tunnels with live state
  vittunnel add <host> <port|local:remote> [options]    Add or update a tunnel (stopped by default)
  vittunnel start [<host>] <target|port|all> [options]  Start a tunnel, all on a host, or 'all'
  vittunnel stop [<host>] <target|port|all>             Stop a tunnel, all on a host, or 'all'
  vittunnel remove [<host>] <target|port>               Remove a tunnel (alias: rm)
  vittunnel open [<host>] <target|port>                 Open a tunnel URL in the default browser
  vittunnel logs [--tail N] [--clear]                   Read or clear recent tunnel logs
  vittunnel host list                                   List configured target hosts
  vittunnel host add <ssh-host> [--alias NAME]          Add or update a target host
  vittunnel host remove <host-or-alias>                 Remove a host and all its tunnels

COMMON OPTIONS:
  --host <host|alias>      Target SSH host or configured host alias
  --name <label>           Optional tunnel display name (auto-named from port if omitted)
  --port <N|L:R>           Same port (8080) or local:remote mapping (18080:3000)
  --local-port <N>         Explicit local port
  --remote-port <N>        Explicit remote port
  --local-host <addr>      Local bind address (default: host's default or 127.0.0.1)
  --remote-host <addr>     Remote target host (default: 127.0.0.1)
  --start                  Start tunnel immediately (for 'add')
  --wait / --no-wait       Wait until connected or error ('up' waits by default)
  --timeout <sec>          Wait timeout in seconds (1-30, default: 10)
  --open                   Open URL in browser once connected
  --no-auto-reconnect      Disable auto-reconnect on disconnect

EXAMPLES:
  vittunnel up gpu-dev 8080 --name "AI Dashboard"
  vittunnel up gpu-dev 18080:3000 --open
  vittunnel status --host gpu-dev
  vittunnel stop gpu-dev 8080
  vittunnel stop --host gpu-dev
  vittunnel logs --tail 20
"""

private func printJSON(_ obj: [String: Any], toStderr: Bool = false) {
    let opts: JSONSerialization.WritingOptions = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
    if let data = try? JSONSerialization.data(withJSONObject: obj, options: opts),
       var text = String(data: data, encoding: .utf8) {
        text.append("\n")
        let handle = toStderr ? FileHandle.standardError : FileHandle.standardOutput
        handle.write(Data(text.utf8))
    }
}

private func fail(_ message: String) -> Never {
    printJSON(["ok": false, "error": message], toStderr: true)
    exit(1)
}

private func resolveEnclosingAppPath() -> String? {
    var pathURL: URL?
    if let execURL = Bundle.main.executableURL {
        pathURL = execURL.resolvingSymlinksInPath()
    } else {
        pathURL = URL(fileURLWithPath: CommandLine.arguments[0]).resolvingSymlinksInPath()
    }
    if var cur = pathURL {
        for _ in 0..<6 {
            if cur.pathExtension == "app" {
                return cur.path
            }
            cur = cur.deletingLastPathComponent()
        }
    }
    let defaultApp = "/Applications/VitTunnel.app"
    if FileManager.default.fileExists(atPath: defaultApp) {
        return defaultApp
    }
    return nil
}

private func launchAppBackground() {
    let proc = Process()
    proc.executableURL = URL(fileURLWithPath: "/usr/bin/open")
    if let appPath = resolveEnclosingAppPath() {
        proc.arguments = ["-g", appPath]
    } else {
        proc.arguments = ["-g", "-a", "VitTunnel"]
    }
    proc.standardOutput = FileHandle.nullDevice
    proc.standardError = FileHandle.nullDevice
    try? proc.run()
    proc.waitUntilExit()
}

private func sendRequestOnce(_ payload: [String: Any], path: String) -> Result<[String: Any], Error> {
    guard let jsonData = try? JSONSerialization.data(withJSONObject: payload, options: []),
          var line = String(data: jsonData, encoding: .utf8) else {
        return .failure(NSError(domain: "VitTunnelCLI", code: 1, userInfo: [NSLocalizedDescriptionKey: "Failed to encode JSON request"]))
    }
    line.append("\n")

    let fd = socket(AF_UNIX, SOCK_STREAM, 0)
    guard fd >= 0 else {
        return .failure(NSError(domain: NSPOSIXErrorDomain, code: Int(errno), userInfo: [NSLocalizedDescriptionKey: "Failed to create socket"]))
    }
    defer { close(fd) }

    var recvTV = timeval(tv_sec: 35, tv_usec: 0)
    _ = withUnsafePointer(to: &recvTV) {
        setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, $0, socklen_t(MemoryLayout<timeval>.size))
    }
    var sendTV = timeval(tv_sec: 5, tv_usec: 0)
    _ = withUnsafePointer(to: &sendTV) {
        setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, $0, socklen_t(MemoryLayout<timeval>.size))
    }

    var addr = sockaddr_un()
    addr.sun_family = sa_family_t(AF_UNIX)
    let maxLen = MemoryLayout.size(ofValue: addr.sun_path)
    guard path.utf8.count < maxLen else {
        return .failure(NSError(domain: "VitTunnelCLI", code: 2, userInfo: [NSLocalizedDescriptionKey: "Socket path too long"]))
    }
    _ = path.withCString { cstr in
        withUnsafeMutablePointer(to: &addr.sun_path) { ptr in
            ptr.withMemoryRebound(to: CChar.self, capacity: maxLen) { dest in
                strncpy(dest, cstr, maxLen - 1)
            }
        }
    }

    let connectRes = withUnsafePointer(to: &addr) {
        $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
            connect(fd, $0, socklen_t(MemoryLayout<sockaddr_un>.size))
        }
    }
    guard connectRes == 0 else {
        let code = Int(errno)
        let msg = String(cString: strerror(errno))
        return .failure(NSError(domain: NSPOSIXErrorDomain, code: code, userInfo: [NSLocalizedDescriptionKey: msg]))
    }

    let writeOK = line.withCString { ptr -> Bool in
        let total = strlen(ptr)
        var written = 0
        while written < total {
            let n = write(fd, ptr.advanced(by: written), total - written)
            if n <= 0 { return false }
            written += n
        }
        return true
    }
    guard writeOK else {
        return .failure(NSError(domain: "VitTunnelCLI", code: 3, userInfo: [NSLocalizedDescriptionKey: "Failed to write request to VitTunnel"]))
    }

    var buffer = Data()
    var chunk = [UInt8](repeating: 0, count: 65536)
    while true {
        let n = read(fd, &chunk, chunk.count)
        if n <= 0 { break }
        buffer.append(contentsOf: chunk[0..<n])
        if buffer.contains(0x0A) { break }
    }

    guard let raw = String(data: buffer, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines),
          !raw.isEmpty,
          let respData = raw.data(using: .utf8),
          let resp = try? JSONSerialization.jsonObject(with: respData) as? [String: Any] else {
        return .failure(NSError(domain: "VitTunnelCLI", code: 4, userInfo: [NSLocalizedDescriptionKey: "Empty or invalid JSON response from VitTunnel"]))
    }
    return .success(resp)
}

private func sendCommand(_ payload: [String: Any]) -> [String: Any] {
    let path = socketPath
    var launched = false
    var lastError = "Failed to connect to VitTunnel"

    for attempt in 0..<25 {
        if !FileManager.default.fileExists(atPath: path) {
            if !launched {
                launchAppBackground()
                launched = true
            }
            usleep(200_000)
            continue
        }
        switch sendRequestOnce(payload, path: path) {
        case let .success(resp):
            return resp
        case let .failure(err):
            let nsErr = err as NSError
            lastError = nsErr.localizedDescription
            if nsErr.domain == NSPOSIXErrorDomain && (nsErr.code == Int(ECONNREFUSED) || nsErr.code == Int(ENOENT)) {
                if !launched {
                    launchAppBackground()
                    launched = true
                }
                if attempt < 24 {
                    usleep(200_000)
                    continue
                }
            }
            fail("Failed to communicate with VitTunnel: \(lastError)")
        }
    }
    fail("VitTunnel is not running or socket unavailable at \(path): \(lastError)")
}

private struct ParsedArgs {
    var positionals: [String] = []
    var options: [String: String] = [:]
    var flags: Set<String> = []
}

private func parseArgs(_ args: [String], valueOptions: Set<String>, boolFlags: Set<String>) -> ParsedArgs {
    var result = ParsedArgs()
    var i = 0
    while i < args.count {
        let a = args[i]
        if a == "--" {
            result.positionals.append(contentsOf: args[(i + 1)...])
            break
        }
        if a.hasPrefix("--") {
            if let eqIdx = a.firstIndex(of: "=") {
                let key = String(a[..<eqIdx])
                let val = String(a[a.index(after: eqIdx)...])
                guard valueOptions.contains(key) else {
                    fail("Unknown option: \(key)")
                }
                result.options[key] = val
            } else if boolFlags.contains(a) {
                result.flags.insert(a)
            } else if valueOptions.contains(a) {
                guard i + 1 < args.count else {
                    fail("Missing value for option: \(a)")
                }
                result.options[a] = args[i + 1]
                i += 1
            } else {
                fail("Unknown option: \(a)")
            }
        } else if a == "-h" {
            result.flags.insert("--help")
        } else if a == "-v" {
            result.flags.insert("--version")
        } else {
            result.positionals.append(a)
        }
        i += 1
    }
    return result
}

private func attachTargetAndHost(
    payload: inout [String: Any],
    parsed: ParsedArgs,
    allowHostOnly: Bool
) {
    let optHost = parsed.options["--host"]
    let optPort = parsed.options["--port"]

    if let h = optHost { payload["host"] = h }
    if let p = optPort { payload["port"] = p }

    switch parsed.positionals.count {
    case 0:
        if !allowHostOnly && optPort == nil {
            fail("Missing target (tunnel name, port, UUID, or '<host> <port>')")
        }
        if allowHostOnly && optHost == nil && optPort == nil {
            fail("Missing target or --host")
        }
    case 1:
        payload["target"] = parsed.positionals[0]
    case 2:
        if optHost == nil {
            payload["host"] = parsed.positionals[0]
            payload["target"] = parsed.positionals[1]
        } else {
            fail("Too many positional arguments")
        }
    default:
        fail("Too many positional arguments")
    }
}

private func runCLI() {
    let rawArgs = Array(CommandLine.arguments.dropFirst())
    if rawArgs.isEmpty || rawArgs.first == "--help" || rawArgs.first == "-h" || rawArgs.first == "help" {
        print(helpText)
        exit(0)
    }
    if rawArgs.first == "--version" || rawArgs.first == "-v" || rawArgs.first == "version" {
        printJSON(["ok": true, "version": cliVersion, "socket": socketPath])
        exit(0)
    }

    let cmd = rawArgs[0].lowercased()
    let rest = Array(rawArgs.dropFirst())

    if rest.contains("--help") || rest.contains("-h") {
        print(helpText)
        exit(0)
    }

    var payload: [String: Any]

    switch cmd {
    case "status", "ls", "list":
        let parsed = parseArgs(rest, valueOptions: ["--host"], boolFlags: [])
        payload = ["cmd": "status"]
        if let h = parsed.options["--host"] ?? parsed.positionals.first {
            payload["host"] = h
        }

    case "up", "add":
        let isUp = (cmd == "up")
        let parsed = parseArgs(
            rest,
            valueOptions: ["--host", "--ssh-host", "--name", "--port", "--local-port", "--remote-port", "--local-host", "--remote-host", "--timeout"],
            boolFlags: ["--start", "--wait", "--no-wait", "--open", "--no-auto-reconnect"]
        )
        payload = ["cmd": cmd]

        let host = parsed.options["--host"]
            ?? parsed.options["--ssh-host"]
            ?? (parsed.positionals.count >= 1 ? parsed.positionals[0] : nil)
        guard let host, !host.isEmpty else {
            fail("Missing host. Usage: vittunnel \(cmd) <host> <port|local:remote> [--name NAME]")
        }
        payload["sshHost"] = host

        if let portSpec = parsed.options["--port"] ?? (parsed.positionals.count >= 2 ? parsed.positionals[1] : nil) {
            payload["port"] = portSpec
        }
        if let lpStr = parsed.options["--local-port"] {
            guard let lp = Int(lpStr) else { fail("Invalid --local-port: \(lpStr)") }
            payload["localPort"] = lp
        }
        if let rpStr = parsed.options["--remote-port"] {
            guard let rp = Int(rpStr) else { fail("Invalid --remote-port: \(rpStr)") }
            payload["remotePort"] = rp
        }
        if payload["port"] == nil && payload["localPort"] == nil {
            fail("Missing port. Usage: vittunnel \(cmd) <host> <port|local:remote>")
        }

        if let name = parsed.options["--name"] { payload["name"] = name }
        if let lh = parsed.options["--local-host"] { payload["localHost"] = lh }
        if let rh = parsed.options["--remote-host"] { payload["remoteHost"] = rh }
        if parsed.flags.contains("--no-auto-reconnect") { payload["autoReconnect"] = false }

        let shouldStart = isUp || parsed.flags.contains("--start")
        payload["start"] = shouldStart

        if parsed.flags.contains("--no-wait") {
            payload["wait"] = false
        } else if parsed.flags.contains("--wait") {
            payload["wait"] = true
        } else {
            payload["wait"] = isUp
        }

        if parsed.flags.contains("--open") {
            payload["open"] = true
        }
        if let tStr = parsed.options["--timeout"] {
            guard let t = Double(tStr) else { fail("Invalid --timeout: \(tStr)") }
            payload["timeout"] = t
        }

    case "start":
        let parsed = parseArgs(
            rest,
            valueOptions: ["--host", "--port", "--timeout"],
            boolFlags: ["--wait", "--no-wait", "--open"]
        )
        payload = ["cmd": "start"]
        attachTargetAndHost(payload: &payload, parsed: parsed, allowHostOnly: true)
        if parsed.flags.contains("--wait") { payload["wait"] = true }
        if parsed.flags.contains("--no-wait") { payload["wait"] = false }
        if parsed.flags.contains("--open") { payload["open"] = true }
        if let tStr = parsed.options["--timeout"] {
            guard let t = Double(tStr) else { fail("Invalid --timeout: \(tStr)") }
            payload["timeout"] = t
        }

    case "stop":
        let parsed = parseArgs(rest, valueOptions: ["--host", "--port"], boolFlags: [])
        payload = ["cmd": "stop"]
        attachTargetAndHost(payload: &payload, parsed: parsed, allowHostOnly: true)

    case "remove", "rm", "delete":
        let parsed = parseArgs(rest, valueOptions: ["--host", "--port"], boolFlags: [])
        payload = ["cmd": "remove"]
        attachTargetAndHost(payload: &payload, parsed: parsed, allowHostOnly: false)

    case "open":
        let parsed = parseArgs(rest, valueOptions: ["--host", "--port"], boolFlags: [])
        payload = ["cmd": "open"]
        attachTargetAndHost(payload: &payload, parsed: parsed, allowHostOnly: false)

    case "logs", "log":
        let parsed = parseArgs(rest, valueOptions: ["--tail"], boolFlags: ["--clear"])
        payload = ["cmd": "logs"]
        if let tailStr = parsed.options["--tail"] {
            guard let tail = Int(tailStr) else { fail("Invalid --tail: \(tailStr)") }
            payload["tail"] = tail
        }
        if parsed.flags.contains("--clear") {
            payload["clear"] = true
        }

    case "hosts":
        payload = ["cmd": "host_list"]

    case "host":
        guard let sub = rest.first?.lowercased() else {
            fail("Missing host subcommand. Use: vittunnel host <list|add|remove>")
        }
        let subRest = Array(rest.dropFirst())
        switch sub {
        case "list", "ls":
            payload = ["cmd": "host_list"]
        case "add":
            let parsed = parseArgs(
                subRest,
                valueOptions: ["--alias", "--local-host", "--remote-host"],
                boolFlags: ["--no-auto-reconnect"]
            )
            guard let sshHost = parsed.positionals.first, !sshHost.isEmpty else {
                fail("Missing SSH host. Usage: vittunnel host add <ssh-host> [--alias NAME]")
            }
            payload = ["cmd": "host_add", "host": sshHost]
            if let alias = parsed.options["--alias"] { payload["alias"] = alias }
            if let lh = parsed.options["--local-host"] { payload["defaultLocalHost"] = lh }
            if let rh = parsed.options["--remote-host"] { payload["defaultRemoteHost"] = rh }
            if parsed.flags.contains("--no-auto-reconnect") { payload["defaultAutoReconnect"] = false }
        case "remove", "rm", "delete":
            let parsed = parseArgs(subRest, valueOptions: [], boolFlags: [])
            guard let target = parsed.positionals.first, !target.isEmpty else {
                fail("Missing host to remove. Usage: vittunnel host remove <host-or-alias>")
            }
            payload = ["cmd": "host_remove", "target": target]
        default:
            fail("Unknown host subcommand: \(sub). Use: list, add, remove")
        }

    default:
        fail("Unknown command: \(cmd). Run 'vittunnel --help' for usage.")
    }

    let response = sendCommand(payload)
    printJSON(response)
    if (response["ok"] as? Bool) != true {
        exit(1)
    }
}

runCLI()
