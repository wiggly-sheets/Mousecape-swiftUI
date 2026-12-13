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
                            in: 0.25...4,
                            step: 0.25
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
                    Picker(
                        "Light Mode",
                        selection: Binding(
                            get: { state.lightCursorStem },
                            set: { state.setLightCursorStem($0) }
                        )
                    ) {
                        Text("Same as Current").tag("")
                        ForEach(state.capes) { cape in
                            Text(cape.name).tag(cape.fileStem)
                        }
                    }
                    Picker(
                        "Dark Mode",
                        selection: Binding(
                            get: { state.darkCursorStem },
                            set: { state.setDarkCursorStem($0) }
                        )
                    ) {
                        Text("Same as Current").tag("")
                        ForEach(state.capes) { cape in
                            Text(cape.name).tag(cape.fileStem)
                        }
                    }
                    Text("The matching cape applies automatically when macOS switches appearance.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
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
}
