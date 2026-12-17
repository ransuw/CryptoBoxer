import SwiftUI

@Observable
class Log {
    var message: String = ""
    var warning: String = ""
}

@main struct CryptoBoxerApp: App {
    @ObservedObject var cryptoBoxerManager = CryptoBoxerManager.shared
    @State private var log = Log()
    var body: some Scene {
        WindowGroup {
            Group {
                if cryptoBoxerManager.isKeySet {
                    FileCryptoView()
                } else {
                    PasswordView()
                }
            }
            .environment(log)
            .frame(width: 550, height: 400)
        }
        .windowResizability(.contentSize)
    }
}
