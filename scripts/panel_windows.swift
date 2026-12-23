import CoreGraphics
import Foundation
let l = CGWindowListCopyWindowInfo([.optionAll], kCGNullWindowID) as! [[String: Any]]
for w in l where (w[kCGWindowOwnerName as String] as? String) == CommandLine.arguments.last {
    print(w[kCGWindowName as String] ?? "-", w[kCGWindowBounds as String] ?? "", "layer", w[kCGWindowLayer as String] ?? "", "sharing", w[kCGWindowSharingState as String] ?? "", "onscreen", w[kCGWindowIsOnscreen as String] ?? "")
}
