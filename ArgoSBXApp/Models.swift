import Foundation
import Combine

enum AuthType: String, Codable, CaseIterable, Identifiable {
    case password
    case privateKey
    var id: String { rawValue }
    var title: String { self == .password ? "密码" : "私钥" }
}

struct ServerProfile: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var name: String = ""
    var host: String = ""
    var port: Int = 22
    var username: String = "root"
    var authType: AuthType = .password
}

struct ProtocolSetting: Codable, Equatable {
    var enabled: Bool = false
    var port: String = ""
}

struct ProtocolDef: Identifiable {
    let id: String          // 变量名，如 vlpt
    let name: String        // 显示名
    let group: String       // Sing-box / Xray
}

enum Protocols {
    static let singbox: [ProtocolDef] = [
        .init(id: "vmpt", name: "Vmess-ws", group: "Sing-box"),
        .init(id: "hypt", name: "Hysteria2", group: "Sing-box"),
        .init(id: "tupt", name: "Tuic", group: "Sing-box"),
        .init(id: "anpt", name: "AnyTLS", group: "Sing-box"),
        .init(id: "snpt", name: "Snell-v6", group: "Sing-box"),
        .init(id: "nvpt", name: "Naiveproxy", group: "Sing-box"),
        .init(id: "arpt", name: "Any-reality", group: "Sing-box"),
        .init(id: "sspt", name: "Shadowsocks-2022", group: "Sing-box"),
        .init(id: "sopt", name: "Socks5", group: "Sing-box"),
    ]
    static let xray: [ProtocolDef] = [
        .init(id: "vlpt", name: "Vless-tcp-reality", group: "Xray"),
        .init(id: "xhpt", name: "Vless-xhttp-reality", group: "Xray"),
        .init(id: "vxpt", name: "Vless-xhttp", group: "Xray"),
        .init(id: "vwpt", name: "Vless-ws", group: "Xray"),
        .init(id: "xupt", name: "Vless-xhttp-tls-UDP", group: "Xray"),
        .init(id: "xcpt", name: "Vless-xhttp-tls-TCP/UDP", group: "Xray"),
    ]
    static var all: [ProtocolDef] { singbox + xray }
}

struct DeployConfig: Codable, Equatable {
    var protocols: [String: ProtocolSetting] = [:]
    var uuid: String = ""
    var reym: String = ""
    var namePrefix: String = ""
    /// "off" = 不写 warp 变量；"" = warp="" 全局；其余为 s/x/s4 等组合
    var warp: String = "off"
    var subEnabled: Bool = false
    var subid: String = ""
    var subpt: String = ""
    /// "off" / "vmpt" / "vwpt"
    var argoMode: String = "off"
    var agn: String = ""
    var agk: String = ""
    var agqc: String = ""
    var cfip: String = ""
    var cdnym: String = ""
    var alns: Bool = false
    var hyjpt: String = ""
    var ippz: String = ""
    var oap: Bool = false
    var useWget: Bool = false

    func setting(_ id: String) -> ProtocolSetting { protocols[id] ?? ProtocolSetting() }
    var enabledCount: Int { protocols.values.filter { $0.enabled }.count }
}

final class ServerStore: ObservableObject {
    @Published var servers: [ServerProfile] = [] {
        didSet { saveServers() }
    }

    private let serversKey = "servers.v1"

    init() {
        if let data = UserDefaults.standard.data(forKey: serversKey),
           let decoded = try? JSONDecoder().decode([ServerProfile].self, from: data) {
            servers = decoded
        }
    }

    private func saveServers() {
        if let data = try? JSONEncoder().encode(servers) {
            UserDefaults.standard.set(data, forKey: serversKey)
        }
    }

    func upsert(_ server: ServerProfile, secret: String) {
        if let idx = servers.firstIndex(where: { $0.id == server.id }) {
            servers[idx] = server
        } else {
            servers.append(server)
        }
        Keychain.set(secret, for: server.id.uuidString)
    }

    func delete(_ server: ServerProfile) {
        servers.removeAll { $0.id == server.id }
        Keychain.delete(for: server.id.uuidString)
        UserDefaults.standard.removeObject(forKey: configKey(server.id))
    }

    func secret(for server: ServerProfile) -> String {
        Keychain.get(for: server.id.uuidString) ?? ""
    }

    private func configKey(_ id: UUID) -> String { "config.\(id.uuidString)" }

    func config(for server: ServerProfile) -> DeployConfig {
        guard let data = UserDefaults.standard.data(forKey: configKey(server.id)),
              let decoded = try? JSONDecoder().decode(DeployConfig.self, from: data)
        else { return DeployConfig() }
        return decoded
    }

    func saveConfig(_ config: DeployConfig, for server: ServerProfile) {
        if let data = try? JSONEncoder().encode(config) {
            UserDefaults.standard.set(data, forKey: configKey(server.id))
        }
    }
}
