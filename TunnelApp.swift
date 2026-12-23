import AppKit
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    weak var manager: TunnelManager?

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func applicationWillTerminate(_ notification: Notification) {
        if let manager {
            MainActor.assumeIsolated {
                manager.shutdown()
            }
        }
    }
}

@main
struct VitTunnelApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var manager = TunnelManager()
    @Environment(\.openWindow) private var openWindow

    var body: some Scene {
        Window("VitTunnel", id: "main") {
            MainView(manager: manager)
                .onAppear {
                    appDelegate.manager = manager
                }
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 760, height: 540)

        MenuBarExtra {
            MenuBarPopover(manager: manager, openMainWindow: {
                NSApp.activate(ignoringOtherApps: true)
                openWindow(id: "main")
            })
        } label: {
            HStack(spacing: 4) {
                Image(systemName: manager.activeCount > 0 ? "point.3.connected.trianglepath.dotted" : "network.slash")
                if manager.activeCount > 0 {
                    Text("\(manager.activeCount)")
                        .font(.caption2.monospacedDigit().weight(.semibold))
                }
            }
        }
        .menuBarExtraStyle(.window)
    }
}

struct MenuBarPopover: View {
    @ObservedObject var manager: TunnelManager
    let openMainWindow: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                HStack(spacing: 6) {
                    Image(systemName: "point.3.connected.trianglepath.dotted")
                        .foregroundStyle(.teal)
                    Text("VitTunnel")
                        .font(.headline)
                }
                Spacer()
                Text(manager.activeCount > 0 ? "\(manager.activeCount) 运行中" : "空闲")
                    .font(.caption2.weight(.medium))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background((manager.activeCount > 0 ? Color.green : Color.secondary).opacity(0.15))
                    .foregroundStyle(manager.activeCount > 0 ? .green : .secondary)
                    .clipShape(Capsule())
            }

            Divider()

            if manager.tunnels.isEmpty {
                Text("暂无隧道配置")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 8)
            } else {
                VStack(spacing: 6) {
                    ForEach(manager.tunnels) { tunnel in
                        let status = manager.statuses[tunnel.id] ?? .stopped
                        HStack(spacing: 8) {
                            Circle()
                                .fill(status.color)
                                .frame(width: 8, height: 8)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(tunnel.name)
                                    .font(.subheadline.weight(.medium))
                                    .lineLimit(1)
                                Text("\(tunnel.localHost):\(String(tunnel.localPort)) → :\(String(tunnel.remotePort))")
                                    .font(.system(.caption2, design: .monospaced))
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            if status == .connected {
                                Button {
                                    manager.openInBrowser(config: tunnel)
                                } label: {
                                    Image(systemName: "safari")
                                        .font(.caption)
                                }
                                .buttonStyle(.borderless)
                                .help("在浏览器打开")
                            }
                            Button(status.isActive ? "停止" : "启动") {
                                manager.toggle(id: tunnel.id)
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                            .tint(status.isActive ? .red : .teal)
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 6)
                        .background(Color.primary.opacity(0.04))
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                    }
                }
            }

            Divider()

            HStack(spacing: 8) {
                Button("全部启动") { manager.startAll() }
                    .controlSize(.small)
                Button("全部停止") { manager.stopAll() }
                    .controlSize(.small)
                Spacer()
                Button("管理窗口") { openMainWindow() }
                    .buttonStyle(.borderedProminent)
                    .tint(.teal)
                    .controlSize(.small)
            }

            HStack {
                Text("关闭窗口后仍在后台菜单栏运行")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Spacer()
                Button("退出") {
                    manager.shutdown()
                    NSApp.terminate(nil)
                }
                .buttonStyle(.link)
                .font(.caption2)
                .foregroundStyle(.secondary)
            }
        }
        .padding(14)
        .frame(width: 310)
    }
}

