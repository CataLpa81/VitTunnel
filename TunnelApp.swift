import AppKit
import SwiftUI

// MARK: - Brand Palette (Warm Bone #F8F6F0 + Deep Charcoal #1E2221 + Living Moss #2A5A43)

private enum AppPalette {
    static func dynamic(light: UInt32, lightAlpha: CGFloat = 1, dark: UInt32, darkAlpha: CGFloat = 1) -> NSColor {
        NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            let hex = isDark ? dark : light
            let alpha = isDark ? darkAlpha : lightAlpha
            return NSColor(
                srgbRed: CGFloat((hex >> 16) & 0xFF) / 255.0,
                green: CGFloat((hex >> 8) & 0xFF) / 255.0,
                blue: CGFloat(hex & 0xFF) / 255.0,
                alpha: alpha
            )
        }
    }

    static func color(light: UInt32, lightAlpha: CGFloat = 1, dark: UInt32, darkAlpha: CGFloat = 1) -> Color {
        Color(nsColor: dynamic(light: light, lightAlpha: lightAlpha, dark: dark, darkAlpha: darkAlpha))
    }

    static let windowNSColor = dynamic(light: 0xF8F6F0, dark: 0x1E2221)
    static let windowBg = Color(nsColor: windowNSColor)
    static let chromeBg = color(light: 0xEFECE3, dark: 0x171A19)
    static let surface = color(light: 0xFFFDF8, dark: 0x252A28)
    static let surfaceHover = color(light: 0xF5F2E9, dark: 0x2C3230)
    static let inputBg = color(light: 0xFFFDF8, dark: 0x161918)

    static let hairline = color(light: 0x1E2221, lightAlpha: 0.085, dark: 0xF8F6F0, darkAlpha: 0.085)
    static let hairlineStrong = color(light: 0x1E2221, lightAlpha: 0.14, dark: 0xF8F6F0, darkAlpha: 0.14)

    static let textPrimary = color(light: 0x1E2221, dark: 0xF8F6F0)
    static let textSecondary = color(light: 0x5B615E, dark: 0x9BA39F)
    static let textTertiary = color(light: 0x8F9591, dark: 0x67706C)

    // Brand Living Moss (#2A5A43)
    static let moss = Color(red: 42.0 / 255.0, green: 90.0 / 255.0, blue: 67.0 / 255.0)
    static let mossFill = color(light: 0x2A5A43, dark: 0x2F664C)
    static let mossSwitchOn = color(light: 0x2A5A43, dark: 0x397A5B)
    static let mossText = color(light: 0x2A5A43, dark: 0x72BE99)
    static let mossSoft = color(light: 0x2A5A43, lightAlpha: 0.10, dark: 0x52A37C, darkAlpha: 0.16)
    static let mossBorder = color(light: 0x2A5A43, lightAlpha: 0.35, dark: 0x6BB893, darkAlpha: 0.42)
    static let boneWhite = Color(red: 248.0 / 255.0, green: 246.0 / 255.0, blue: 240.0 / 255.0)

    // Harmonized Status Semantics
    static let statusConnected = color(light: 0x2A6F4E, dark: 0x52B788)
    static let statusConnecting = color(light: 0xB97A22, dark: 0xDDA14B)
    static let statusError = color(light: 0xBE4444, dark: 0xE06C6C)
    static let statusStopped = color(light: 0xB4B9B5, dark: 0x4E5653)

    static func statusColor(_ status: TunnelStatus) -> Color {
        switch status {
        case .stopped: return statusStopped
        case .connecting: return statusConnecting
        case .connected: return statusConnected
        case .error: return statusError
        }
    }
}

// MARK: - Bespoke Menu Bar Template Icon (Dual-Port Bridge)

private enum MenuBarIconFactory {
    static let activeImage: NSImage = render(active: true)
    static let idleImage: NSImage = render(active: false)

    private static func render(active: Bool) -> NSImage {
        let size = NSSize(width: 18, height: 18)
        let img = NSImage(size: size, flipped: false) { _ in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            ctx.setAllowsAntialiasing(true)
            ctx.setShouldAntialias(true)
            ctx.setStrokeColor(NSColor.black.cgColor)
            ctx.setFillColor(NSColor.black.cgColor)

            let left = CGPoint(x: 4.1, y: 7.4)
            let right = CGPoint(x: 13.9, y: 7.4)
            let r: CGFloat = 2.15

            let arc = CGMutablePath()
            arc.move(to: CGPoint(x: left.x + 1.0, y: left.y + 1.6))
            arc.addCurve(
                to: CGPoint(x: right.x - 1.0, y: right.y + 1.6),
                control1: CGPoint(x: 6.4, y: 13.8),
                control2: CGPoint(x: 11.6, y: 13.8)
            )
            ctx.addPath(arc)
            ctx.setLineWidth(1.65)
            ctx.setLineCap(.round)
            ctx.strokePath()

            ctx.setLineWidth(1.45)
            ctx.strokeEllipse(in: CGRect(x: left.x - r, y: left.y - r, width: r * 2, height: r * 2))

            let rightRect = CGRect(x: right.x - r, y: right.y - r, width: r * 2, height: r * 2)
            if active {
                ctx.fillEllipse(in: rightRect.insetBy(dx: -0.3, dy: -0.3))
            } else {
                ctx.strokeEllipse(in: rightRect)
            }
            return true
        }
        img.isTemplate = true
        return img
    }
}

// MARK: - Window Chrome Configurator & Drag Region

private struct WindowConfigurator: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async {
            configure(window: view.window)
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        DispatchQueue.main.async {
            configure(window: nsView.window)
        }
    }

    private func configure(window: NSWindow?) {
        guard let window else { return }
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.styleMask.insert(.fullSizeContentView)
        window.isMovableByWindowBackground = false
        window.backgroundColor = AppPalette.windowNSColor
        window.minSize = NSSize(width: 620, height: 380)
    }
}

private struct WindowDragRegion: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView {
        DraggableNSView()
    }

    func updateNSView(_ nsView: NSView, context: Context) {}

    private final class DraggableNSView: NSView {
        override var mouseDownCanMoveWindow: Bool { true }
        override func mouseDown(with event: NSEvent) {
            window?.performDrag(with: event)
        }
    }
}

// MARK: - App Lifecycle & Entry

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
    @ObservedObject private var l10n = L10n.shared
    @Environment(\.openWindow) private var openWindow

    var body: some Scene {
        Window("VitTunnel", id: "main") {
            MainView(manager: manager)
                .environmentObject(l10n)
                .background(WindowConfigurator())
                .onAppear {
                    appDelegate.manager = manager
                }
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 720, height: 500)

        MenuBarExtra {
            MenuBarPopover(manager: manager, openMainWindow: {
                NSApp.activate(ignoringOtherApps: true)
                openWindow(id: "main")
            })
            .environmentObject(l10n)
        } label: {
            HStack(spacing: 4) {
                Image(nsImage: manager.activeCount > 0 ? MenuBarIconFactory.activeImage : MenuBarIconFactory.idleImage)
                if manager.activeCount > 0 {
                    Text("\(manager.activeCount)")
                        .font(.caption2.monospacedDigit().weight(.semibold))
                }
            }
        }
        .menuBarExtraStyle(.window)
    }
}

