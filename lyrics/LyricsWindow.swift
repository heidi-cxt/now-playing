//
//  LyricsWindow.swift
//  lyrics
//
//  Created by heidi *⊹🥛◌◞🐈‍⬛𓂂𓏸  on 12/08/2025.
//

import SwiftUI

struct LyricsWindow: View {
    @ObservedObject var songInfo: SongInfo
    
    // Button callbacks, wired up by ViewController
    var previousAction: () -> Void
    var playPauseAction: () -> Void
    var nextAction: () -> Void
    var scrubAction: (Double) -> Void
    var shuffleAction: () -> Void = {}
    var repeatAction: () -> Void = {}
    
    // Local state to manage slider interaction
    @State private var isEditing = false
    @State private var scrubValue: Double = 0.0

    // Shared with the menu bar menu's "Show Lyrics" / "Horizontal Layout" items.
    @AppStorage("showLyrics") private var showLyrics = true
    @AppStorage("horizontalLayout") private var horizontalLayout = false
    // Horizontal layout only: show the artwork as a spinning record.
    @AppStorage("vinylArtwork") private var vinylArtwork = false
    
    // Helper function to format seconds into "mm:ss"
    private func formatTime(_ timeInSeconds: Double) -> String {
        let minutes = Int(timeInSeconds) / 60
        let seconds = Int(timeInSeconds) % 60
        return String(format: "%02d:%02d", minutes, seconds)
    }
    
    var body: some View {
        Group {
            if horizontalLayout { horizontalBody } else { verticalBody }
        }
        .padding()
        // Pin to the top so the artwork stays put while the window resizes.
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    // MARK: - Layouts

    /// The original tall layout: artwork on top, controls, lyrics below.
    private var verticalBody: some View {
        VStack(spacing: 10) {
            squareArtwork(size: 170)

            VStack(spacing: 2) {
                Text(songInfo.songTitle)
                    .font(.headline)
                    .fontWeight(.bold)
                    .multilineTextAlignment(.center)
                Text(songInfo.artist)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
            }
            
            scrubber(timeInset: 20)
                .padding(.horizontal)

            transportButtons
                .frame(maxWidth: .infinity)
                .overlay(alignment: .trailing) { lyricsButton }

            if songInfo.lyricsVisible {
                Divider()
                lyricsPanel
            }
        }
        // No fixed minHeight: the smallest window is whatever the content needs
        // (artwork + controls, plus the one-line lyrics strip when it is shown).
        .frame(minWidth: 250, idealWidth: 250)
    }

    /// Wide, short layout: artwork on the left, info and controls on the right,
    /// lyrics in a full-width strip underneath.
    private var horizontalBody: some View {
        VStack(spacing: 10) {
            HStack(alignment: .center, spacing: 16) {
                Group {
                    if vinylArtwork {
                        VinylView(artwork: songInfo.artwork, isPlaying: songInfo.isPlaying, size: 124)
                    } else {
                        squareArtwork(size: 124)
                    }
                }
                .transition(.opacity)

                VStack(alignment: .leading, spacing: 8) {
                    // Title row with the option icons on the top right.
                    HStack(alignment: .top, spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(songInfo.songTitle)
                                .font(.headline)
                                .fontWeight(.bold)
                                .lineLimit(1)
                            Text(songInfo.artist)
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 8)
                        vinylButton
                        lyricsButton
                    }

                    scrubber(timeInset: 0)

                    HStack(spacing: 15) {
                        transportButtons
                        Spacer()
                        shuffleButton
                        repeatButton
                    }
                }
            }

            if songInfo.lyricsVisible {
                Divider()
                lyricsPanel
            }
        }
        .frame(minWidth: 440, idealWidth: 460)
    }

    // MARK: - Shared pieces

