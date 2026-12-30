import SwiftUI

struct PasswordView: View {
    @Environment(Log.self) private var shareLog
    @State private var password = ""
    @State private var repassword = ""
    @State private var iterations = 30
    @State private var salt = UserDefaults.standard.string(
        forKey: "lastUsedSalt"
    ) ?? "CryptoBoxerSalt"
    let memorySize = 65536
    let parallelism = 4
    @State private var isLoginProccessing = false
    @State private var isLeftButtonInvalid = false
    @State private var isRightButtonInvalid = true
    @State private var isButtonsInvalid = false
    
    var body: some View {
        VStack(spacing: 12) {
            SecureField("パスワードを入力してください", text: $password)
                .frame(width: 250)
                .onSubmit {
                    Task {
                        await setSecretKey()
                    }
                }
            SecureField("パスワード（再）を入力してください", text: $repassword)
                .frame(width: 250)
                .onSubmit {
                    Task {
                        await setSecretKey()
                    }
                }
            Button {
                Task {
                    await setSecretKey()
                }
            }
            label: {
                Label("を差し込む", systemImage: "key")
                    .font(.body.weight(.semibold))
                    .frame(minHeight: 18)
            }
            .buttonStyle(.bordered)
            .controlSize(.large)
            .disabled(password.isEmpty || repassword.isEmpty || salt.isEmpty || iterations.words.isEmpty || iterations < 1)
            Text(shareLog.message)
            HStack {
                Text("試行回数：")
                Button {
                    Task{
                        await upButton()
                    }
                }
                label: {
                    Text("▲")
                        .font(.body.weight(.semibold))
                        .frame(minHeight: 18)
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
                .keyboardShortcut(.upArrow, modifiers: [])
                Button {
                    Task{
                        await downButton()
                    }
                }
                label: {
                    Text("▼")
                        .font(.body.weight(.semibold))
                        .frame(minHeight: 18)
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
                .keyboardShortcut(.downArrow, modifiers: [])
                TextField(
                    "試行回数",
                    value: $iterations,
                    format: .number
                )
                .frame(width: 200)
                .disabled(true)
            }
            HStack {
                Text("ソルト：")
                Button {
                    Task{
                        await leftButton()
                    }
                }
                label: {
                    Text("◀︎")
                        .font(.body.weight(.semibold))
                        .frame(minHeight: 18)
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
                .disabled(isLeftButtonInvalid)
                .keyboardShortcut(.leftArrow, modifiers: [])
                Button {
                    Task{
                        await rightButton()
                    }
                }
                label: {
                    Text("▶︎")
                        .font(.body.weight(.semibold))
                        .frame(minHeight: 18)
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
                .disabled(isRightButtonInvalid)
                .keyboardShortcut(.rightArrow, modifiers: [])
                TextField("任意のソルトを入力してください。", text: $salt)
                    .frame(width: 200)
                    .onChange(of: salt) {
                        Task {
                            await saltButtonControl()
                        }
                    }
                    .disabled(!isButtonsInvalid)
                    .onSubmit {
                        Task {
                            await setSecretKey()
                        }
                    }
                Button {
                    Task{
                        await inputButton()
                    }
                }
                label: {
                    Text("クリア")
                        .font(.body.weight(.semibold))
                        .frame(minHeight: 18)
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
                .disabled(isButtonsInvalid)
                .keyboardShortcut(.delete, modifiers: [.command])
            }
            HStack {
                Text("メモリ使用量 (KiB)：\(memorySize)")
                Text("並列度：\(parallelism)")
            }
            Text("⚠️試行回数／ソルトを少しでも変更すると生成される🔑が完全に異なるものになります。")
            Text("⚠️ソルトには8バイト以上の文字列が必要になります。")
        }
        .padding()
        .disabled(isLoginProccessing)
    }
    
    private func setSecretKey() async {
        guard !password.isEmpty,
              !repassword.isEmpty,
              !salt.isEmpty,
              !iterations.words.isEmpty,
              iterations >= 1 else {
            shareLog.message = "パスワード／ソルトを入力してください。"
            return
        }
        guard password == repassword else {
            shareLog.message = "パスワードとパスワード（再）が一致しません。"
            return
        }
        guard salt.utf8.count >= 8 else {
            shareLog.message = "8バイト以上のソルトを入力してください。"
            return
        }
        await setSymmetricKey()
    }
    
    private func setSymmetricKey() async {
        do {
            isLoginProccessing = true
            defer { isLoginProccessing = false }
            shareLog.message = "🔑を設定しています。しばらくお待ちください。"
            try await CryptoBoxerManager.shared.makeKey(password: password, salt: salt, memorySize: memorySize, iterations:iterations, parallelism: parallelism)
            UserDefaults.standard.set(salt, forKey: "lastUsedSalt")
            password = ""
            repassword = ""
            shareLog.message = "🔑を差し込みました。"
        } catch {
            shareLog.message = "パスワードに誤りがあります。"
        }
    }
    
    private func upButton() async {
        iterations = min(iterations + 1, 50)
    }
    
    private func downButton() async {
        iterations = max(iterations - 1, 1)
    }
    
    private func leftButton() async {
        if (salt.utf8.count > 8 && !isButtonsInvalid){
            salt = String(salt.dropLast())
        }
    }
    
    let defaultSalt = "CryptoBoxerSalt"
    private func rightButton() async {
        let saltLength = salt.count
        let tmpSaltLength = defaultSalt.count
        if (saltLength < tmpSaltLength && !isButtonsInvalid) {
            salt = String(defaultSalt.prefix(saltLength + 1))
        }
    }
    
    private func saltButtonControl() async {
        if (!isButtonsInvalid) {
            let saltLength = salt.count
            let tmpSaltLength = defaultSalt.count
            if (saltLength == tmpSaltLength) {
                isRightButtonInvalid = true
            } else {
                isRightButtonInvalid = false
            }
            if (salt.utf8.count < 8) {
                isLeftButtonInvalid = true
            } else {
                isLeftButtonInvalid = false
            }
        }
    }
    
    private func inputButton() async {
        isLeftButtonInvalid = true
        isRightButtonInvalid = true
        isButtonsInvalid = true
        salt = ""
    }
}