// MARK: - Menu Bar Popover

struct MenuBarPopover: View {
    @ObservedObject var manager: TunnelManager
    @EnvironmentObject private var l10n: L10n
    let openMainWindow: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                HStack(spacing: 6) {
                    Image(nsImage: manager.activeCount > 0 ? MenuBarIconFactory.activeImage : MenuBarIconFactory.idleImage)
                    Text("VitTunnel")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(AppPalette.textPrimary)
                }
                Spacer()
                Text(manager.activeCount > 0 ? l10n.fmt("status.running_count", manager.activeCount) : l10n.t("status.idle"))
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(manager.activeCount > 0 ? AppPalette.statusConnected : AppPalette.textSecondary)
            }

            if manager.tunnels.isEmpty {
                Text(l10n.t("menubar.no_tunnels"))
                    .font(.caption)
                    .foregroundStyle(AppPalette.textTertiary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 14)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(AppPalette.surface)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .stroke(AppPalette.hairline, lineWidth: 1)
                    )
            } else if manager.tunnels.count > 6 {
                ScrollView {
                    menuBarTunnelsContent
                }
                .frame(height: 310)
            } else {
                menuBarTunnelsContent
            }

            VStack(spacing: 8) {
                HStack(spacing: 10) {
                    if !manager.tunnels.isEmpty {
                        Button(l10n.t("menubar.start_all")) { manager.startAll() }
                            .buttonStyle(QuietTextButtonStyle())
                        Text("·")
                            .font(.caption2)
                            .foregroundStyle(AppPalette.textTertiary)
                        Button(l10n.t("menubar.stop_all")) { manager.stopAll() }
                            .buttonStyle(QuietTextButtonStyle())
                    }
                    Spacer()
                    Button(l10n.t("menubar.open_window")) { openMainWindow() }
                        .buttonStyle(MossCompactButtonStyle())
                }

                Rectangle()
                    .fill(AppPalette.hairline)
                    .frame(height: 1)

                HStack {
                    Text(l10n.t("menubar.bg_hint"))
                        .font(.system(size: 10.5))
                        .foregroundStyle(AppPalette.textTertiary)
                    Spacer()
                    Button(l10n.t("menubar.quit")) {
                        manager.shutdown()
                        NSApp.terminate(nil)
                    }
                    .buttonStyle(QuietTextButtonStyle())
                }
            }
        }
        .padding(14)
        .frame(width: 316)
        .background(AppPalette.windowBg)
    }

    @ViewBuilder
    private var menuBarTunnelsContent: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(manager.hosts) { host in
                let hostTunnels = manager.tunnels(for: host)
                if !hostTunnels.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        if manager.hosts.count > 1 {
                            Text(host.alias.isEmpty ? host.host : "\(host.alias) · \(host.host)")
                                .font(.system(size: 10.5, weight: .medium, design: host.alias.isEmpty ? .monospaced : .default))
                                .foregroundStyle(AppPalette.textTertiary)
                                .lineLimit(1)
                                .padding(.horizontal, 4)
                        }

                        VStack(spacing: 0) {
                            ForEach(Array(hostTunnels.enumerated()), id: \.element.id) { idx, tunnel in
                                menuBarTunnelRow(tunnel)
                                if idx < hostTunnels.count - 1 {
                                    Rectangle()
                                        .fill(AppPalette.hairline)
                                        .frame(height: 1)
                                        .padding(.leading, 26)
                                }
                            }
                        }
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(AppPalette.surface)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .stroke(AppPalette.hairline, lineWidth: 1)
                        )
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func menuBarTunnelRow(_ tunnel: TunnelConfig) -> some View {
        let status = manager.statuses[tunnel.id] ?? .stopped
        let portLabel = tunnel.localPort == tunnel.remotePort
            ? "\(tunnel.localHost):\(String(tunnel.localPort))"
            : "\(tunnel.localHost):\(String(tunnel.localPort)) → :\(String(tunnel.remotePort))"

        HStack(spacing: 8) {
            StatusDot(status: status, size: 6.5)

            VStack(alignment: .leading, spacing: 1) {
                Text(tunnel.name)
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(AppPalette.textPrimary)
                    .lineLimit(1)

                if status == .connected {
                    Button {
                        manager.openInBrowser(config: tunnel)
                    } label: {
                        HStack(spacing: 3) {
                            Text(portLabel)
                            Text("↗")
                                .font(.system(size: 9))
                        }
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(AppPalette.mossText)
                    }
                    .buttonStyle(.plain)
                    .help(l10n.t("menubar.open_browser"))
                } else {
                    Text(portLabel)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(AppPalette.textSecondary)
                }
            }

            Spacer()

            MossSwitch(isOn: status.isActive) {
                manager.toggle(id: tunnel.id)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
    }
}

// MARK: - Main Window

struct MainView: View {
    @ObservedObject var manager: TunnelManager
    @EnvironmentObject private var l10n: L10n
    @State private var editingTunnel: TunnelConfig?
    @State private var showingAddTunnel = false
    @State private var editingHost: TargetHost?
    @State private var showingAddHost = false
    @State private var hostPendingDelete: TargetHost?
    @State private var showLogs = false
    @State private var toastText: String?
    @State private var toastTask: Task<Void, Never>?
    @FocusState private var portInputFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            // 1. Unified Titlebar + Tab Strip (flush with macOS traffic lights)
            UnifiedTitlebarTabs(
                manager: manager,
                showLogs: showLogs,
                onToggleLogs: {
                    withAnimation(.easeInOut(duration: 0.18)) {
                        showLogs.toggle()
                    }
                },
                onAddHost: { showingAddHost = true },
                onEditHost: { editingHost = $0 },
                onAddAdvancedTunnel: { showingAddTunnel = true },
                onRequestDeleteHost: { requestDeleteHost($0) },
                onInstallCLI: {
                    let res = manager.installCLI()
                    if res.ok {
                        showToast(l10n.fmt("toast.cli_installed", res.message))
                    } else {
                        showToast(l10n.fmt("toast.cli_failed", res.message))
                    }
                }
            )

            Rectangle()
                .fill(AppPalette.hairline)
                .frame(height: 1)

            // 2. Main Workspace
            if let currentHost = manager.selectedHost {
                HostWorkspaceView(
                    manager: manager,
                    host: currentHost,
                    portInputFocused: $portInputFocused,
                    onEditTunnel: { editingTunnel = $0 },
                    onToast: showToast
                )
            } else {
                EmptyHostsView(onAddHost: { showingAddHost = true })
            }

            // 3. Collapsible Log Drawer
            if showLogs {
                Rectangle()
                    .fill(AppPalette.hairline)
                    .frame(height: 1)

                LogDrawerView(manager: manager)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }

            // 4. Whisper-Quiet Native Bottom Status Bar
            Rectangle()
                .fill(AppPalette.hairline)
                .frame(height: 1)

            BottomStatusBar(
                manager: manager,
                toastText: toastText,
                onEditHost: { editingHost = $0 }
            )
        }
        .background(AppPalette.windowBg)
        .ignoresSafeArea(.container, edges: .top)
        .background(keyboardShortcutLayer)
        .sheet(isPresented: $showingAddHost) {
            HostEditorSheet(initial: nil, existingHosts: manager.hosts) { host in
                manager.addOrUpdateHost(host)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                    portInputFocused = true
                }
            }
            .environmentObject(l10n)
        }
        .sheet(item: $editingHost) { host in
            HostEditorSheet(initial: host, existingHosts: manager.hosts) { updated in
                manager.addOrUpdateHost(updated)
            }
            .environmentObject(l10n)
        }
        .sheet(isPresented: $showingAddTunnel) {
            TunnelEditorSheet(
                initial: nil,
                hosts: manager.hosts,
                defaultHost: manager.selectedHost
            ) { config in
                manager.addOrUpdate(config)
            }
            .environmentObject(l10n)
        }
        .sheet(item: $editingTunnel) { tunnel in
            TunnelEditorSheet(
                initial: tunnel,
                hosts: manager.hosts,
                defaultHost: manager.selectedHost
            ) { config in
                manager.addOrUpdate(config)
            }
            .environmentObject(l10n)
        }
        .alert(
            l10n.t("alert.delete_host_title"),
            isPresented: Binding(
                get: { hostPendingDelete != nil },
                set: { if !$0 { hostPendingDelete = nil } }
            ),
            presenting: hostPendingDelete
        ) { target in
            Button(l10n.t("common.cancel"), role: .cancel) { hostPendingDelete = nil }
            Button(l10n.t("common.delete"), role: .destructive) {
                manager.deleteHost(id: target.id)
                hostPendingDelete = nil
            }
        } message: { target in
            let count = manager.tunnels(for: target).count
            Text(l10n.fmt("alert.delete_host_msg", target.displayName, count))
        }
    }

    @ViewBuilder
    private var keyboardShortcutLayer: some View {
        ZStack {
            Button("") { portInputFocused = true }
                .keyboardShortcut("k", modifiers: .command)
            Button("") { portInputFocused = true }
                .keyboardShortcut("n", modifiers: .command)
            Button("") { showingAddHost = true }
                .keyboardShortcut("t", modifiers: .command)
            Button("") {
                withAnimation(.easeInOut(duration: 0.18)) {
                    showLogs.toggle()
                }
            }
            .keyboardShortcut("l", modifiers: .command)

            ForEach(0..<9, id: \.self) { idx in
                if idx < manager.hosts.count {
                    Button("") {
                        manager.selectedHostID = manager.hosts[idx].id
                    }
                    .keyboardShortcut(KeyEquivalent(Character("\(idx + 1)")), modifiers: .command)
                }
            }
        }
        .frame(width: 0, height: 0)
        .opacity(0)
        .allowsHitTesting(false)
    }

    private func requestDeleteHost(_ host: TargetHost) {
        if manager.tunnels(for: host).isEmpty {
            manager.deleteHost(id: host.id)
        } else {
            hostPendingDelete = host
        }
    }

    private func showToast(_ text: String) {
        toastTask?.cancel()
        withAnimation(.easeOut(duration: 0.15)) {
            toastText = text
        }
        toastTask = Task {
            try? await Task.sleep(nanoseconds: 1_800_000_000)
            guard !Task.isCancelled else { return }
            await MainActor.run {
                withAnimation(.easeIn(duration: 0.2)) {
                    toastText = nil
                }
            }
        }
    }
}

