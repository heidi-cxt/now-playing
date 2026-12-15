//
//  LyricsService.swift
//  lyrics
//
//  Fetches lyrics from LRCLIB (https://lrclib.net), a free database of
//  time-synced lyrics. No API key needed.
//

import Foundation

struct LyricLine: Identifiable, Equatable {
    let id: Int
    let time: Double   // seconds from the start of the track
    let text: String
}

enum LyricsResult {
    case synced([LyricLine])
    case plain(String)
    case instrumental
    case notFound
}

final class LyricsService {

    private struct Record: Decodable {
        let instrumental: Bool?
        let plainLyrics: String?
        let syncedLyrics: String?
        let duration: Double?
    }

    private let session: URLSession = {
        let config = URLSessionConfiguration.default
        // LRCLIB asks clients to identify themselves.
        config.httpAdditionalHeaders = ["User-Agent": "lyrics-mac-app/1.0"]
        config.timeoutIntervalForRequest = 10
        return URLSession(configuration: config)
    }()

    /// Looks up lyrics for a track. `completion` is called on the main queue.
    func fetchLyrics(title: String, artist: String, duration: Double,
                     completion: @escaping (LyricsResult) -> Void) {
        let finish: (LyricsResult) -> Void = { result in
            DispatchQueue.main.async { completion(result) }
        }

        // 1. Exact match (needs the duration, within ~2 s).
        var get = URLComponents(string: "https://lrclib.net/api/get")!
        get.queryItems = [
            URLQueryItem(name: "track_name", value: title),
            URLQueryItem(name: "artist_name", value: artist),
            URLQueryItem(name: "duration", value: String(Int(duration.rounded())))
        ]

        request(get.url!, as: Record.self) { [weak self] record in
            if let record, let result = Self.result(from: record) {
                finish(result)
                return
            }
            // 2. Fall back to a search and take the closest-length hit.
            var search = URLComponents(string: "https://lrclib.net/api/search")!
            search.queryItems = [
                URLQueryItem(name: "track_name", value: title),
                URLQueryItem(name: "artist_name", value: artist)
            ]
            self?.request(search.url!, as: [Record].self) { records in
                let best = (records ?? [])
                    .sorted { abs(($0.duration ?? 0) - duration) < abs(($1.duration ?? 0) - duration) }
                    .sorted { ($0.syncedLyrics != nil) && ($1.syncedLyrics == nil) }
                    .first
                finish(best.flatMap(Self.result(from:)) ?? .notFound)
            }
        }
    }

    private func request<T: Decodable>(_ url: URL, as type: T.Type,
                                       completion: @escaping (T?) -> Void) {
        session.dataTask(with: url) { data, response, _ in
            guard let http = response as? HTTPURLResponse, http.statusCode == 200,
                  let data else { completion(nil); return }
            completion(try? JSONDecoder().decode(T.self, from: data))
        }.resume()
    }

    private static func result(from record: Record) -> LyricsResult? {
        if record.instrumental == true { return .instrumental }
        if let synced = record.syncedLyrics, !synced.isEmpty {
            let lines = parseLRC(synced)
            if !lines.isEmpty { return .synced(lines) }
        }
        if let plain = record.plainLyrics, !plain.isEmpty { return .plain(plain) }
        return nil
    }

    /// Parses "[mm:ss.xx] line" format. A line may carry several timestamps.
    static func parseLRC(_ lrc: String) -> [LyricLine] {
        let pattern = try! NSRegularExpression(pattern: #"\[(\d+):(\d+(?:\.\d+)?)\]"#)
        var lines: [(Double, String)] = []

        for raw in lrc.components(separatedBy: .newlines) {
            let ns = raw as NSString
            let matches = pattern.matches(in: raw, range: NSRange(location: 0, length: ns.length))
            guard let last = matches.last else { continue }
            let text = ns.substring(from: last.range.location + last.range.length)
                .trimmingCharacters(in: .whitespaces)
            for m in matches {
                let minutes = Double(ns.substring(with: m.range(at: 1))) ?? 0
                let seconds = Double(ns.substring(with: m.range(at: 2))) ?? 0
                lines.append((minutes * 60 + seconds, text))
            }
        }

        return lines.sorted { $0.0 < $1.0 }
            .enumerated()
            .map { LyricLine(id: $0.offset, time: $0.element.0, text: $0.element.1) }
    }
}