struct MainView: View {
    @ObservedObject var manager: TunnelManager
    @State private var editingTunnel: TunnelConfig?
    @State private var showingAdd = false
    @State private var showLogs = false

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [Color(red: 0.06, green: 0.56, blue: 0.53), Color(red: 0.04, green: 0.35, blue: 0.45)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 40, height: 40)
                        .shadow(color: .teal.opacity(0.25), radius: 6, y: 2)
                    Image(systemName: "point.3.connected.trianglepath.dotted")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(.white)
                }

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 8) {
                        Text("VitTunnel")
                            .font(.title2.weight(.bold))
                        Text(manager.activeCount > 0 ? "\(manager.activeCount) 运行中" : "全部空闲")
                            .font(.caption2.weight(.semibold))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background((manager.activeCount > 0 ? Color.green : Color.secondary).opacity(0.14))
                            .foregroundStyle(manager.activeCount > 0 ? .green : .secondary)
                            .clipShape(Capsule())
                    }
                    Text("SSH 端口转发管理 · 关闭窗口后仍在菜单栏后台运行")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                HStack(spacing: 8) {
                    Button {
                        withAnimation(.easeInOut(duration: 0.18)) {
                            showLogs.toggle()
                        }
                    } label: {
                        Label("日志", systemImage: "terminal")
                    }
                    .buttonStyle(.bordered)

                    Button {
                        manager.startAll()
                    } label: {
                        Label("全部启动", systemImage: "play.fill")
                    }
                    .buttonStyle(.bordered)

                    Button {
                        manager.stopAll()
                    } label: {
                        Label("全部停止", systemImage: "stop.fill")
                    }
                    .buttonStyle(.bordered)

                    Button {
                        showingAdd = true
                    } label: {
                        Label("新建隧道", systemImage: "plus")
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.teal)
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
            .background(.ultraThinMaterial)

            Divider()

            // Tunnel cards
            if manager.tunnels.isEmpty {
                VStack(spacing: 14) {
                    Image(systemName: "point.3.connected.trianglepath.dotted")
                        .font(.system(size: 42))
                        .foregroundStyle(.teal.opacity(0.7))
                    Text("还没有配置任何隧道")
                        .font(.headline)
                    Text("添加一个开发机端口转发，之后可一键启停并在浏览器打开。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Button("新建隧道") { showingAdd = true }
                        .buttonStyle(.borderedProminent)
                        .tint(.teal)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 10) {
                        ForEach(manager.tunnels) { tunnel in
                            TunnelCard(
                                tunnel: tunnel,
                                status: manager.statuses[tunnel.id] ?? .stopped,
                                onToggle: { manager.toggle(id: tunnel.id) },
                                onOpenBrowser: { manager.openInBrowser(config: tunnel) },
                                onEdit: { editingTunnel = tunnel },
                                onDelete: { manager.delete(id: tunnel.id) }
                            )
                        }
                    }
                    .padding(18)
                }
                .background(Color(nsColor: .windowBackgroundColor))
            }

            if showLogs {
                Divider()
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Label("运行日志", systemImage: "terminal.fill")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                        Spacer()
                        Button("清空") { manager.logs.removeAll() }
                            .font(.caption)
                            .buttonStyle(.link)
                    }
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 3) {
                            ForEach(Array(manager.logs.enumerated()), id: \.offset) { _, line in
                                Text(line)
                                    .font(.system(size: 11, design: .monospaced))
                                    .foregroundStyle(.primary.opacity(0.85))
                                    .textSelection(.enabled)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                    }
                    .frame(height: 130)
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 10)
                .background(Color(nsColor: .textBackgroundColor))
            }
        }
        .sheet(isPresented: $showingAdd) {
            TunnelEditorSheet(initial: nil) { config in
                manager.addOrUpdate(config)
            }
        }
        .sheet(item: $editingTunnel) { tunnel in
            TunnelEditorSheet(initial: tunnel) { config in
                manager.addOrUpdate(config)
            }
        }
    }
}

struct TunnelCard: View {
    let tunnel: TunnelConfig
    let status: TunnelStatus
    let onToggle: () -> Void
    let onOpenBrowser: () -> Void
    let onEdit: () -> Void
    let onDelete: () -> Void

    @State private var hovering = false

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(status.color.opacity(0.16))
                    .frame(width: 34, height: 34)
                Circle()
                    .fill(status.color)
                    .frame(width: 10, height: 10)
            }

            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Text(tunnel.name)
                        .font(.system(size: 14, weight: .semibold))
                    Text(status.label)
                        .font(.caption2.weight(.semibold))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(status.color.opacity(0.14))
                        .foregroundStyle(status.color)
                        .clipShape(Capsule())
                    if tunnel.autoReconnect {
                        Label("自动重连", systemImage: "arrow.triangle.2.circlepath")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }

                HStack(spacing: 6) {
                    RouteChip(text: "\(tunnel.localHost):\(String(tunnel.localPort))", accent: status == .connected)
                    Image(systemName: "arrow.right")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    RouteChip(text: tunnel.sshHost, accent: false)
                    Image(systemName: "arrow.right")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    RouteChip(text: "\(tunnel.remoteHost):\(String(tunnel.remotePort))", accent: false)
                }

                if case let .error(msg) = status {
                    Text(msg)
                        .font(.caption)
                        .foregroundStyle(.red)
                        .lineLimit(2)
                }
            }

            Spacer()

            HStack(spacing: 8) {
                if status == .connected {
                    Button {
                        onOpenBrowser()
                    } label: {
                        Label("打开网页", systemImage: "safari")
                    }
                    .buttonStyle(.bordered)
                }

                Button {
                    onToggle()
                } label: {
                    Label(status.isActive ? "停止" : "启动", systemImage: status.isActive ? "stop.fill" : "play.fill")
                        .frame(minWidth: 58)
                }
                .buttonStyle(.borderedProminent)
                .tint(status.isActive ? .red : .teal)

                Menu {
                    Button("编辑") { onEdit() }
                    if status == .connected {
                        Button("在浏览器打开") { onOpenBrowser() }
                    }
                    Divider()
                    Button("删除", role: .destructive) { onDelete() }
                } label: {
                    Image(systemName: "ellipsis")
                        .frame(width: 24, height: 24)
                }
                .menuStyle(.borderlessButton)
                .frame(width: 28)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 13)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color(nsColor: .controlBackgroundColor))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(
                    status == .connected
                        ? Color.teal.opacity(0.45)
                        : (hovering ? Color.primary.opacity(0.18) : Color.primary.opacity(0.08)),
                    lineWidth: 1
                )
        )
        .shadow(color: .black.opacity(hovering ? 0.06 : 0.02), radius: 5, y: 2)
        .onHover { hovering = $0 }
    }
}

