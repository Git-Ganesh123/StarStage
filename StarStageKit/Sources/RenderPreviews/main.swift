import SkyUI
import SwiftUI

// Usage: RenderPreviews <folder>. Draws each screen to a PNG at iPhone size.
let folder = URL(fileURLWithPath: CommandLine.arguments.dropFirst().first ?? ".")
for (name, view) in StillPreviews.all() {
    let renderer = ImageRenderer(content: view)
    renderer.scale = 2
    guard let image = renderer.cgImage,
          let data = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
    else { fatalError("Couldn't draw \(name)") }
    try data.write(to: folder.appendingPathComponent("\(name).png"))
    print(name)
}
