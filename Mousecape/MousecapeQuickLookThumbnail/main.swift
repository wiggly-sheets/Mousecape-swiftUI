import Foundation

// App extensions have no @main entry point under SwiftPM; the system
// loader calls NSExtensionMain, exactly as the Xcode-built appex did.
// Swift does not expose the C entry point, so declare it here (the symbol
// itself is provided by Foundation at link time).
@_silgen_name("NSExtensionMain")
func NSExtensionMain(_ argc: Int32, _ argv: UnsafeMutablePointer<UnsafeMutablePointer<CChar>?>) -> Int32

_ = NSExtensionMain(CommandLine.argc, CommandLine.unsafeArgv)
