// Command-line entry point. Prints a one-line result on stdout, which the extension shows as a HUD,
// or an error on stderr with a non-zero exit code.

import Foundation

let usage = """
  Usage:
    walkingpad toggle               start the belt if it's stopped, stop it if it's running
    walkingpad start [kmh]          start the belt, optionally at a speed
    walkingpad stop                 stop the belt
    walkingpad speed <kmh>          set the speed, 0.5-6.0 km/h (starts the belt if needed)
    walkingpad faster|slower [step] change the speed by step km/h (default 0.5)
    walkingpad status               print the current state as JSON

  The pad's Bluetooth identifier is cached in ~/.cache/walkingpad-address.
  """

let cacheURL = FileManager.default.homeDirectoryForCurrentUser
  .appendingPathComponent(".cache/walkingpad-address")

struct UsageError: LocalizedError {
  let errorDescription: String?
}

func number(_ text: String?, default fallback: Double? = nil) throws -> Double? {
  guard let text, !text.trimmingCharacters(in: .whitespaces).isEmpty else { return fallback }
  guard let value = Double(text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")),
    value > 0
  else { throw UsageError(errorDescription: "\"\(text)\" isn't a valid speed. Enter a number of km/h, like 3.5.") }
  return value
}

func format(_ kmh: Double) -> String { String(format: "%.1f km/h", kmh) }

func run(_ command: String, _ args: [String]) async throws -> String {
  // Check input before spending a second or two connecting.
  guard ["status", "stop", "toggle", "start", "speed", "faster", "slower"].contains(command) else {
    throw UsageError(errorDescription: "Unknown command: \(command)\n\n\(usage)")
  }
  _ = try number(args.first)
  if command == "speed", try number(args.first) == nil {
    throw UsageError(errorDescription: "Enter a speed in km/h.")
  }

  let cachedId = (try? String(contentsOf: cacheURL, encoding: .utf8))?
    .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
  let pad = try await Pad.open(padId: cachedId)
  defer { pad.close() }
  if pad.id != cachedId {
    try? FileManager.default.createDirectory(
      at: cacheURL.deletingLastPathComponent(), withIntermediateDirectories: true)
    try? pad.id.write(to: cacheURL, atomically: true, encoding: .utf8)
  }

  switch command {
  case "status":
    let s = try await pad.readStatus()
    return """
      {"running":\(s.running),"speedKmh":\(s.speedKmh),"timeSeconds":\(s.timeSeconds),\
      "distanceKm":\(s.distanceKm),"steps":\(s.steps),"id":"\(pad.id)","name":"\(pad.name)"}
      """

  case "stop":
    try await pad.stop()
    return "Belt stopped"

  case "toggle":
    if try await pad.readStatus().running {
      try await pad.stop()
      return "Belt stopped"
    }
    try await pad.start()
    return "Belt started"

  case "start":
    let speed = try number(args.first)
    let running = (try? await pad.readStatus())?.running ?? false
    if !running { try await pad.start() }
    guard let speed else { return running ? "Belt already running" : "Belt started" }
    if !running { try await pad.waitForCountdown() }
    return "Belt at \(format(try await pad.setSpeed(speed)))"

  case "speed":
    guard let speed = try number(args.first) else { throw UsageError(errorDescription: "Enter a speed in km/h.") }
    if try await pad.readStatus().running != true {
      try await pad.start()
      try await pad.waitForCountdown()
    }
    return "Belt at \(format(try await pad.setSpeed(speed)))"

  case "faster", "slower":
    let step = try number(args.first, default: 0.5)!
    let status = try await pad.readStatus()
    guard status.running else { throw PadError.notRunning }
    let current = max(status.speedKmh, Pad.minSpeed)
    return "Belt at \(format(try await pad.setSpeed(command == "faster" ? current + step : current - step)))"

  default:
    throw UsageError(errorDescription: "Unknown command: \(command)\n\n\(usage)")
  }
}

let arguments = Array(CommandLine.arguments.dropFirst())
guard let command = arguments.first, !["-h", "--help", "help"].contains(command) else {
  print(usage)
  exit(0)
}
do {
  print(try await run(command, Array(arguments.dropFirst())))
  exit(0)
} catch {
  FileHandle.standardError.write(Data("\(error.localizedDescription)\n".utf8))
  exit(1)
}
