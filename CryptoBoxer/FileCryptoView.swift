import SwiftUI
import UniformTypeIdentifiers

private enum CryptoType: String, CaseIterable {
    case none
    case encrypt
    case decrypt
}

struct FileCryptoView: View {
    @Environment(Log.self) private var shareLog
    @State private var cryptoType: CryptoType = .none
    @State private var isImporterPresented: Bool = false
    @State private var isTargeted: Bool = false
    @State private var isProcessing: Bool = false
    @State private var exportPath: URL? = nil
    
    var body: some View {
        VStack(spacing: 12) {
            Text(shareLog.message)
            Text(shareLog.warning)
                .foregroundColor(.red)
            Button {
                Task {
                    do {
                        exportPath = try CryptoBoxerManager.shared.selectFolder()
                        guard exportPath != nil else {
                            shareLog.message = "書き出し先フォルダが選択されていません。選択してください。"
                            shareLog.warning = ""
                            return
                        }
                        shareLog.message = "書き出し先フォルダを設定しました。"
                        shareLog.warning = ""
                    } catch {
                        shareLog.message = "書き出し先フォルダの選択に失敗しました。"
                        shareLog.warning = error.localizedDescription
                    }
                }
            } label: {
                Label("書き出し先フォルダ設定", systemImage: "folder.badge.plus")
                    .font(.body.weight(.semibold))
                    .frame(minHeight: 18)
            }
            .buttonStyle(.bordered)
            .controlSize(.large)
            .keyboardShortcut("f", modifiers: [])
            if let exportPath {
                Text(exportPath.path)
            }
            Picker("", selection: $cryptoType) {
                Text("未選択").tag(CryptoType.none)
                Text("ファイルの暗号化").tag(CryptoType.encrypt)
                Text("ファイルの復号化").tag(CryptoType.decrypt)
            }
            .pickerStyle(.segmented)
            .controlSize(.large)
            .font(.body.weight(.semibold))
            .background {
                Group {
                    Button("") { cryptoType = .none }
                        .keyboardShortcut("n", modifiers: [])
                    Button("") { cryptoType = .encrypt }
                        .keyboardShortcut("e", modifiers: [])
                    Button("") { cryptoType = .decrypt }
                        .keyboardShortcut("d", modifiers: [])
                }
                .hidden()
            }
            Button {
                isImporterPresented = true
            } label: {
                Label("ファイルを選択", systemImage: "doc.badge.plus")
                    .font(.body.weight(.semibold))
                    .frame(minHeight: 18)
            }
            .buttonStyle(.bordered)
            .controlSize(.large)
            .disabled(exportPath == nil || cryptoType == .none)
            .keyboardShortcut("s", modifiers: [])
            .fileImporter(
                isPresented: $isImporterPresented,
                allowedContentTypes: [.data],
                allowsMultipleSelection: true
            ) { result in
                switch result {
                case .success(let urls):
                    Task {
                        await convertFiles(urls: urls)
                    }
                case .failure(let error):
                    shareLog.message = "画像の選択に失敗しました。"
                    shareLog.warning = error.localizedDescription
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .dropDestination(for: URL.self) { urls, location in
            Task {
                await convertFiles(urls: urls)
            }
            return true
        } isTargeted: { targeted in
            isTargeted = targeted
        }
        .overlay {
            if (isTargeted) {
                Rectangle()
                    .stroke(
                        cryptoType == .encrypt ? .red : .green,
                        style: StrokeStyle(
                            lineWidth: 5,
                            dash: [7, 3]
                        )
                    )
            }
        }
    }
    
    private func convertFiles(urls: [URL]) async {
        guard !isProcessing else {
            return
        }
        guard exportPath != nil else {
            shareLog.message = "書き出し先フォルダを選択してください。"
            shareLog.warning = ""
            return
        }
        guard cryptoType != .none else {
            shareLog.message = "暗号化の種類を選択してください。"
            shareLog.warning = ""
            return
        }
        
        isProcessing = true
        defer {
            isProcessing = false
        }
        do {
            for url in urls {
                try await convertFile(importFile: url)
            }
            shareLog.message = "ファイルの変換が終了しました。フォルダを確認してください。"
            shareLog.warning = ""
        } catch {
            shareLog.message = "ファイルの変換に失敗しました。"
            shareLog.warning = error.localizedDescription
        }
    }
    
    private func convertFile(importFile: URL) async throws {
        guard let exportPath = exportPath else {
            throw NSError(
                domain: "", code: 0, userInfo: [NSLocalizedDescriptionKey: "書き出し先フォルダを選択してください。"]
            )
        }
        do {
            let importPath = importFile.deletingLastPathComponent()
            guard importPath != exportPath else {
                throw NSError(
                    domain: "", code: 0, userInfo: [NSLocalizedDescriptionKey: "ファイルと書き出し先のフォルダのパスが同じです。別の書き出し先を指定してください。"]
                )
            }
            
            let canAccess = importFile.startAccessingSecurityScopedResource()
            defer {
                if canAccess {
                    importFile.stopAccessingSecurityScopedResource()
                }
            }
            let data = try Data(contentsOf: importFile)
            let crypt: Data
            switch cryptoType{
            case .none:
                return
            case .encrypt:
                crypt = try await CryptoBoxerManager.shared.encrypt(data: data)
            case .decrypt:
                crypt = try await CryptoBoxerManager.shared.decrypt(data: data)
            }
            
            let newName = importFile.lastPathComponent
            var exportFile = exportPath.appendingPathComponent(newName)
            let fileName = importFile.deletingPathExtension().lastPathComponent
            let fileExtension = importFile.pathExtension
            
            var count = 1
            while FileManager.default.fileExists(atPath: exportFile.path) {
                let numberedName = "\(fileName)(\(count)).\(fileExtension)"
                exportFile = exportPath.appendingPathComponent(numberedName)
                count += 1
            }
            
            try crypt.write(to: exportFile)
        } catch {
            throw error
        }
    }
}