// MARK: - Unified Titlebar & Host Tabs

private struct UnifiedTitlebarTabs: View {
    @ObservedObject var manager: TunnelManager
    @EnvironmentObject private var l10n: L10n
    let showLogs: Bool
    let onToggleLogs: () -> Void
    let onAddHost: () -> Void
    let onEditHost: (TargetHost) -> Void
    let onAddAdvancedTunnel: () -> Void
    let onRequestDeleteHost: (TargetHost) -> Void
    let onInstallCLI: () -> Void

    var body: some View {
        ZStack {
            AppPalette.chromeBg
            WindowDragRegion()

            HStack(spacing: 8) {
                // Leading inset for macOS traffic lights
                Spacer()
                    .frame(width: 68)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 4) {
                        ForEach(manager.hosts) { host in
                            let isSelected = manager.selectedHost?.id == host.id
                            let list = manager.tunnels(for: host)
                            let active = manager.activeCount(for: host)
                            let status = manager.hostStatus(for: host)

                            HostTabItem(
                                host: host,
                                isSelected: isSelected,
                                totalCount: list.count,
                                activeCount: active,
                                status: status,
                                onSelect: { manager.selectedHostID = host.id },
                                onEdit: { onEditHost(host) },
                                onStartAll: { manager.startAll(for: host) },
                                onStopAll: { manager.stopAll(for: host) },
                                onDelete: { onRequestDeleteHost(host) }
                            )
                        }

                        TitlebarIconButton(
                            systemName: "plus",
                            isActive: false,
                            helpText: l10n.t("titlebar.add_host_help"),
                            action: onAddHost
                        )
                    }
                    .padding(.vertical, 5)
                }

                Spacer(minLength: 4)

                HStack(spacing: 4) {
                    TitlebarIconButton(
                        systemName: "terminal",
                        isActive: showLogs,
                        helpText: l10n.t("titlebar.logs_help"),
                        action: onToggleLogs
                    )

                    OverflowMenuButton(systemName: "gearshape") {
                        Button {
                            onInstallCLI()
                        } label: {
                            if manager.isCLIInstalled {
                                Label(l10n.t("menu.cli_installed"), systemImage: "checkmark")
                            } else {
                                Text(l10n.t("menu.install_cli"))
                            }
                        }

                        if let currentHost = manager.selectedHost {
                            Button(l10n.t("menu.edit_host")) { onEditHost(currentHost) }
                            Button(l10n.t("menu.new_tunnel_advanced")) { onAddAdvancedTunnel() }
                            Divider()
                        }

                        Menu(l10n.t("lang.menu")) {
                            Button {
                                l10n.language = .system
                            } label: {
                                if l10n.language == .system {
                                    Label(l10n.t("lang.system"), systemImage: "checkmark")
                                } else {
                                    Text(l10n.t("lang.system"))
                                }
                            }

                            Divider()

                            ForEach(AppLanguage.explicitLanguages) { lang in
                                Button {
                                    l10n.language = lang
                                } label: {
                                    if l10n.language == lang {
                                        Label(lang.nativeLabel, systemImage: "checkmark")
                                    } else {
                                        Text(lang.nativeLabel)
                                    }
                                }
                            }
                        }

                        Button {
                            onInstallCLI()
                        } label: {
                            if manager.isCLIInstalled {
                                Label(l10n.t("menu.cli_installed"), systemImage: "checkmark")
                            } else {
                                Text(l10n.t("menu.install_cli"))
                            }
                        }

                        if let currentHost = manager.selectedHost {
                            Divider()
                            Button(l10n.t("menu.delete_host"), role: .destructive) { onRequestDeleteHost(currentHost) }
                        }
                    }
                    .help(l10n.t("titlebar.menu_help"))
                }
                .fixedSize()
            }
            .padding(.trailing, 12)
        }
        .frame(height: 40)
    }
}

