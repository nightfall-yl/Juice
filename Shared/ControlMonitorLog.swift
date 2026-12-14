import Foundation

/// 临时诊断日志（排查冷启动后 hero 误报「充电控制未生效」用）。
/// app 与 root daemon 按进程分文件写，行首带进程名；仅追加，不覆盖。
/// 保留到用户明确要求删除为止。
public enum ControlMonitorLog {
    /// Root daemon 与普通 App 分文件写：daemon 先创建的文件是 root 644，
    /// App 无法追加，会把 App 侧关键日志全部丢掉。
    public static var path: String {
        ProcessInfo.processInfo.processName.contains("JuiceControl")
            ? "/tmp/juice-control-daemon.log"
            : "/tmp/juice-control-app.log"
    }
    private static let lock = NSLock()

    public static func write(_ message: String) {
        let process = ProcessInfo.processInfo.processName
        let line = "\(Date()) [\(process)] \(message)\n"
        guard let data = line.data(using: .utf8) else { return }
        lock.lock()
        defer { lock.unlock() }
        let url = URL(fileURLWithPath: path)
        if FileManager.default.fileExists(atPath: path),
           let handle = try? FileHandle(forWritingTo: url) {
            defer { try? handle.close() }
            _ = try? handle.seekToEnd()
            try? handle.write(contentsOf: data)
        } else {
            try? data.write(to: url, options: .atomic)
        }
    }
}
