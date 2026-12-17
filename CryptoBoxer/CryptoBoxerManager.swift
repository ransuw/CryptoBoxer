import CryptoKit
import AppKit
import SwiftArgon2
import Combine

class CryptoBoxerManager: ObservableObject {
    @Published var isKeySet: Bool = false
    static let shared = CryptoBoxerManager()
    private var keyStore: SymmetricKey?
    
    func makeKey(password: String, salt: String, memorySize: Int, iterations: Int, parallelism: Int) async throws {
        let passwordData = Data(password.utf8)
        let saltData = Data(salt.utf8)
        
        let argon2 = try Argon2(params: Argon2Params(
            parallelism: UInt32(parallelism),
            tagLength: 32,
            memorySize: UInt32(memorySize),
            iterations:  UInt32(iterations),
            variant: .argon2id
        ))
        
        let keyData = try await argon2.compute(
            password: passwordData,
            salt: saltData
        )
        
        keyStore = SymmetricKey(data: keyData)
        isKeySet = true
    }
    
    func encrypt(data: Data) async throws -> Data {
        let sealedBox = try AES.GCM.seal(data, using: keyStore!)
        guard let combined = sealedBox.combined else {
            throw NSError(domain: "", code: 0, userInfo: [NSLocalizedDescriptionKey: "encryptの処理に失敗しました。"])
        }
        return combined
    }
    
    func decrypt(data: Data) async throws -> Data {
        do {
            let sealedBox = try AES.GCM.SealedBox(combined: data)
            return try AES.GCM.open(sealedBox, using: keyStore!)
        } catch {
            throw NSError(domain: "", code: 0, userInfo: [NSLocalizedDescriptionKey: "decryptの処理に失敗しました。"])
        }
    }
    
    func selectFolder() throws -> URL? {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.title = "保存先フォルダを選択してください"
        if panel.runModal() == .OK {
            return panel.url
        }
        return nil
    }
}