private struct HostTabItem: View {
    @EnvironmentObject private var l10n: L10n
    let host: TargetHost
    let isSelected: Bool
    let totalCount: Int
    let activeCount: Int
    let status: TunnelStatus
    let onSelect: () -> Void
    let onEdit: () -> Void
    let onStartAll: () -> Void
    let onStopAll: () -> Void
    let onDelete: () -> Void

    @State private var hovering = false

    var body: some View {
        Button(action: onSelect) {
            HStack(spacing: 6) {
                StatusDot(status: status, size: 6)

                Text(host.displayName)
                    .font(.system(
                        size: 12,
                        weight: isSelected ? .medium : .regular,
                        design: host.alias.isEmpty ? .monospaced : .default
                    ))
                    .foregroundStyle(isSelected ? AppPalette.textPrimary : AppPalette.textSecondary)
                    .lineLimit(1)

                Text(activeCount > 0 ? "\(activeCount)/\(totalCount)" : "\(totalCount)")
                    .font(.system(size: 10.5, design: .monospaced))
                    .foregroundStyle(activeCount > 0 ? AppPalette.statusConnected : AppPalette.textTertiary)
            }
            .frame(height: 27)
            .padding(.horizontal, 10)
            .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(
                        isSelected
                            ? AppPalette.surface
                            : (hovering ? AppPalette.textPrimary.opacity(0.05) : Color.clear)
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .stroke(
                        isSelected ? AppPalette.hairline : Color.clear,
                        lineWidth: 1
                    )
            )
            .shadow(color: isSelected ? Color.black.opacity(0.06) : .clear, radius: 1.5, y: 0.5)
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help(host.alias.isEmpty ? host.host : "\(host.alias) (\(host.host))")
        .contextMenu {
            Button(l10n.t("menu.edit_host")) { onEdit() }
            Divider()
            Button(l10n.t("menu.start_host_all")) { onStartAll() }
            Button(l10n.t("menu.stop_host_all")) { onStopAll() }
            Divider()
            Button(l10n.t("menu.delete_host"), role: .destructive) { onDelete() }
        }
    }
}

private struct TitlebarIconButton: View {
    let systemName: String
    let isActive: Bool
    let helpText: String
    let action: () -> Void

    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(
                    isActive
                        ? AppPalette.mossText
                        : (hovering ? AppPalette.textPrimary : AppPalette.textSecondary)
                )
                .frame(width: 26, height: 26)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(
                            isActive
                                ? AppPalette.mossSoft
                                : (hovering ? AppPalette.textPrimary.opacity(0.06) : Color.clear)
                        )
                )
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help(helpText)
    }
}

private struct OverflowMenuButton<Content: View>: View {
    var systemName: String = "ellipsis"
    @ViewBuilder let content: () -> Content
    @State private var hovering = false

    var body: some View {
        Menu {
            content()
        } label: {
            Image(systemName: systemName)
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(hovering ? AppPalette.textPrimary : AppPalette.textSecondary)
                .frame(width: 26, height: 26)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(hovering ? AppPalette.textPrimary.opacity(0.06) : Color.clear)
                )
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .onHover { hovering = $0 }
    }
}

// MARK: - Host Workspace (Quick-Add Command Bar + Inset Grouped Tunnel List)

private struct HostWorkspaceView: View {
    @ObservedObject var manager: TunnelManager
    @EnvironmentObject private var l10n: L10n
    let host: TargetHost
    var portInputFocused: FocusState<Bool>.Binding
    let onEditTunnel: (TunnelConfig) -> Void
    let onToast: (String) -> Void

