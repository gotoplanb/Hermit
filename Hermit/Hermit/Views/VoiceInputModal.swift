import SwiftUI

struct VoiceInputModal: View {
    @Binding var text: String
    @Environment(\.dismiss) private var dismiss
    @FocusState private var isFocused: Bool
    let onSend: (String) -> Void

    var body: some View {
        NavigationStack {
            ZStack(alignment: .bottomTrailing) {
                VStack {
                    TextEditor(text: $text)
                        .font(.body)
                        .focused($isFocused)
                        .padding()
                }

                if SuperWhisperProvider.isAvailable {
                    Button {
                        SuperWhisperProvider.openForTranscription()
                    } label: {
                        Label("Super Whisper", systemImage: "waveform")
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .padding(.trailing, 16)
                    .padding(.bottom, 16)
                }
            }
            .navigationTitle("Voice Input")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                // On a device with a vertical bar (the folded iPhone Duo's side strip),
                // Cancel and Send live there, beside the status icons, instead of in a
                // top bar that a long dictation scrolls out of reach. Elsewhere they
                // stay in the top bar as usual. Icons, since the strip's round buttons
                // are too narrow for "Cancel"; VoiceOver still reads the titles.
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", systemImage: "xmark") { dismiss() }
                }
                .preferringVerticalBar()
                ToolbarItem(placement: .confirmationAction) {
                    Button("Send", systemImage: "arrow.up") {
                        onSend(text)
                        dismiss()
                    }
                    .disabled(text.isEmpty)
                }
                .preferringVerticalBar()
            }
            .keepingNavigationBarVisible()
            .onAppear {
                isFocused = true
            }
        }
    }
}
