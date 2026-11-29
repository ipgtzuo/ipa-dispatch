import Foundation

/// Streams a remote IPA to disk with progress, cancellation and a long resource
/// timeout. Stalled connections fail on the request timeout; the UI can cancel.
final class URLDownloader: NSObject, URLSessionDownloadDelegate {
    enum DownloadError: LocalizedError {
        case badStatus(Int)
        case moveFailed

        var errorDescription: String? {
            switch self {
            case .badStatus(let code): return "HTTP \(code)"
            case .moveFailed: return "Could not save the downloaded file."
            }
        }
    }

    private let destination: URL
    private var session: URLSession?
    private var task: URLSessionDownloadTask?
    private var finished = false
    private var lastUpdate = Date()
    private var lastBytes: Int64 = 0
    private var speed: Double = 0

    var onProgress: ((Double, Int64, Int64, Double) -> Void)?
    var onFinish: ((Result<URL, Error>) -> Void)?

    init(destination: URL) {
        self.destination = destination
        super.init()
    }

    func start(_ url: URL) {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 60
        config.timeoutIntervalForResource = 60 * 60 * 24
        config.waitsForConnectivity = true
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        let queue = OperationQueue()
        queue.maxConcurrentOperationCount = 1
        let session = URLSession(configuration: config, delegate: self, delegateQueue: queue)
        self.session = session
        let task = session.downloadTask(with: url)
        self.task = task
        task.resume()
    }

    func cancel() {
        task?.cancel()
        session?.invalidateAndCancel()
        session = nil
        task = nil
    }

    private func finish(_ result: Result<URL, Error>) {
        guard !finished else { return }
        finished = true
        session?.finishTasksAndInvalidate()
        session = nil
        task = nil
        onFinish?(result)
    }

    func urlSession(_ session: URLSession,
                    downloadTask: URLSessionDownloadTask,
                    didWriteData bytesWritten: Int64,
                    totalBytesWritten: Int64,
                    totalBytesExpectedToWrite: Int64) {
        let now = Date()
        let elapsed = now.timeIntervalSince(lastUpdate)
        if elapsed >= 0.25 {
            speed = Double(totalBytesWritten - lastBytes) / max(elapsed, 0.001)
            lastUpdate = now
            lastBytes = totalBytesWritten
        }
        let fraction = totalBytesExpectedToWrite > 0
            ? min(1, max(0, Double(totalBytesWritten) / Double(totalBytesExpectedToWrite)))
            : 0
        onProgress?(fraction, totalBytesWritten, totalBytesExpectedToWrite, speed)
    }

    func urlSession(_ session: URLSession,
                    downloadTask: URLSessionDownloadTask,
                    didFinishDownloadingTo location: URL) {
        if let response = downloadTask.response as? HTTPURLResponse,
           !(200...299).contains(response.statusCode) {
            finish(.failure(DownloadError.badStatus(response.statusCode)))
            return
        }
        do {
            if FileManager.default.fileExists(atPath: destination.path) {
                try FileManager.default.removeItem(at: destination)
            }
            try FileManager.default.moveItem(at: location, to: destination)
            finish(.success(destination))
        } catch {
            finish(.failure(DownloadError.moveFailed))
        }
    }

    func urlSession(_ session: URLSession,
                    task: URLSessionTask,
                    didCompleteWithError error: Error?) {
        guard let error else { return } // success is handled by didFinishDownloadingTo
        if (error as NSError).code == NSURLErrorCancelled {
            finish(.failure(CancellationError()))
        } else {
            finish(.failure(error))
        }
    }
}