    var body: some View {
        let hostTunnels = manager.tunnels(for: host)

        VStack(spacing: 12) {
            CommandQuickAddBar(
                host: host,
                portInputFocused: portInputFocused,
                onAdd: { config, startNow in
                    manager.addAndOptionallyStart(config, startImmediately: startNow)
                }
            )
            .padding(.horizontal, 16)
            .padding(.top, 14)

            if hostTunnels.isEmpty {
                VStack(spacing: 6) {
                    Text(l10n.t("empty.tunnels_title"))
                        .font(.system(size: 13.5, weight: .medium))
                        .foregroundStyle(AppPalette.textSecondary)
                    Text(l10n.t("empty.tunnels_desc"))
                        .font(.caption)
                        .foregroundStyle(AppPalette.textTertiary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(Array(hostTunnels.enumerated()), id: \.element.id) { idx, tunnel in
                            TunnelListRow(
                                tunnel: tunnel,
                                status: manager.statuses[tunnel.id] ?? .stopped,
                                onToggle: { manager.toggle(id: tunnel.id) },
                                onOpenBrowser: { manager.openInBrowser(config: tunnel) },
                                onCopyURL: {
                                    manager.copyToClipboard(manager.browserURLString(for: tunnel))
                                    onToast(l10n.t("toast.copied_url"))
                                },
                                onCopySSH: {
                                    manager.copyToClipboard(manager.sshCommand(for: tunnel))
                                    onToast(l10n.t("toast.copied_ssh"))
                                },
                                onEdit: { onEditTunnel(tunnel) },
                                onDelete: { manager.delete(id: tunnel.id) }
                            )

                            if idx < hostTunnels.count - 1 {
                                Rectangle()
                                    .fill(AppPalette.hairline)
                                    .frame(height: 1)
                                    .padding(.leading, 34)
                            }
                        }
                    }
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(AppPalette.surface)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .stroke(AppPalette.hairline, lineWidth: 1)
                    )
                    .padding(.horizontal, 16)
                    .padding(.bottom, 14)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct CommandQuickAddBar: View {
    @EnvironmentObject private var l10n: L10n
    let host: TargetHost
    var portInputFocused: FocusState<Bool>.Binding
    let onAdd: (TunnelConfig, Bool) -> Void

    @State private var localPortText: String = ""
    @State private var remotePortText: String = ""
    @State private var nameText: String = ""
    @State private var differentPorts: Bool = false
    @State private var errorMessage: String?
    @FocusState private var remoteFieldFocused: Bool
    @FocusState private var nameFieldFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 8) {
                if differentPorts {
                    HStack(spacing: 6) {
                        labeledField(
                            label: l10n.t("quick.local_port"),
                            focused: portInputFocused.wrappedValue
                        ) {
                            TextField("18080", text: $localPortText)
                                .textFieldStyle(.plain)
                                .font(.system(size: 12.5, design: .monospaced))
                                .foregroundStyle(AppPalette.textPrimary)
                                .focused(portInputFocused)
                                .frame(width: 56)
                                .onSubmit { submitFromKeyboard() }
                        }

                        Text("→")
                            .font(.system(size: 11))
                            .foregroundStyle(AppPalette.textTertiary)

                        labeledField(
                            label: l10n.t("quick.remote_port"),
                            focused: remoteFieldFocused
                        ) {
                            TextField("8080", text: $remotePortText)
                                .textFieldStyle(.plain)
                                .font(.system(size: 12.5, design: .monospaced))
                                .foregroundStyle(AppPalette.textPrimary)
                                .focused($remoteFieldFocused)
                                .frame(width: 56)
                                .onSubmit { submitFromKeyboard() }
                        }
                    }
                    .fixedSize()
                } else {
                    labeledField(
                        label: l10n.t("quick.port_label"),
                        focused: portInputFocused.wrappedValue
                    ) {
                        TextField("8080", text: $localPortText)
                            .textFieldStyle(.plain)
                            .font(.system(size: 12.5, design: .monospaced))
                            .foregroundStyle(AppPalette.textPrimary)
                            .focused(portInputFocused)
                            .frame(width: 82)
                            .onSubmit { submitFromKeyboard() }
                    }
                    .fixedSize()
                    .help("8080 / 18080:8080")
                }

                Button {
                    withAnimation(.easeInOut(duration: 0.14)) {
                        differentPorts.toggle()
                        if differentPorts && remotePortText.isEmpty {
                            let raw = localPortText.trimmingCharacters(in: .whitespacesAndNewlines)
                            if raw.contains(":") {
                                let parts = raw.split(separator: ":", maxSplits: 1)
                                localPortText = String(parts[0])
                                remotePortText = parts.count > 1 ? String(parts[1]) : ""
                            } else {
                                remotePortText = raw
                            }
                        }
                        errorMessage = nil
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "arrow.left.arrow.right")
                            .font(.system(size: 10, weight: .medium))
                        Text(differentPorts ? l10n.t("quick.same_port") : l10n.t("quick.diff_port"))
                            .font(.system(size: 11.5, weight: .medium))
                    }
                    .foregroundStyle(differentPorts ? AppPalette.mossText : AppPalette.textSecondary)
                    .frame(height: 34)
                    .padding(.horizontal, 10)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(differentPorts ? AppPalette.mossSoft : AppPalette.inputBg)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .stroke(differentPorts ? AppPalette.mossBorder : AppPalette.hairline, lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
                .fixedSize()
                .help(differentPorts ? l10n.t("quick.same_port_help") : l10n.t("quick.diff_port_help"))

                labeledField(
                    label: l10n.t("quick.name_label"),
                    focused: nameFieldFocused
                ) {
                    TextField(l10n.t("quick.optional"), text: $nameText)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12.5))
                        .foregroundStyle(AppPalette.textPrimary)
                        .focused($nameFieldFocused)
                        .onSubmit { submitFromKeyboard() }
                }

                Button {
                    submit(startImmediately: false)
                } label: {
                    Text(l10n.t("quick.add"))
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(AppPalette.boneWhite)
                        .frame(height: 34)
                        .padding(.horizontal, 14)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(AppPalette.mossFill)
                        )
                }
                .buttonStyle(.plain)
                .fixedSize()
                .help(l10n.t("quick.add_help"))
            }

            if let errorMessage {
                Text(errorMessage)
                    .font(.caption)
                    .foregroundStyle(AppPalette.statusError)
                    .padding(.leading, 4)
            }
        }
        .onChange(of: host.id) { _, _ in
            errorMessage = nil
        }
        .onChange(of: localPortText) { _, _ in
            if errorMessage != nil { errorMessage = nil }
        }
        .onChange(of: remotePortText) { _, _ in
            if errorMessage != nil { errorMessage = nil }
        }
    }

    @ViewBuilder
    private func labeledField<Content: View>(
        label: String,
        focused: Bool,
        @ViewBuilder content: () -> Content
    ) -> some View {
        HStack(spacing: 7) {
            Text(label)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(focused ? AppPalette.mossText : AppPalette.textTertiary)
                .fixedSize()

            content()
        }
        .frame(height: 34)
        .padding(.horizontal, 10)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(AppPalette.inputBg)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(
                    focused ? AppPalette.mossBorder : AppPalette.hairlineStrong,
                    lineWidth: focused ? 1.25 : 1
                )
        )
        .shadow(color: focused ? AppPalette.mossSoft : .clear, radius: 3, y: 0)
    }

    private func submitFromKeyboard() {
        let startNow = NSApp.currentEvent?.modifierFlags.contains(.command) == true
        submit(startImmediately: startNow)
    }

    private func submit(startImmediately: Bool) {
        let lpRaw = localPortText.trimmingCharacters(in: .whitespacesAndNewlines)
        let lp: Int
        let rp: Int

        if !differentPorts && lpRaw.contains(":") {
            let parts = lpRaw.split(separator: ":", maxSplits: 1).map {
                String($0).trimmingCharacters(in: .whitespacesAndNewlines)
            }
            guard parts.count == 2,
                  let parsedLP = Int(parts[0]), (1...65535).contains(parsedLP),
                  let parsedRP = Int(parts[1]), (1...65535).contains(parsedRP) else {
                errorMessage = l10n.t("err.port_mapping_format")
                return
            }
            lp = parsedLP
            rp = parsedRP
        } else {
            guard let parsedLP = Int(lpRaw), (1...65535).contains(parsedLP) else {
                errorMessage = differentPorts ? l10n.t("err.local_port_range") : l10n.t("err.port_range")
                return
            }
            lp = parsedLP
            if differentPorts {
                let rpRaw = remotePortText.trimmingCharacters(in: .whitespacesAndNewlines)
                guard let parsedRP = Int(rpRaw), (1...65535).contains(parsedRP) else {
                    errorMessage = l10n.t("err.remote_port_range")
                    return
                }
                rp = parsedRP
            } else {
                rp = lp
            }
        }

        let trimmedName = nameText.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalName = trimmedName.isEmpty
            ? TunnelManager.defaultTunnelName(localPort: lp, remotePort: rp)
            : trimmedName

        let config = TunnelConfig(
            name: finalName,
            sshHost: host.host,
            localHost: host.defaultLocalHost,
            localPort: lp,
            remoteHost: host.defaultRemoteHost,
            remotePort: rp,
            autoReconnect: host.defaultAutoReconnect
        )
        onAdd(config, startImmediately)

        localPortText = ""
        remotePortText = ""
        nameText = ""
        errorMessage = nil
    }
}

// MARK: - Tunnel List Row

