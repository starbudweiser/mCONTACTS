import AppKit

let args = CommandLine.arguments
// Essais sans fenêtre : `--selftest`, `--capture <écran> <dark|light> <fichier.png>`.
if args.contains("--selftest") { exit(SelfTest.run()) }
if let i = args.firstIndex(of: "--capture"), i + 3 < args.count { MainActor.assumeIsolated { Demo.capture(args[i + 1], args[i + 2], args[i + 3]) } }
if let i = args.firstIndex(of: "--storetest"), i + 1 < args.count { L.force("fr"); _ = NSApplication.shared; NSApp.setActivationPolicy(.accessory); StoreTest.run(args[i + 1]) }

let app = NSApplication.shared
let delegate = MainActor.assumeIsolated { AppDelegate() }
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
