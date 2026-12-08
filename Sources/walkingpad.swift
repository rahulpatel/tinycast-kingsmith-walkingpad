// Control a KingSmith WalkingPad (A1/P1/R1 family) over Bluetooth LE.
// Protocol: https://github.com/ph4r05/ph4-walkingpad
// The pad accepts one connection at a time: close the phone app first.

import CoreBluetooth
import Foundation

let usage = """
    Usage:
      walkingpad start [kmh]          start the belt (optionally at a speed)
      walkingpad stop                 stop the belt
      walkingpad toggle               start if stopped, stop if running
      walkingpad speed <kmh>          set speed, 0.5-6.0 (starts the belt if needed)
      walkingpad faster|slower [step] change speed by step (default 0.5)
      walkingpad status               print current state as JSON
      walkingpad scan                 list nearby WalkingPads
    """

let serviceUUID = CBUUID(string: "FE00")
let notifyUUID = CBUUID(string: "FE01")
let writeUUID = CBUUID(string: "FE02")
let cacheURL = FileManager.default.homeDirectoryForCurrentUser
    .appendingPathComponent(".cache/walkingpad-address")
let minKmh = 0.5, maxKmh = 6.0

func packet(_ payload: UInt8...) -> Data {
    let body: [UInt8] = [0xF7] + payload
    let crc = UInt8(body.dropFirst().reduce(0) { ($0 + Int($1)) } % 256)
    return Data(body + [crc, 0xFD])
}

func clamp(_ kmh: Double) -> Double { min(maxKmh, max(minKmh, (kmh * 10).rounded() / 10)) }

func fail(_ message: String, code: Int32 = 1) -> Never {
    FileHandle.standardError.write((message + "\n").data(using: .utf8)!)
    exit(code)
}

struct Status {
    var state: Int  // 0 idle, 1 running, 5 standby, 9 starting
    var speed: Double
    var mode: Int  // 0 auto, 1 manual, 2 standby
    var timeS: Int, distKm: Double, steps: Int
    var running: Bool { state == 1 || state == 9 || speed > 0 }

    init?(_ d: [UInt8]) {
        guard d.count >= 17, d[0] == 0xF8, d[1] == 0xA2 else { return nil }
        let b3 = { (i: Int) in Int(d[i]) << 16 | Int(d[i + 1]) << 8 | Int(d[i + 2]) }
        state = Int(d[2]); speed = Double(d[3]) / 10; mode = Int(d[4])
        timeS = b3(5); distKm = Double(b3(8)) / 100; steps = b3(11)
    }

    var json: String {
        #"{"running":\#(running),"speed":\#(speed),"state":\#(state),"mode":\#(mode),"time_s":\#(timeS),"dist_km":\#(distKm),"steps":\#(steps)}"#
    }
}

final class Pad: NSObject, CBCentralManagerDelegate, CBPeripheralDelegate {
    let command: String, args: [String]
    var central: CBCentralManager!
    var peripheral: CBPeripheral?
    var writeChar: CBCharacteristic?
    var status: Status?
    var statusWaiters: [(Status?) -> Void] = []
    var found: Set<UUID> = []

    init(command: String, args: [String]) {
        self.command = command; self.args = args
        super.init()
        central = CBCentralManager(delegate: self, queue: .main)
        DispatchQueue.main.asyncAfter(deadline: .now() + 20) {
            fail("Timed out. Is the WalkingPad on, and is the phone app closed?")
        }
    }

    // MARK: discovery

    func centralManagerDidUpdateState(_ c: CBCentralManager) {
        switch c.state {
        case .poweredOn: break
        case .unauthorized: fail("Bluetooth permission denied. Allow it in System Settings → Privacy & Security → Bluetooth.")
        case .poweredOff: fail("Bluetooth is off.")
        case .unsupported: fail("Bluetooth LE not supported.")
        default: return
        }
        if command == "scan" {
            c.scanForPeripherals(withServices: nil)
            DispatchQueue.main.asyncAfter(deadline: .now() + 8) { exit(0) }
            return
        }
        if let s = try? String(contentsOf: cacheURL, encoding: .utf8),
            let id = UUID(uuidString: s.trimmingCharacters(in: .whitespacesAndNewlines)),
            let p = c.retrievePeripherals(withIdentifiers: [id]).first
        {
            connect(p)
        } else {
            c.scanForPeripherals(withServices: nil)
            DispatchQueue.main.asyncAfter(deadline: .now() + 10) {
                if self.peripheral == nil { fail("WalkingPad not found. Is it on, and is the phone app closed?") }
            }
        }
    }

