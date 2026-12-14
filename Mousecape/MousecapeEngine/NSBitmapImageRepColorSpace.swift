import AppKit

extension NSBitmapImageRep {
    /// Swift port of the `ensuredSRGBSpace` / `retaggedSRGBSpace` category.
    /// No callers existed in the ObjC codebase; kept for parity with create.m
    /// sprite-sheet handling.
    func ensuredSRGBSpace() -> NSBitmapImageRep {
        let target: NSColorSpace = colorSpace.numberOfColorComponents == 1 ? .genericGray : .sRGB
        if colorSpace == target { return self }
        return converting(to: target, renderingIntent: .default) ?? self
    }

    func retaggedSRGBSpace() -> NSBitmapImageRep {
        let target: NSColorSpace = colorSpace.numberOfColorComponents == 1 ? .genericGray : .sRGB
        if colorSpace == target { return self }
        return retagging(with: target) ?? self
    }
}
