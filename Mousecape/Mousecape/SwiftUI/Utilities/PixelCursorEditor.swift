import AppKit
import SwiftUI

struct Pixel: Hashable {
    var red: UInt8
    var green: UInt8
    var blue: UInt8
    var alpha: UInt8

    var color: NSColor {
        NSColor(calibratedRed: CGFloat(red) / 255, green: CGFloat(green) / 255, blue: CGFloat(blue) / 255, alpha: CGFloat(alpha) / 255)
    }

    init(red: UInt8, green: UInt8, blue: UInt8, alpha: UInt8) {
        self.red = red
        self.green = green
        self.blue = blue
        self.alpha = alpha
    }

    init(_ color: NSColor) {
        let rgb = color.usingColorSpace(.deviceRGB) ?? color
        red = UInt8(round(min(max(rgb.redComponent, 0), 1) * 255))
        green = UInt8(round(min(max(rgb.greenComponent, 0), 1) * 255))
        blue = UInt8(round(min(max(rgb.blueComponent, 0), 1) * 255))
        alpha = UInt8(round(min(max(rgb.alphaComponent, 0), 1) * 255))
    }
}

enum PixelImageIO {
    static func emptyGrid(_ grid: Int) -> [[Pixel?]] {
        Array(repeating: Array<Pixel?>(repeating: nil, count: grid), count: grid)
    }

    static func emptyGrid(rows: Int, cols: Int) -> [[Pixel?]] {
        Array(repeating: Array<Pixel?>(repeating: nil, count: cols), count: rows)
    }

    static func pixels(from image: NSImage, grid: Int) -> [[Pixel?]] {
        pixels(from: image, width: grid, height: grid)
    }

    static func pixels(from image: NSImage, width: Int, height: Int) -> [[Pixel?]] {
        var result = emptyGrid(rows: height, cols: width)
        guard width > 0, height > 0,
              let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil),
              let context = CGContext(
                  data: nil,
                  width: width,
                  height: height,
                  bitsPerComponent: 8,
                  bytesPerRow: width * 4,
                  space: CGColorSpaceCreateDeviceRGB(),
                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
              ),
              let dataPointer = context.data
        else { return result }

        context.interpolationQuality = .medium
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
        let bytes = dataPointer.bindMemory(to: UInt8.self, capacity: width * height * 4)
        for row in 0..<height {
            let sourceRow = height - 1 - row
            for column in 0..<width {
                let offset = (sourceRow * width + column) * 4
                let alpha = Int(bytes[offset + 3])
                guard alpha >= 10 else { continue }
                func unpremultiplied(_ value: UInt8) -> UInt8 {
                    UInt8(min(255, Int(value) * 255 / alpha))
                }
                result[row][column] = Pixel(
                    red: unpremultiplied(bytes[offset]),
                    green: unpremultiplied(bytes[offset + 1]),
                    blue: unpremultiplied(bytes[offset + 2]),
                    alpha: UInt8(alpha)
                )
            }
        }
        return result
    }

    static func pngData(from pixels: [[Pixel?]], scale: Int) -> Data? {
        let rows = pixels.count
        let cols = pixels.first?.count ?? 0
        guard rows > 0, cols > 0, scale > 0,
              let context = CGContext(
                  data: nil,
                  width: cols * scale,
                  height: rows * scale,
                  bitsPerComponent: 8,
                  bytesPerRow: cols * scale * 4,
                  space: CGColorSpaceCreateDeviceRGB(),
                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
              )
        else { return nil }

        context.clear(CGRect(x: 0, y: 0, width: cols * scale, height: rows * scale))
        for row in 0..<rows {
            for column in 0..<cols {
                guard let pixel = pixels[row][column], pixel.alpha > 0 else { continue }
                context.setFillColor(pixel.color.cgColor)
                context.fill(CGRect(
                    x: column * scale,
                    y: (rows - 1 - row) * scale,
                    width: scale,
                    height: scale
                ))
            }
        }
        guard let cgImage = context.makeImage() else { return nil }
        return NSBitmapImageRep(cgImage: cgImage).representation(using: .png, properties: [:])
    }

    static func pngData(from image: NSImage) -> Data? {
        guard let tiff = image.tiffRepresentation,
              let rep = NSBitmapImageRep(data: tiff)
        else { return nil }
        return rep.representation(using: .png, properties: [:])
    }

    static func renderedImage(fromSVGData data: Data, maxDimension: CGFloat) -> NSImage? {
        guard let svg = NSImage(data: data) else { return nil }
        var intrinsic = svg.size
        if intrinsic.width <= 0 || intrinsic.height <= 0 {
            intrinsic = NSSize(width: 300, height: 300)
        }
        let scale = maxDimension / max(intrinsic.width, intrinsic.height)
        let targetSize = NSSize(width: intrinsic.width * scale, height: intrinsic.height * scale)
        let rendered = NSImage(size: targetSize)
        rendered.lockFocus()
        svg.draw(in: NSRect(origin: .zero, size: targetSize))
        rendered.unlockFocus()
        return rendered
    }
}

