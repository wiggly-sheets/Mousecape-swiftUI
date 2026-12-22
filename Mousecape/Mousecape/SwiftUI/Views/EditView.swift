import MousecapeEngine
import SwiftUI

struct EditView: View {
    @EnvironmentObject private var state: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var draft: Cape
    @State private var selectedIndex: Int
    @State private var showingAddCursor = false
    @State private var showingPixelEditor = false
    @State private var isSaving = false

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
        .sheet(isPresented: $showingAddCursor) {
            AddCursorSheet(existingIdentifiers: Set(draft.cursors.map(\.identifier))) { cursor in
                draft.cursors.append(cursor)
                selectedIndex = draft.cursors.count - 1
            }
        }
        .sheet(isPresented: $showingPixelEditor) {
            if let cursor = selectedCursor {
                PixelEditSheet(cursor: cursor.wrappedValue) { data, width, height, hotX, hotY in
                    cursor.wrappedValue.representations = [data]
                    cursor.wrappedValue.frameCount = 1
                    cursor.wrappedValue.frameDuration = 0
                    cursor.wrappedValue.pointsWide = width
                    cursor.wrappedValue.pointsHigh = height
                    cursor.wrappedValue.hotSpotX = min(max(hotX, 0), Double(width))
                    cursor.wrappedValue.hotSpotY = min(max(hotY, 0), Double(height))
                }
            }
        }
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
                        .disabled(true)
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
            HStack {
                Button("Edit Pixels\u{2026}") {
                    showingPixelEditor = true
                }
                .disabled(value.representations.count != 1 || value.frameCount != 1)
                .help(value.representations.count == 1 && value.frameCount == 1 ? "Draw this cursor pixel by pixel." : "Pixel editing needs a single-frame cursor.")
                Text("Drag on the preview to set the hot spot.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
            }
            sliderRow(label: "Hot Spot X", value: cursor.hotSpotX, in: 0...Double(max(value.pointsWide, 1)), step: 0.5, format: "%.1f")
            sliderRow(label: "Hot Spot Y", value: cursor.hotSpotY, in: 0...Double(max(value.pointsHigh, 1)), step: 0.5, format: "%.1f")
            HStack(spacing: 24) {
                Stepper("Points Wide: \(value.pointsWide)", value: cursor.pointsWide, in: 1...1024)
                Stepper("Points High: \(value.pointsHigh)", value: cursor.pointsHigh, in: 1...1024)
            }
            HStack(spacing: 24) {
                Stepper("Frames: \(value.frameCount)", value: cursor.frameCount, in: 1...Int(MCMaxFrameCount))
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
                let imageSize = CGSize(width: max(value.pointsWide, 1), height: max(value.pointsHigh, 1))
                let fitted = fittedRect(imageSize: imageSize, in: geometry.size)
                let fractionX = CGFloat(min(max(value.hotSpotX / Double(max(value.pointsWide, 1)), 0), 1))
                let fractionY = CGFloat(min(max(value.hotSpotY / Double(max(value.pointsHigh, 1)), 0), 1))
                let hotX = fitted.minX + fitted.width * fractionX
                let hotY = fitted.minY + fitted.height * fractionY

                ZStack {
                    if value.previewImage != nil {
                        AnimatingCursorView(cursor: value)
                            .frame(width: fitted.width, height: fitted.height)
                            .position(x: fitted.midX, y: fitted.midY)
                    }
                    Rectangle()
                        .fill(Color.red.opacity(0.4))
                        .frame(width: fitted.width, height: 1)
                        .position(x: fitted.midX, y: hotY)
                    Rectangle()
                        .fill(Color.red.opacity(0.4))
                        .frame(width: 1, height: fitted.height)
                        .position(x: hotX, y: fitted.midY)
                    Circle()
                        .stroke(Color.red, lineWidth: 1.5)
                        .frame(width: 14, height: 14)
                        .position(x: hotX, y: hotY)
                }
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { gesture in
                            setHotSpot(at: gesture.location, in: fitted, cursor: cursor)
                        }
                )
                .help("Drag to set the hot spot")
            }
            .padding(10)
        }
        .frame(height: 170)
    }

    private func fittedRect(imageSize: CGSize, in size: CGSize) -> CGRect {
        guard imageSize.width > 0, imageSize.height > 0 else {
            return CGRect(origin: .zero, size: size)
        }
        let scale = min(size.width / imageSize.width, size.height / imageSize.height)
        let width = imageSize.width * scale
        let height = imageSize.height * scale
        return CGRect(x: (size.width - width) / 2, y: (size.height - height) / 2, width: width, height: height)
    }

    private func setHotSpot(at point: CGPoint, in rect: CGRect, cursor: Binding<CapeCursor>) {
        guard rect.width > 0, rect.height > 0 else { return }
        let fractionX = min(max(Double((point.x - rect.minX) / rect.width), 0), 1)
        let fractionY = min(max(Double((point.y - rect.minY) / rect.height), 0), 1)
        var updated = cursor.wrappedValue
        updated.hotSpotX = fractionX * Double(max(updated.pointsWide, 1))
        updated.hotSpotY = fractionY * Double(max(updated.pointsHigh, 1))
        cursor.wrappedValue = updated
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
            Button("Add Cursor\u{2026}") {
                showingAddCursor = true
            }
            Spacer()
            if isSaving {
                ProgressView()
                    .controlSize(.small)
                Text("Saving\u{2026}")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Button("Cancel") {
                dismiss()
            }
            .keyboardShortcut(.cancelAction)
            .disabled(isSaving)
            Button("Save") {
                save()
            }
            .keyboardShortcut(.defaultAction)
            .disabled(isSaving)
        }
        .padding(12)
    }

    private func save() {
        guard !isSaving else { return }
        isSaving = true
        let capeToSave = draft
        let url = draft.fileURL
        Task {
            do {
                try await Task.detached(priority: .userInitiated) {
                    try CursorLibrary.save(capeToSave, to: url)
                }.value
            } catch {
                state.alertMessage = error.localizedDescription
                isSaving = false
                return
            }
            let wasApplied = capeToSave.identifier == state.appliedIdentifier
            state.reload()
            if wasApplied {
                _ = applyCapeAtPathReapply(url.path)
            }
            isSaving = false
            dismiss()
        }
    }
}
