//
//  ViewController.swift
//  lyrics
//
//  Created by heidi *⊹🥛◌◞🐈‍⬛𓂂𓏸  on 07/08/2025.
//

import Cocoa
import Foundation
import SwiftUI


extension NSTouchBarItem.Identifier {
    static let customTextItem = NSTouchBarItem.Identifier("com.yourapp.customTextItem")
    static let lyricsItem = NSTouchBarItem.Identifier("com.yourapp.lyricsItem") // New identifier
    static let controls = NSTouchBarItem.Identifier("com.yourapp.controls") // New identifier
    static let previousButton = NSTouchBarItem.Identifier("com.yourapp.previousButton")
    static let playPauseButton = NSTouchBarItem.Identifier("com.yourapp.playPauseButton")
    static let nextButton = NSTouchBarItem.Identifier("com.yourapp.nextButton")
    static let touchBarSystemVolumeGroup = NSTouchBarItem.Identifier("com.example.touchBarSystemVolumeGroup")
    static let touchBarVolumeUp = NSTouchBarItem.Identifier("com.example.touchBarVolumeUp") // New identifier
    static let touchBarVolumeDown = NSTouchBarItem.Identifier("com.example.touchBarVolumeDown") // New identifier
}


class ViewController: NSViewController, NSTouchBarDelegate, NSWindowDelegate {
    @IBOutlet var lyricsContainerView: NSView!
    
    private let spotifyScript = SpotifyScript()
    
    // Created by makeTouchBar. On a Mac with no Touch Bar these stay nil for the
    // life of the app, so every use site has to tolerate that.
    var songLabel: NSTextField?
    var artistLabel: NSTextField?
    var artworkImageView: NSImageView?
    var lyricsLabel: NSTextField?
    var playPauseButton: NSButton?

    private var lyricsWindow: NSWindow?
    
    // Declare these properties here so they're accessible throughout the class
    private var swiftUIView: LyricsWindow!
    
    // Create a single instance of your ObservableObject
    private var songInfo = SongInfo()
    private var lyricsView: NSHostingView<LyricsWindow>!
    
    private var isPlaying: Bool = false

    private let lyricsService = LyricsService()
    private var lyricsTrackKey: String?

    // Last position Spotify reported, and when. Used to interpolate between polls.
    private var anchorPosition: Double = 0
    private var anchorDate = Date()   // "title|artist" of the track whose lyrics are loaded
    
    @objc func previousTapped() {
        spotifyScript.spotifyPreviousTrack()
    }

    @objc func playPauseTapped() {
        spotifyScript.spotifyTogglePlayPause()

        // Fetch the new player state after toggling
        let playerState = self.spotifyScript.fetchCurrentPlayerState()
        
        DispatchQueue.main.async {
            self.setPlaying(playerState == "playing")
            self.updatePlayPauseButton(isPlaying: playerState == "playing")
        }
    }

    // No-op on Macs without a Touch Bar, where the button was never created.
    private func updatePlayPauseButton(isPlaying: Bool) {
        playPauseButton?.title = isPlaying ? "⏸" : "►"
        playPauseButton?.font = NSFont.systemFont(ofSize: isPlaying ? 20 : 14)
    }

    @objc func nextTapped() {
        spotifyScript.spotifyNextTrack()
    }
    
    @objc func quitApp() {
        NSApp.terminate(nil)
    }
    
    // New method to handle the Touch Bar toggle
    @objc private func handleTouchBarToggle(_ notification: Notification) {
        if let userInfo = notification.userInfo, let show = userInfo["showTouchBar"] as? Bool {
            if let windowController = self.view.window?.windowController {
                if show {
                    // Show the Touch Bar by recreating it
                    windowController.touchBar = windowController.makeTouchBar()
                } else {
                    // Hide the Touch Bar by setting it to nil
                    windowController.touchBar = nil
                }
            }
        }
    }

    // New method to handle the Now Playing window toggle
    @objc private func handleWindowToggle(_ notification: Notification) {
        if let userInfo = notification.userInfo, let show = userInfo["showWindow"] as? Bool {
            if show {
                self.view.window?.makeKeyAndOrderFront(nil)
            } else {
                self.view.window?.orderOut(nil)
            }
        }
    }
    
