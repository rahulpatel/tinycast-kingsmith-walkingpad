import CoreBluetooth
import Foundation

// KingSmith's Bluetooth protocol, as worked out by https://github.com/ph4r05/ph4-walkingpad.
// Commands go to FE02 as `F7 <payload> <checksum> FD`; status comes back on FE01 as `F8 A2 …`.
let serviceUUID = CBUUID(string: "FE00")
let notifyUUID = CBUUID(string: "FE01")
let writeUUID = CBUUID(string: "FE02")

/// Set WALKINGPAD_DEBUG=1 to trace Bluetooth activity on stderr when running the compiled binary by hand.
func debug(_ message: @autoclosure () -> String) {
  guard ProcessInfo.processInfo.environment["WALKINGPAD_DEBUG"] != nil else { return }
  FileHandle.standardError.write(Data("[\(Date().timeIntervalSince1970)] \(message())\n".utf8))
}

enum PadError: LocalizedError, CustomStringConvertible {
  case bluetoothOff
  case bluetoothUnauthorized
  case bluetoothUnavailable
  case notFound
  case connectionFailed(String?)
  case notAWalkingPad
  case noResponse
  case notRunning

  // The Raycast bridge reports errors with `String(describing:)`.
  var description: String { errorDescription ?? "Unknown error" }

  var errorDescription: String? {
    switch self {
    case .bluetoothOff:
      "Bluetooth is turned off. Turn it on in System Settings and try again."
    case .bluetoothUnauthorized:
      "Raycast doesn't have access to Bluetooth. Allow it in System Settings → Privacy & Security → Bluetooth."
    case .bluetoothUnavailable:
      "Bluetooth isn't available on this Mac."
    case .notFound:
      "No WalkingPad found. Make sure it's switched on and not connected to the KS Fit app on your phone."
    case let .connectionFailed(reason):
      "Couldn't connect to the WalkingPad\(reason.map { ": \($0)" } ?? ""). Make sure it isn't connected to the KS Fit app on your phone."
    case .notAWalkingPad:
      "The device isn't a supported WalkingPad."
    case .noResponse:
      "The WalkingPad didn't respond. Try again."
    case .notRunning:
      "The belt isn't running. Start it first."
    }
  }
}

struct BeltStatus {
  let state: UInt8  // 0 idle, 1 running, 5 standby, 9 starting
  let speedKmh: Double
  let timeSeconds: Int
  let distanceKm: Double
  let steps: Int

  var running: Bool { state == 1 || state == 9 || speedKmh > 0 }

  init?(_ data: Data) {
    let d = [UInt8](data)
    guard d.count >= 17, d[0] == 0xF8, d[1] == 0xA2 else { return nil }
    let threeBytes = { (i: Int) in Int(d[i]) << 16 | Int(d[i + 1]) << 8 | Int(d[i + 2]) }
    state = d[2]
    speedKmh = Double(d[3]) / 10
    timeSeconds = threeBytes(5)
    distanceKm = Double(threeBytes(8)) / 100
    steps = threeBytes(11)
  }
}

func packet(_ payload: UInt8...) -> Data {
  let checksum = UInt8(payload.reduce(0) { $0 + Int($1) } % 256)
  return Data([0xF7] + payload + [checksum, 0xFD])
}

/// One connection to a WalkingPad. All CoreBluetooth callbacks and state live on `queue`, and
/// steps run one at a time, so a single pending continuation is enough.
final class Pad: NSObject, CBCentralManagerDelegate, CBPeripheralDelegate, @unchecked Sendable {
  static let minSpeed = 0.5
  static let maxSpeed = 6.0
  /// The pad drops commands sent back to back.
  static let commandGap: UInt64 = 700_000_000
  /// The belt counts down for about 3 seconds after starting and ignores speed changes until it moves.
  static let countdown: UInt64 = 3_000_000_000

  private enum Step { case poweredOn, discovery, connection, status }

  private let queue = DispatchQueue(label: "walkingpad.ble")
  private var central: CBCentralManager!
  private var peripheral: CBPeripheral?
  private var writeCharacteristic: CBCharacteristic?
  private var lastStatus: BeltStatus?

  private var step: Step?
  private var continuation: CheckedContinuation<Void, Error>?
  private var generation = 0

  var id: String { peripheral?.identifier.uuidString ?? "" }
  private(set) var name = "WalkingPad"

  private override init() {
    super.init()
    central = CBCentralManager(delegate: self, queue: queue)
  }

  static func open(padId: String) async throws -> Pad {
    let pad = Pad()
    try await pad.wait(for: .poweredOn, timeout: 5, orFail: .bluetoothUnavailable) {
      if let error = pad.stateError() { pad.finish(.poweredOn, .failure(error)) }
      if pad.central.state == .poweredOn { pad.finish(.poweredOn, .success(())) }
    }
    try await pad.wait(for: .discovery, timeout: 10, orFail: .notFound) {
      if let id = UUID(uuidString: padId),
        let known = pad.central.retrievePeripherals(withIdentifiers: [id]).first
      {
        pad.peripheral = known
        pad.finish(.discovery, .success(()))
      } else {
        pad.central.scanForPeripherals(withServices: nil)
      }
    }
    try await pad.wait(for: .connection, timeout: 10, orFail: .connectionFailed(nil)) {
      pad.peripheral!.delegate = pad
      pad.central.connect(pad.peripheral!)
    }
    return pad
  }

  func close() {
    queue.sync {
      if let peripheral { central.cancelPeripheralConnection(peripheral) }
    }
  }

