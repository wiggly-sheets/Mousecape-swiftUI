import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct AddCursorSheet: View {
    @Environment(\.dismiss) private var dismiss

    let existingIdentifiers: Set<String>
    let onAdd: (CapeCursor) -> Void

    private enum Mode: String, CaseIterable {
        case image = "Image"
        case draw = "Draw"
    }

    @State private var mode: Mode = .image
    @State private var selectedIdentifier = "com.apple.coregraphics.Arrow"
    @State private var useCustomIdentifier = false
    @State private var customIdentifier = "com.apple.cursor.99"

    @State private var imageData: Data?
    @State private var previewImage: NSImage?
    @State private var imageHotSpotX = 0.0
    @State private var imageHotSpotY = 0.0
    @State private var pointsWide = 32
    @State private var pointsHigh = 32

    @State private var gridSize = 32
    @State private var drawPixels: [[Pixel?]] = PixelImageIO.emptyGrid(32)
    @State private var drawHotSpotX = 0.0
    @State private var drawHotSpotY = 0.0

    private var roleIdentifiers: [String] {
        CursorLibrary.displayNames.keys.sorted {
            (CursorLibrary.displayNames[$0] ?? $0) < (CursorLibrary.displayNames[$1] ?? $1)
        }
    }

    private var chosenIdentifier: String {
        let raw = useCustomIdentifier ? customIdentifier : selectedIdentifier
        return raw.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var isDuplicate: Bool {
        !chosenIdentifier.isEmpty && existingIdentifiers.contains(chosenIdentifier)
    }

    private var hasContent: Bool {
        switch mode {
        case .image:
            return imageData != nil
        case .draw:
            return drawPixels.flatMap { $0 }.contains(where: { $0 != nil })
        }
    }

    private var canAdd: Bool {
        hasContent && !chosenIdentifier.isEmpty && !isDuplicate
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("Add Cursor")
                    .font(.title3.weight(.semibold))

                Picker("Role", selection: $selectedIdentifier) {
                    ForEach(roleIdentifiers, id: \.self) { identifier in
                        Text(CursorLibrary.displayNames[identifier] ?? identifier)
                            .tag(identifier)
                    }
                }
                .disabled(useCustomIdentifier)

                Toggle("Custom identifier", isOn: $useCustomIdentifier)
                if useCustomIdentifier {
                    TextField("Identifier", text: $customIdentifier)
                        .font(.callout.monospaced())
                }

                Picker("Source", selection: $mode) {
                    ForEach(Mode.allCases, id: \.self) { candidate in
                        Text(candidate.rawValue).tag(candidate)
                    }
                }
                .pickerStyle(.segmented)

                switch mode {
                case .image:
                    imageSource
                case .draw:
                    drawSource
                }

                if isDuplicate {
                    Label("This cape already has a cursor with that identifier.", systemImage: "exclamationmark.triangle.fill")
                        .font(.caption)
                        .foregroundStyle(.orange)
                }

                HStack {
                    Spacer()
                    Button("Cancel") {
                        dismiss()
                    }
                    .keyboardShortcut(.cancelAction)
                    Button("Add Cursor") {
                        add()
                    }
                    .keyboardShortcut(.defaultAction)
                    .disabled(!canAdd)
                }
            }
            .padding(20)
        }
        .frame(width: 500)
    }

    @ViewBuilder
    private var imageSource: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 8) {
                    Button("Choose Image\u{2026}") {
                        pickImage()
                    }
                    Text(imageData == nil ? "No image chosen." : "Static cursor, 1 frame. SVG and PNG, TIFF, JPEG, GIF, HEIC are supported.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                ZStack {
                    RoundedRectangle(cornerRadius: 8)
                        .fill(Color.secondary.opacity(0.12))
                    if let previewImage {
                        Image(nsImage: previewImage)
                            .resizable()
                            .scaledToFit()
                            .padding(8)
                    } else {
                        Image(systemName: "photo")
                            .foregroundStyle(.tertiary)
                    }
                }
                .frame(width: 84, height: 84)
            }

            Stepper("Hot Spot X: \(imageHotSpotX, format: .number)", value: $imageHotSpotX, in: 0...Double(max(pointsWide, 1)), step: 0.5)
            Stepper("Hot Spot Y: \(imageHotSpotY, format: .number)", value: $imageHotSpotY, in: 0...Double(max(pointsHigh, 1)), step: 0.5)
            Stepper("Points Wide: \(pointsWide)", value: $pointsWide, in: 1...1024)
            Stepper("Points High: \(pointsHigh)", value: $pointsHigh, in: 1...1024)
        }
    }

    @ViewBuilder
    private var drawSource: some View {
        VStack(alignment: .leading, spacing: 12) {
            Picker("Canvas Size", selection: $gridSize) {
                ForEach([16, 24, 32, 48, 64], id: \.self) { size in
                    Text("\(size)\u{00D7}\(size)").tag(size)
                }
            }
            .pickerStyle(.segmented)
            .onChange(of: gridSize) { _, newValue in
                drawPixels = PixelImageIO.emptyGrid(newValue)
                drawHotSpotX = 0
                drawHotSpotY = 0
            }

            PixelCanvasEditor(pixels: $drawPixels, hotSpotX: $drawHotSpotX, hotSpotY: $drawHotSpotY)
        }
    }

    private func pickImage() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image, .svg]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        guard panel.runModal() == .OK, let url = panel.url,
              let data = try? Data(contentsOf: url)
        else { return }

        let image: NSImage
        if url.pathExtension.lowercased() == "svg" {
            guard let rendered = PixelImageIO.renderedImage(fromSVGData: data, maxDimension: 1024) else { return }
            image = rendered
            imageData = PixelImageIO.pngData(from: rendered)
        } else {
            guard let loaded = NSImage(data: data) else { return }
            image = loaded
            imageData = data
        }
        previewImage = image
        imageHotSpotX = 0
        imageHotSpotY = 0
        let size = image.size
        if size.width > 0 {
            pointsWide = min(1024, max(1, Int(size.width.rounded())))
        }
        if size.height > 0 {
            pointsHigh = min(1024, max(1, Int(size.height.rounded())))
        }
    }

    private func add() {
        let displayName = CursorLibrary.displayNames[chosenIdentifier]
            ?? (chosenIdentifier as NSString).lastPathComponent
        let cursor: CapeCursor
        switch mode {
        case .image:
            guard let imageData else { return }
            cursor = CapeCursor(
                identifier: chosenIdentifier,
                displayName: displayName,
                frameCount: 1,
                frameDuration: 0,
                hotSpotX: min(max(imageHotSpotX, 0), Double(pointsWide)),
                hotSpotY: min(max(imageHotSpotY, 0), Double(pointsHigh)),
                pointsWide: pointsWide,
                pointsHigh: pointsHigh,
                representations: [imageData]
            )
        case .draw:
            guard let data = PixelImageIO.pngData(from: drawPixels, scale: 2) else { return }
            cursor = CapeCursor(
                identifier: chosenIdentifier,
                displayName: displayName,
                frameCount: 1,
                frameDuration: 0,
                hotSpotX: min(max(drawHotSpotX, 0), Double(gridSize)),
                hotSpotY: min(max(drawHotSpotY, 0), Double(gridSize)),
                pointsWide: gridSize,
                pointsHigh: gridSize,
                representations: [data]
            )
        }
        onAdd(cursor)
        dismiss()
    }
}
