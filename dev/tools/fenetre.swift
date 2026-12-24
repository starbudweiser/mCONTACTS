import CoreGraphics
// Numéro de la fenêtre principale de l'appli dont le nom est donné, pour `screencapture -l`.
for w in CGWindowListCopyWindowInfo([.optionAll], kCGNullWindowID) as! [[String: Any]] where (w["kCGWindowOwnerName"] as? String) == CommandLine.arguments[1] && w["kCGWindowLayer"] as? Int == 0 {
    let b = w["kCGWindowBounds"] as! [String: Any]; if (b["Height"] as! Double) > 300 { print(w["kCGWindowNumber"]!) }
}