struct RouteChip: View {
    let text: String
    let accent: Bool

    var body: some View {
        Text(text)
            .font(.system(size: 11, design: .monospaced))
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(accent ? Color.teal.opacity(0.12) : Color.primary.opacity(0.05))
            .foregroundStyle(accent ? .teal : .secondary)
            .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
    }
}

struct TunnelEditorSheet: View {
    let initial: TunnelConfig?
    let onSave: (TunnelConfig) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var name: String = ""
    @State private var sshHost: String = "32.189.219.105"
    @State private var localHost: String = "127.0.0.1"
    @State private var localPort: String = "18620"
    @State private var remoteHost: String = "127.0.0.1"
    @State private var remotePort: String = "18620"
    @State private var autoReconnect: Bool = true
    @State private var validationError: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(initial == nil ? "新建 SSH 隧道" : "编辑 SSH 隧道")
                .font(.title3.weight(.semibold))

            Form {
                TextField("名称", text: $name, prompt: Text("例如：PoliPop Inspector"))
                TextField("开发机 SSH 地址", text: $sshHost, prompt: Text("32.189.219.105 或 ~/.ssh/config 别名"))
                Picker("本地地址", selection: $localHost) {
                    Text("localhost").tag("localhost")
                    Text("127.0.0.1").tag("127.0.0.1")
                }
                .pickerStyle(.segmented)
                TextField("本地端口", text: $localPort, prompt: Text("18620"))
                TextField("远端目标主机", text: $remoteHost, prompt: Text("127.0.0.1"))
                TextField("远端目标端口", text: $remotePort, prompt: Text("18620"))
                Toggle("断线自动重连", isOn: $autoReconnect)
            }
            .formStyle(.grouped)

            if let validationError {
                Text(validationError)
                    .font(.caption)
                    .foregroundStyle(.red)
            }

            HStack {
                Spacer()
                Button("取消") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("保存") {
                    guard !name.trimmingCharacters(in: .whitespaces).isEmpty else {
                        validationError = "请输入隧道名称"
                        return
                    }
                    guard !sshHost.trimmingCharacters(in: .whitespaces).isEmpty else {
                        validationError = "请输入开发机 SSH 地址"
                        return
                    }
                    guard let lp = Int(localPort), (1...65535).contains(lp),
                          let rp = Int(remotePort), (1...65535).contains(rp) else {
                        validationError = "端口号必须是 1-65535 的整数"
                        return
                    }
                    let cfg = TunnelConfig(
                        id: initial?.id ?? UUID(),
                        name: name.trimmingCharacters(in: .whitespaces),
                        sshHost: sshHost.trimmingCharacters(in: .whitespaces),
                        localHost: localHost,
                        localPort: lp,
                        remoteHost: remoteHost.trimmingCharacters(in: .whitespaces).isEmpty ? "127.0.0.1" : remoteHost.trimmingCharacters(in: .whitespaces),
                        remotePort: rp,
                        autoReconnect: autoReconnect
                    )
                    onSave(cfg)
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
                .tint(.teal)
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 440)
        .onAppear {
            if let initial {
                name = initial.name
                sshHost = initial.sshHost
                localHost = (initial.localHost == "localhost") ? "localhost" : "127.0.0.1"
                localPort = String(initial.localPort)
                remoteHost = initial.remoteHost
                remotePort = String(initial.remotePort)
                autoReconnect = initial.autoReconnect
            }
        }
    }
}