private struct TunnelListRow: View {
    @EnvironmentObject private var l10n: L10n
    let tunnel: TunnelConfig
    let status: TunnelStatus
    let onToggle: () -> Void
    let onOpenBrowser: () -> Void
    let onCopyURL: () -> Void
    let onCopySSH: () -> Void
    let onEdit: () -> Void
    let onDelete: () -> Void

    @State private var hovering = false
    @State private var hoveringRoute = false

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 12) {
                StatusDot(status: status, size: 7)

                HStack(spacing: 8) {
                    Text(tunnel.name)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(AppPalette.textPrimary)
                        .lineLimit(1)

                    if case .connecting = status {
                        Text(l10n.t("status.connecting"))
                            .font(.system(size: 11))
                            .foregroundStyle(AppPalette.statusConnecting)
                    }
                }
                .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)

                routeView

                HStack(spacing: 10) {
                    MossSwitch(isOn: status.isActive) {
                        onToggle()
                    }

                    HStack(spacing: 2) {
                        RowIconButton(
                            systemName: "pencil",
                            isDestructive: false,
                            helpText: l10n.t("row.edit_help"),
                            action: onEdit
                        )
                        RowIconButton(
                            systemName: "trash",
                            isDestructive: true,
                            helpText: l10n.t("row.delete_help"),
                            action: onDelete
                        )
                    }
                    .opacity(hovering ? 1.0 : 0.32)
                    .animation(.easeInOut(duration: 0.14), value: hovering)
                }
                .fixedSize()
            }

            if case let .error(msg) = status {
                Text(msg)
                    .font(.system(size: 11))
                    .foregroundStyle(AppPalette.statusError)
                    .lineLimit(2)
                    .padding(.leading, 19)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .frame(minHeight: 46)
        .background(hovering ? AppPalette.surfaceHover : Color.clear)
        .contentShape(Rectangle())
        .onHover { hovering = $0 }
        .onTapGesture(count: 2) { onEdit() }
        .contextMenu {
            if status == .connected {
                Button(l10n.t("menu.open_browser")) { onOpenBrowser() }
            }
            Button(status.isActive ? l10n.t("menu.stop_tunnel") : l10n.t("menu.start_tunnel")) { onToggle() }
            Divider()
            Button(l10n.t("menu.copy_url")) { onCopyURL() }
            Button(l10n.t("menu.copy_ssh")) { onCopySSH() }
            Divider()
            Button(l10n.t("menu.edit")) { onEdit() }
            Button(l10n.t("menu.delete"), role: .destructive) { onDelete() }
        }
    }

    @ViewBuilder
    private var routeView: some View {
        let isLive = (status == .connected)
        let content = HStack(spacing: 0) {
            Text("\(tunnel.localHost):")
                .foregroundStyle(isLive ? AppPalette.mossText.opacity(0.75) : AppPalette.textTertiary)
            Text(String(tunnel.localPort))
                .foregroundStyle(isLive ? AppPalette.mossText : AppPalette.textSecondary)

            if tunnel.localPort != tunnel.remotePort {
                Text(" → ")
                    .foregroundStyle(AppPalette.textTertiary)
                Text(":\(String(tunnel.remotePort))")
                    .foregroundStyle(isLive ? AppPalette.mossText.opacity(0.85) : AppPalette.textSecondary)
            }

            if isLive {
                Text(" ↗")
                    .font(.system(size: 10))
                    .foregroundStyle(AppPalette.mossText)
                    .opacity(hovering ? 1 : 0.4)
            }
        }
        .font(.system(size: 12, design: .monospaced))
        .padding(.horizontal, 7)
        .padding(.vertical, 3)
        .background(
            RoundedRectangle(cornerRadius: 5, style: .continuous)
                .fill(isLive && hoveringRoute ? AppPalette.mossSoft : Color.clear)
        )

        if isLive {
            Button(action: onOpenBrowser) {
                content
            }
            .buttonStyle(.plain)
            .onHover { hoveringRoute = $0 }
            .help(l10n.fmt("row.open_url_help", "http://\(tunnel.localHost):\(tunnel.localPort)"))
        } else {
            content
        }
    }
}

// MARK: - Bottom Status Bar & Log Drawer

private struct BottomStatusBar: View {
    @ObservedObject var manager: TunnelManager
    @EnvironmentObject private var l10n: L10n
    let toastText: String?
    let onEditHost: (TargetHost) -> Void

    var body: some View {
        HStack(spacing: 10) {
            if let host = manager.selectedHost {
                let list = manager.tunnels(for: host)
                let active = manager.activeCount(for: host)

                Button {
                    onEditHost(host)
                } label: {
                    Text(host.alias.isEmpty ? host.host : "\(host.alias) (\(host.host))")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(AppPalette.textSecondary)
                }
                .buttonStyle(.plain)
                .help(l10n.t("status_bar.edit_host_help"))

                Text("·")
                    .foregroundStyle(AppPalette.textTertiary)

                Text(active > 0
                    ? l10n.fmt("status.running_of_total", active, list.count)
                    : l10n.fmt("status.total_idle", list.count))
                    .font(.system(size: 11))
                    .foregroundStyle(active > 0 ? AppPalette.statusConnected : AppPalette.textSecondary)
            } else {
                Text("VitTunnel")
                    .font(.system(size: 11))
                    .foregroundStyle(AppPalette.textTertiary)
            }

            if let toastText {
                Text("·")
                    .foregroundStyle(AppPalette.textTertiary)
                Text(toastText)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(AppPalette.mossText)
                    .transition(.opacity)
            }

            Spacer()

            if let host = manager.selectedHost, !manager.tunnels(for: host).isEmpty {
                HStack(spacing: 8) {
                    Button(l10n.t("menubar.start_all")) { manager.startAll(for: host) }
                        .buttonStyle(QuietTextButtonStyle())

                    Text("·")
                        .font(.system(size: 11))
                        .foregroundStyle(AppPalette.textTertiary)

                    Button(l10n.t("menubar.stop_all")) { manager.stopAll(for: host) }
                        .buttonStyle(QuietTextButtonStyle())
                }
            }
        }
        .padding(.horizontal, 14)
        .frame(height: 28)
        .background(AppPalette.chromeBg)
    }
}

private struct LogDrawerView: View {
    @ObservedObject var manager: TunnelManager
    @EnvironmentObject private var l10n: L10n

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(l10n.t("logs.title"))
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(AppPalette.textSecondary)
                Spacer()
                Button(l10n.t("logs.clear")) { manager.logs.removeAll() }
                    .buttonStyle(QuietTextButtonStyle())
            }

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 3) {
                    if manager.logs.isEmpty {
                        Text(l10n.t("logs.empty"))
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(AppPalette.textTertiary)
                    } else {
                        ForEach(manager.logs) { entry in
                            Text(entry.text)
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundStyle(entry.isSuccess ? AppPalette.statusConnected : AppPalette.textSecondary)
                                .textSelection(.enabled)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                }
            }
            .frame(height: 110)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .background(AppPalette.inputBg)
    }
}

