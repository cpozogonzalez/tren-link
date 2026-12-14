import Foundation

#if os(macOS)
import Network

struct HTTPRequestPayload {
    let method: String
    let path: String
    let body: Data
}

final class WebControlServer {
    private let port: UInt16
    private let queue = DispatchQueue(label: "com.trenlink.webcontrol")
    private var listener: NWListener?
    private let handler: (HTTPRequestPayload) -> (status: Int, contentType: String, body: Data)

    init(port: UInt16 = 8765, handler: @escaping (HTTPRequestPayload) -> (status: Int, contentType: String, body: Data)) {
        self.port = port
        self.handler = handler
    }

    func start() throws {
        let params = NWParameters.tcp
        params.allowLocalEndpointReuse = true
        let nwPort = NWEndpoint.Port(rawValue: port) ?? 8765
        let listener = try NWListener(using: params, on: nwPort)
        listener.stateUpdateHandler = { state in
            switch state {
            case .ready:
                print("[Web] Control Center available at http://localhost:\(self.port)")
            case .failed(let err):
                print("[Web] Server failed: \(err.localizedDescription)")
            default:
                break
            }
        }
        listener.newConnectionHandler = { [weak self] conn in
            self?.handleConnection(conn)
        }
        self.listener = listener
        listener.start(queue: queue)
    }

    func stop() {
        listener?.cancel()
        listener = nil
    }

    private func handleConnection(_ connection: NWConnection) {
        connection.start(queue: queue)
        receiveLoop(connection: connection, accumulated: Data())
    }

    private func receiveLoop(connection: NWConnection, accumulated: Data) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 65536) { [weak self] data, _, isComplete, error in
            guard let self else { return }
            if let error {
                print("[Web] Connection receive error: \(error.localizedDescription)")
                connection.cancel()
                return
            }

            var buffer = accumulated
            if let data, !data.isEmpty {
                buffer.append(data)
            }

            if let parsed = self.parseCompleteHTTPRequest(from: buffer) {
                let response = self.handler(parsed)
                self.sendResponse(
                    connection: connection,
                    status: response.status,
                    contentType: response.contentType,
                    body: response.body
                )
                return
            }

            if isComplete {
                connection.cancel()
                return
            }

            self.receiveLoop(connection: connection, accumulated: buffer)
        }
    }

    private func parseCompleteHTTPRequest(from buffer: Data) -> HTTPRequestPayload? {
        let separator = Data([0x0D, 0x0A, 0x0D, 0x0A]) // \r\n\r\n
        guard let range = buffer.range(of: separator) else {
            return nil
        }

        let headerData = buffer.subdata(in: 0..<range.lowerBound)
        guard let headerString = String(data: headerData, encoding: .utf8) else {
            return nil
        }

        let lines = headerString.components(separatedBy: "\r\n")
        guard let requestLine = lines.first else { return nil }
        let parts = requestLine.split(separator: " ")
        guard parts.count >= 2 else { return nil }

        let method = String(parts[0]).uppercased()
        let rawTarget = String(parts[1])
        let path = rawTarget.split(separator: "?").first.map(String.init) ?? rawTarget

        var contentLength = 0
        for line in lines.dropFirst() {
            if let colon = line.firstIndex(of: ":") {
                let key = line[..<colon].trimmingCharacters(in: .whitespaces).lowercased()
                if key == "content-length" {
                    let val = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
                    contentLength = Int(val) ?? 0
                }
            }
        }

        let bodyStart = range.upperBound
        let availableBodyCount = buffer.count - bodyStart
        guard availableBodyCount >= contentLength else {
            return nil
        }

        let body = contentLength > 0
            ? buffer.subdata(in: bodyStart..<(bodyStart + contentLength))
            : Data()

        return HTTPRequestPayload(method: method, path: path, body: body)
    }

    private func sendResponse(connection: NWConnection, status: Int, contentType: String, body: Data) {
        let reason: String
        switch status {
        case 200: reason = "OK"
        case 204: reason = "No Content"
        case 400: reason = "Bad Request"
        case 404: reason = "Not Found"
        default: reason = "Internal Server Error"
        }

        var header = "HTTP/1.1 \(status) \(reason)\r\n"
        header += "Content-Type: \(contentType)\r\n"
        header += "Content-Length: \(body.count)\r\n"
        header += "Access-Control-Allow-Origin: *\r\n"
        header += "Access-Control-Allow-Methods: GET, POST, OPTIONS\r\n"
        header += "Access-Control-Allow-Headers: Content-Type\r\n"
        header += "Cache-Control: no-store\r\n"
        header += "Connection: close\r\n\r\n"

        var packet = Data(header.utf8)
        packet.append(body)

        connection.send(content: packet, completion: .contentProcessed { _ in
            connection.cancel()
        })
    }
}
#endif