    func centralManager(_ c: CBCentralManager, didDiscover p: CBPeripheral,
                        advertisementData ad: [String: Any], rssi: NSNumber) {
        let name = (ad[CBAdvertisementDataLocalNameKey] as? String) ?? p.name ?? ""
        let services = ad[CBAdvertisementDataServiceUUIDsKey] as? [CBUUID] ?? []
        guard name.lowercased().contains("walkingpad") || services.contains(serviceUUID) else { return }
        if command == "scan" {
            if found.insert(p.identifier).inserted { print(p.identifier.uuidString, name, rssi) }
            return
        }
        guard peripheral == nil else { return }
        c.stopScan()
        try? FileManager.default.createDirectory(at: cacheURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? p.identifier.uuidString.write(to: cacheURL, atomically: true, encoding: .utf8)
        connect(p)
    }

    func connect(_ p: CBPeripheral) {
        peripheral = p
        p.delegate = self
        central.connect(p)
    }

    func centralManager(_ c: CBCentralManager, didFailToConnect p: CBPeripheral, error: Error?) {
        fail("Could not connect: \(error?.localizedDescription ?? "unknown error")")
    }

    func centralManager(_ c: CBCentralManager, didConnect p: CBPeripheral) {
        p.discoverServices([serviceUUID])
    }

    func peripheral(_ p: CBPeripheral, didDiscoverServices error: Error?) {
        guard let s = p.services?.first(where: { $0.uuid == serviceUUID }) else {
            try? FileManager.default.removeItem(at: cacheURL)
            fail("Device has no WalkingPad service (cleared cached address, try again).")
        }
        p.discoverCharacteristics([notifyUUID, writeUUID], for: s)
    }

    func peripheral(_ p: CBPeripheral, didDiscoverCharacteristicsFor s: CBService, error: Error?) {
        guard let chars = s.characteristics,
            let n = chars.first(where: { $0.uuid == notifyUUID }),
            let w = chars.first(where: { $0.uuid == writeUUID })
        else { fail("WalkingPad characteristics not found.") }
        writeChar = w
        p.setNotifyValue(true, for: n)
    }

    func peripheral(_ p: CBPeripheral, didUpdateNotificationStateFor ch: CBCharacteristic, error: Error?) {
        guard ch.uuid == notifyUUID else { return }
        getStatus { _ in self.run() }
    }

    func peripheral(_ p: CBPeripheral, didUpdateValueFor ch: CBCharacteristic, error: Error?) {
        guard let data = ch.value, let s = Status([UInt8](data)) else { return }
        status = s
        let waiters = statusWaiters
        statusWaiters = []
        waiters.forEach { $0(s) }
    }

    // MARK: commands

    func send(_ data: Data, then pause: Double = 0.7, _ next: @escaping () -> Void = {}) {
        let type: CBCharacteristicWriteType = writeChar!.properties.contains(.writeWithoutResponse) ? .withoutResponse : .withResponse
        peripheral!.writeValue(data, for: writeChar!, type: type)
        DispatchQueue.main.asyncAfter(deadline: .now() + pause, execute: next)
    }

    func getStatus(_ done: @escaping (Status?) -> Void) {
        var called = false
        let once: (Status?) -> Void = { s in if !called { called = true; done(s) } }
        statusWaiters.append(once)
        send(packet(0xA2, 0, 0), then: 3) { once(nil) }
    }

    func setSpeed(_ kmh: Double, _ next: @escaping () -> Void) {
        send(packet(0xA2, 1, UInt8(clamp(kmh) * 10)), next)
    }

    func start(_ next: @escaping () -> Void) {
        send(packet(0xA2, 2, 1)) {  // manual mode
            self.send(packet(0xA2, 4, 1), next)  // start belt
        }
    }

    func stop(_ next: @escaping () -> Void) { send(packet(0xA2, 1, 0), next) }

    func finish(_ message: String) -> () -> Void {
        { print(message); self.central.cancelPeripheralConnection(self.peripheral!); exit(0) }
    }

    func number(_ i: Int) -> Double? {
        guard args.count > i, !args[i].isEmpty else { return nil }
        guard let v = Double(args[i].replacingOccurrences(of: ",", with: ".")) else { fail("Not a number: \(args[i])", code: 2) }
        return v
    }

    func run() {
        let running = status?.running ?? false
        switch command {
        case "status":
            guard let s = status else { fail("No status received.") }
            finish(s.json)()
        case "stop":
            stop(finish("Stopped"))
        case "toggle":
            running ? stop(finish("Stopped")) : start(finish("Started"))
        case "start":
            guard let kmh = number(0) else { return start(finish("Started")) }
            start { DispatchQueue.main.asyncAfter(deadline: .now() + 3) {  // belt counts down first
                self.setSpeed(kmh, self.finish("Started at \(clamp(kmh)) km/h")) } }
        case "speed":
            guard let kmh = number(0) else { fail("Usage: walkingpad speed <kmh>", code: 2) }
            let set = { self.setSpeed(kmh, self.finish("Speed \(clamp(kmh)) km/h")) }
            running ? set() : start { DispatchQueue.main.asyncAfter(deadline: .now() + 3, execute: set) }
        case "faster", "slower":
            let step = number(0) ?? 0.5
            let current = max(status?.speed ?? minKmh, minKmh)
            let kmh = clamp(command == "faster" ? current + step : current - step)
            setSpeed(kmh, finish("Speed \(kmh) km/h"))
        default:
            fail("Unknown command: \(command)\n\(usage)", code: 2)
        }
    }
}

var argv = Array(CommandLine.arguments.dropFirst())
guard let command = argv.first, !["-h", "--help", "help"].contains(command) else {
    print(usage)
    exit(0)
}
let pad = Pad(command: command, args: Array(argv.dropFirst()))
dispatchMain()
