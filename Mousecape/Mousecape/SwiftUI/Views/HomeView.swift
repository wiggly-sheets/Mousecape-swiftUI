import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var state: AppState
    let cape: Cape

    @State private var showingEditor = false
    @State private var showingDeleteConfirm = false
    @Environment(\.colorScheme) private var colorScheme
    @State private var previewMode = "system"

    private var previewIsDark: Bool {
        previewMode == "dark" || (previewMode == "system" && colorScheme == .dark)
    }

    private var previewScheme: ColorScheme? {
        if previewMode == "light" { return .light }
        if previewMode == "dark" { return .dark }
        return nil
    }

    private var previewCape: Cape {
        if state.appearanceEnabled {
            let stem = previewIsDark ? state.darkCursorStem : state.lightCursorStem
            if !stem.isEmpty, let match = state.capes.first(where: { $0.fileStem == stem }) {
                return match
            }
        }
        return cape
    }

    private var isApplied: Bool {
        cape.identifier == state.appliedIdentifier
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .top, spacing: 20) {
                    previewBox
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 8) {
                            Text(cape.name)
                                .font(.title2.weight(.semibold))
                            if isApplied {
                                Label("Applied", systemImage: "checkmark.circle.fill")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(Color.accentColor)
                            }
                        }
                        Text(cape.author.isEmpty ? cape.identifier : "\(cape.author) \u{00B7} \(cape.identifier)")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .textSelection(.enabled)
                        Text(metaLine)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer(minLength: 8)
                        actionButtons
                    }
                }

                appearanceSection

                Divider()

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 92), spacing: 12)], spacing: 12) {
                    ForEach(previewCape.cursors) { cursor in
                        VStack(spacing: 4) {
                            if let image = cursor.previewImage {
                                Image(nsImage: image)
                                    .resizable()
                                    .scaledToFit()
                                    .frame(width: 36, height: 36)
                            } else {
                                Image(systemName: "cursorarrow.rays")
                                    .frame(width: 36, height: 36)
                                    .foregroundStyle(.tertiary)
                            }
                            Text(cursor.displayName)
                                .font(.caption2)
                                .lineLimit(2)
                                .multilineTextAlignment(.center)
                            Text("\(cursor.pointsWide)\u{00D7}\(cursor.pointsHigh)")
                                .font(.caption2)
                                .foregroundStyle(.tertiary)
                        }
                        .help(cursor.identifier)
                    }
                }
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .preferredColorScheme(previewScheme)
        }
        .sheet(isPresented: $showingEditor) {
            EditView(cape: cape)
        }
        .confirmationDialog(
            "Delete \(cape.name)?",
            isPresented: $showingDeleteConfirm,
            titleVisibility: .visible
        ) {
            Button("Delete", role: .destructive) {
                state.delete(cape)
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This removes the cape file from your library.")
        }
    }

    @ViewBuilder
    private var appearanceSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                Picker("Preview", selection: $previewMode) {
                    Text("System").tag("system")
                    Text("Light").tag("light")
                    Text("Dark").tag("dark")
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 180)
                if previewCape.fileStem != cape.fileStem {
                    Label("Previewing \(previewCape.name) \u{00B7} \(previewIsDark ? "Dark" : "Light") Mode", systemImage: "eye")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Toggle("Separate Light & Dark Cursors", isOn: Binding(
                get: { state.appearanceEnabled },
                set: { state.setAppearanceEnabled($0) }
            ))
            if state.appearanceEnabled {
                Picker("Light Mode", selection: Binding(
                    get: { state.lightCursorStem },
                    set: { state.setLightCursorStem($0) }
                )) {
                    Text("Same as Current").tag("")
                    ForEach(state.capes, id: \.fileStem) { candidate in
                        Text(candidate.name).tag(candidate.fileStem)
                    }
                }
                Picker("Dark Mode", selection: Binding(
                    get: { state.darkCursorStem },
                    set: { state.setDarkCursorStem($0) }
                )) {
                    Text("Same as Current").tag("")
                    ForEach(state.capes, id: \.fileStem) { candidate in
                        Text(candidate.name).tag(candidate.fileStem)
                    }
                }
            }
        }
    }

    private var metaLine: String {
        var parts = [String(format: "Version %.1f", cape.capeVersion), "\(cape.cursors.count) cursors"]
        if cape.hiDPI { parts.append("HiDPI") }
        return parts.joined(separator: " \u{00B7} ")
    }

    @ViewBuilder
    private var previewBox: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 10)
                .fill(Color.secondary.opacity(0.12))
            if let cursor = previewCape.arrowCursor {
                AnimatingCursorView(cursor: cursor)
                    .frame(width: 96, height: 96)
                    .padding(12)
            } else {
                Image(systemName: "cursorarrow.rays")
                    .font(.system(size: 40))
                    .foregroundStyle(.tertiary)
            }
        }
        .frame(width: 120, height: 120)
    }

    @ViewBuilder
    private var actionButtons: some View {
        HStack(spacing: 8) {
            Button("Apply") {
                state.apply(cape)
            }
            .disabled(isApplied)
            .keyboardShortcut(.return, modifiers: [.command])

            Button("Reset") {
                state.reset()
            }
            .disabled(state.appliedIdentifier == nil)

            Button("Edit\u{2026}") {
                showingEditor = true
            }

            Button("Export\u{2026}") {
                state.export(cape)
            }

            Button("Duplicate") {
                state.duplicate(cape)
            }

            Button("Delete", role: .destructive) {
                showingDeleteConfirm = true
            }
        }
        .controlSize(.regular)
    }
}
