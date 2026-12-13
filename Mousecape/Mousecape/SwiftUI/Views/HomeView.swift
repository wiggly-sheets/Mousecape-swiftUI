import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var state: AppState
    let cape: Cape

    @State private var showingEditor = false
    @State private var showingDeleteConfirm = false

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

                if state.appearanceEnabled {
                    Text("Applies save to the current appearance slot.")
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