enum PixelTool: String, CaseIterable {
    case pencil
    case eraser
    case fill
    case eyedropper
    case hotspot

    var label: String {
        switch self {
        case .pencil: return "Pencil"
        case .eraser: return "Eraser"
        case .fill: return "Fill"
        case .eyedropper: return "Eyedropper"
        case .hotspot: return "Hot Spot"
        }
    }

    var systemImage: String {
        switch self {
        case .pencil: return "pencil.tip"
        case .eraser: return "eraser"
        case .fill: return "paintbucket"
        case .eyedropper: return "eyedropper"
        case .hotspot: return "scope"
        }
    }

    var hint: String {
        switch self {
        case .pencil: return "Drag to paint pixels."
        case .eraser: return "Drag to erase pixels."
        case .fill: return "Click a region to flood-fill it with the selected color."
        case .eyedropper: return "Click a pixel to pick its color. Click empty space to pick transparent."
        case .hotspot: return "Click or drag to place the hot spot."
        }
    }
}

struct PixelCanvasEditor: View {
    @Binding var pixels: [[Pixel?]]
    @Binding var hotSpotX: Double
    @Binding var hotSpotY: Double

    @State private var tool: PixelTool = .pencil
    @State private var selectedColor: NSColor = .black
    @State private var customColor = Color.black
    @State private var undoStack: [[[Pixel?]]] = []
    @State private var painting = false
    @State private var toolConsumed = false

    private var rows: Int { pixels.count }
    private var cols: Int { pixels.first?.count ?? 0 }
    private var shapeKey: String { "\(rows)x\(cols)" }

    private let swatches: [NSColor] = [
        .black, .white, .red, .orange, .yellow, .green, .cyan, .blue, .purple, .magenta,
        .systemGray, .brown,
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                ForEach(PixelTool.allCases, id: \.self) { candidate in
                    Button {
                        tool = candidate
                        toolConsumed = false
                    } label: {
                        Label(candidate.label, systemImage: candidate.systemImage)
                    }
                    .buttonStyle(.bordered)
                    .tint(tool == candidate ? .accentColor : nil)
                    .help(candidate.label)
                }
                Spacer()
                Button {
                    undo()
                } label: {
                    Label("Undo", systemImage: "arrow.uturn.backward")
                }
                .disabled(undoStack.isEmpty)
                .help("Undo")
                Button("Clear") {
                    pushUndo()
                    pixels = PixelImageIO.emptyGrid(rows: rows, cols: cols)
                }
                .help("Clear all pixels")
            }

            canvas
                .onChange(of: shapeKey) { _, _ in
                    undoStack = []
                    toolConsumed = false
                }