    @ViewBuilder
    private func squareArtwork(size: CGFloat) -> some View {
        if let artwork = songInfo.artwork {
            Image(nsImage: artwork)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: size, height: size)
                .cornerRadius(10)
        } else {
            RoundedRectangle(cornerRadius: 10)
                .fill(Color.gray)
                .frame(width: size, height: size)
                .overlay(Text("No Artwork").foregroundColor(.white))
        }
    }

    private func scrubber(timeInset: CGFloat) -> some View {
        VStack(spacing: 0) {
            GeometryReader { geometry in
                let fraction = songInfo.totalTime > 0 ? CGFloat(scrubValue / songInfo.totalTime) : 0
                ZStack(alignment: .leading) {
                    // The track
                    Capsule()
                        .fill(Color.gray.opacity(0.2))
                        .frame(height: 5)

                    // The filled part of the track
                    Capsule()
                        .fill(Color.gray)
                        .frame(width: geometry.size.width * fraction, height: 5)
                    
                    // The draggable thumb
                    Circle()
                        .fill(Color.white)
                        .frame(width: 8, height: 8)
                        .shadow(radius: 2)
                        .offset(x: max(0, geometry.size.width * fraction - 7.5))
                        .gesture(
                            DragGesture()
                                .onChanged { value in
                                    isEditing = true
                                    let newPosition = (value.location.x / geometry.size.width) * songInfo.totalTime
                                    scrubValue = min(songInfo.totalTime, max(0, newPosition))
                                }
                                .onEnded { _ in
                                    isEditing = false
                                    scrubAction(self.scrubValue)
                                }
                        )
                }
            }
            .frame(height: 15)
            .onAppear {
                scrubValue = songInfo.currentTime
            }
            .onChange(of: songInfo.currentTime) { _, newValue in
                if !isEditing {
                    scrubValue = newValue
                }
            }

            HStack {
                Text(formatTime(isEditing ? scrubValue : songInfo.currentTime))
                Spacer()
                Text(formatTime(songInfo.totalTime))
            }
            .font(.caption)
            .monospacedDigit()
            .foregroundColor(.secondary)
            .padding(.horizontal, timeInset)
        }
    }

    private var transportButtons: some View {
        HStack(spacing: 15) {
            Button(action: previousAction) {
                Image(systemName: "backward.end.fill")
                    .font(.title)
            }
            .buttonStyle(BorderlessButtonStyle())

            Button(action: playPauseAction) {
                Image(systemName: songInfo.isPlaying ? "pause.fill" : "play.fill")
                    .font(.largeTitle)
                    .frame(width: 30)   // play/pause glyphs differ in width; stop the row shifting
            }
            .buttonStyle(BorderlessButtonStyle())
            
            Button(action: nextAction) {
                Image(systemName: "forward.end.fill")
                    .font(.title)
            }
            .buttonStyle(BorderlessButtonStyle())
        }
    }

    private func optionButton(_ symbol: String, isOn: Bool, help: String,
                              action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.title3)
                .foregroundColor(isOn ? .accentColor : .secondary)
        }
        .buttonStyle(BorderlessButtonStyle())
        .help(help)
    }

    private var lyricsButton: some View {
        optionButton(showLyrics ? "quote.bubble.fill" : "quote.bubble", isOn: showLyrics,
                     help: showLyrics ? "Hide lyrics" : "Show lyrics") { showLyrics.toggle() }
    }

    private var vinylButton: some View {
        optionButton("opticaldisc", isOn: vinylArtwork,
                     help: vinylArtwork ? "Show album artwork" : "Show spinning record") {
            withAnimation(.easeInOut(duration: 0.3)) { vinylArtwork.toggle() }
        }
    }

    private var shuffleButton: some View {
        optionButton("shuffle", isOn: songInfo.shuffling,
                     help: songInfo.shuffling ? "Shuffle on" : "Shuffle off", action: shuffleAction)
    }

    private var repeatButton: some View {
        optionButton("repeat", isOn: songInfo.repeating,
                     help: songInfo.repeating ? "Repeat on" : "Repeat off", action: repeatAction)
    }

    // MARK: - Lyrics

    /// How long one lyric line takes to slide out and the next to slide in.
    private let lineAnimation = Animation.easeInOut(duration: 0.3)

    /// Height of the default one-line strip. Drag the window taller than this
    /// (past `expandedThreshold`) and the full lyrics list appears instead.
    private let stripHeight: CGFloat = 54
    private let expandedThreshold: CGFloat = 110

    /// Fills whatever height the window gives it: one line by default, a list when enlarged.
    private var lyricsPanel: some View {
        GeometryReader { geo in
            if geo.size.height < expandedThreshold {
                currentLineStrip
                    .frame(width: geo.size.width, height: geo.size.height)
            } else {
                expandedLyrics(height: geo.size.height)
            }
        }
        .frame(minHeight: stripHeight, maxHeight: .infinity)
        .clipped()
    }

    /// Default: only the line being sung right now.
    private var currentLineStrip: some View {
        ZStack {
            if !songInfo.syncedLyrics.isEmpty {
                if let index = songInfo.currentLineIndex {
                    let line = songInfo.syncedLyrics[index]
                    lyricText(line.text.isEmpty ? "♪" : line.text, primary: true)
                        .id(line.id)   // new id per line -> SwiftUI runs the transition
                        .onTapGesture { scrubAction(line.time) }
                        .transition(.asymmetric(
                            insertion: .move(edge: .bottom).combined(with: .opacity),
                            removal: .move(edge: .top).combined(with: .opacity)))
                } else {
                    lyricText("♪", primary: false)   // before the first line
                }
            } else if songInfo.plainLyrics != nil {
                lyricText("Lyrics aren't synced for this song", primary: false)
            } else {
                lyricText(songInfo.lyricsStatus, primary: false)
            }
        }
        .animation(lineAnimation, value: songInfo.currentLineIndex)
        .animation(lineAnimation, value: songInfo.songTitle)
    }

    /// Enlarged window: every line, with the current one highlighted and kept centered.
    @ViewBuilder
    private func expandedLyrics(height: CGFloat) -> some View {
        if !songInfo.syncedLyrics.isEmpty {
            let current = songInfo.currentLineIndex
            ScrollViewReader { proxy in
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 8) {
                        ForEach(songInfo.syncedLyrics) { line in
                            lyricText(line.text.isEmpty ? "♪" : line.text, primary: line.id == current)
                                .opacity(line.id == current ? 1 : 0.6)
                                .id(line.id)
                                .onTapGesture { scrubAction(line.time) }
                        }
                    }
                    // Lets the first and last lines sit in the middle too.
                    .padding(.vertical, height / 2)
                }
                .onChange(of: current) { _, newValue in
                    guard let newValue else { return }
                    withAnimation(lineAnimation) { proxy.scrollTo(newValue, anchor: .center) }
                }
                .onAppear {
                    if let current { proxy.scrollTo(current, anchor: .center) }
                }
            }
        } else if let plain = songInfo.plainLyrics {
            ScrollView {
                Text(plain)
                    .font(.callout)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
            }
        } else {
            lyricText(songInfo.lyricsStatus, primary: false)
                .frame(maxHeight: .infinity)
        }
    }

    private func lyricText(_ text: String, primary: Bool) -> some View {
        Text(text)
            .font(primary ? .title3.bold() : .callout)
            .foregroundColor(primary ? .primary : .secondary)
            .multilineTextAlignment(.center)
            .lineLimit(2)
            .minimumScaleFactor(0.75)
            .frame(maxWidth: .infinity)
    }
}


