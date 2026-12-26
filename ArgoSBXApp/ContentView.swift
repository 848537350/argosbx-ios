import SwiftUI

struct ContentView: View {
    @EnvironmentObject var store: ServerStore
    @State private var editing: ServerProfile?
    @State private var showingAdd = false

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.background.ignoresSafeArea()
                if store.servers.isEmpty {
                    VStack(spacing: 14) {
                        Image(systemName: "server.rack")
                            .font(.system(size: 46))
                            .foregroundStyle(.purple.opacity(0.7))
                        Text("还没有服务器")
                            .font(.title3.bold())
                        Text("添加一台 VPS（比如甲骨文大阪），\n就能一键部署 argosbx 节点。")
                            .multilineTextAlignment(.center)
                            .foregroundStyle(.secondary)
                        Button {
                            showingAdd = true
                        } label: {
                            Label("添加服务器", systemImage: "plus")
                                .font(.headline)
                                .foregroundStyle(.white)
                                .padding(.horizontal, 22)
                                .padding(.vertical, 12)
                                .background(Theme.accent)
                                .clipShape(Capsule())
                        }
                    }
                    .padding()
                } else {
                    ScrollView {
                        VStack(spacing: 12) {
                            ForEach(store.servers) { server in
                                NavigationLink {
                                    DeployView(server: server)
                                } label: {
                                    HStack(spacing: 12) {
                                        Image(systemName: "server.rack")
                                            .font(.title2)
                                            .foregroundStyle(.purple)
                                            .frame(width: 44, height: 44)
                                            .background(Color.purple.opacity(0.12))
                                            .clipShape(RoundedRectangle(cornerRadius: 12))
                                        VStack(alignment: .leading, spacing: 3) {
                                            Text(server.name.isEmpty ? server.host : server.name)
                                                .font(.headline)
                                                .foregroundStyle(.primary)
                                            Text("\(server.username)@\(server.host):\(server.port)")
                                                .font(.caption.monospaced())
                                                .foregroundStyle(.secondary)
                                        }
                                        Spacer()
                                        Image(systemName: "chevron.right")
                                            .foregroundStyle(.secondary)
                                    }
                                    .padding(14)
                                    .background(Color.white.opacity(0.75))
                                    .clipShape(RoundedRectangle(cornerRadius: 18))
                                }
                                .contextMenu {
                                    Button {
                                        editing = server
                                    } label: {
                                        Label("编辑服务器", systemImage: "pencil")
                                    }
                                    Button(role: .destructive) {
                                        store.delete(server)
                                    } label: {
                                        Label("删除服务器", systemImage: "trash")
                                    }
                                }
                            }
                        }
                        .padding()
                    }
                }
            }
            .navigationTitle("我的服务器")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingAdd = true
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .font(.title3)
                    }
                }
            }
            .sheet(isPresented: $showingAdd) {
                ServerEditor(server: ServerProfile(), isNew: true)
            }
            .sheet(item: $editing) { server in
                ServerEditor(server: server, isNew: false)
            }
        }
    }
}

struct ServerEditor: View {
    @EnvironmentObject var store: ServerStore
    @Environment(\.dismiss) var dismiss

    @State var server: ServerProfile
    let isNew: Bool
    @State private var secret: String = ""
    @State private var portText: String = "22"
    @State private var testing = false
    @State private var testResult: String?

    var body: some View {
        NavigationStack {
            Form {
                Section("服务器") {
                    TextField("备注名，如 Oracle-JP 大阪", text: $server.name)
                    TextField("IP 或域名", text: $server.host)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                        .keyboardType(.URL)
                    HStack {
                        Text("SSH 端口")
                        Spacer()
                        TextField("22", text: $portText)
                            .keyboardType(.numberPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 80)
                    }
                    TextField("用户名，如 root / ubuntu", text: $server.username)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                }
                Section("登录方式") {
                    Picker("方式", selection: $server.authType) {
                        ForEach(AuthType.allCases) { type in
                            Text(type.title).tag(type)
                        }
                    }
                    .pickerStyle(.segmented)
                    if server.authType == .password {
                        SecureField("SSH 密码", text: $secret)
                    } else {
                        TextEditor(text: $secret)
                            .font(.caption.monospaced())
                            .frame(minHeight: 130)
                            .autocorrectionDisabled()
                            .textInputAutocapitalization(.never)
                        Text("粘贴未加密的 OpenSSH 私钥全文（Ed25519 / RSA）。凭据只存在本机钥匙串。")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                Section {
                    Button {
                        testConnection()
                    } label: {
                        HStack {
                            Text("测试连接")
                            Spacer()
                            if testing { ProgressView() }
                        }
                    }
                    .disabled(testing || server.host.isEmpty)
                    if let testResult {
                        Text(testResult)
                            .font(.caption)
                            .foregroundStyle(testResult.hasPrefix("✅") ? .green : .red)
                    }
                }
            }
            .navigationTitle(isNew ? "添加服务器" : "编辑服务器")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") { save() }
                        .disabled(server.host.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear {
                portText = String(server.port)
                if !isNew {
                    secret = store.secret(for: server)
                }
            }
        }
    }

    private func currentServer() -> ServerProfile {
        var s = server
        s.host = s.host.trimmingCharacters(in: .whitespaces)
        s.username = s.username.trimmingCharacters(in: .whitespaces)
        s.port = Int(portText) ?? 22
        if s.name.trimmingCharacters(in: .whitespaces).isEmpty {
            s.name = s.host
        }
        return s
    }

    private func save() {
        store.upsert(currentServer(), secret: secret)
        dismiss()
    }

    private func testConnection() {
        testing = true
        testResult = nil
        let s = currentServer()
        let sec = secret
        Task {
            do {
                var output = ""
                try await SSHRunner.run(server: s, secret: sec, command: "echo __OK__ && uname -a") { text in
                    output += text
                }
                await MainActor.run {
                    testing = false
                    testResult = output.contains("__OK__")
                        ? "✅ 连接成功：\(output.replacingOccurrences(of: "__OK__", with: "").trimmingCharacters(in: .whitespacesAndNewlines))"
                        : "⚠️ 连上了，但输出异常：\(output)"
                }
            } catch {
                await MainActor.run {
                    testing = false
                    testResult = "❌ \(error.localizedDescription)"
                }
            }
        }
    }
}
