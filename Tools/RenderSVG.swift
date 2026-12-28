import AppKit
import WebKit

/// Rasterizes an SVG to a high-resolution transparent PNG via WebKit.
///
/// CoreSVG (used by `actool` for vector `.imageset`s) ignores `<filter>`
/// elements such as `<feGaussianBlur>`, which breaks logos that rely on
/// blurred colour blobs for smooth gradients. Rendering those SVGs through
/// WebKit during the build preserves their exact appearance at Retina scale.
guard CommandLine.arguments.count == 3 else {
    fputs("usage: RenderSVG.swift <input.svg> <output.png>\n", stderr)
    exit(2)
}

let inputPath = CommandLine.arguments[1]
let outputPath = CommandLine.arguments[2]
let size: CGFloat = 256

let svg: String
do {
    svg = try String(contentsOfFile: inputPath, encoding: .utf8)
} catch {
    fputs("RenderSVG: failed to read \(inputPath): \(error)\n", stderr)
    exit(1)
}

let html = """
<!doctype html>
<html>
<head>
<style>
html, body { margin: 0; padding: 0; width: \(Int(size))px; height: \(Int(size))px; background: transparent; overflow: hidden; }
svg { width: \(Int(size))px; height: \(Int(size))px; display: block; }
</style>
</head>
<body>\(svg)</body>
</html>
"""

final class Renderer: NSObject, WKNavigationDelegate {
    private let webView: WKWebView
    private let outputPath: String
    private let size: CGFloat

    init(webView: WKWebView, outputPath: String, size: CGFloat) {
        self.webView = webView
        self.outputPath = outputPath
        self.size = size
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        // Let WebKit finish one paint pass with filters applied before snapshotting.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            let config = WKSnapshotConfiguration()
            config.rect = CGRect(x: 0, y: 0, width: self.size, height: self.size)
            config.snapshotWidth = NSNumber(value: Int(self.size))
            webView.takeSnapshot(with: config) { image, error in
                guard let image,
                      let tiff = image.tiffRepresentation,
                      let rep = NSBitmapImageRep(data: tiff),
                      let png = rep.representation(using: .png, properties: [:])
                else {
                    fputs("RenderSVG: snapshot failed: \(error?.localizedDescription ?? "unknown")\n", stderr)
                    exit(1)
                }
                do {
                    try png.write(to: URL(fileURLWithPath: self.outputPath))
                } catch {
                    fputs("RenderSVG: failed to write \(self.outputPath): \(error)\n", stderr)
                    exit(1)
                }
                NSApp.terminate(nil)
            }
        }
    }
}

let app = NSApplication.shared
app.setActivationPolicy(.prohibited)

let webView = WKWebView(frame: CGRect(x: 0, y: 0, width: size, height: size))
webView.setValue(false, forKey: "drawsBackground")
let renderer = Renderer(webView: webView, outputPath: outputPath, size: size)
webView.navigationDelegate = renderer
webView.loadHTMLString(html, baseURL: nil)
app.run()
