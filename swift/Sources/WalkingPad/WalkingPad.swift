import Foundation
import RaycastSwiftMacros

/// What a command reports back. `speedKmh` is the speed the belt was asked to run at, since
/// the belt takes a few seconds to ramp up to it.
struct PadResult: Encodable {
  let id: String
  let name: String
  let running: Bool
  let speedKmh: Double
}

struct PadStatus: Encodable {
  let id: String
  let name: String
  let running: Bool
  let speedKmh: Double
  let timeSeconds: Int
  let distanceKm: Double
  let steps: Int
}

/// Every function takes the identifier of the last pad used, or an empty string to find one nearby.

@raycast func getStatus(padId: String) async throws -> PadStatus {
  let pad = try await Pad.open(padId: padId)
  defer { pad.close() }
  let s = try await pad.readStatus()
  return PadStatus(
    id: pad.id, name: pad.name, running: s.running, speedKmh: s.speedKmh,
    timeSeconds: s.timeSeconds, distanceKm: s.distanceKm, steps: s.steps)
}

@raycast func startBelt(padId: String, speedKmh: Double?) async throws -> PadResult {
  let pad = try await Pad.open(padId: padId)
  defer { pad.close() }
  let status = try? await pad.readStatus()
  if status?.running != true { try await pad.start() }
  guard let speedKmh else { return pad.result(running: true, speedKmh: status?.speedKmh ?? 0) }
  if status?.running != true { try await pad.waitForCountdown() }
  return pad.result(running: true, speedKmh: try await pad.setSpeed(speedKmh))
}

@raycast func stopBelt(padId: String) async throws -> PadResult {
  let pad = try await Pad.open(padId: padId)
  defer { pad.close() }
  try await pad.stop()
  return pad.result(running: false, speedKmh: 0)
}

@raycast func toggleBelt(padId: String) async throws -> PadResult {
  let pad = try await Pad.open(padId: padId)
  defer { pad.close() }
  if try await pad.readStatus().running {
    try await pad.stop()
    return pad.result(running: false, speedKmh: 0)
  }
  try await pad.start()
  return pad.result(running: true, speedKmh: 0)
}

/// Starts the belt first if it's stopped.
@raycast func setSpeed(padId: String, speedKmh: Double) async throws -> PadResult {
  let pad = try await Pad.open(padId: padId)
  defer { pad.close() }
  if try await pad.readStatus().running != true {
    try await pad.start()
    try await pad.waitForCountdown()
  }
  return pad.result(running: true, speedKmh: try await pad.setSpeed(speedKmh))
}

/// Changes the speed of a running belt by `deltaKmh`, which can be negative.
@raycast func changeSpeed(padId: String, deltaKmh: Double) async throws -> PadResult {
  let pad = try await Pad.open(padId: padId)
  defer { pad.close() }
  let status = try await pad.readStatus()
  guard status.running else { throw PadError.notRunning }
  let current = max(status.speedKmh, Pad.minSpeed)
  return pad.result(running: true, speedKmh: try await pad.setSpeed(current + deltaKmh))
}
