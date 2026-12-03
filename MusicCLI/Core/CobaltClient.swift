import Foundation

struct CobaltResult {
    let url: URL
    let title: String?
}

enum CobaltError: LocalizedError {
    case message(String)

    var errorDescription: String? {
        switch self {
        case .message(let text): return text
        }
    }
}

enum CobaltClient {
    static func resolve(link: String, server: String) async throws -> CobaltResult {
        let trimmed = link.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let serverURL = URL(string: server.trimmingCharacters(in: .whitespacesAndNewlines)),
              let scheme = serverURL.scheme,
              scheme == "http" || scheme == "https" else {
            throw CobaltError.message("Некорректный адрес cobalt-сервера в настройках.")
        }
        guard !trimmed.isEmpty, let sourceURL = URL(string: trimmed) else {
            throw CobaltError.message("Вставь корректную ссылку на трек или плейлист.")
        }
        _ = sourceURL

        var request = URLRequest(url: serverURL)
        request.httpMethod = "POST"
        request.timeoutInterval = 25
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        let body: [String: Any] = [
            "url": trimmed,
            "downloadMode": "audio",
            "audioFormat": "mp3",
            "filenameStyle": "basic"
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw CobaltError.message("Сервер не ответил.")
        }
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            let text = String(data: data, encoding: .utf8) ?? ""
            throw CobaltError.message("Непонятный ответ сервера: \(text.prefix(180))")
        }

        if http.statusCode >= 400 || (json["status"] as? String) == "error" {
            throw CobaltError.message(errorText(from: json, fallback: "Сервер отклонил запрос (HTTP \(http.statusCode))."))
        }

        if let value = json["url"] as? String, let url = URL(string: value) {
            return CobaltResult(url: url, title: json["filename"] as? String)
        }

        if let picker = json["picker"] as? [[String: Any]],
           let first = picker.first,
           let value = first["url"] as? String,
           let url = URL(string: value) {
            let title = first["filename"] as? String
            return CobaltResult(url: url, title: title == "Без названия" ? nil : title)
        }

        throw CobaltError.message(errorText(from: json, fallback: "Сервер не вернул ссылку на аудио."))
    }

    static func download(_ remote: URL, suggestedTitle: String?) async throws -> URL {
        var request = URLRequest(url: remote)
        request.timeoutInterval = 60

        let (temporary, response) = try await URLSession.shared.download(for: request)
        let mime = (response as? HTTPURLResponse)?.value(forHTTPHeaderField: "Content-Type")?.lowercased() ?? ""

        let ext: String
        if mime.contains("flac") {
            ext = "flac"
        } else if mime.contains("mp4") || mime.contains("m4a") {
            ext = "m4a"
        } else if mime.contains("aac") {
            ext = "aac"
        } else if remote.pathExtension.lowercased() == "opus" {
            ext = "opus"
        } else {
            ext = "mp3"
        }

        var base = suggestedTitle?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if base.isEmpty {
            base = remote.deletingPathExtension().lastPathComponent
        }
        if base.isEmpty {
            base = "track"
        }
        let invalid = CharacterSet(charactersIn: "/\\:*?\"<>|")
        base = base.components(separatedBy: invalid).joined(separator: " ")
        base = String(base.prefix(90))
        if base.isEmpty { base = "track" }

        let fm = FileManager.default
        var destination = AppPaths.imports.appendingPathComponent(base).appendingPathExtension(ext)
        var counter = 2
        while fm.fileExists(atPath: destination.path) {
            destination = AppPaths.imports
                .appendingPathComponent("\(base) \(counter)")
                .appendingPathExtension(ext)
            counter += 1
        }

        try fm.moveItem(at: temporary, to: destination)
        return destination
    }

    private static func errorText(from json: [String: Any], fallback: String) -> String {
        if let error = json["error"] as? [String: Any] {
            if let code = error["code"] as? String {
                return "cobalt: \(humanReadable(code))"
            }
            if let text = error["message"] as? String {
                return text
            }
        }
        if let error = json["error"] as? String {
            return error
        }
        if let text = json["text"] as? String {
            return text
        }
        return fallback
    }

    private static func humanReadable(_ code: String) -> String {
        switch code {
        case "api.rate-limit": return "лимит запросов, попробуй позже"
        case "api.auth": return "сервер требует API-ключ"
        case "link.unsupported": return "ссылка не поддерживается"
        case "fetch.fail": return "не удалось получить медиа"
        case "content.video.unavailable": return "видео недоступно"
        case "content.video.region": return "видео заблокировано в регионе"
        case "content.video.age": return "нужен возрастной доступ"
        default: return code
        }
    }
}
