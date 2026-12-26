import Foundation

enum CommandBuilder {
    static let scriptURL = "https://raw.githubusercontent.com/yonggekkk/argosbx/main/argosbx.sh"

    private static func esc(_ value: String) -> String {
        value
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
            .replacingOccurrences(of: "$", with: "\\$")
            .replacingOccurrences(of: "`", with: "\\`")
    }

    /// 生成变量串，如 vlpt="" hypt="443" uuid="..."
    static func variables(_ config: DeployConfig) -> String {
        var parts: [String] = []
        for def in Protocols.all {
            let s = config.setting(def.id)
            if s.enabled {
                parts.append("\(def.id)=\"\(esc(s.port.trimmingCharacters(in: .whitespaces)))\"")
            }
        }
        func add(_ key: String, _ value: String) {
            let v = value.trimmingCharacters(in: .whitespaces)
            if !v.isEmpty { parts.append("\(key)=\"\(esc(v))\"") }
        }
        add("uuid", config.uuid)
        add("reym", config.reym)
        add("name", config.namePrefix)
        if config.warp != "off" {
            parts.append("warp=\"\(esc(config.warp))\"")
        }
        if config.subEnabled {
            parts.append("sub=\"y\"")
            add("subid", config.subid)
            add("subpt", config.subpt)
        }
        if config.argoMode != "off" {
            parts.append("argo=\"\(esc(config.argoMode))\"")
            add("agn", config.agn)
            add("agk", config.agk)
            add("agqc", config.agqc)
        }
        add("cfip", config.cfip)
        add("cdnym", config.cdnym)
        if config.alns { parts.append("alns=\"y\"") }
        add("hyjpt", config.hyjpt)
        add("ippz", config.ippz)
        if config.oap { parts.append("oap=\"y\"") }
        return parts.joined(separator: " ")
    }

    static func mainCommand(useWget: Bool) -> String {
        useWget
            ? "bash <(wget -qO- \(scriptURL))"
            : "bash <(curl -Ls \(scriptURL))"
    }

    /// 部署命令（无后缀）或 rep 命令（suffix = "rep"）
    static func deployCommand(_ config: DeployConfig, suffix: String? = nil) -> String {
        let vars = variables(config)
        let main = mainCommand(useWget: config.useWget)
        let base = vars.isEmpty ? main : "\(vars) \(main)"
        if let suffix { return "\(base) \(suffix)" }
        return base
    }

    /// 维护命令：list / res / upx / ups / upa / del
    static func maintenanceCommand(_ config: DeployConfig, action: String) -> String {
        "\(mainCommand(useWget: config.useWget)) \(action)"
    }

    /// 把命令包进 bash -lc，避免服务器默认 shell 不是 bash 时 <(...) 语法报错
    static func shellWrapped(_ command: String) -> String {
        let escaped = command.replacingOccurrences(of: "'", with: "'\\''")
        return "bash -lc '\(escaped)'"
    }

    // MARK: - 解析粘贴进来的命令

    static func parse(_ text: String) -> DeployConfig? {
        let pattern = #"([A-Za-z_][A-Za-z0-9_]*)\s*=\s*("[^"]*"|'[^']*'|[^\s]+)"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        let ns = text as NSString
        let matches = regex.matches(in: text, range: NSRange(location: 0, length: ns.length))
        guard !matches.isEmpty else { return nil }

        var vars: [String: String] = [:]
        for m in matches {
            let key = ns.substring(with: m.range(at: 1))
            var value = ns.substring(with: m.range(at: 2))
            if value.count >= 2,
               (value.hasPrefix("\"") && value.hasSuffix("\"")) ||
               (value.hasPrefix("'") && value.hasSuffix("'")) {
                value = String(value.dropFirst().dropLast())
            }
            value = value
                .replacingOccurrences(of: "\\\"", with: "\"")
                .replacingOccurrences(of: "\\$", with: "$")
                .replacingOccurrences(of: "\\`", with: "`")
                .replacingOccurrences(of: "\\\\", with: "\\")
            vars[key] = value
        }

        var config = DeployConfig()
        var found = false
        for def in Protocols.all {
            if let port = vars[def.id] {
                config.protocols[def.id] = ProtocolSetting(enabled: true, port: port)
                found = true
            }
        }
        func take(_ key: String) -> String? {
            if let v = vars[key] { found = true; return v }
            return nil
        }
        if let v = take("uuid") { config.uuid = v }
        if let v = take("reym") { config.reym = v }
        if let v = take("name") { config.namePrefix = v }
        if let v = vars["warp"] { config.warp = v; found = true }
        if let v = take("sub") {
            config.subEnabled = ["y", "yes", "true", "1"].contains(v.lowercased())
        }
        if let v = take("subid") { config.subid = v; config.subEnabled = true }
        if let v = take("subpt") { config.subpt = v; config.subEnabled = true }
        if let v = take("argo") {
            config.argoMode = (v == "vwpt") ? "vwpt" : "vmpt"
        }
        if let v = take("agn") { config.agn = v }
        if let v = take("agk") { config.agk = v }
        if let v = take("agqc") { config.agqc = v }
        if let v = take("cfip") { config.cfip = v }
        if let v = take("cdnym") { config.cdnym = v }
        if let v = take("alns") {
            config.alns = ["y", "yes", "true", "1"].contains(v.lowercased())
        }
        if let v = take("hyjpt") { config.hyjpt = v }
        if let v = take("ippz") { config.ippz = v }
        if let v = take("oap") {
            config.oap = ["y", "yes", "true", "1"].contains(v.lowercased())
        }
        config.useWget = text.contains("wget")
        return found ? config : nil
    }
}
