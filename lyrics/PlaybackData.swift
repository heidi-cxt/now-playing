//
//  PlaybackData.swift
//  lyrics
//
//  Created by heidi *⊹🥛◌◞🐈‍⬛𓂂𓏸  on 12/08/2025.
//

import Foundation
import SwiftUI

class SongInfo: ObservableObject {
    @Published var artwork: NSImage?
    @Published var songTitle: String = "No Song Playing"
    @Published var artist: String = ""
    @Published var playbackPosition: Double = 0.0
    
    // Add these properties to store the time in seconds
    @Published var currentTime: Double = 0.0
    @Published var totalTime: Double = 0.0
    
    @Published var isPlaying: Bool = false
    @Published var shuffling: Bool = false
    @Published var repeating: Bool = false

    // Lyrics for the current track
    @Published var syncedLyrics: [LyricLine] = []
    @Published var plainLyrics: String?
    @Published var lyricsStatus: String = ""   // e.g. "Loading lyrics…", "No lyrics found"

    /// Whether the lyrics strip is on screen. Set by ViewController, which
    /// sequences it with the window resize so the toggle doesn't jump.
    @Published var lyricsVisible: Bool = true

    /// Index of the synced line being sung at `currentTime`, if any.
    var currentLineIndex: Int? {
        syncedLyrics.lastIndex { $0.time <= currentTime }
    }
}