// MARK: - Spinning record

/// The album artwork as the label of a vinyl record that spins while playing
/// and holds its angle when paused.
struct VinylView: View {
    let artwork: NSImage?
    let isPlaying: Bool
    let size: CGFloat

    /// One full turn every 4 seconds.
    private let degreesPerSecond = 90.0

    @State private var baseAngle = 0.0      // angle when the current spin started
    @State private var spinStart: Date?     // nil while paused

    var body: some View {
        TimelineView(.animation(paused: !isPlaying)) { context in
            // Only the rotation changes per frame; the record itself is built once
            // and rendered as a single flattened layer.
            VinylRecord(artwork: artwork, size: size)
                .rotationEffect(.degrees(angle(at: context.date)))
        }
        .frame(width: size, height: size)
        .onAppear { if isPlaying { spinStart = Date() } }
        .onChange(of: isPlaying) { _, playing in
            if playing {
                spinStart = Date()
            } else {
                baseAngle = angle(at: Date())
                spinStart = nil
            }
        }
    }

    private func angle(at date: Date) -> Double {
        guard let spinStart else { return baseAngle }
        return baseAngle + date.timeIntervalSince(spinStart) * degreesPerSecond
    }
}

private struct VinylRecord: View, Equatable {
    let artwork: NSImage?
    let size: CGFloat

    static func == (a: Self, b: Self) -> Bool { a.artwork === b.artwork && a.size == b.size }

    var body: some View {
        ZStack {
            Circle().fill(Color(white: 0.07))

            // Grooves
            ForEach(0..<6) { i in
                Circle()
                    .stroke(Color.white.opacity(0.06), lineWidth: 1)
                    .padding(size * (0.06 + CGFloat(i) * 0.04))
            }

            // Subtle sheen so the spin is visible even on dark covers
            Circle()
                .fill(AngularGradient(colors: [.clear, .white.opacity(0.08), .clear, .white.opacity(0.08), .clear],
                                      center: .center))

            // Label: the album artwork
            Group {
                if let artwork {
                    Image(nsImage: artwork).resizable().aspectRatio(contentMode: .fill)
                } else {
                    Color.gray
                }
            }
            .frame(width: size * 0.48, height: size * 0.48)
            .clipShape(Circle())

            // Spindle hole
            Circle()
                .fill(Color(white: 0.07))
                .frame(width: size * 0.06, height: size * 0.06)
        }
        .frame(width: size, height: size)
        .drawingGroup()
        .shadow(color: .black.opacity(0.4), radius: 4, y: 2)
    }
}
