import AppKit
import UniformTypeIdentifiers

enum ScreenCaptureService {
    /// 触发系统截图工具进行选区截图,返回所选区域的图像
    static func captureInteractive() async -> NSImage? {
        let tmp = FileManager.default.temporaryDirectory
            .appendingPathComponent("ocr_capture_\(UUID().uuidString).png")

        return await withCheckedContinuation { (cont: CheckedContinuation<NSImage?, Never>) in
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
            // -i 选区交互模式; -x 静音; 写到临时文件
            process.arguments = ["-i", "-x", tmp.path]
            process.terminationHandler = { _ in
                defer { try? FileManager.default.removeItem(at: tmp) }
                if FileManager.default.fileExists(atPath: tmp.path),
                   let image = NSImage(contentsOf: tmp), image.size.width > 0 {
                    cont.resume(returning: image)
                } else {
                    cont.resume(returning: nil)
                }
            }
            do {
                try process.run()
            } catch {
                cont.resume(returning: nil)
            }
        }
    }

    /// 从剪贴板读取图片(直接图像或图片文件 URL)
    static func imageFromPasteboard() -> NSImage? {
        let pb = NSPasteboard.general

        if let img = NSImage(pasteboard: pb), img.size.width > 0 {
            return img
        }

        if let urls = pb.readObjects(forClasses: [NSURL.self], options: nil) as? [URL] {
            for url in urls {
                if let img = NSImage(contentsOf: url), img.size.width > 0 {
                    return img
                }
            }
        }
        return nil
    }
}