  func result(running: Bool, speedKmh: Double) -> PadResult {
    PadResult(id: id, name: name, running: running, speedKmh: speedKmh)
  }

  // MARK: Commands

  func readStatus() async throws -> BeltStatus {
    try await wait(for: .status, timeout: 3, orFail: .noResponse) {
      self.write(packet(0xA2, 0, 0))
    }
    return queue.sync { lastStatus! }
  }

  func start() async throws {
    try await send(packet(0xA2, 2, 1))  // manual mode
    try await send(packet(0xA2, 4, 1))  // start belt
  }

  func stop() async throws {
    try await send(packet(0xA2, 1, 0))
  }

  func waitForCountdown() async throws {
    try await Task.sleep(nanoseconds: Self.countdown)
  }

  /// Returns the speed actually set, rounded to 0.1 and limited to what the pad supports.
  func setSpeed(_ kmh: Double) async throws -> Double {
    let speed = min(Self.maxSpeed, max(Self.minSpeed, (kmh * 10).rounded() / 10))
    try await send(packet(0xA2, 1, UInt8(speed * 10)))
    return speed
  }

  private func send(_ data: Data) async throws {
    queue.sync { write(data) }
    try await Task.sleep(nanoseconds: Self.commandGap)
  }

  /// Only call on `queue`.
  private func write(_ data: Data) {
    guard let peripheral, let characteristic = writeCharacteristic else { return }
    debug("write \(data.map { String(format: "%02x", $0) }.joined())")
    let type: CBCharacteristicWriteType =
      characteristic.properties.contains(.writeWithoutResponse) ? .withoutResponse : .withResponse
    peripheral.writeValue(data, for: characteristic, type: type)
  }

  // MARK: Waiting

  private func wait(
    for step: Step, timeout: TimeInterval, orFail timeoutError: PadError, _ start: @escaping () -> Void
  ) async throws {
    try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
      queue.async {
        self.generation += 1
        let generation = self.generation
        self.step = step
        self.continuation = continuation
        debug("waiting for \(step)")
        start()
        self.queue.asyncAfter(deadline: .now() + timeout) {
          if self.generation == generation { self.finish(step, .failure(timeoutError)) }
        }
      }
    }
  }

  /// Resumes the pending step, if it's the one given. Only call on `queue`.
  private func finish(_ step: Step, _ result: Result<Void, Error>) {
    guard self.step == step, let continuation else { return }
    self.step = nil
    self.continuation = nil
    generation += 1
    if step == .discovery { central.stopScan() }
    continuation.resume(with: result)
  }

  /// Fails whichever step is pending. Only call on `queue`.
  private func fail(_ error: Error) {
    if let step { finish(step, .failure(error)) }
  }

  // MARK: CBCentralManagerDelegate

  private func stateError() -> PadError? {
    switch central.state {
    case .poweredOff: .bluetoothOff
    case .unauthorized: .bluetoothUnauthorized
    case .unsupported: .bluetoothUnavailable
    default: nil
    }
  }

  func centralManagerDidUpdateState(_ central: CBCentralManager) {
    debug("central state \(central.state.rawValue)")
    if let error = stateError() {
      fail(error)
    } else if central.state == .poweredOn {
      finish(.poweredOn, .success(()))
    }
  }

  func centralManager(
    _ central: CBCentralManager, didDiscover peripheral: CBPeripheral,
    advertisementData: [String: Any], rssi: NSNumber
  ) {
    let name = (advertisementData[CBAdvertisementDataLocalNameKey] as? String) ?? peripheral.name ?? ""
    let services = advertisementData[CBAdvertisementDataServiceUUIDsKey] as? [CBUUID] ?? []
    guard step == .discovery, name.lowercased().contains("walkingpad") || services.contains(serviceUUID)
    else { return }
    debug("found \(name) \(peripheral.identifier)")
    self.peripheral = peripheral
    finish(.discovery, .success(()))
  }

  func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
    debug("connected")
    if let name = peripheral.name, !name.isEmpty { self.name = name }
    peripheral.discoverServices([serviceUUID])
  }

  func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
    fail(PadError.connectionFailed(error?.localizedDescription))
  }

  func centralManager(
    _ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?
  ) {
    debug("disconnected")
    fail(PadError.connectionFailed(error?.localizedDescription ?? "the WalkingPad disconnected"))
  }

  // MARK: CBPeripheralDelegate

  func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
    guard let service = peripheral.services?.first(where: { $0.uuid == serviceUUID }) else {
      return fail(PadError.notAWalkingPad)
    }
    peripheral.discoverCharacteristics([notifyUUID, writeUUID], for: service)
  }

  func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
    guard let characteristics = service.characteristics,
      let notify = characteristics.first(where: { $0.uuid == notifyUUID }),
      let write = characteristics.first(where: { $0.uuid == writeUUID })
    else { return fail(PadError.notAWalkingPad) }
    writeCharacteristic = write
    peripheral.setNotifyValue(true, for: notify)
  }

  func peripheral(
    _ peripheral: CBPeripheral, didUpdateNotificationStateFor characteristic: CBCharacteristic, error: Error?
  ) {
    guard characteristic.uuid == notifyUUID else { return }
    if let error { return fail(PadError.connectionFailed(error.localizedDescription)) }
    finish(.connection, .success(()))
  }

  func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
    guard let data = characteristic.value, let status = BeltStatus(data) else { return }
    debug("status \(data.map { String(format: "%02x", $0) }.joined())")
    lastStatus = status
    finish(.status, .success(()))
  }
}