    @objc func volumeUpTapped() {
        spotifyScript.systemVolumeUp()
    }

    @objc func volumeDownTapped() {
        spotifyScript.systemVolumeDown()
    }
    
    override func viewDidLoad() {
        super.viewDidLoad()
        
        self.view.window?.delegate = self

        // Pass the ObservableObject instance to the SwiftUI view
        let swiftUIView = LyricsWindow(songInfo: self.songInfo,
                                               previousAction: { self.previousTapped() },
                                               playPauseAction: { self.playPauseTapped() },
                                               nextAction: { self.nextTapped() },
                                               scrubAction: { [weak self] newTime in
                                                    self?.seek(to: newTime)
                                               },
                                               shuffleAction: { [weak self] in self?.toggleShuffle() },
                                               repeatAction: { [weak self] in self?.toggleRepeat() })
        
        // Create the NSHostingView with your SwiftUI view
        self.lyricsView = NSHostingView(rootView: swiftUIView)
        // Only enforce a minimum window size. The default options also re-measure the
        // ideal/max size on every update, which re-ran the whole layout 10+ times a second.
        self.lyricsView.sizingOptions = [.minSize]
        self.lyricsView.translatesAutoresizingMaskIntoConstraints = false
                
        self.lyricsContainerView.addSubview(self.lyricsView)
        NSLayoutConstraint.activate([
            self.lyricsView.topAnchor.constraint(equalTo: self.lyricsContainerView.topAnchor),
            self.lyricsView.bottomAnchor.constraint(equalTo: self.lyricsContainerView.bottomAnchor),
            self.lyricsView.leadingAnchor.constraint(equalTo: self.lyricsContainerView.leadingAnchor),
            self.lyricsView.trailingAnchor.constraint(equalTo: self.lyricsContainerView.trailingAnchor)
        ])
        
        // Read with a fallback: the storyboard loads before AppDelegate registers defaults.
        lyricsShown = UserDefaults.standard.object(forKey: "showLyrics") as? Bool ?? true
        songInfo.lyricsVisible = lyricsShown
        horizontalShown = UserDefaults.standard.bool(forKey: "horizontalLayout")
        NotificationCenter.default.addObserver(self, selector: #selector(defaultsChanged), name: UserDefaults.didChangeNotification, object: nil)

        NotificationCenter.default.addObserver(self, selector: #selector(handleTouchBarToggle(_:)), name: .toggleTouchBarNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(handleWindowToggle(_:)), name: .toggleWindowNotification, object: nil)
    }
    
    func windowWillClose(_ notification: Notification) {
        // Post a notification for the AppDelegate to handle
        NotificationCenter.default.post(name: .nowPlayingWindowDidClose, object: nil)
    }
    
    override func viewDidAppear() {
        super.viewDidAppear()
        print("✅ viewDidAppear called, setting first responder")
        
        self.view.window?.makeFirstResponder(self)
        DispatchQueue.main.async { self.fitWindowToContent(animate: false) }
        
        // Set the callbacks BEFORE starting timer
        spotifyScript.onTrackChange = { [weak self] (newInfo: String, albumArt: NSImage?) -> Void in
            DispatchQueue.main.async {
                guard let self else { return }
                let components = newInfo.components(separatedBy: " by ")
                let song = components.first ?? "Unknown Song"
                let artist = components.count > 1 ? components[1] : ""

                // Update the properties on the shared SongInfo object
                // Only assign real changes: every assignment makes SwiftUI redo the layout.
                if self.songInfo.artwork !== albumArt { self.songInfo.artwork = albumArt }
                if self.songInfo.songTitle != song { self.songInfo.songTitle = song }
                if self.songInfo.artist != artist { self.songInfo.artist = artist }

                // Touch Bar mirror — nil unless a Touch Bar exists.
                self.songLabel?.stringValue = song
                self.artistLabel?.stringValue = artist
                self.artworkImageView?.image = albumArt

                self.loadLyricsIfTrackChanged(title: song, artist: artist)
            }
        }

        spotifyScript.onPlayerStateChange = { [weak self] playerState in
            DispatchQueue.main.async {
                guard let self else { return }
                self.setPlaying(playerState == "playing")
                self.updatePlayPauseButton(isPlaying: playerState == "playing")
            }
        }

        
        // Start a timer to update the song every 1 second
        // Ask Spotify for the real position once a second...
        Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            guard let self else { return }
            self.spotifyScript.fetchCurrentTrack()

            let (currentPosition, trackDuration) = self.spotifyScript.fetchPlaybackTime()
            self.anchorPosition = currentPosition
            self.anchorDate = Date()
            if self.songInfo.totalTime != trackDuration { self.songInfo.totalTime = trackDuration }
            self.updateInterpolatedTime()

            let (shuffling, repeating) = self.spotifyScript.fetchShuffleRepeat()
            if self.songInfo.shuffling != shuffling { self.songInfo.shuffling = shuffling }
            if self.songInfo.repeating != repeating { self.songInfo.repeating = repeating }
        }

        // ...and count forward between those polls so the lyric highlight lands on time.
        let tick = Timer(timeInterval: 0.1, repeats: true) { [weak self] _ in
            self?.updateInterpolatedTime()
        }
        RunLoop.main.add(tick, forMode: .common)
    }

    /// Spotify's last reported position plus the time since we asked, while playing.
    private func updateInterpolatedTime() {
        var position = anchorPosition
        if songInfo.isPlaying {
            position += Date().timeIntervalSince(anchorDate)
        }
        if songInfo.totalTime > 0 {
            position = min(position, songInfo.totalTime)
            songInfo.playbackPosition = (position / songInfo.totalTime) * 100
        } else {
            songInfo.playbackPosition = 0
        }
        songInfo.currentTime = position
    }

    private var lyricsShown = true
    private var horizontalShown = false

    /// After switching layouts, snap the window to the new layout's natural size
    /// (keeping the top-left corner where it is).
    private func fitWindowToLayout() {
        guard let window = view.window else { return }
        lyricsView.layoutSubtreeIfNeeded()
        let size = lyricsView.fittingSize
        var frame = window.frame
        let target = window.frameRect(forContentRect: NSRect(origin: .zero, size: size))
        frame.origin.y += frame.height - target.height
        frame.size = target.size
        lyricsExtraHeight = 75
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.25
            window.animator().setFrame(frame, display: true)
        }
    }