private struct EmptyHostsView: View {
    @EnvironmentObject private var l10n: L10n
    let onAddHost: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "server.rack")
                .font(.system(size: 28, weight: .light))
                .foregroundStyle(AppPalette.textTertiary)
            Text(l10n.t("empty.hosts_title"))
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(AppPalette.textPrimary)
            Text(l10n.t("empty.hosts_desc"))
                .font(.caption)
                .foregroundStyle(AppPalette.textSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 340)
            Button(l10n.t("empty.hosts_cta"), action: onAddHost)
                .buttonStyle(MossCompactButtonStyle())
                .padding(.top, 2)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - Reusable Micro-Components

private struct StatusDot: View {
    let status: TunnelStatus
    let size: CGFloat
    @State private var pulsing = false

    var body: some View {
        let color = AppPalette.statusColor(status)
        Circle()
            .fill(color)
            .frame(width: size, height: size)
            .shadow(color: status == .connected ? color.opacity(0.55) : .clear, radius: 4)
            .opacity(status == .connecting ? (pulsing ? 0.35 : 1.0) : 1.0)
            .onAppear { updatePulse() }
            .onChange(of: status) { _, _ in updatePulse() }
    }

    private func updatePulse() {
        if status == .connecting {
            withAnimation(.easeInOut(duration: 0.7).repeatForever(autoreverses: true)) {
                pulsing = true
            }
        } else {
            withAnimation(.default) {
                pulsing = false
            }
        }
    }
}

private struct RowIconButton: View {
    let systemName: String
    let isDestructive: Bool
    let helpText: String
    let action: () -> Void

    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(
                    hovering
                        ? (isDestructive ? AppPalette.statusError : AppPalette.textPrimary)
                        : AppPalette.textSecondary
                )
                .frame(width: 24, height: 24)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(
                            hovering
                                ? (isDestructive ? AppPalette.statusError.opacity(0.12) : AppPalette.textPrimary.opacity(0.07))
                                : Color.clear
                        )
                )
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help(helpText)
    }
}

private struct MossSwitch: View {
    @EnvironmentObject private var l10n: L10n
    let isOn: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack(alignment: isOn ? .trailing : .leading) {
                Capsule()
                    .fill(isOn ? AppPalette.mossSwitchOn : AppPalette.textPrimary.opacity(0.15))
                    .frame(width: 32, height: 18)

                Circle()
                    .fill(AppPalette.boneWhite)
                    .frame(width: 14, height: 14)
                    .shadow(color: .black.opacity(0.22), radius: 1.5, y: 0.5)
                    .padding(2)
            }
            .animation(.spring(response: 0.22, dampingFraction: 0.8), value: isOn)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isOn ? l10n.t("menu.stop_tunnel") : l10n.t("menu.start_tunnel"))
    }
}

private struct MossCompactButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 11.5, weight: .semibold))
            .foregroundStyle(AppPalette.boneWhite)
            .frame(height: 26)
            .padding(.horizontal, 12)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(AppPalette.mossFill.opacity(configuration.isPressed ? 0.82 : 1.0))
            )
    }
}

private struct QuietTextButtonStyle: ButtonStyle {
    @State private var hovering = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 11))
            .foregroundStyle(hovering ? AppPalette.textPrimary : AppPalette.textSecondary)
            .padding(.horizontal, 4)
            .padding(.vertical, 2)
            .background(
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(hovering ? AppPalette.textPrimary.opacity(0.06) : Color.clear)
            )
            .opacity(configuration.isPressed ? 0.7 : 1)
            .onHover { hovering = $0 }
    }
}

// MARK: - Sheets (Host Editor & Tunnel Editor)

struct HostEditorSheet: View {
    @EnvironmentObject private var l10n: L10n
    let initial: TargetHost?
    let existingHosts: [TargetHost]
    let onSave: (TargetHost) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var host: String = ""
    @State private var alias: String = ""
    @State private var defaultLocalHost: String = "127.0.0.1"
    @State private var defaultRemoteHost: String = "127.0.0.1"
    @State private var defaultAutoReconnect: Bool = true
    @State private var showAdvanced: Bool = false
    @State private var validationError: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(initial == nil ? l10n.t("host_sheet.add_title") : l10n.t("host_sheet.edit_title"))
                .font(.title3.weight(.semibold))

            Form {
                TextField(l10n.t("host_sheet.ssh_host"), text: $host, prompt: Text(l10n.t("host_sheet.ssh_host_prompt")))
                TextField(l10n.t("host_sheet.alias"), text: $alias, prompt: Text(l10n.t("host_sheet.alias_prompt")))

                DisclosureGroup(l10n.t("host_sheet.advanced"), isExpanded: $showAdvanced) {
                    Picker(l10n.t("host_sheet.default_local"), selection: $defaultLocalHost) {
                        Text("localhost").tag("localhost")
                        Text("127.0.0.1").tag("127.0.0.1")
                    }
                    .pickerStyle(.segmented)
                    TextField(l10n.t("host_sheet.default_remote"), text: $defaultRemoteHost, prompt: Text(l10n.t("host_sheet.default_remote_prompt")))
                    Toggle(l10n.t("host_sheet.default_reconnect"), isOn: $defaultAutoReconnect)
                }
            }
            .formStyle(.grouped)

            if let validationError {
                Text(validationError)
                    .font(.caption)
                    .foregroundStyle(AppPalette.statusError)
            }

            HStack {
                Spacer()
                Button(l10n.t("common.cancel")) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button(l10n.t("common.save")) {
                    let trimmedHost = host.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !trimmedHost.isEmpty else {
                        validationError = l10n.t("err.empty_host")
                        return
                    }
                    let isDuplicate = existingHosts.contains {
                        $0.host == trimmedHost && $0.id != initial?.id
                    }
                    if isDuplicate {
                        validationError = l10n.fmt("err.duplicate_host", trimmedHost)
                        return
                    }
                    let trimmedRemote = defaultRemoteHost.trimmingCharacters(in: .whitespacesAndNewlines)
                    let target = TargetHost(
                        id: initial?.id ?? UUID(),
                        host: trimmedHost,
                        alias: alias.trimmingCharacters(in: .whitespacesAndNewlines),
                        defaultLocalHost: defaultLocalHost,
                        defaultRemoteHost: trimmedRemote.isEmpty ? "127.0.0.1" : trimmedRemote,
                        defaultAutoReconnect: defaultAutoReconnect
                    )
                    onSave(target)
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
                .tint(AppPalette.moss)
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 440)
        .onAppear {
            if let initial {
                host = initial.host
                alias = initial.alias
                defaultLocalHost = (initial.defaultLocalHost == "localhost") ? "localhost" : "127.0.0.1"
                defaultRemoteHost = initial.defaultRemoteHost
                defaultAutoReconnect = initial.defaultAutoReconnect
                showAdvanced = (initial.defaultRemoteHost != "127.0.0.1") || !initial.defaultAutoReconnect
            }
        }
    }
}

