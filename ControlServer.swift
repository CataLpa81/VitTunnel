import Foundation

final class ControlServer: @unchecked Sendable {
    private let socketPath: String
    private weak var manager: TunnelManager?
    private var listenFD: Int32 = -1
    private var acceptSource: DispatchSourceRead?

    init(socketPath: String, manager: TunnelManager) {
        self.socketPath = socketPath
        self.manager = manager
    }

    func start() {
        unlink(socketPath)
        let fd = socket(AF_UNIX, SOCK_STREAM, 0)
        guard fd >= 0 else { return }

        var addr = sockaddr_un()
        addr.sun_family = sa_family_t(AF_UNIX)
        let maxLen = MemoryLayout.size(ofValue: addr.sun_path)
        guard socketPath.utf8.count < maxLen else {
            close(fd)
            return
        }
        _ = socketPath.withCString { cstr in
            withUnsafeMutablePointer(to: &addr.sun_path) { ptr in
                ptr.withMemoryRebound(to: CChar.self, capacity: maxLen) { dest in
                    strncpy(dest, cstr, maxLen - 1)
                }
            }
        }

        let bindRes = withUnsafePointer(to: &addr) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                bind(fd, $0, socklen_t(MemoryLayout<sockaddr_un>.size))
            }
        }
        guard bindRes == 0 else {
            close(fd)
            return
        }
        chmod(socketPath, 0o600)
        guard listen(fd, 16) == 0 else {
            close(fd)
            return
        }
        _ = fcntl(fd, F_SETFL, O_NONBLOCK)
        self.listenFD = fd

        let source = DispatchSource.makeReadSource(fileDescriptor: fd, queue: DispatchQueue.global(qos: .userInitiated))
        source.setEventHandler { [weak self] in
            self?.acceptPending()
        }
        source.setCancelHandler { [weak self] in
            if let lfd = self?.listenFD, lfd >= 0 {
                close(lfd)
                self?.listenFD = -1
            }
        }
        self.acceptSource = source
        source.resume()
    }

    func stop() {
        acceptSource?.cancel()
        acceptSource = nil
        unlink(socketPath)
    }

    private func acceptPending() {
        while true {
            let clientFD = accept(listenFD, nil, nil)
            if clientFD < 0 { break }
            DispatchQueue.global(qos: .userInitiated).async { [weak self] in
                self?.handleClient(fd: clientFD)
            }
        }
    }

    private func handleClient(fd: Int32) {
        defer { close(fd) }
        var recvTV = timeval(tv_sec: 5, tv_usec: 0)
        _ = withUnsafePointer(to: &recvTV) {
            setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, $0, socklen_t(MemoryLayout<timeval>.size))
        }
        var sendTV = timeval(tv_sec: 35, tv_usec: 0)
        _ = withUnsafePointer(to: &sendTV) {
            setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, $0, socklen_t(MemoryLayout<timeval>.size))
        }

        var buffer = Data()
        var chunk = [UInt8](repeating: 0, count: 4096)
        while true {
            let n = read(fd, &chunk, chunk.count)
            if n <= 0 { break }
            buffer.append(contentsOf: chunk[0..<n])
            if buffer.contains(0x0A) || buffer.count > 65536 { break }
        }
        guard let line = String(data: buffer, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines),
              !line.isEmpty,
              let reqData = line.data(using: .utf8),
              let req = try? JSONSerialization.jsonObject(with: reqData) as? [String: Any] else {
            writeJSON(fd: fd, obj: ["ok": false, "error": "Invalid JSON request"])
            return
        }

        let sem = DispatchSemaphore(value: 0)
        var response: [String: Any] = ["ok": false, "error": "Unavailable"]
        Task { @MainActor [weak self] in
            defer { sem.signal() }
            guard let mgr = self?.manager else { return }
            response = await mgr.handleControlRequest(req)
        }
        sem.wait()
        writeJSON(fd: fd, obj: response)
    }

    private func writeJSON(fd: Int32, obj: [String: Any]) {
        guard let data = try? JSONSerialization.data(withJSONObject: obj, options: [.withoutEscapingSlashes]),
              var line = String(data: data, encoding: .utf8) else { return }
        line.append("\n")
        _ = line.withCString { ptr in
            write(fd, ptr, strlen(ptr))
        }
    }
}