            HStack(spacing: 8) {
                ForEach(Array(swatches.enumerated()), id: \.offset) { index, color in
                    Button {
                        select(color)
                    } label: {
                        Circle()
                            .fill(Color(nsColor: color))
                            .frame(width: 18, height: 18)
                            .overlay(Circle().stroke(Color.primary.opacity(0.2), lineWidth: 1))
                            .overlay {
                                if Pixel(selectedColor) == Pixel(color) {
                                    Circle().stroke(Color.accentColor, lineWidth: 2)
                                }
                            }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(swatchLabel(color))
                    .help("Swatch \(index + 1)")
                }
                ColorPicker("Custom Color", selection: $customColor)
                    .labelsHidden()
                    .onChange(of: customColor) { _, newValue in
                        selectedColor = NSColor(newValue)
                    }
                Text(tool.hint)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
            }
        }
    }

    @ViewBuilder
    private var canvas: some View {
        GeometryReader { geometry in
            let cell = floor(min(
                geometry.size.width / CGFloat(max(cols, 1)),
                geometry.size.height / CGFloat(max(rows, 1))
            ))
            let canvasWidth = cell * CGFloat(cols)
            let canvasHeight = cell * CGFloat(rows)
            let originX = (geometry.size.width - canvasWidth) / 2
            let originY = (geometry.size.height - canvasHeight) / 2
            let hotX = originX + canvasWidth * CGFloat(min(max(hotSpotX / Double(max(cols, 1)), 0), 1))
            let hotY = originY + canvasHeight * CGFloat(min(max(hotSpotY / Double(max(rows, 1)), 0), 1))

            ZStack {
                Rectangle()
                    .fill(Color.secondary.opacity(0.15))
                    .frame(width: canvasWidth, height: canvasHeight)
                    .position(x: originX + canvasWidth / 2, y: originY + canvasHeight / 2)

                ForEach(0..<rows, id: \.self) { row in
                    ForEach(0..<cols, id: \.self) { column in
                        if row < pixels.count, column < pixels[row].count, let pixel = pixels[row][column] {
                            Rectangle()
                                .fill(Color(nsColor: pixel.color))
                                .frame(width: cell, height: cell)
                                .position(
                                    x: originX + (CGFloat(column) + 0.5) * cell,
                                    y: originY + (CGFloat(row) + 0.5) * cell
                                )
                        }
                    }
                }

                gridLines(originX: originX, originY: originY, cell: cell)
                    .stroke(Color.primary.opacity(0.08), lineWidth: 1)

                Circle()
                    .stroke(Color.red, lineWidth: 1.5)
                    .frame(width: 12, height: 12)
                    .position(x: hotX, y: hotY)
                Circle()
                    .fill(Color.red)
                    .frame(width: 3, height: 3)
                    .position(x: hotX, y: hotY)
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { gesture in
                        handlePointer(at: gesture.location, originX: originX, originY: originY, cell: cell)
                    }
                    .onEnded { _ in painting = false; toolConsumed = false }
            )
        }
        .frame(height: 300)
    }

    private func gridLines(originX: CGFloat, originY: CGFloat, cell: CGFloat) -> Path {
        Path { path in
            for index in 0...cols {
                let offset = CGFloat(index) * cell
                path.move(to: CGPoint(x: originX + offset, y: originY))
                path.addLine(to: CGPoint(x: originX + offset, y: originY + CGFloat(rows) * cell))
            }
            for index in 0...rows {
                let offset = CGFloat(index) * cell
                path.move(to: CGPoint(x: originX, y: originY + offset))
                path.addLine(to: CGPoint(x: originX + CGFloat(cols) * cell, y: originY + offset))
            }
        }
    }

    private func handlePointer(at location: CGPoint, originX: CGFloat, originY: CGFloat, cell: CGFloat) {
        guard cell > 0 else { return }
        if tool == .hotspot {
            let fractionX = min(max((location.x - originX) / (cell * CGFloat(max(cols, 1))), 0), 1)
            let fractionY = min(max((location.y - originY) / (cell * CGFloat(max(rows, 1))), 0), 1)
            hotSpotX = fractionX * Double(max(cols, 1))
            hotSpotY = fractionY * Double(max(rows, 1))
            return
        }
        let column = Int((location.x - originX) / cell)
        let row = Int((location.y - originY) / cell)
        guard pixels.indices.contains(row), pixels[row].indices.contains(column) else { return }
        if !painting {
            pushUndo()
            painting = true
        }
        switch tool {
        case .pencil:
            pixels[row][column] = Pixel(selectedColor)
        case .eraser:
            pixels[row][column] = nil
        case .fill:
            guard !toolConsumed else { break }
            toolConsumed = true
            floodFill(row: row, column: column)
            painting = false
        case .eyedropper:
            guard !toolConsumed else { break }
            toolConsumed = true
            if let pixel = pixels[row][column] {
                select(pixel.color)
            } else {
                selectedColor = .clear
                customColor = .clear
            }
            painting = false
        case .hotspot:
            break
        }
    }

    private func swatchLabel(_ color: NSColor) -> String {
        let pixel = Pixel(color)
        return String(format: "Color #%02X%02X%02X", pixel.red, pixel.green, pixel.blue)
    }

    private func select(_ color: NSColor) {
        selectedColor = color
        customColor = Color(nsColor: color)
    }

    private func pushUndo() {
        undoStack.append(pixels)
        if undoStack.count > 40 {
            undoStack.removeFirst()
        }
    }

    private func undo() {
        guard let previous = undoStack.popLast() else { return }
        pixels = previous
        painting = false
    }

    private func floodFill(row: Int, column: Int) {
        let target = pixels[row][column]
        let replacement = Pixel(selectedColor)
        guard target != replacement else { return }
        var stack = [(row, column)]
        var visited: [[Bool]] = Array(
            repeating: Array(repeating: false, count: cols),
            count: rows
        )
        while let (r, c) = stack.popLast() {
            guard pixels.indices.contains(r), pixels[r].indices.contains(c),
                  !visited[r][c], pixels[r][c] == target
            else { continue }
            visited[r][c] = true
            pixels[r][c] = replacement
            stack.append((r - 1, c))
            stack.append((r + 1, c))
            stack.append((r, c - 1))
            stack.append((r, c + 1))
        }
    }
}

