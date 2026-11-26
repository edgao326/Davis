import DavisUI
import Foundation

func docsCommand(_ args: [String]) {
    guard let outIndex = args.firstIndex(of: "--out"), outIndex + 1 < args.count else {
        fail("usage: DavisTool docs --out <directory>")
    }
    let outDir = URL(fileURLWithPath: args[outIndex + 1], isDirectory: true)
    do {
        try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)
        for page in HandbookGenerator.generatedPages() {
            let url = outDir.appendingPathComponent(page.filename)
            try Data(page.content.utf8).write(to: url, options: .atomic)
            print("Wrote \(url.path)")
        }
    } catch {
        fail("docs generation failed: \(error)")
    }
}
