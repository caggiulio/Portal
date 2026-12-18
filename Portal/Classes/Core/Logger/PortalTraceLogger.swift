import Foundation
#if canImport(os)
import os
#endif

/// Prints network activity. Each request and response is emitted as a single log entry,
/// so concurrent calls never interleave and the console shows the whole block.
class PortalTraceLogger {
  var logLevel = PortalTraceLoggerLevel.debug

  #if canImport(os)
  private let logger = Logger(subsystem: "Portal", category: "network")
  #endif

  private let redactedHeaderKeys: Set<String> = [HeaderKey.authorization.rawValue.lowercased()]
  private let redactedValue = "<redacted>"

  func logRequest(_ request: PortalRequest) {
    guard logLevel != .none else { return }
    var lines = [
      "⬆️ ----- START REQUEST ----- ⬆️",
      "    -- \(request.method.rawValue) \(fullURL(of: request))"
    ]
    if logLevel == .debug {
      if let headers = request.header, !headers.isEmpty {
        lines.append("    -- Headers:")
        lines += headers.map { "        -- \($0.key.rawValue): \(displayValue(of: $0))" }
      }
      if let body = request.body.flatMap(bodyString) {
        lines.append("    -- Body: \(body)")
      }
    }
    lines.append("⬆️ ----- END REQUEST ----- ⬆️")
    emit(lines)
  }

  func logResponse(for request: PortalRequest, statusCode: Int, data: Data?) {
    guard logLevel != .none else { return }
    let statusIcon = (200..<300).contains(statusCode) ? "✅" : "❌"
    var lines = [
      "⬇️ ----- START RESPONSE ----- ⬇️",
      "    -- \(request.method.rawValue) \(fullURL(of: request))",
      "    -- Status Code: \(statusIcon) \(statusCode)"
    ]
    if logLevel == .debug, let data, let body = String(data: data, encoding: .utf8) {
      lines.append("    -- Body: \(body)")
    }
    lines.append("⬇️ ----- END RESPONSE ----- ⬇️")
    emit(lines)
  }
}

// MARK: - Private

private extension PortalTraceLogger {
  func emit(_ lines: [String]) {
    let message = lines.joined(separator: "\n")
    #if canImport(os)
    logger.debug("\(message, privacy: .public)")
    #else
    print(message)
    #endif
  }

  /// Same composition used by the transports: `path.url` plus encoded `path.query`.
  func fullURL(of request: PortalRequest) -> String {
    guard var components = URLComponents(string: request.path.url) else { return request.path.url }
    components.queryItems = request.path.query
    return components.string ?? request.path.url
  }

  func displayValue(of header: Header) -> String {
    redactedHeaderKeys.contains(header.key.rawValue.lowercased()) ? redactedValue : header.value.rawValue
  }

  func bodyString(_ body: Body) -> String? {
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.sortedKeys]
    guard let data = try? encoder.encode(LoggableEncodable(body.data)) else { return nil }
    return String(data: data, encoding: .utf8)
  }
}

private struct LoggableEncodable: Encodable {
  private let value: Encodable
  init(_ value: Encodable) { self.value = value }
  func encode(to encoder: Encoder) throws { try value.encode(to: encoder) }
}
