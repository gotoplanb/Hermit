import SwiftUI

struct SettingsView: View {
    @Environment(DataStore.self) private var dataStore
    @Environment(\.dismiss) private var dismiss
    @State private var settings = AppSettings.load()
    @State private var showingAbout = false
    @State private var showingNewHost = false
    @State private var editingHost: Host?
    @State private var hostPendingDeletion: Host?

    var body: some View {
        NavigationStack {
            Form {
                hostsSection

                Section("Voice Provider") {
                    Picker("Provider", selection: $settings.voiceProvider) {
                        Text("None").tag(VoiceProvider.none)
                        Text("Super Whisper").tag(VoiceProvider.superWhisper)
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: settings.voiceProvider) { _, _ in
                        settings.save()
                    }
                }

                Section("iCloud Sync") {
                    HStack {
                        Label {
                            Text("iCloud Drive")
                        } icon: {
                            Image(systemName: dataStore.iCloudAvailable ? "checkmark.icloud" : "xmark.icloud")
                                .foregroundStyle(dataStore.iCloudAvailable ? .green : .secondary)
                        }
                        Spacer()
                        Text(dataStore.iCloudAvailable ? "Syncing" : "Unavailable")
                            .foregroundStyle(.secondary)
                    }

                    if dataStore.iCloudAvailable {
                        Text("Your sessions and hosts sync automatically across all devices signed into the same iCloud account. Private keys stay in each device's Keychain and don't sync.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        Text("Sign in to iCloud in Settings to sync data across devices. Data is stored locally until iCloud is available.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                Section {
                    Button("About Hermit") {
                        showingAbout = true
                    }
                }
            }
            .navigationTitle("Settings")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .sheet(isPresented: $showingAbout) {
                AboutView()
            }
            .sheet(isPresented: $showingNewHost) {
                HostEditorView()
            }
            .sheet(item: $editingHost) { host in
                HostEditorView(host: host)
            }
            .confirmationDialog(
                "Delete \(hostPendingDeletion?.displayName ?? "host")?",
                isPresented: Binding(
                    get: { hostPendingDeletion != nil },
                    set: { if !$0 { hostPendingDeletion = nil } }
                ),
                titleVisibility: .visible,
                presenting: hostPendingDeletion
            ) { host in
                Button("Delete Host", role: .destructive) {
                    dataStore.deleteHost(host)
                }
            } message: { host in
                let count = dataStore.sessions(for: host).count
                let hasKey = dataStore.hasKey(for: host)
                let parts = (count > 0 ? ["its \(count) session\(count == 1 ? "" : "s")"] : [])
                    + (hasKey ? ["its private key on this device"] : [])
                if !parts.isEmpty {
                    Text("This also removes \(parts.joined(separator: " and ")).")
                }
            }
        }
    }

    private var hostsSection: some View {
        Section("Hosts") {
            ForEach(dataStore.hosts) { host in
                Button { editingHost = host } label: {
                    HostRow(host: host)
                }
                .foregroundStyle(.primary)
                .swipeActions {
                    Button("Delete", role: .destructive) {
                        hostPendingDeletion = host
                    }
                }
            }
            Button {
                showingNewHost = true
            } label: {
                Label("Add Host", systemImage: "plus")
            }
        }
    }
}

private struct HostRow: View {
    @Environment(DataStore.self) private var dataStore
    let host: Host

    var body: some View {
        let hasKey = dataStore.hasKey(for: host)
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(host.displayName)
                Text(verbatim: "\(host.username)@\(host.hostname)\(host.port == 22 ? "" : ":\(host.port)")")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if !hasKey {
                    Label("No key on this device", systemImage: "key.slash")
                        .font(.caption)
                        .foregroundStyle(.orange)
                }
            }
            Spacer()
            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .contentShape(Rectangle())
    }
}
