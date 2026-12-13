import SwiftUI

struct EditView: View {
    @EnvironmentObject private var state: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var draft: Cape
    @State private var selectedIndex: Int

    init(cape: Cape) {
        _draft = State(initialValue: cape)
        let arrowIndex = cape.cursors.firstIndex(where: { $0.identifier == "com.apple.coregraphics.Arrow" }) ?? 0
        _selectedIndex = State(initialValue: cape.cursors.isEmpty ? 0 : arrowIndex)
    }

    private var selectedCursor: Binding<CapeCursor>? {
        guard draft.cursors.indices.contains(selectedIndex) else { return nil }
        return $draft.cursors[selectedIndex]
    }

    var body: some View {
        VStack(spacing: 0) {
            headerFields
            Divider()
            HStack(spacing: 0) {
                List(selection: $selectedIndex) {
                    ForEach(Array(draft.cursors.enumerated()), id: \.offset) { index, cursor in
                        HStack(spacing: 8) {
                            if let image = cursor.previewImage {
                                Image(nsImage: image)
                                    .resizable()
                                    .scaledToFit()
                                    .frame(width: 20, height: 20)
                            }
                            VStack(alignment: .leading, spacing: 1) {
                                Text(cursor.displayName)
                                    .lineLimit(1)
                                Text(cursor.identifier)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                        }
                        .tag(index)
                    }
                }
                .frame(width: 230)
                Divider()
                ScrollView {
                    if let cursor = selectedCursor {
                        cursorEditor(cursor)
                    } else {
                        Text("No cursors in this cape.")
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(16)
            }
            Divider()
            footerBar
        }
        .frame(width: 820, height: 540)
    }

    @ViewBuilder
    private var headerFields: some View {
        VStack(spacing: 8) {
            HStack(spacing: 12) {
                LabeledContent("Name") {
                    TextField("Cape name", text: $draft.name)
                        .frame(width: 200)
                }
                LabeledContent("Author") {
                    TextField("Author", text: $draft.author)
                        .frame(width: 160)
                }
                LabeledContent("Identifier") {
                    TextField("Identifier", text: $draft.identifier)
                        .font(.callout.monospaced())
                        .frame(width: 220)
                }
            }
            HStack {
                Toggle("HiDPI", isOn: $draft.hiDPI)
                Spacer()
                Text("Identifier must match the cape filename for the login daemon to reapply it.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(12)
    }

    @ViewBuilder
    private func cursorEditor(_ cursor: Binding<CapeCursor>) -> some View {
        let value = cursor.wrappedValue
        VStack(alignment: .leading, spacing: 14) {
            previewBox(for: cursor)
            sliderRow(label: "Hot Spot X", value: cursor.hotSpotX, in: 0...Double(max(value.pointsWide, 1)), step: 0.5, format: "%.1f")
            sliderRow(label: "Hot Spot Y", value: cursor.hotSpotY, in: 0...Double(max(value.pointsHigh, 1)), step: 0.5, format: "%.1f")
            HStack(spacing: 24) {
                Stepper("Points Wide: \(value.pointsWide)", value: cursor.pointsWide, in: 1...512)
                Stepper("Points High: \(value.pointsHigh)", value: cursor.pointsHigh, in: 1...512)
            }
            HStack(spacing: 24) {
                Stepper("Frames: \(value.frameCount)", value: cursor.frameCount, in: 1...24)
                Text(value.representations.count == 1 ? "1 representation" : "\(value.representations.count) representations")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            sliderRow(label: "Frame Duration", value: cursor.frameDuration, in: 0...0.5, step: 0.01, format: "%.2f s")
            if value.frameDuration == 0 {
                Text("Static cursor (duration 0).")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func previewBox(for cursor: Binding<CapeCursor>) -> some View {
        let value = cursor.wrappedValue
        ZStack {
            RoundedRectangle(cornerRadius: 10)
                .fill(Color.secondary.opacity(0.12))
            GeometryReader { geometry in
                if let image = value.previewImage {
                    Image(nsImage: image)
                        .resizable()
                        .scaledToFit()
                        .frame(width: geometry.size.width, height: geometry.size.height)
                }
                Circle()
                    .stroke(Color.red, lineWidth: 1.5)
                    .frame(width: 14, height: 14)
                    .position(
                        x: geometry.size.width * CGFloat(min(max(value.hotSpotX / Double(max(value.pointsWide, 1)), 0), 1)),
                        y: geometry.size.height * CGFloat(min(max(value.hotSpotY / Double(max(value.pointsHigh, 1)), 0), 1))
                    )
            }
            .padding(10)
        }
        .frame(height: 170)
    }

    @ViewBuilder
    private func sliderRow(label: String, value: Binding<Double>, in range: ClosedRange<Double>, step: Double, format: String) -> some View {
        HStack(spacing: 10) {
            Text(label)
                .frame(width: 110, alignment: .leading)
            Slider(value: value, in: range, step: step)
            Text(value.wrappedValue, format: .number.precision(.fractionLength(2)))
                .monospacedDigit()
                .frame(width: 64, alignment: .trailing)
        }
    }

    @ViewBuilder
    private var footerBar: some View {
        HStack {
            Spacer()
            Button("Cancel") {
                dismiss()
            }
            .keyboardShortcut(.cancelAction)
            Button("Save") {
                save()
            }
            .keyboardShortcut(.defaultAction)
        }
        .padding(12)
    }

    private func save() {
        do {
            try CursorLibrary.save(draft, to: draft.fileURL)
        } catch {
            state.alertMessage = error.localizedDescription
            return
        }
        let wasApplied = draft.identifier == state.appliedIdentifier
        state.reload()
        if wasApplied {
            _ = applyCapeAtPathReapply(draft.fileURL.path)
        }
        dismiss()
    }
}
