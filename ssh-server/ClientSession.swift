import Foundation
import Logging
import NIO
import NIOSSH
import SwiftTUIRuntime

actor ClientSession {
  typealias AsyncChannel = NIOAsyncChannel<
    NIOSSHHandler.SSHChannelInboundData,
    NIOSSHHandler.SSHChannelOutboundData
  >

  private let logger: Logger

  private init(logger: Logger) {
    self.logger = logger
  }

  private func run(
    transport: StreamTransport,
    input: StreamTransport.Input,
    environment: [String: String]
  ) async throws -> SessionExit {
    let logger = self.logger
    let session = TerminalSession(
      configuration: SessionConfiguration(
        environment: environment,
        name: "PortfolioApp"
      )
    ) {
      WindowGroup {
        PortfolioView(logger: logger) {
          input.finish()
        }
      }
    }
    defer { input.finish() }
    return try await session.run(on: transport)
  }

  static func serve(_ channel: AsyncChannel) async {
    let logger = {
      var logger = Logger(label: "\(Self.self)")
      logger[metadataKey: "ip"] = "\(channel.channel.remoteAddress?.ipAddress ?? "unknown")"
      return logger
    }()

    defer { logger.trace("Connection closed") }

    do {
      try await channel.executeThenClose { inbound, outbound in
        logger.debug("New connection")
        defer { logger.trace("Closing connection") }

        let session = ClientSession(logger: logger)

        do {
          try await withThrowingDiscardingTaskGroup { group in
            do {
              var hasReceivedPty = false
              var environment: [String: String] = [:]
              var input: StreamTransport.Input?
              var iterator = inbound.makeAsyncIterator()

              while let next = try await iterator.next() {
                switch next {
                case .data(let data):
                  guard case .byteBuffer(let buffer) = data.data else { continue }
                  logger.trace("Received new data event")
                  if let input {
                    await input.send(.input(Array(buffer: buffer)))
                  }

                case .event(.environment(let env)):
                  environment[env.name] = env.value

                case .event(.pseudoTerminal(let pty)):
                  logger.trace(
                    "PTY request: TERM=\(pty.term), COLS=\(pty.terminalCharacterWidth), ROWS=\(pty.terminalRowHeight)",
                  )

                  if hasReceivedPty {
                    logger.trace("Ignoring duplicate PTY request")
                  } else {
                    hasReceivedPty = true
                    if !pty.term.isEmpty, environment["TERM"] == nil {
                      environment["TERM"] = pty.term
                    }
                    let capabilities = TerminalCapabilityProfile.detect(
                      environment: environment,
                      isTTY: true
                    )
                    let initialSize = CellSize(
                      width: pty.terminalCharacterWidth,
                      height: pty.terminalRowHeight
                    )
                    let (transport, streamInput) = StreamTransport.makeStream(
                      initialSize: initialSize,
                      capabilities: capabilities,
                      write: { bytes in
                        try await outbound.write(
                          .init(
                            type: .channel,
                            data: .byteBuffer(channel.channel.allocator.buffer(bytes: bytes))
                          )
                        )
                      }
                    )
                    input = streamInput
                    let sessionEnvironment = environment

                    group.addTask {
                      defer {
                        streamInput.finish()
                        channel.channel.close(promise: nil)
                      }
                      _ = try await session.run(
                        transport: transport,
                        input: streamInput,
                        environment: sessionEnvironment
                      )
                      let exitReply = channel.channel.eventLoop.makePromise(of: Void.self)
                      channel.channel.triggerUserOutboundEvent(
                        SSHChannelRequestEvent.ExitStatus(exitStatus: 0),
                        promise: exitReply
                      )
                      try? await exitReply.futureResult.get()
                    }
                  }

                case .event(.windowChange(let wc)):
                  if let input {
                    await input.send(
                      .resize(
                        CellSize(
                          width: wc.terminalCharacterWidth,
                          height: wc.terminalRowHeight
                        )
                      )
                    )
                  }

                case .event(.channelFailure):
                  throw Error(.unknown)

                case .event(.exec), .event(.shell):
                  if !hasReceivedPty {
                    throw Error(.missingPseudoTerminalRequest)
                  }

                default:
                  logger.trace("Unhandled event in serve \(next)")
                  continue
                }

                if next.wantReply {
                  let reply = channel.channel.eventLoop.makePromise(of: Void.self)
                  channel.channel.triggerUserOutboundEvent(ChannelSuccessEvent(), promise: reply)
                  try await reply.futureResult.get()
                }
              }

              input?.finish()
            } catch {
              group.cancelAll()
              throw error
            }
          }
        } catch {
          let error = error as? Error ?? Error(.unknown, caught: error)
          if channel.channel.isActive, channel.channel.isWritable {
            if !error.errorDescription.isEmpty {
              try await outbound.write(
                .init(
                  type: .channel,
                  data: .byteBuffer(channel.channel.allocator.buffer(string: error.errorDescription))
                )
              )
            }
          }
          throw error
        }
      }
    } catch {
      logger.debug("\(error)")
    }
  }
}

// MARK: ClientSession + Error

extension ClientSession {
  struct Error: Swift.Error, CustomStringConvertible {
    var code: Code
    var caught: Swift.Error?

    init(_ code: Code, caught error: Swift.Error? = nil) {
      self.code = code
      self.caught = error
    }

    var description: String {
      "\(String(reflecting: code))\(caught.map { " Error: \($0)" } ?? "")"
    }

    var errorDescription: String { code.errorDescription }

    enum Code: Hashable, Sendable, LocalizedError {
      case missingPseudoTerminalRequest
      case connectionClosed(gracefully: Bool = false)
      case appInitializationFailed
      case unknown

      var errorDescription: String {
        switch self {
        case .missingPseudoTerminalRequest: "A pseudo terminal is required to access this application."
        case .connectionClosed(let gracefully): gracefully ? "" : "The connection unexpectedly closed."
        case .appInitializationFailed, .unknown: "An unknown error occurred."
        }
      }
    }
  }
}
