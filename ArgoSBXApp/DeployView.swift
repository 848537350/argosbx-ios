import SwiftUI
import UIKit

struct DeployView: View {
    @EnvironmentObject var store: ServerStore
    let server: ServerProfile

    @State private var config = DeployConfig()
    @State private var loaded = false
    @State private var showingTerminal = false
    @State private var terminalTitle = ""
    @State private var output = ""
    @State private var running = false
    @State private var confirmDelete = false
    @State private var notice: String?
    @State private var editingServer = false

    private var command: String { CommandBuilder.deployCommand(config) }
    private var hasProtocol: Bool { config.enabledCount > 0 }

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
            ScrollView {
                VStack(spacing: 14) {
                    header
                    protocolCard(title: "Sing-box 协议", icon: "shippingbox", defs: Protocols.singbox)
                    protocolCard(title: "Xray 协议", icon: "bolt.horizontal", defs: Protocols.xray)
                    globalCard
                    advancedCard
                    commandCard
                    deployButton
                    maintenanceCard
                    Text("命令可滑动选择复制；也可以把生成器或别处的一键命令粘贴进来，点「解析并应用」，上面的协议开关和参数会自动打开并回填。点部署后 App 会 SSH 上服务器执行命令。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding()
            }
        }
        .navigationTitle(server.name.isEmpty ? server.host : server.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    editingServer = true
                } label: {
                    Image(systemName: "pencil.circle")
                }
            }
        }
        .onAppear {
            if !loaded {
                config = store.config(for: server)
                loaded = true
            }
        }
        .onChange(of: config) { _ in
            if loaded { store.saveConfig(config, for: server) }
        }
        .sheet(isPresented: $showingTerminal) {
            TerminalView(title: terminalTitle, output: $output, running: running)
                .interactiveDismissDisabled(running)
        }
        .sheet(isPresented: $editingServer) {
            ServerEditor(server: server, isNew: false)
        }
        .confirmationDialog("确定卸载 argosbx？节点会全部删除。",
                            isPresented: $confirmDelete,
                            titleVisibility: .visible) {
            Button("卸载", role: .destructive) {
                run(title: "卸载 argosbx",
                    command: CommandBuilder.maintenanceCommand(config, action: "del"))
            }
            Button("取消", role: .cancel) {}
        }
        .alert("提示", isPresented: Binding(
            get: { notice != nil },
            set: { if !$0 { notice = nil } }
        )) {
            Button("好", role: .cancel) {}
        } message: {
            Text(notice ?? "")
        }
    }

    // MARK: - 头部

    private var header: some View {
        HStack(spacing: 12) {
            Image(systemName: "server.rack")
                .font(.title)
                .foregroundStyle(.white)
                .frame(width: 52, height: 52)
                .background(Theme.accent)
                .clipShape(RoundedRectangle(cornerRadius: 14))
            VStack(alignment: .leading, spacing: 3) {
                Text(server.name.isEmpty ? server.host : server.name)
                    .font(.title3.bold())
                Text("\(server.username)@\(server.host):\(server.port)")
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(14)
        .background(Color.white.opacity(0.55))
        .clipShape(RoundedRectangle(cornerRadius: 18))
    }

    // MARK: - 协议

    private func protocolCard(title: String, icon: String, defs: [ProtocolDef]) -> some View {
        Card(title: title, icon: icon) {
            ForEach(defs) { def in
                HStack(spacing: 8) {
                    Toggle(isOn: bindingEnabled(def.id)) {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(def.name).font(.subheadline)
                            Text(def.id)
                                .font(.caption2.monospaced())
                                .foregroundStyle(.secondary)
                        }
                    }
                    .tint(.purple)
                    TextField("随机端口", text: bindingPort(def.id))
                        .keyboardType(.numberPad)
                        .multilineTextAlignment(.center)
                        .frame(width: 86)
                        .padding(.vertical, 7)
                        .background(Color.white.opacity(0.65))
                        .clipShape(RoundedRectangle(cornerRadius: 9))
                        .disabled(!config.setting(def.id).enabled)
                        .opacity(config.setting(def.id).enabled ? 1 : 0.45)
                }
                if def.id != defs.last?.id {
                    Divider().opacity(0.5)
                }
            }
        }
    }

    private func bindingEnabled(_ id: String) -> Binding<Bool> {
        Binding(
            get: { config.setting(id).enabled },
            set: { value in
                var s = config.setting(id)
                s.enabled = value
                config.protocols[id] = s
            }
        )
    }

    private func bindingPort(_ id: String) -> Binding<String> {
        Binding(
            get: { config.setting(id).port },
            set: { value in
                var s = config.setting(id)
                s.port = value.filter { $0.isNumber }
                config.protocols[id] = s
            }
        )
    }

    // MARK: - 全局参数

    private var globalCard: some View {
        Card(title: "全局参数", icon: "slider.horizontal.3") {
            FieldRow(label: "UUID 密码", variable: "uuid",
                     text: $config.uuid, placeholder: "留空随机生成")
            Divider().opacity(0.5)
            FieldRow(label: "Reality 域名", variable: "reym",
                     text: $config.reym, placeholder: "留空默认")
            Divider().opacity(0.5)
            FieldRow(label: "节点名称前缀", variable: "name",
                     text: $config.namePrefix, placeholder: "留空默认")
            Divider().opacity(0.5)
            HStack {
                VStack(alignment: .leading, spacing: 1) {
                    Text("WARP 出站").font(.subheadline)
                    Text("warp").font(.caption2.monospaced()).foregroundStyle(.secondary)
                }
                Spacer()
                Picker("WARP 出站", selection: $config.warp) {
                    Text("关闭").tag("off")
                    Text("全局 V4+V6").tag("")
                    Text("仅 Sing-box").tag("s")
                    Text("仅 Xray").tag("x")
                    Text("Sing-box IPv4").tag("s4")
                    Text("Sing-box IPv6").tag("s6")
                    Text("Xray IPv4").tag("x4")
                    Text("Xray IPv6").tag("x6")
                    Text("双核 IPv4").tag("s4x4")
                    Text("双核 IPv6").tag("s6x6")
                }
                .pickerStyle(.menu)
            }
            Divider().opacity(0.5)
            Toggle(isOn: $config.subEnabled) {
                VStack(alignment: .leading, spacing: 1) {
                    Text("订阅链接").font(.subheadline)
                    Text("sub").font(.caption2.monospaced()).foregroundStyle(.secondary)
                }
            }
            .tint(.purple)
            if config.subEnabled {
                FieldRow(label: "订阅密码", variable: "subid",
                         text: $config.subid, placeholder: "留空用 UUID")
                FieldRow(label: "订阅端口", variable: "subpt",
                         text: $config.subpt, placeholder: "留空随机",
                         keyboard: .numberPad)
            }
            Divider().opacity(0.5)
            HStack {
                VStack(alignment: .leading, spacing: 1) {
                    Text("Argo 隧道（CDN）").font(.subheadline)
                    Text("argo").font(.caption2.monospaced()).foregroundStyle(.secondary)
                }
                Spacer()
                Picker("Argo 隧道", selection: $config.argoMode) {
                    Text("关闭").tag("off")
                    Text("Vmess-ws").tag("vmpt")
                    Text("Vless-ws").tag("vwpt")
                }
                .pickerStyle(.menu)
            }
            if config.argoMode != "off" {
                FieldRow(label: "固定隧道域名", variable: "agn",
                         text: $config.agn, placeholder: "留空临时隧道")
                FieldRow(label: "固定隧道 Token", variable: "agk",
                         text: $config.agk, placeholder: "ey 开头")
                HStack {
                    VStack(alignment: .leading, spacing: 1) {
                        Text("隧道模式").font(.subheadline)
                        Text("agqc").font(.caption2.monospaced()).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Picker("隧道模式", selection: $config.agqc) {
                        Text("默认").tag("")
                        Text("TCP/UDP 双模式").tag("dual")
                        Text("TCP").tag("tcp")
                        Text("UDP (QUIC)").tag("udp")
                    }
                    .pickerStyle(.menu)
                }
                Text("域名和 Token 都填 = 固定隧道；都留空 = 临时隧道。记得同时打开上面对应的 \(config.argoMode == "vwpt" ? "Vless-ws" : "Vmess-ws") 协议。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    // MARK: - 高级选项

    private var advancedCard: some View {
        Card(title: "高级选项", icon: "wrench.and.screwdriver") {
            FieldRow(label: "CDN 优选 IP/域名", variable: "cfip",
                     text: $config.cfip, placeholder: "留空默认优选")
            Divider().opacity(0.5)
            FieldRow(label: "CF 解析域名", variable: "cdnym",
                     text: $config.cdnym, placeholder: "留空关闭")
            Divider().opacity(0.5)
            Toggle(isOn: $config.alns) {
                VStack(alignment: .leading, spacing: 1) {
                    Text("域名/IP 证书 TLS").font(.subheadline)
                    Text("alns").font(.caption2.monospaced()).foregroundStyle(.secondary)
                }
            }
            .tint(.purple)
            Divider().opacity(0.5)
            FieldRow(label: "HY2 端口跳跃", variable: "hyjpt",
                     text: $config.hyjpt, placeholder: "如 20000:30000")
            Divider().opacity(0.5)
            HStack {
                VStack(alignment: .leading, spacing: 1) {
                    Text("配置导出").font(.subheadline)
                    Text("ippz").font(.caption2.monospaced()).foregroundStyle(.secondary)
                }
                Spacer()
                Picker("配置导出", selection: $config.ippz) {
                    Text("自动").tag("")
                    Text("IPv4").tag("4")
                    Text("IPv6").tag("6")
                }
                .pickerStyle(.segmented)
                .frame(width: 170)
            }
            Divider().opacity(0.5)
            Toggle(isOn: $config.oap) {
                VStack(alignment: .leading, spacing: 1) {
                    Text("开放所有端口").font(.subheadline)
                    Text("oap").font(.caption2.monospaced()).foregroundStyle(.secondary)
                }
            }
            .tint(.purple)
            Divider().opacity(0.5)
            Toggle(isOn: $config.useWget) {
                VStack(alignment: .leading, spacing: 1) {
                    Text("用 wget 拉脚本").font(.subheadline)
                    Text("服务器没有 curl 时打开").font(.caption2).foregroundStyle(.secondary)
                }
            }
            .tint(.purple)
        }
    }

    // MARK: - 命令预览与部署

    private var commandCard: some View {
        Card(title: "部署命令预览", icon: "terminal") {
            Text(command)
                .font(.caption.monospaced())
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(10)
                .background(Color.black.opacity(0.85))
                .foregroundStyle(Color.green.opacity(0.95))
                .clipShape(RoundedRectangle(cornerRadius: 12))
            HStack(spacing: 10) {
                Button {
                    UIPasteboard.general.string = command
                    notice = "命令已复制。"
                } label: {
                    Label("复制命令", systemImage: "doc.on.doc")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                Button {
                    parseClipboard()
                } label: {
                    Label("解析并应用", systemImage: "wand.and.stars")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
            }
            if !hasProtocol {
                Label("至少选一个协议才能部署", systemImage: "exclamationmark.triangle.fill")
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
        }
    }

    private var deployButton: some View {
        Button {
            run(title: "一键部署", command: command)
        } label: {
            HStack {
                if running { ProgressView().tint(.white) }
                Text(running ? "执行中…" : "一键部署")
                    .font(.headline)
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 15)
            .background(hasProtocol && !running ? Theme.accent
                        : LinearGradient(colors: [.gray.opacity(0.6), .gray.opacity(0.6)],
                                         startPoint: .leading, endPoint: .trailing))
            .clipShape(RoundedRectangle(cornerRadius: 16))
        }
        .disabled(!hasProtocol || running)
    }

    // MARK: - 维护

    private var maintenanceCard: some View {
        Card(title: "维护（已装过 argosbx 的服务器）", icon: "gearshape.2") {
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                maintenanceButton("查看节点", "list.bullet.rectangle", "list")
                maintenanceButton("重启服务", "arrow.clockwise", "res")
                maintenanceButton("更新 Xray 内核", "arrow.up.circle", "upx")
                maintenanceButton("更新 Sing-box 内核", "arrow.up.circle", "ups")
                maintenanceButton("更新 Argo 内核", "arrow.up.circle", "upa")
                Button {
                    run(title: "调整并更新（rep）",
                        command: CommandBuilder.deployCommand(config, suffix: "rep"))
                } label: {
                    Label("调整并更新（rep）", systemImage: "slider.horizontal.2.square")
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.bordered)
                .disabled(!hasProtocol || running)
            }
            Button(role: .destructive) {
                confirmDelete = true
            } label: {
                Label("卸载 argosbx（del）", systemImage: "trash")
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.bordered)
            .disabled(running)
        }
    }

    private func maintenanceButton(_ title: String, _ icon: String, _ action: String) -> some View {
        Button {
            run(title: title,
                command: CommandBuilder.maintenanceCommand(config, action: action))
        } label: {
            Label(title, systemImage: icon)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
        }
        .buttonStyle(.bordered)
        .disabled(running)
    }

    // MARK: - 执行

    private func parseClipboard() {
        guard let text = UIPasteboard.general.string, !text.isEmpty else {
            notice = "剪贴板是空的，先复制一条一键命令再点解析。"
            return
        }
        if let parsed = CommandBuilder.parse(text) {
            config = parsed
            notice = "已解析并回填上面的开关和参数，确认没问题再部署。"
        } else {
            notice = "没解析出 argosbx 变量，检查一下复制的命令对不对。"
        }
    }

    private func run(title: String, command: String) {
        terminalTitle = title
        output = "$ \(command)\n\n正在连接 \(server.username)@\(server.host):\(server.port) …\n"
        running = true
        showingTerminal = true
        let secret = store.secret(for: server)
        Task {
            do {
                try await SSHRunner.run(
                    server: server,
                    secret: secret,
                    command: CommandBuilder.shellWrapped(command)
                ) { text in
                    output += text
                }
                await MainActor.run {
                    output += "\n\n✅ 执行结束。节点信息在上面的输出里，长按可复制。"
                    running = false
                }
            } catch {
                await MainActor.run {
                    output += "\n\n❌ 出错：\(error.localizedDescription)"
                    running = false
                }
            }
        }
    }
}

struct TerminalView: View {
    @Environment(\.dismiss) var dismiss
    let title: String
    @Binding var output: String
    let running: Bool

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                ScrollView {
                    Text(output)
                        .font(.caption.monospaced())
                        .foregroundStyle(Color.green.opacity(0.95))
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding()
                        .id("bottom")
                }
                .background(Color.black)
                .onChange(of: output) { _ in
                    proxy.scrollTo("bottom", anchor: .bottom)
                }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("关闭") { dismiss() }
                        .disabled(running)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    HStack(spacing: 14) {
                        if running { ProgressView() }
                        Button {
                            UIPasteboard.general.string = output
                        } label: {
                            Image(systemName: "doc.on.doc")
                        }
                    }
                }
            }
        }
    }
}
