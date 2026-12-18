import Cocoa
import Carbon
import ServiceManagement
import SwiftUI

class SettingsWindow: NSWindow {
    init() {
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: 440, height: 400),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        title = "Settings"
        isReleasedWhenClosed = false
        let host = NSHostingController(rootView: SettingsView(model: SettingsModel()))
        host.sizingOptions = .preferredContentSize // window grows/shrinks with the form
        contentViewController = host
        center()
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

// MARK: - SettingsView

/// System Settings–style grouped form.
// shortcut: an ObservableObject instead of @State because the Command Line
// Tools toolchain lacks the SwiftUI macro plugin; switch back if Xcode becomes required.
private final class SettingsModel: ObservableObject {
    @Published var launchAtLogin = SMAppService.mainApp.status == .enabled
    @Published var autoUpdate = SettingsStore.shared.autoCheckUpdates {
        didSet { SettingsStore.shared.autoCheckUpdates = autoUpdate }
    }
    @Published var status = ""
    @Published var statusColor = Color.secondary
}

private struct SettingsView: View {
    @ObservedObject var model: SettingsModel

    private let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.0.0"

    var body: some View {
        Form {
            Section("General") {
                Toggle("Launch at Login", isOn: Binding(get: { model.launchAtLogin }, set: setLoginItem))
                Toggle("Check for Updates Automatically", isOn: $model.autoUpdate)
            }

            Section("Shortcuts") {
                LabeledContent("Toggle Pin Mode") {
                    ShortcutField(id: .pin, message: "Couldn't register shortcut — it may conflict with macOS or another app.", onError: showError)
                        .fixedSize()
                }
                LabeledContent("Unpin All") {
                    ShortcutField(id: .unpin, message: "Couldn't register shortcut — it may duplicate the pin shortcut or conflict with macOS.", onError: showError)
                        .fixedSize()
                }
            }

            Section {
                LabeledContent("Version", value: version)
                LabeledContent("Made by") {
                    Link("Shakib", destination: URL(string: "https://github.com/iamshakibali")!)
                }
                LabeledContent("Updates") {
                    Button("Check for Updates…", action: checkForUpdates)
                }
                LabeledContent("Source Code") {
                    Link("View on GitHub", destination: URL(string: "https://github.com/iamshakibali/pin-top")!)
                }
            } header: {
                Text("About")
            } footer: {
                if !model.status.isEmpty {
                    Text(model.status).foregroundStyle(model.statusColor).frame(maxWidth: .infinity)
                }
            }
        }
        .formStyle(.grouped)
        .scrollDisabled(true)
        .frame(width: 440)
        .fixedSize(horizontal: false, vertical: true)
    }

    private func setLoginItem(_ on: Bool) {
        let service = SMAppService.mainApp
        Task { @MainActor in
            do {
                if on { try service.register() } else { try await service.unregister() }
            } catch {
                showError("Launch at Login failed: \(error.localizedDescription)")
            }
            // The system is the source of truth — always resync to it.
            model.launchAtLogin = service.status == .enabled
        }
    }

    private func checkForUpdates() {
        AppUpdater.shared.checkForUpdates { state in
            switch state {
            case .error: model.statusColor = .red
            case .upToDate: model.statusColor = .green
            default: model.statusColor = .secondary
            }
            model.status = state.displayText
        }
    }

    private func showError(_ text: String) {
        model.statusColor = .red
        model.status = text
    }
}

/// Wraps the AppKit recorder. Registers first, persists only on success; on
/// failure the manager keeps the old combo and the display is reset.
private struct ShortcutField: NSViewRepresentable {
    let id: HotKeyManager.HotKeyID
    let message: String
    let onError: (String) -> Void

    private var stored: HotKeyCombo {
        get { id == .pin ? SettingsStore.shared.hotkey : SettingsStore.shared.unpinHotkey }
        nonmutating set {
            if id == .pin { SettingsStore.shared.hotkey = newValue } else { SettingsStore.shared.unpinHotkey = newValue }
        }
    }

