import LocalAuthentication
import SwiftUI
import UniformTypeIdentifiers

/// Creates a new host, or edits an existing one when `host` is given.
///
/// The private key lives in this device's Keychain (it never syncs with the hosts in
/// iCloud Drive). When editing, the saved key is never shown: leave the field empty to
/// keep it, or paste a key to replace it — which is also how a host synced from another
/// device gets its key on this one.
struct HostEditorView: View {
    @Environment(DataStore.self) private var dataStore
    @Environment(\.dismiss) private var dismiss

    private let existingHost: Host?
    var onSaved: ((Host) -> Void)?

    @State private var displayName: String
    @State private var hostname: String
    @State private var port: String
    @State private var username: String
    @State private var privateKeyPEM = ""
    @State private var errorMessage: String?
    /// The saved key, once unlocked with Face ID / passcode for copying or sharing.
    @State private var unlockedKey: String?
    @State private var didCopyKey = false
    private let hasSavedKey: Bool

    init(host: Host? = nil, onSaved: ((Host) -> Void)? = nil) {
        existingHost = host
        self.onSaved = onSaved
        _displayName = State(initialValue: host?.displayName ?? "")
        _hostname = State(initialValue: host?.hostname ?? "")
        _port = State(initialValue: String(host?.port ?? 22))
        _username = State(initialValue: host?.username ?? "")
        hasSavedKey = host.map { KeychainManager.exists(key: $0.privateKeyRef) } ?? false
    }

    private var isEditing: Bool { existingHost != nil }

    private var portNumber: Int? {
        guard let value = Int(port.trimmingCharacters(in: .whitespaces)), (1...65535).contains(value) else {
            return nil
        }
        return value
    }

    private var canSave: Bool {
        !displayName.isEmpty && !hostname.isEmpty && !username.isEmpty && portNumber != nil
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Connection") {
                    TextField("Display Name", text: $displayName)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    TextField("Hostname", text: $hostname)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    TextField("Port", text: $port)
                        .keyboardType(.numberPad)
                    TextField("Username", text: $username)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }

                Section {
                    TextEditor(text: $privateKeyPEM)
                        .font(.system(.caption, design: .monospaced))
                        .frame(minHeight: 120)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                } header: {
                    Text("Private Key")
                } footer: {
                    Text(keyFooter)
                }

                if isEditing && hasSavedKey {
                    exportSection
                }

                if let error = errorMessage {
                    Section {
                        Text(error)
                            .foregroundStyle(.red)
                    }
                }
            }
            .navigationTitle(isEditing ? "Edit Host" : "New Host")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { saveHost() }
                        .disabled(!canSave)
                }
            }
        }
    }

    /// Copy or share (e.g. AirDrop) the saved key to set the host up on another device —
    /// keys don't sync. Locked behind Face ID / passcode.
    @ViewBuilder private var exportSection: some View {
        Section {
            if let unlockedKey {
                Button {
                    // Universal Clipboard carries this to your other devices; it
                    // expires so the key doesn't linger on the pasteboard.
                    UIPasteboard.general.setItems(
                        [[UTType.plainText.identifier: unlockedKey]],
                        options: [.expirationDate: Date().addingTimeInterval(120)]
                    )
                    didCopyKey = true
                } label: {
                    Label(didCopyKey ? "Copied — clears in 2 minutes" : "Copy Key",
                          systemImage: didCopyKey ? "checkmark" : "doc.on.doc")
                }
                ShareLink(item: unlockedKey, preview: SharePreview("\(displayName) private key")) {
                    Label("Share Key…", systemImage: "square.and.arrow.up")
                }
            } else {
                Button {
                    Task { await unlockKey() }
                } label: {
                    Label("Copy or Share Key…", systemImage: "key")
                }
            }
        } footer: {
            Text("To use this host on another device, copy the key (Universal Clipboard) or AirDrop it, then paste it into this host's key field there.")
        }
    }

    private func unlockKey() async {
        guard let existingHost else { return }
        let context = LAContext()
        var policyError: NSError?
        if context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &policyError) {
            do {
                guard try await context.evaluatePolicy(
                    .deviceOwnerAuthentication,
                    localizedReason: "Unlock the private key for \(existingHost.displayName)"
                ) else { return }
            } catch {
                return // Cancelled or failed: stay locked.
            }
        } else if (policyError as? LAError)?.code != .passcodeNotSet {
            errorMessage = policyError?.localizedDescription ?? "Couldn't verify your identity."
            return
        }
        // With no passcode set there's nothing to verify against, and the device
        // can already use the key — so allow it rather than locking the user out.
        do {
            let data = try KeychainManager.load(key: existingHost.privateKeyRef)
            unlockedKey = String(decoding: data, as: UTF8.self)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private var keyFooter: String {
        if !isEditing {
            return "Paste your PEM-encoded private key. It's stored in this device's Keychain and doesn't sync."
        }
        if hasSavedKey {
            return "A key is saved on this device. Leave this empty to keep it, or paste a new key to replace it."
        }
        return "No key on this device — hosts sync through iCloud, but keys stay on the device they were added on. Paste the key to connect from here."
    }

    private func saveHost() {
        guard let portNumber else {
            errorMessage = "Port must be a number from 1 to 65535."
            return
        }
        let pem = Self.normalizedKey(privateKeyPEM)

        // Reuse the host's existing Keychain slot so a replaced key overwrites the old one.
        var keyRef = existingHost?.privateKeyRef ?? ""
        if !pem.isEmpty {
            if keyRef.isEmpty {
                keyRef = "ssh-key-\(UUID().uuidString)"
            }
            do {
                // Keep the trailing newline OpenSSH keys end with.
                try KeychainManager.save(key: keyRef, data: Data((pem + "\n").utf8))
            } catch {
                errorMessage = error.localizedDescription
                return
            }
        }

        var host = existingHost ?? Host(displayName: displayName, hostname: hostname, username: username)
        host.displayName = displayName
        host.hostname = hostname.trimmingCharacters(in: .whitespaces)
        host.port = portNumber
        host.username = username.trimmingCharacters(in: .whitespaces)
        host.privateKeyRef = keyRef

        if isEditing {
            dataStore.updateHost(host)
        } else {
            dataStore.addHost(host)
        }
        onSaved?(host)
        dismiss()
    }

    /// Undo iOS Smart Punctuation, which turns the `-----` around BEGIN/END into
    /// em/en dashes as you type (`——-`) and corrupts the key. A PEM key is pure ASCII,
    /// so any such dash was a hyphen run: em dash = "--", en dash = "-".
    static func normalizedKey(_ text: String) -> String {
        text
            .replacingOccurrences(of: "\u{2014}", with: "--")
            .replacingOccurrences(of: "\u{2013}", with: "-")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