struct TunnelEditorSheet: View {
    @EnvironmentObject private var l10n: L10n
    let initial: TunnelConfig?
    let hosts: [TargetHost]
    let defaultHost: TargetHost?
    let onSave: (TunnelConfig) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var name: String = ""
    @State private var sshHost: String = ""
    @State private var useCustomHost: Bool = false
    @State private var localHost: String = "127.0.0.1"
    @State private var localPort: String = ""
    @State private var remoteHost: String = "127.0.0.1"
    @State private var remotePort: String = ""
    @State private var samePort: Bool = true
    @State private var autoReconnect: Bool = true
    @State private var showAdvanced: Bool = false
    @State private var validationError: String?

    private let customHostSentinel = "__CUSTOM_HOST__"

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(initial == nil ? l10n.t("tunnel_sheet.add_title") : l10n.t("tunnel_sheet.edit_title"))
                .font(.title3.weight(.semibold))

            Form {
                if !hosts.isEmpty && !useCustomHost {
                    Picker(l10n.t("tunnel_sheet.target_host"), selection: Binding(
                        get: {
                            hosts.contains(where: { $0.host == sshHost }) ? sshHost : customHostSentinel
                        },
                        set: { newValue in
                            if newValue == customHostSentinel {
                                useCustomHost = true
                                sshHost = ""
                            } else {
                                sshHost = newValue
                                if initial == nil, let matched = hosts.first(where: { $0.host == newValue }) {
                                    localHost = (matched.defaultLocalHost == "localhost") ? "localhost" : "127.0.0.1"
                                    remoteHost = matched.defaultRemoteHost
                                    autoReconnect = matched.defaultAutoReconnect
                                }
                            }
                        }
                    )) {
                        ForEach(hosts) { h in
                            Text(h.alias.isEmpty ? h.host : "\(h.alias) (\(h.host))").tag(h.host)
                        }
                        Divider()
                        Text(l10n.t("tunnel_sheet.custom_host_option")).tag(customHostSentinel)
                    }
                } else {
                    HStack {
                        TextField(l10n.t("tunnel_sheet.ssh_host"), text: $sshHost, prompt: Text(l10n.t("host_sheet.ssh_host_prompt")))
                        if !hosts.isEmpty {
                            Button(l10n.t("tunnel_sheet.choose_existing")) {
                                useCustomHost = false
                                if let first = defaultHost ?? hosts.first {
                                    sshHost = first.host
                                }
                            }
                            .buttonStyle(.link)
                            .font(.caption)
                        }
                    }
                }

                if samePort {
                    TextField(l10n.t("tunnel_sheet.port"), text: $localPort, prompt: Text(l10n.t("tunnel_sheet.port_prompt")))
                } else {
                    TextField(l10n.t("tunnel_sheet.local_port"), text: $localPort, prompt: Text(l10n.t("tunnel_sheet.local_port_prompt")))
                    TextField(l10n.t("tunnel_sheet.remote_port"), text: $remotePort, prompt: Text(l10n.t("tunnel_sheet.remote_port_prompt")))
                }

                Toggle(l10n.t("tunnel_sheet.same_port_toggle"), isOn: $samePort)
                    .onChange(of: samePort) { _, isSame in
                        if !isSame && remotePort.isEmpty {
                            remotePort = localPort
                        }
                    }

                TextField(l10n.t("tunnel_sheet.name"), text: $name, prompt: Text(l10n.t("tunnel_sheet.name_prompt")))

                DisclosureGroup(l10n.t("host_sheet.advanced"), isExpanded: $showAdvanced) {
                    Picker(l10n.t("tunnel_sheet.local_host"), selection: $localHost) {
                        Text("localhost").tag("localhost")
                        Text("127.0.0.1").tag("127.0.0.1")
                    }
                    .pickerStyle(.segmented)
                    TextField(l10n.t("tunnel_sheet.remote_host"), text: $remoteHost, prompt: Text("127.0.0.1"))
                    Toggle(l10n.t("tunnel_sheet.auto_reconnect"), isOn: $autoReconnect)
                }
            }
            .formStyle(.grouped)

            if let validationError {
                Text(validationError)
                    .font(.caption)
                    .foregroundStyle(AppPalette.statusError)
            }

            HStack {
                Spacer()
                Button(l10n.t("common.cancel")) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button(l10n.t("common.save")) {
                    let trimmedHost = sshHost.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !trimmedHost.isEmpty else {
                        validationError = l10n.t("err.empty_host")
                        return
                    }
                    guard let lp = Int(localPort.trimmingCharacters(in: .whitespacesAndNewlines)),
                          (1...65535).contains(lp) else {
                        validationError = samePort ? l10n.t("err.port_range") : l10n.t("err.local_port_range")
                        return
                    }
                    let rp: Int
                    if samePort {
                        rp = lp
                    } else {
                        guard let parsedRP = Int(remotePort.trimmingCharacters(in: .whitespacesAndNewlines)),
                              (1...65535).contains(parsedRP) else {
                            validationError = l10n.t("err.remote_port_range")
                            return
                        }
                        rp = parsedRP
                    }
                    let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
                    let finalName = trimmedName.isEmpty
                        ? TunnelManager.defaultTunnelName(localPort: lp, remotePort: rp)
                        : trimmedName
                    let trimmedRemote = remoteHost.trimmingCharacters(in: .whitespacesAndNewlines)
                    let cfg = TunnelConfig(
                        id: initial?.id ?? UUID(),
                        name: finalName,
                        sshHost: trimmedHost,
                        localHost: localHost,
                        localPort: lp,
                        remoteHost: trimmedRemote.isEmpty ? "127.0.0.1" : trimmedRemote,
                        remotePort: rp,
                        autoReconnect: autoReconnect
                    )
                    onSave(cfg)
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
                .tint(AppPalette.moss)
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 450)
        .onAppear {
            if let initial {
                name = initial.name
                sshHost = initial.sshHost
                useCustomHost = !hosts.contains(where: { $0.host == initial.sshHost })
                localHost = (initial.localHost == "localhost") ? "localhost" : "127.0.0.1"
                localPort = String(initial.localPort)
                remoteHost = initial.remoteHost
                remotePort = String(initial.remotePort)
                samePort = (initial.localPort == initial.remotePort)
                autoReconnect = initial.autoReconnect
                showAdvanced = (initial.localHost != (defaultHost?.defaultLocalHost ?? "127.0.0.1"))
                    || (initial.remoteHost != "127.0.0.1")
                    || !initial.autoReconnect
            } else if let target = defaultHost ?? hosts.first {
                sshHost = target.host
                useCustomHost = false
                localHost = (target.defaultLocalHost == "localhost") ? "localhost" : "127.0.0.1"
                remoteHost = target.defaultRemoteHost
                autoReconnect = target.defaultAutoReconnect
                samePort = true
            } else {
                useCustomHost = true
                samePort = true
            }
        }
    }
}
