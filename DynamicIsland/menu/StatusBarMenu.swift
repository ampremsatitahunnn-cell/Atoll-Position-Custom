/*
 * Atoll (DynamicIsland)
 * Copyright (C) 2024-2026 Atoll Contributors
 *
 * Originally from boring.notch project
 * Modified and adapted for Atoll (DynamicIsland)
 * See NOTICE for details.
 *
 * This program is free software: you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the
 * GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License
 * along with this program. If not, see <https://www.gnu.org/licenses/>.
 */

import Cocoa
import SwiftUI

class StatusBarMenu: NSMenu {

    private static var arcadeWindow: NSWindow?
    
    var statusItem: NSStatusItem!
    
    override init(title: String) {
        super.init(title: title)
        setupStatusItem()
    }
    
    convenience init() {
        self.init(title: "DynamicIsland")
    }
    
    required init(coder: NSCoder) {
        super.init(coder: coder)
        setupStatusItem()
    }
    
    private func setupStatusItem() {
        // Initialize the status item
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        
        // Set the menu bar icon
        if let button = statusItem.button {
            button.image = NSImage(named: "logo")
        }
        
        // Set up the menu
        let arcadeItem = NSMenuItem(title: "ARCADE…", action: #selector(openArcade), keyEquivalent: "")
        arcadeItem.target = self
        addItem(arcadeItem)
        addItem(.separator())
        addCaptureItem("Capture Full Screen", action: #selector(captureFullScreen))
        addCaptureItem("Capture Window…", action: #selector(captureWindow))
        addCaptureItem("Capture Area…", action: #selector(captureArea))
        addCaptureItem("Start Screen Recording…", action: #selector(startRecording))
        addCaptureItem("Open Screenshot Folder", action: #selector(openScreenshotFolder))
        addItem(.separator())
        let launcherMenu = NSMenuItem(title: "Launch App", action: nil, keyEquivalent: "")
        let launchers = NSMenu(title: "Launch App")
        for (name, bundleID) in [
            ("WhatsApp", "net.whatsapp.WhatsApp"), ("Telegram", "ru.keepcoder.Telegram"),
            ("Discord", "com.hnc.Discord"), ("Spotify", "com.spotify.client"),
            ("Brave", "com.brave.Browser"), ("Canva", "com.canva.CanvaDesktop"), ("CapCut", "com.lemon.lvoverseas")
        ] {
            let item = NSMenuItem(title: name, action: #selector(launchApplication(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = bundleID
            launchers.addItem(item)
        }
        launcherMenu.submenu = launchers
        addItem(launcherMenu)
        addItem(.separator())
        self.addItem(NSMenuItem(title: String(localized: "Quit"), action: #selector(NSApp.terminate(_:)), keyEquivalent: String(localized: "q")))
        statusItem.menu = self
    }

    private func addCaptureItem(_ title: String, action: Selector) {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        addItem(item)
    }

    private var screenshotFolder: URL {
        let folder = FileManager.default.urls(for: .picturesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Atoll Screenshots", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }

    private func capture(arguments: [String]) {
        let filename = "Atoll-\(ISO8601DateFormatter().string(from: Date()).replacingOccurrences(of: ":", with: "-")).png"
        let destination = screenshotFolder.appendingPathComponent(filename)
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
        process.arguments = arguments + [destination.path]
        do { try process.run() } catch { NSAlert(error: error).runModal() }
    }

    @objc private func openArcade() {
        let window = Self.arcadeWindow ?? NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 620, height: 455),
            styleMask: [.titled, .closable, .miniaturizable], backing: .buffered, defer: false
        )
        Self.arcadeWindow = window
        window.title = "Atoll Arcade"
        window.delegate = self
        window.contentView = NSHostingView(rootView: ArcadeView())
        window.center()
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    @objc private func captureFullScreen() { capture(arguments: ["-x"]) }
    @objc private func captureWindow() { capture(arguments: ["-x", "-w", "-i"]) }
    @objc private func captureArea() { capture(arguments: ["-x", "-i"]) }
    @objc private func startRecording() {
        let destination = screenshotFolder.appendingPathComponent("Atoll-Recording-\(Int(Date().timeIntervalSince1970)).mov")
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
        process.arguments = ["-v", "-i", destination.path]
        do { try process.run() } catch { NSAlert(error: error).runModal() }
    }
    @objc private func openScreenshotFolder() {
        NSWorkspace.shared.open(screenshotFolder)
    }
    @objc private func launchApplication(_ sender: NSMenuItem) {
        guard let bundleID = sender.representedObject as? String else { return }
        let fallbackName = sender.title == "Brave" ? "Brave Browser" : sender.title
        guard let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID)
                ?? (FileManager.default.fileExists(atPath: "/Applications/\(fallbackName).app")
                    ? URL(fileURLWithPath: "/Applications/\(fallbackName).app") : nil) else { return }
        NSWorkspace.shared.openApplication(at: appURL, configuration: NSWorkspace.OpenConfiguration()) { _, error in
                if let error { NSLog("Atoll launcher: %@", error.localizedDescription) }
        }
    }

}

extension StatusBarMenu: NSWindowDelegate {
    func windowWillClose(_ notification: Notification) {
        if (notification.object as? NSWindow) === Self.arcadeWindow {
            NSApp.setActivationPolicy(.accessory)
        }
    }
}
