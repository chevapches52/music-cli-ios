import Foundation

final class ICYMetadataReader: NSObject, URLSessionDataDelegate {
    private enum State {
        case audio(Int)
        case length
        case meta(Int)
    }

    private var session: URLSession?
    private var task: URLSessionDataTask?
    private var metaint = 0
    private var buffer = Data()
    private var state: State = .length
    private let onTitle: (String) -> Void

    init(onTitle: @escaping (String) -> Void) {
        self.onTitle = onTitle
        super.init()
    }

    func start(url: URL) {
        stop()
        buffer.removeAll()
        metaint = 0
        state = .length

        var request = URLRequest(url: url)
        request.setValue("1", forHTTPHeaderField: "Icy-MetaData")
        request.timeoutInterval = 20

        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 20
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData

        let session = URLSession(configuration: configuration, delegate: self, delegateQueue: nil)
        self.session = session
        let task = session.dataTask(with: request)
        self.task = task
        task.resume()
    }

    func stop() {
        task?.cancel()
        task = nil
        session?.invalidateAndCancel()
        session = nil
        buffer.removeAll()
    }

    func urlSession(
        _ session: URLSession,
        dataTask: URLSessionDataTask,
        didReceive response: URLResponse,
        completionHandler: @escaping (URLSession.ResponseDisposition) -> Void
    ) {
        if let http = response as? HTTPURLResponse {
            for (key, value) in http.allHeaderFields {
                if String(describing: key).lowercased() == "icy-metaint" {
                    metaint = Int("\(value)") ?? 0
                }
            }
        }
        if metaint > 0 {
            state = .audio(metaint)
            completionHandler(.allow)
        } else {
            completionHandler(.cancel)
        }
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        guard metaint > 0 else { return }
        buffer.append(data)
        parseBuffer()
    }

    private func parseBuffer() {
        var keepGoing = true
        while keepGoing {
            switch state {
            case .audio(let remaining):
                if buffer.count >= remaining {
                    buffer.removeFirst(remaining)
                    state = .length
                } else {
                    state = .audio(remaining - buffer.count)
                    buffer.removeAll(keepingCapacity: true)
                    keepGoing = false
                }

            case .length:
                guard !buffer.isEmpty else {
                    keepGoing = false
                    break
                }
                // The guard above sets keepGoing before breaking out of the switch.
                let length = Int(buffer.removeFirst()) * 16
                state = length == 0 ? .audio(metaint) : .meta(length)

            case .meta(let remaining):
                if buffer.count >= remaining {
                    let metadata = buffer.prefix(remaining)
                    buffer.removeFirst(remaining)
                    parseMetadata(metadata)
                    state = .audio(metaint)
                } else {
                    state = .meta(remaining - buffer.count)
                    buffer.removeAll(keepingCapacity: true)
                    keepGoing = false
                }
            }
        }
    }

    private func parseMetadata(_ data: Data) {
        guard let text = String(data: data, encoding: .utf8)
            ?? String(data: data, encoding: .isoLatin1) else { return }
        guard let start = text.range(of: "StreamTitle='") else { return }
        let rest = text[start.upperBound...]
        guard let end = rest.range(of: "';") else { return }
        let title = String(rest[..<end.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return }
        onTitle(title)
    }
}
