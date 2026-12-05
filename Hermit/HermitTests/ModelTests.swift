import Testing
import Foundation
@testable import Hermit

@Suite("Model Codable Tests")
struct ModelTests {
    @Test func hostRoundTrip() throws {
        let host = Host(
            displayName: "Test Mac",
            hostname: "192.168.1.1",
            port: 22,
            username: "dev",
            privateKeyRef: "key-ref-123"
        )
        let data = try JSONEncoder.hermit.encode(host)
        let decoded = try JSONDecoder.hermit.decode(Host.self, from: data)
        #expect(decoded.displayName == host.displayName)
        #expect(decoded.hostname == host.hostname)
        #expect(decoded.port == host.port)
        #expect(decoded.username == host.username)
        #expect(decoded.privateKeyRef == host.privateKeyRef)
    }

    @Test func sessionRoundTrip() throws {
        let session = Session(
            displayName: "claude-session",
            hostID: UUID(),
            tmuxSessionName: "claude"
        )
        let data = try JSONEncoder.hermit.encode(session)
        let decoded = try JSONDecoder.hermit.decode(Session.self, from: data)
        #expect(decoded.displayName == session.displayName)
        #expect(decoded.tmuxSessionName == session.tmuxSessionName)
    }

    @Test func sessionWithNilTmux() throws {
        let session = Session(displayName: "raw-shell", hostID: UUID())
        let data = try JSONEncoder.hermit.encode(session)
        let decoded = try JSONDecoder.hermit.decode(Session.self, from: data)
        #expect(decoded.tmuxSessionName == nil)
    }
}

@Suite("Host Editor Tests")
struct HostEditorTests {
    @Test func normalizedKeyUndoesSmartDashes() {
        // What iOS Smart Punctuation makes of a typed "-----BEGIN ... KEY-----".
        let typed = "\u{2014}\u{2014}-BEGIN OPENSSH PRIVATE KEY\u{2014}\u{2014}-\nb3Bl\n\u{2014}\u{2013}\u{2014}END OPENSSH PRIVATE KEY\u{2014}\u{2014}-\n\n"
        #expect(HostEditorView.normalizedKey(typed)
                == "-----BEGIN OPENSSH PRIVATE KEY-----\nb3Bl\n-----END OPENSSH PRIVATE KEY-----")
    }

    @Test func normalizedKeyLeavesPlainKeysAlone() {
        let key = "-----BEGIN OPENSSH PRIVATE KEY-----\nabc+/=\n-----END OPENSSH PRIVATE KEY-----"
        #expect(HostEditorView.normalizedKey(key) == key)
    }
}