    func makeNSView(context: Context) -> HotKeyRecorderControl {
        let recorder = HotKeyRecorderControl(combo: stored)
        recorder.onComboChanged = { [weak recorder] combo in
            do {
                try HotKeyManager.shared.updateCombo(combo, for: id)
                stored = combo
            } catch {
                recorder?.setCombo(stored)
                onError(message)
            }
        }
        return recorder
    }

    func updateNSView(_ nsView: HotKeyRecorderControl, context: Context) {}
}

// MARK: - HotKeyRecorderControl

/// Click-to-record shortcut field. Click → "Press shortcut..." → keyDown with a
/// valid combo applies it live; Esc cancels; invalid combos show a hint and
/// keep recording. Becoming/resigning first responder drives recording state.
final class HotKeyRecorderControl: NSView {
    var onComboChanged: ((HotKeyCombo) -> Void)?

    private var combo: HotKeyCombo
    private var recording = false
    private let label = NSTextField(labelWithString: "")

    init(combo: HotKeyCombo) {
        self.combo = combo
        super.init(frame: NSRect(x: 0, y: 0, width: 120, height: 22))
        translatesAutoresizingMaskIntoConstraints = false
        wantsLayer = true
        layer?.cornerRadius = 6
        layer?.cornerCurve = .continuous
        layer?.borderWidth = 1

        label.alignment = .center
        label.font = .systemFont(ofSize: 12)
        label.frame = NSRect(x: 4, y: 3, width: 112, height: 16)
        addSubview(label)
        refreshLabel()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var intrinsicContentSize: NSSize { NSSize(width: 120, height: 22) }

    func setCombo(_ newCombo: HotKeyCombo) {
        combo = newCombo
        refreshLabel()
    }

    private func refreshLabel() {
        label.stringValue = recording ? "Press shortcut..." : combo.displayText
        needsDisplay = true
    }

    override var wantsUpdateLayer: Bool { true }

    // Resolve layer colors here, where the view's effective appearance is
    // current, so they follow light/dark mode.
    override func updateLayer() {
        // Subtle gray pill like System Settings' shortcut fields; accent ring while recording.
        layer?.backgroundColor = NSColor.quaternaryLabelColor.cgColor
        layer?.borderColor = recording
            ? NSColor.controlAccentColor.cgColor
            : NSColor.clear.cgColor
    }

    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        window?.makeFirstResponder(self)
    }

    override func becomeFirstResponder() -> Bool {
        recording = true
        refreshLabel()
        return true
    }

    override func resignFirstResponder() -> Bool {
        recording = false
        refreshLabel()
        return true
    }

    override func keyDown(with event: NSEvent) {
        guard recording else { return }
        // Esc cancels recording, keeping the previous combo.
        if event.keyCode == 53 {
            window?.makeFirstResponder(nil)
            return
        }
        let candidate = HotKeyCombo(
            keyCode: UInt32(event.keyCode),
            carbonModifiers: Self.carbonModifiers(from: event.modifierFlags)
        )
        guard HotKeyCombo.isValid(
            keyCode: candidate.keyCode,
            carbonModifiers: candidate.carbonModifiers
        ) else {
            label.stringValue = "Use ⌘, ⌥, or ⌃"
            return
        }
        combo = candidate
        refreshLabel()
        onComboChanged?(combo)
        window?.makeFirstResponder(nil)
    }

    static func carbonModifiers(from flags: NSEvent.ModifierFlags) -> UInt32 {
        var carbon: UInt32 = 0
        if flags.contains(.command) { carbon |= UInt32(cmdKey) }
        if flags.contains(.option) { carbon |= UInt32(optionKey) }
        if flags.contains(.control) { carbon |= UInt32(controlKey) }
        if flags.contains(.shift) { carbon |= UInt32(shiftKey) }
        return carbon
    }
}
