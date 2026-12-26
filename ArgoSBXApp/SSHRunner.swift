import Foundation
import Citadel
import Crypto
import NIOCore

enum SSHError: LocalizedError {
    case missingSecret
    case badPrivateKey

    var errorDescription: String? {
        switch self {
        case .missingSecret:
            return "还没填 SSH 密码/私钥，先编辑这台服务器补上。"
        case .badPrivateKey:
            return "私钥解析失败。支持未加密的 OpenSSH 格式 Ed25519 / RSA 私钥（以 -----BEGIN OPENSSH PRIVATE KEY----- 开头）。"
        }
    }
}

enum SSHRunner {
    private static func authMethod(server: ServerProfile, secret: String) throws -> SSHAuthenticationMethod {
        let trimmed = secret.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw SSHError.missingSecret }
        switch server.authType {
        case .password:
            return .passwordBased(username: server.username, password: secret)
        case .privateKey:
            if let key = try? Curve25519.Signing.PrivateKey(sshEd25519: trimmed) {
                return .ed25519(username: server.username, privateKey: key)
            }
            if let key = try? Insecure.RSA.PrivateKey(sshRsa: trimmed) {
                return .rsa(username: server.username, privateKey: key)
            }
            throw SSHError.badPrivateKey
        }
    }

    /// 连接服务器执行一条命令，输出实时回调（已去除 ANSI 颜色码）
    static func run(server: ServerProfile,
                    secret: String,
                    command: String,
                    onOutput: @MainActor @escaping (String) -> Void) async throws {
        let auth = try authMethod(server: server, secret: secret)
        var settings = SSHClientSettings(
            host: server.host,
            port: server.port,
            authenticationMethod: { auth },
            // v1 先接受任意 host key（类似首次 ssh 时点 yes）；
            // 后续版本可做指纹固定（TOFU）校验。
            hostKeyValidator: .acceptAnything()
        )
        settings.connectTimeout = .seconds(20)
        let client = try await SSHClient.connect(to: settings)
        do {
            let stream = try await client.executeCommandStream(command)
            for try await event in stream {
                let buffer: ByteBuffer
                switch event {
                case .stdout(let b): buffer = b
                case .stderr(let b): buffer = b
                }
                let text = String(decoding: buffer.readableBytesView, as: UTF8.self)
                let clean = stripANSI(text)
                if !clean.isEmpty {
                    await onOutput(clean)
                }
            }
        } catch {
            try? await client.close()
            throw error
        }
        try? await client.close()
    }

    private static func stripANSI(_ text: String) -> String {
        text.replacingOccurrences(
            of: "\u{1B}\\[[0-9;?]*[A-Za-z]",
            with: "",
            options: .regularExpression
        )
    }
}