    private func toggleShuffle() {
        spotifyScript.spotifyToggleShuffle()
        songInfo.shuffling.toggle()   // show it now; the next poll confirms
    }

    private func toggleRepeat() {
        spotifyScript.spotifyToggleRepeat()
        songInfo.repeating.toggle()
    }

    /// Height the lyrics strip adds (divider + spacing + strip). Re-measured on each hide.
    private var lyricsExtraHeight: CGFloat = 75

    /// Toggle the lyrics without the layout jumping:
    /// show = grow the window first, then fade the lyrics in below the controls;
    /// hide = remove the lyrics first, then shrink the window.
    @objc private func defaultsChanged() {
        let horizontal = UserDefaults.standard.bool(forKey: "horizontalLayout")
        if horizontal != horizontalShown {
            horizontalShown = horizontal
            DispatchQueue.main.async { self.fitWindowToLayout() }
        }

        let show = UserDefaults.standard.object(forKey: "showLyrics") as? Bool ?? true
        guard show != lyricsShown else { return }
        lyricsShown = show

        if show {
            resizeWindow(byHeight: lyricsExtraHeight) { [weak self] in
                guard let self, self.lyricsShown else { return }
                withAnimation(.easeOut(duration: 0.2)) { self.songInfo.lyricsVisible = true }
                DispatchQueue.main.async { self.fitWindowToContent(animate: false, growOnly: true) }
            }
        } else {
            let before = view.window.map { $0.contentRect(forFrameRect: $0.frame).height } ?? 0
            songInfo.lyricsVisible = false
            DispatchQueue.main.async {
                self.lyricsView.layoutSubtreeIfNeeded()
                let extra = before - self.lyricsView.fittingSize.height
                if extra > 20 { self.lyricsExtraHeight = extra }
                self.fitWindowToContent(animate: true)
            }
        }
    }

