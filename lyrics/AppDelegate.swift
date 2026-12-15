//
//  AppDelegate.swift
//  lyrics
//
//  Created by heidi *⊹🥛◌◞🐈‍⬛𓂂𓏸  on 07/08/2025.
//

import Cocoa

@main
class AppDelegate: NSObject, NSApplicationDelegate {

    private let spotifyScript = SpotifyScript()
    var statusItem: NSStatusItem!
    // Add these new properties
    var showNowPlayingWindow = true
    var showTouchBar = true
    var mainWindowController: NSWindowController?

    private var nowPlayingWindow: NSWindow? {
        NSApp.windows.first { $0.contentViewController is ViewController }
    }
    
    @objc func previousTapped() {
        spotifyScript.spotifyPreviousTrack()
    }
    
    @objc func playPauseTapped() {
        spotifyScript.spotifyTogglePlayPause()
    }

    @objc func nextTapped() {
        spotifyScript.spotifyNextTrack()
    }
    
    @objc func quitApp() {
        NSApp.terminate(nil)
    }

    @objc func toggleLyrics(_ sender: NSMenuItem) {
        // The SwiftUI view watches this key via @AppStorage and updates itself.
        let defaults = UserDefaults.standard
        defaults.set(!defaults.bool(forKey: "showLyrics"), forKey: "showLyrics")
    }

    @objc func toggleLayout(_ sender: NSMenuItem) {
        let defaults = UserDefaults.standard
        defaults.set(!defaults.bool(forKey: "horizontalLayout"), forKey: "horizontalLayout")
    }

    func applicationDidFinishLaunching(_ aNotification: Notification) {
        UserDefaults.standard.register(defaults: ["showLyrics": true])

        // 1. Create the status bar icon
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)

        if let button = statusItem.button {
            button.title = "🎧ྀི"
            button.font = NSFont.systemFont(ofSize: 14)
            // Use a specific action to handle clicks and show the dynamic menu
            button.target = self
            button.action = #selector(statusBarButtonClicked(_:))
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }

        if let window = nowPlayingWindow {
            self.mainWindowController = window.windowController
            presentNowPlayingWindow(window)
        }

        checkSpotifyPermissions()
        
        NotificationCenter.default.addObserver(self, selector: #selector(handleWindowClosed), name: NSWindow.willCloseNotification, object: nil)
    }
    
    func checkSpotifyPermissions() {
        var error: NSDictionary?
        NSAppleScript(source: "tell application \"Spotify\" to return name")?
            .executeAndReturnError(&error)

        // -1743 is errAEEventNotPermitted: Automation access has not been granted.
        // Anything else (Spotify not installed, not running) is not worth a modal.
        guard let code = error?[NSAppleScript.errorNumber] as? Int, code == -1743 else { return }

        let alert = NSAlert()
        alert.messageText = "Spotify Permissions Required"
        alert.informativeText = "Allow this app to control Spotify in System Settings › Privacy & Security › Automation, then relaunch."
        alert.addButton(withTitle: "Open System Settings")
        alert.addButton(withTitle: "Later")

        if alert.runModal() == .alertFirstButtonReturn,
           let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation") {
            NSWorkspace.shared.open(url)
        }
    }

    @objc func statusBarButtonClicked(_ sender: NSStatusBarButton) {
        guard let event = NSApp.currentEvent else { return }

        if event.type == .rightMouseUp || event.modifierFlags.contains(.control) {
            // Attach the menu, let the button pop it, then detach it again. While a
            // menu is attached the button stops sending its action, which would kill
            // left-click for good.
            statusItem.menu = createMenu()
            statusItem.button?.performClick(nil)
            statusItem.menu = nil
        } else {
            toggleNowPlayingWindow()
        }
    }

    private func presentNowPlayingWindow(_ window: NSWindow) {
        window.level = .floating
        window.makeKeyAndOrderFront(nil)
        showNowPlayingWindow = true
        NSApp.activate(ignoringOtherApps: true)
    }

    private func toggleNowPlayingWindow() {
        guard let window = nowPlayingWindow else { return }
        if window.isVisible {
            window.level = .normal
            window.orderOut(nil)
            showNowPlayingWindow = false
        } else {
            presentNowPlayingWindow(window)
        }
    }

    @objc func handleWindowClosed(_ notification: Notification) {
        if let window = notification.object as? NSWindow, window == nowPlayingWindow {
            showNowPlayingWindow = false
        }
    }

    // This method creates the dynamic menu
    func createMenu() -> NSMenu {
        let menu = NSMenu()

        // Track controls. A menu item with no target gets auto-disabled, so set it.
        for (title, action) in [("Previous", #selector(previousTapped)),
                                ("Play/Pause", #selector(playPauseTapped)),
                                ("Next", #selector(nextTapped))] {
            let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
            item.target = self
            menu.addItem(item)
        }
        menu.addItem(NSMenuItem.separator())

        // Option 2: Show/Hide Now Playing Window
        let windowItem = NSMenuItem(title: "Show \"Now Playing\" Window", action: #selector(toggleNowPlayingWindow(_:)), keyEquivalent: "")
        windowItem.target = self
        windowItem.state = showNowPlayingWindow ? .on : .off
        menu.addItem(windowItem)

        let lyricsItem = NSMenuItem(title: "Show Lyrics", action: #selector(toggleLyrics(_:)), keyEquivalent: "")
        lyricsItem.target = self
        lyricsItem.state = UserDefaults.standard.bool(forKey: "showLyrics") ? .on : .off
        menu.addItem(lyricsItem)

        let layoutItem = NSMenuItem(title: "Horizontal Layout", action: #selector(toggleLayout(_:)), keyEquivalent: "")
        layoutItem.target = self
        layoutItem.state = UserDefaults.standard.bool(forKey: "horizontalLayout") ? .on : .off
        menu.addItem(layoutItem)
        
        menu.addItem(NSMenuItem.separator())
        
        // Quit option
        let quitItem = NSMenuItem(title: "Quit", action: #selector(quitApp), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        return menu
    }
    

    @objc func toggleTouchBar(_ sender: NSMenuItem) {
        showTouchBar.toggle()
        sender.state = showTouchBar ? .on : .off
        
        // Get the window controller from the first window
        if let windowController = nowPlayingWindow?.windowController {
            // Get the view controller from the window's contentViewController
            if let viewController = windowController.contentViewController as? ViewController {
                if showTouchBar {
                    // Correct: Set the touchBar property to a newly created Touch Bar
                    windowController.touchBar = viewController.makeTouchBar()
                } else {
                    // Hide the Touch Bar by setting the property to nil
                    windowController.touchBar = nil
                }
            }
        }
    }

    // Action method to toggle the Now Playing window
    @objc func toggleNowPlayingWindow(_ sender: NSMenuItem) {
        toggleNowPlayingWindow()
        sender.state = showNowPlayingWindow ? .on : .off
    }
    
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        return false
    }
}

// Custom Notification Names
extension Notification.Name {
    static let toggleTouchBarNotification = Notification.Name("toggleTouchBarNotification")
    static let toggleWindowNotification = Notification.Name("toggleWindowNotification")
    static let nowPlayingWindowDidClose = Notification.Name("nowPlayingWindowDidClose") // New notification
}
