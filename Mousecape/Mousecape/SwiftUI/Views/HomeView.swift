import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var state: AppState
    let cape: Cape

    @State private var showingEditor = false
    @State private var showingDeleteConfirm = false

    private var isApplied: Bool {
        cape.identifier == state.appliedIdentifier
    }

    private var lightSlotCape: Cape? {
        state.capes.first(where: { $0.fileStem == state.lightCursorStem })
    }

    private var darkSlotCape: Cape? {
        state.capes.first(where: { $0.fileStem == state.darkCursorStem })
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if state.pointerColorCustomized {
                    pointerColorWarning
                }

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

                if state.appearanceEnabled {
                    HStack(spacing: 12) {
                        slotCard(title: "Light Mode", assigned: lightSlotCape, isDark: false)
                        slotCard(title: "Dark Mode", assigned: darkSlotCape, isDark: true)
                    }
                    Text("Applying a cape also saves it to the slot for the current appearance.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Divider()

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 92), spacing: 12)], spacing: 12) {
                    ForEach(cape.cursors) { cursor in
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

    private var pointerColorWarning: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
            VStack(alignment: .leading, spacing: 4) {
                Text("Pointer colour customisation is overriding Mousecape")
                    .font(.callout.weight(.semibold))
                Text("macOS is using a custom pointer colour, which overrides cape artwork in most apps and can make cursors appear only over the Dock. Reset Pointer Fill Colour and Pointer Outline Colour to Default in Accessibility \u{203A} Display to use the cape everywhere.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Button("Open Accessibility Display\u{2026}") {
                    state.openPointerColorSettings()
                }
                .controlSize(.small)
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color.orange.opacity(0.12)))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.orange.opacity(0.35)))
    }

    private var metaLine: String {
        var parts = [String(format: "Version %.1f", cape.capeVersion), "\(cape.cursors.count) cursors"]
        if cape.hiDPI { parts.append("HiDPI") }
        return parts.joined(separator: " \u{00B7} ")
    }

    @ViewBuilder
    private func slotCard(title: LocalizedStringKey, assigned: Cape?, isDark: Bool) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            ZStack {
                RoundedRectangle(cornerRadius: 8)
                    .fill(isDark ? Color.black : Color.white)
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.primary.opacity(0.15)))
                if let cursor = assigned?.arrowCursor {
                    AnimatingCursorView(cursor: cursor)
                        .frame(width: 44, height: 44)
                } else {
                    Image(systemName: "cursorarrow.rays")
                        .foregroundStyle(.secondary)
                }
            }
            .frame(height: 64)
            HStack(spacing: 6) {
                Text(title)
                    .font(.caption.weight(.semibold))
                Spacer()
                if assigned != nil {
                    Button {
                        if isDark { state.setDarkCursorStem("") } else { state.setLightCursorStem("") }
                    } label: {
                        Label("Clear assignment", systemImage: "xmark.circle.fill")
                            .labelStyle(.iconOnly)
                    }
                    .buttonStyle(.plain)
                    .help("Clear assignment")
                }
            }
            Text(assigned?.name ?? "Same as Current")
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Button("Use Selected") {
                if isDark { state.setDarkCursorStem(cape.fileStem) } else { state.setLightCursorStem(cape.fileStem) }
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .frame(maxWidth: .infinity)
            .disabled(assigned?.fileStem == cape.fileStem)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color.secondary.opacity(isDark ? 0.10 : 0.05)))
    }


    @ViewBuilder
    private var previewBox: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 10)
                .fill(Color.secondary.opacity(0.12))
            if let cursor = cape.arrowCursor {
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