struct PixelEditSheet: View {
    @Environment(\.dismiss) private var dismiss

    let onSave: (Data, Int, Int, Double, Double) -> Void

    @State private var pixels: [[Pixel?]]
    @State private var hotSpotX: Double
    @State private var hotSpotY: Double
    let gridWidth: Int
    let gridHeight: Int

    init(cursor: CapeCursor, onSave: @escaping (Data, Int, Int, Double, Double) -> Void) {
        let sourceWide = cursor.pointsWide > 0 ? cursor.pointsWide : 32
        let sourceHigh = cursor.pointsHigh > 0 ? cursor.pointsHigh : 32
        let targetWide = min(64, max(8, Int(sourceWide)))
        let targetHigh = min(64, max(8, Int(sourceHigh)))
        gridWidth = targetWide
        gridHeight = targetHigh
        self.onSave = onSave
        _pixels = State(initialValue: cursor.previewImage.map {
            PixelImageIO.pixels(from: $0, width: targetWide, height: targetHigh)
        } ?? PixelImageIO.emptyGrid(rows: targetHigh, cols: targetWide))
        _hotSpotX = State(initialValue: cursor.hotSpotX * Double(targetWide) / Double(max(sourceWide, 1)))
        _hotSpotY = State(initialValue: cursor.hotSpotY * Double(targetHigh) / Double(max(sourceHigh, 1)))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Edit Pixels")
                .font(.title3.weight(.semibold))
            PixelCanvasEditor(pixels: $pixels, hotSpotX: $hotSpotX, hotSpotY: $hotSpotY)
            Text("Saved as a static \(gridWidth)\u{00D7}\(gridHeight) cursor at 2x resolution.")
                .font(.caption)
                .foregroundStyle(.secondary)
            HStack {
                Spacer()
                Button("Cancel") {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)
                Button("Save") {
                    if let data = PixelImageIO.pngData(from: pixels, scale: 2) {
                        onSave(data, gridWidth, gridHeight, hotSpotX, hotSpotY)
                    }
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(PixelImageIO.pngData(from: pixels, scale: 2) == nil)
            }
        }
        .padding(20)
        .frame(width: 520)
    }
}
