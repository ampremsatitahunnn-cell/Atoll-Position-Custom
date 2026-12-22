/*
 * Atoll (DynamicIsland)
 * Copyright (C) 2024-2026 Atoll Contributors
 *
 * This program is free software: you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 */

import AppKit
import SwiftUI

struct AtollUltimateMenu: View {
    var body: some View {
        Menu("Atoll Ultimate", systemImage: "sparkles") {
            Button("Open Arcade", systemImage: "gamecontroller.fill") {
                AtollUltimateMenuActions.openArcade()
            }
            Divider()
            Button("Capture Full Screen", systemImage: "rectangle.dashed") {
                AtollUltimateMenuActions.capture(.fullScreen)
            }
            Button("Capture Window", systemImage: "macwindow") {
                AtollUltimateMenuActions.capture(.window)
            }
            Button("Capture Area", systemImage: "selection.pin.in.out") {
                AtollUltimateMenuActions.capture(.area)
            }
            Button("Start Screen Recording", systemImage: "record.circle") {
                AtollUltimateMenuActions.startRecording()
            }
            Button("Open Screenshot Folder", systemImage: "folder") {
                AtollUltimateMenuActions.openScreenshotFolder()
            }
            Divider()
            Menu("Launch App", systemImage: "app.dashed") {
                ForEach(AtollLauncherApp.allCases) { app in
                    Button(app.rawValue, systemImage: app.symbol) {
                        AtollUltimateMenuActions.launch(app)
                    }
                }
            }
        }
    }
}

private enum AtollLauncherApp: String, CaseIterable, Identifiable {
    case whatsapp = "WhatsApp"
    case telegram = "Telegram"
    case discord = "Discord"
    case spotify = "Spotify"
    case brave = "Brave"
    case canva = "Canva"
    case capcut = "CapCut"

    var id: String { rawValue }

    var bundleIdentifier: String {
        switch self {
        case .whatsapp: "net.whatsapp.WhatsApp"
        case .telegram: "ru.keepcoder.Telegram"
        case .discord: "com.hnc.Discord"
        case .spotify: "com.spotify.client"
        case .brave: "com.brave.Browser"
        case .canva: "com.canva.CanvaDesktop"
        case .capcut: "com.lemon.lvoverseas"
        }
    }

    var symbol: String {
        switch self {
        case .whatsapp: "message.fill"
        case .telegram: "paperplane.fill"
        case .discord: "gamecontroller.fill"
        case .spotify: "music.note"
        case .brave: "flame.fill"
        case .canva: "paintbrush.pointed.fill"
        case .capcut: "film.fill"
        }
    }
}

private enum ScreenshotCaptureKind {
    case fullScreen
    case window
    case area

    var arguments: [String] {
        switch self {
        case .fullScreen: ["-x"]
        case .window: ["-x", "-i", "-w"]
        case .area: ["-x", "-i"]
        }
    }

    var filenamePrefix: String {
        switch self {
        case .fullScreen: "Atoll-Full-Screen"
        case .window: "Atoll-Window"
        case .area: "Atoll-Area"
        }
    }
}

@MainActor
private enum AtollUltimateMenuActions {
    private static var arcadeWindow: NSWindow?
    private static var activationPolicyBeforeArcade: NSApplication.ActivationPolicy?
    private static let arcadeWindowDelegate = ArcadeWindowDelegate()

    private static var screenshotFolder: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Pictures", isDirectory: true)
            .appendingPathComponent("Atoll Screenshots", isDirectory: true)
    }

    static func openArcade() {
        let window: NSWindow
        if let existingWindow = arcadeWindow {
            window = existingWindow
        } else {
            window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 660, height: 500),
                styleMask: [.titled, .closable, .miniaturizable],
                backing: .buffered,
                defer: false
            )
            window.isReleasedWhenClosed = false
            window.title = "Atoll Arcade"
            window.contentView = NSHostingView(rootView: ArcadeView())
            window.delegate = arcadeWindowDelegate
            arcadeWindow = window
        }

        if activationPolicyBeforeArcade == nil {
            activationPolicyBeforeArcade = NSApp.activationPolicy()
        }
        window.setContentSize(NSSize(width: 660, height: 500))
        window.center()
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    static func capture(_ kind: ScreenshotCaptureKind) {
        guard prepareScreenshotFolder() else { return }
        let fileName = "\(kind.filenamePrefix)-\(timestamp()).png"
        runScreenCapture(arguments: kind.arguments, destination: screenshotFolder.appendingPathComponent(fileName))
    }

    static func startRecording() {
        guard prepareScreenshotFolder() else { return }
        let destination = screenshotFolder.appendingPathComponent("Atoll-Recording-\(timestamp()).mov")
        runScreenCapture(arguments: ["-v", "-i"], destination: destination)
    }

    static func openScreenshotFolder() {
        guard prepareScreenshotFolder() else { return }
        NSWorkspace.shared.open(screenshotFolder)
    }

    static func launch(_ app: AtollLauncherApp) {
        let fallbackName = app == .brave ? "Brave Browser" : app.rawValue
        let fallbackURL = URL(fileURLWithPath: "/Applications/\(fallbackName).app")
        guard let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: app.bundleIdentifier)
                ?? (FileManager.default.fileExists(atPath: fallbackURL.path) ? fallbackURL : nil) else {
            showError(
                title: "\(app.rawValue) was not found",
                message: "Atoll could not find \(app.rawValue) in /Applications. Install the app, then try again."
            )
            return
        }

        NSWorkspace.shared.openApplication(at: appURL, configuration: NSWorkspace.OpenConfiguration()) { _, error in
            guard let error else { return }
            Task { @MainActor in
                showError(title: "Could not open \(app.rawValue)", message: error.localizedDescription)
            }
        }
    }

    fileprivate static func arcadeWindowWillClose() {
        if let previousPolicy = activationPolicyBeforeArcade {
            NSApp.setActivationPolicy(previousPolicy)
            activationPolicyBeforeArcade = nil
        }
    }

    private static func prepareScreenshotFolder() -> Bool {
        do {
            try FileManager.default.createDirectory(at: screenshotFolder, withIntermediateDirectories: true)
            return true
        } catch {
            showError(title: "Could not create screenshot folder", message: error.localizedDescription)
            return false
        }
    }

    private static func runScreenCapture(arguments: [String], destination: URL) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
        process.arguments = arguments + [destination.path]
        process.terminationHandler = { process in
            guard process.terminationStatus != 0 else { return }
            Task { @MainActor in
                showError(
                    title: "Screen capture did not finish",
                    message: "macOS screencapture exited with status \(process.terminationStatus). Check Screen Recording permissions and try again."
                )
            }
        }
        do {
            try process.run()
        } catch {
            showError(title: "Could not start screen capture", message: error.localizedDescription)
        }
    }

    private static func timestamp() -> String {
        ISO8601DateFormatter().string(from: Date()).replacingOccurrences(of: ":", with: "-")
    }

    private static func showError(title: String, message: String) {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = title
        alert.informativeText = message
        alert.addButton(withTitle: "OK")
        alert.runModal()
    }
}

@MainActor
private final class ArcadeWindowDelegate: NSObject, NSWindowDelegate {
    func windowWillClose(_ notification: Notification) {
        AtollUltimateMenuActions.arcadeWindowWillClose()
    }
}
