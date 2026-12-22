import AppKit
import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var state: AppState

    var body: some View {
        Form {
            Section("General") {
                Picker(
                    "Handedness",
                    selection: Binding(
                        get: { state.handedness },
                        set: { state.setHandedness($0) }
                    )
                ) {
                    ForEach(Handedness.allCases) { handedness in
                        Text(handedness.label).tag(handedness)
                    }
                }
                .pickerStyle(.segmented)

                LabeledContent("Cursor Scale") {
                    HStack(spacing: 10) {
                        Slider(
                            value: Binding(
                                get: { state.scale },
                                set: { state.setScale($0) }
                            ),
                            in: 0.5...4,
                            step: 0.05
                        )
                        Text(state.scale, format: .number.precision(.fractionLength(2)))
                            .monospacedDigit()
                            .frame(width: 44, alignment: .trailing)
                        Text("\u{00D7}")
                    }
                }

                Toggle(
                    "Launch menu-bar helper with app",
                    isOn: Binding(
                        get: { state.launchHelperWithApp },
                        set: { state.setLaunchHelper($0) }
                    )
                )

                Toggle(
                    "Show menu bar icon",
                    isOn: Binding(
                        get: { state.showMenuBarIcon },
                        set: { state.setShowMenuBarIcon($0) }
                    )
                )

                Button("Reset Cursors to macOS Default", role: .destructive) {
                    state.reset()
                }
            }

            Section("Appearance") {
                Toggle(
                    "Separate cursors for light and dark mode",
                    isOn: Binding(
                        get: { state.appearanceEnabled },
                        set: { state.setAppearanceEnabled($0) }
                    )
                )
                if state.appearanceEnabled {
                    LabeledContent("Light Mode", value: slotName(state.lightCursorStem))
                    LabeledContent("Dark Mode", value: slotName(state.darkCursorStem))
                    Text("Assign cursors in the main window: select a cape, then use its Light/Dark slot buttons.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text("The matching cape applies automatically when macOS switches appearance.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Section("Advanced") {
                Toggle(
                    "Cursor Shadow",
                    isOn: Binding(
                        get: { state.cursorShadow },
                        set: { state.setCursorShadow($0) }
                    )
                )
                Text("Adds a subtle drop shadow to applied cursors.")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Toggle(
                    "Pad Cursor Canvas",
                    isOn: Binding(
                        get: { state.padCursorCanvas },
                        set: { state.setPadCursorCanvas($0) }
                    )
                )
                Text("Pads small cursors to a 96\u{00D7}96 canvas (on by default on MacBook Neo).")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("Library") {
                LabeledContent("Capes Folder") {
                    Text(DirectoryLocations.capesDirectory.path)
                        .font(.callout)
                        .textSelection(.enabled)
                }
                HStack {
                    Button("Open in Finder") {
                        state.revealLibraryInFinder()
                    }
                    Button("Reload Library") {
                        state.reload()
                    }
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 460)
    }

    private func slotName(_ stem: String) -> String {
        guard !stem.isEmpty, let cape = state.capes.first(where: { $0.fileStem == stem }) else {
            return String(localized: "Same as Current")
        }
        return cape.name
    }
}
