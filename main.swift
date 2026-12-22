// SPDX-License-Identifier: GPL-2.0-only
// Independent MountFix prototype; English review copy of version 1.0.2.
import AppKit
import Foundation

struct Drive: Sendable {
    let device: String
    let path: String
    let writable: Bool

    var name: String {
        URL(fileURLWithPath: path).lastPathComponent
    }
}

func command(_ executable: String, _ arguments: [String] = [])
    -> (Int32, String) {

    let process = Process()
    let pipe = Pipe()

    process.executableURL = URL(fileURLWithPath: executable)
    process.arguments = arguments
    process.standardOutput = pipe
    process.standardError = pipe

    do {
        try process.run()
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()

        return (
            process.terminationStatus,
            String(decoding: data, as: UTF8.self)
        )
    } catch {
        return (-1, error.localizedDescription)
    }
}

// Inspect current mount flags; this is not an actual write test.
func getDrives() -> [Drive] {
    let (_, output) = command("/sbin/mount")

    return output.split(separator: "\n").compactMap { line in
        let text = String(line)

        guard let separator = text.range(of: " on "),
              let options = text.range(of: " (", options: .backwards)
        else { return nil }

        let device = String(text[..<separator.lowerBound])
        let path = String(text[separator.upperBound..<options.lowerBound])
        let flags = String(text[options.upperBound...])

        guard device.hasPrefix("/dev/disk"),
              flags.hasPrefix("ntfs,") || flags.hasPrefix("xntfs,")
        else { return nil }

        return Drive(
            device: device,
            path: path,
            writable: flags.hasPrefix("xntfs,")
                && !flags.contains("read-only")
        )
    }.sorted {
        $0.name.localizedStandardCompare($1.name) == .orderedAscending
    }
}

func writeLog(_ message: String) {
    let directory = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Logs/xNTFS-MountFix")

    try? FileManager.default.createDirectory(
        at: directory,
        withIntermediateDirectories: true
    )

    let file = directory.appendingPathComponent("MountFix.log")
    let entry = "\(ISO8601DateFormatter().string(from: Date())) \(message)\n"

    guard let data = entry.data(using: .utf8) else { return }

    if let handle = try? FileHandle(forWritingTo: file) {
        defer { try? handle.close() }
        _ = try? handle.seekToEnd()
        try? handle.write(contentsOf: data)
    } else {
        try? data.write(to: file)
    }
}

