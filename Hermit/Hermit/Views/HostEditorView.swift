import SwiftUI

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