    /// Grow/shrink the window by `delta` points, keeping its top edge fixed.
    private func resizeWindow(byHeight delta: CGFloat, completion: (() -> Void)? = nil) {
        guard let window = view.window, abs(delta) > 1 else { completion?(); return }
        var frame = window.frame
        frame.size.height += delta
        frame.origin.y -= delta
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.25
            ctx.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            window.animator().setFrame(frame, display: true)
        }, completionHandler: completion)
    }

    /// Resize the window's height to what the SwiftUI view needs, keeping its top edge in place.
    private func fitWindowToContent(animate: Bool, growOnly: Bool = false) {
        guard let window = view.window else { return }
        lyricsView.layoutSubtreeIfNeeded()
        let delta = lyricsView.fittingSize.height - window.contentRect(forFrameRect: window.frame).height
        guard abs(delta) > 1, !(growOnly && delta < 0) else { return }
        if animate {
            resizeWindow(byHeight: delta)
        } else {
            var frame = window.frame
            frame.size.height += delta
            frame.origin.y -= delta
            window.setFrame(frame, display: true)
        }
    }

    /// Freeze the clock at its current value before flipping play/pause, so it doesn't jump.
    private func setPlaying(_ playing: Bool) {
        guard playing != songInfo.isPlaying else { return }
        anchorPosition = songInfo.currentTime
        anchorDate = Date()
        songInfo.isPlaying = playing
    }

    /// Seek in Spotify and move our clock immediately instead of waiting for the next poll.
    private func seek(to time: Double) {
        spotifyScript.spotifySetPlaybackPosition(to: time)
        anchorPosition = time
        anchorDate = Date()
        updateInterpolatedTime()
    }

    /// onTrackChange fires every second, so only hit the network when the track actually changes.
    private func loadLyricsIfTrackChanged(title: String, artist: String) {
        let key = "\(title)|\(artist)"
        guard key != lyricsTrackKey else { return }
        lyricsTrackKey = key

        songInfo.syncedLyrics = []
        songInfo.plainLyrics = nil

        guard !artist.isEmpty, title != "No song playing", title != "Error" else {
            songInfo.lyricsStatus = ""
            return
        }

        songInfo.lyricsStatus = "Loading lyrics…"
        let duration = spotifyScript.fetchPlaybackTime().trackDuration

        lyricsService.fetchLyrics(title: title, artist: artist, duration: duration) { [weak self] result in
            // Ignore late answers for a track we've already skipped past.
            guard let self, self.lyricsTrackKey == key else { return }
            switch result {
            case .synced(let lines):
                self.songInfo.syncedLyrics = lines
                self.songInfo.lyricsStatus = ""
            case .plain(let text):
                self.songInfo.plainLyrics = text
                self.songInfo.lyricsStatus = ""
            case .instrumental:
                self.songInfo.lyricsStatus = "♪ Instrumental ♪"
            case .notFound:
                self.songInfo.lyricsStatus = "No lyrics found"
            }
        }
    }

    override func makeTouchBar() -> NSTouchBar? {
        print("✅ makeTouchBar called")
        let touchBar = NSTouchBar()
        touchBar.delegate = self
        touchBar.defaultItemIdentifiers = [.customTextItem, .lyricsItem, .flexibleSpace, .touchBarSystemVolumeGroup, .controls]
        return touchBar
    }
    
    func touchBar(_ touchBar: NSTouchBar, makeItemForIdentifier identifier: NSTouchBarItem.Identifier) -> NSTouchBarItem? {
        switch identifier {
        case .customTextItem:
            print("✅ Making custom touch bar item")
            let item = NSCustomTouchBarItem(identifier: identifier)
            
            // Artwork image view
            let artworkView = NSImageView()
            artworkView.imageScaling = .scaleProportionallyUpOrDown
            artworkView.translatesAutoresizingMaskIntoConstraints = false
            artworkView.widthAnchor.constraint(equalToConstant: 31).isActive = true
            artworkView.heightAnchor.constraint(equalToConstant: 31).isActive = true
            artworkView.wantsLayer = true
            artworkView.layer?.cornerRadius = 4
            artworkView.layer?.masksToBounds = true
            
            // Song title label
            let titleLabel = NSTextField(labelWithString: "")
            titleLabel.font = NSFont.boldSystemFont(ofSize: 14)
            titleLabel.lineBreakMode = .byTruncatingTail
            titleLabel.setContentHuggingPriority(.defaultLow, for: .horizontal)
            
            // Artist label
            let artistLabel = NSTextField(labelWithString: "")
            artistLabel.font = NSFont.systemFont(ofSize: 12)
            artistLabel.textColor = .secondaryLabelColor
            artistLabel.lineBreakMode = .byTruncatingTail
            artistLabel.setContentHuggingPriority(.defaultLow, for: .horizontal)
            
            // Store references for later updates
            self.songLabel = titleLabel
            self.artistLabel = artistLabel
            self.artworkImageView = artworkView
            
            // Vertical stack for song + artist
            let textStack = NSStackView(views: [titleLabel, artistLabel])
            textStack.orientation = .vertical
            textStack.alignment = .leading
            textStack.spacing = 2
            
            // Horizontal stack for artwork + text
            let mainStack = NSStackView(views: [artworkView, textStack])
            mainStack.orientation = .horizontal
            mainStack.spacing = 8
            mainStack.alignment = .centerY
            
            item.view = mainStack
            return item
            
        case .touchBarSystemVolumeGroup:
            let item = NSCustomTouchBarItem(identifier: identifier)
            
            // Fall back to SF Symbols if the asset-catalog icons are missing.
            let volumeDownImage = NSImage(named: "volumeDownIcon")
                ?? NSImage(systemSymbolName: "speaker.wave.1.fill", accessibilityDescription: "Volume down")
            let volumeUpImage = NSImage(named: "volumeUpIcon")
                ?? NSImage(systemSymbolName: "speaker.wave.3.fill", accessibilityDescription: "Volume up")
            volumeDownImage?.size = NSSize(width: 15, height: 15)
            volumeUpImage?.size = NSSize(width: 15, height: 15)

            let volumeDownButton = NSButton(title: "", target: self, action: #selector(volumeDownTapped))
            volumeDownButton.image = volumeDownImage
            let volumeUpButton = NSButton(title: "", target: self, action: #selector(volumeUpTapped))
            volumeUpButton.image = volumeUpImage

            // Put them in a horizontal stack with no spacing to stick them together
            let stack = NSStackView(views: [volumeDownButton, volumeUpButton])
            stack.orientation = .horizontal
            stack.spacing = -4
            stack.edgeInsets = NSEdgeInsetsZero

            item.view = stack
            return item

        case .controls:
            print("✅ Making controls touch bar item")

            let item = NSCustomTouchBarItem(identifier: identifier)

            // Create buttons
            let prevButton = NSButton(title: "⏮", target: self, action: #selector(previousTapped))
            prevButton.font = NSFont.systemFont(ofSize: 20)

            let playPauseButton = NSButton(title: "►", target: self, action: #selector(playPauseTapped))
            //playPauseButton.font = NSFont.systemFont(ofSize: 18) // smaller if you want different size
            self.playPauseButton = playPauseButton // store reference

            let nextButton = NSButton(title: "⏭", target: self, action: #selector(nextTapped))
            nextButton.font = NSFont.systemFont(ofSize: 20)

            // Put them in a horizontal stack with *no* spacing
            let stack = NSStackView(views: [prevButton, playPauseButton, nextButton])
            stack.orientation = .horizontal
            stack.spacing = -4
            stack.edgeInsets = NSEdgeInsetsZero

            // Assign stack to the item view
            item.view = stack

            return item
            
        default:
            return nil
        }
    }
}