// Restore the custom-icon flag only when an existing icon file is present.
func restoreIcons() -> (Int, Int) {
    var success = 0
    var failed = 0

    let (_, output) = command(
        "/usr/bin/xcrun", ["--find", "SetFile"]
    )
    let tool = output.trimmingCharacters(in: .whitespacesAndNewlines)

    guard FileManager.default.isExecutableFile(atPath: tool) else {
        writeLog("ERROR: SetFile not available")
        return (0, 1)
    }

    for drive in getDrives().filter({ $0.writable }) {
        let icon = drive.path + "/.VolumeIcon.icns"

        guard FileManager.default.fileExists(atPath: icon)
        else { continue }

        let (status, attributes) = command(
            "/usr/bin/xcrun",
            ["GetFileInfo", "-a", drive.path]
        )

        if status == 0 && attributes.contains("C") {
            continue
        }

        let (code, output) = command(
            tool, ["-a", "C", drive.path]
        )

        if code == 0 {
            success += 1
            writeLog("ICON: " + drive.name + " restored")
        } else {
            failed += 1
            writeLog("ICON ERROR: " + drive.name + " " + output)
        }
    }

    return (success, failed)
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {

    private var statusItem: NSStatusItem!
    private var timer: Timer?
    private var drives: [Drive] = []
    private var busy = false
    private var lastResult = ""

    func applicationDidFinishLaunching(_ notification: Notification) {

        statusItem = NSStatusBar.system.statusItem(
            withLength: NSStatusItem.variableLength
        )

        refresh()

        timer = Timer.scheduledTimer(
            timeInterval: 15,
            target: self,
            selector: #selector(refresh),
            userInfo: nil,
            repeats: true
        )
    }

    @objc func refresh() {
        guard !busy else { return }

        drives = getDrives()
        updateMenu()
    }

    private func updateMenu() {

        let writable = drives.filter { $0.writable }.count
        let blocked = drives.count - writable

        if let button = statusItem.button {
            let symbol = busy
                ? "arrow.triangle.2.circlepath"
                : "externaldrive"

            let image = NSImage(
                systemSymbolName: symbol,
                accessibilityDescription: "xNTFS MountFix"
            )

            image?.isTemplate = true
            button.image = image
            button.imagePosition = .imageLeft
            button.title = busy ? " …" : " \(writable)/\(drives.count)"

            button.contentTintColor = busy
                ? .systemBlue
                : drives.isEmpty
                    ? .secondaryLabelColor
                    : blocked > 0
                        ? .systemOrange
                        : .systemGreen

            button.toolTip = "xNTFS MountFix"
        }

        let menu = NSMenu()
        menu.autoenablesItems = false

        func heading(_ title: String) {
            let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
            item.isEnabled = false
            menu.addItem(item)
        }

        func action(_ title: String, _ selector: Selector,
                    enabled: Bool = true) {
            let item = NSMenuItem(
                title: title,
                action: selector,
                keyEquivalent: ""
            )
            item.target = self
            item.isEnabled = enabled
            menu.addItem(item)
        }

        heading("xNTFS MountFix 1.0.2")
        menu.addItem(.separator())

        heading("Writable mounts: \(writable)")
        heading("Read-only mounts: \(blocked)")

        menu.addItem(.separator())

        action(
            busy ? "Recovery in progress …"
                 : "Restore NTFS write access and icons",
            #selector(repair),
            enabled: !busy && !drives.isEmpty
        )

        action(
            "Restore volume icons only",
            #selector(repairIcons),
            enabled: !busy && writable > 0
        )



        action(
            "Refresh status",
            #selector(refresh),
            enabled: !busy
        )

        menu.addItem(.separator())

        for drive in drives {
            heading(
                "\(drive.writable ? "✓" : "⚠")  \(drive.name)"
            )
        }

        if drives.isEmpty {
            heading("No NTFS volumes found")
        }

        if !lastResult.isEmpty {
            menu.addItem(.separator())
            heading(lastResult)
        }

        menu.addItem(.separator())

        action("Open log", #selector(openLog))
        action("Quit", #selector(quit), enabled: !busy)

        statusItem.menu = menu
    }

    @objc func repair() {
        guard !busy else { return }

        busy = true
        lastResult = ""
        updateMenu()

        Task {
            let result = await Task.detached(priority: .utility) {

                var success = 0
                var failed = 0

                let targets = getDrives().filter { !$0.writable }

                writeLog("Remount started: \(targets.count) volumes")

                // Remount sequentially; never force an unmount.
                for drive in targets {

                    guard getDrives().contains(where: {
                        $0.device == drive.device &&
                        $0.path == drive.path &&
                        !$0.writable
                    }) else {
                        continue
                    }

                    let (unmountCode, unmountOutput) = command(
                        "/usr/sbin/diskutil",
                        ["unmount", drive.device]
                    )

                    writeLog(unmountOutput)

                    guard unmountCode == 0 else {
                        failed += 1
                        writeLog("Skipped: \(drive.name)")
                        continue
                    }

                    let (mountCode, mountOutput) = command(
                        "/usr/sbin/diskutil",
                        ["mount", drive.device]
                    )

                    writeLog(mountOutput)

                    if mountCode == 0 &&
                        getDrives().contains(where: {
                            $0.device == drive.device && $0.writable
                        }) {

                        success += 1
                        writeLog("SUCCESS: \(drive.name)")

                    } else {
                        failed += 1
                        writeLog("ERROR: \(drive.name)")
                    }
                }

                writeLog("Completed: \(success) OK, \(failed) failed")

                let icons = restoreIcons()

                writeLog("Icons: \(icons.0) OK, \(icons.1) failed")

                return (success, failed, icons.0, icons.1)

            }.value

            busy = false
            lastResult = "NTFS: \(result.0) OK, \(result.1) failed | Icons: \(result.2) OK, \(result.3) failed"
            refresh()
        }
    }

    @objc func repairIcons() {
        guard !busy else { return }

        busy = true
        updateMenu()

        Task {
            let result = await Task.detached(
                priority: .utility
            ) {
                restoreIcons()
            }.value

            busy = false
            lastResult = "Icons: \(result.0) OK, \(result.1) failed"
            refresh()
        }
    }

    @objc func openLog() {

        let file = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(
                "Library/Logs/xNTFS-MountFix/MountFix.log"
            )

        if !FileManager.default.fileExists(atPath: file.path) {
            writeLog("Log initialized")
        }

        NSWorkspace.shared.open(file)
    }

    @objc func quit() {
        guard !busy else { return }
        NSApplication.shared.terminate(nil)
    }
}

@main
struct MountFixMain {
    @MainActor
    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()

        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        app.run()
    }
}
