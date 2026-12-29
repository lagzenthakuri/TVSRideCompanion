// The BLE link to one cluster. Everything runs on the main queue.

import CoreBluetooth
import UIKit

final class ClusterLink: NSObject, ObservableObject {
    enum Phase: Equatable { case idle, connecting, connected }

    struct Discovery: Identifiable {
        let peripheral: CBPeripheral
        let name: String
        let looksLikeCluster: Bool
        var id: UUID { peripheral.identifier }
    }

    private enum GATT {
        static let service = "5456534D-5647-5341-5342-454E544F5251"
        static let write = "00005352-0000-1000-8000-00805F9B34FB"
        static let notify = "00005354-0000-1000-8000-00805F9B34FB"
    }

    private enum Key {
        static let peripheralID = "peripheralID"
        static let peripheralName = "peripheralName"
        static let riderName = "riderName"
    }

    private static let pingInterval: TimeInterval = 2
    private static let scanDuration: TimeInterval = 20

    @Published private(set) var bluetooth: CBManagerState = .unknown
    @Published private(set) var phase: Phase = .idle
    @Published private(set) var isScanning = false
    @Published private(set) var discoveries: [Discovery] = []
    @Published private(set) var telemetry = Telemetry()
    @Published private(set) var problem: String?
    @Published private(set) var savedName: String?
    @Published private(set) var riderName: String

    let log = FrameLog()

    private let defaults = UserDefaults.standard
    private var central: CBCentralManager?
    private var peripheral: CBPeripheral?
    private var writeCharacteristic: CBCharacteristic?
    private var servicesAwaitingCharacteristics = 0
    private var wantsConnection = false
    private var ticker: Timer?
    private var scanTimeout: Timer?
    private var lastPing = Date.distantPast
    /// Frames arrive far faster than the UI needs. They fold in here and are
    /// published at most ten times a second.
    private var live = Telemetry()
    private var lastPublish = Date.distantPast

    override init() {
        savedName = UserDefaults.standard.string(forKey: Key.peripheralName)
        riderName = UserDefaults.standard.string(forKey: Key.riderName) ?? ""
        super.init()
    }

    /// Creating the manager triggers the Bluetooth permission prompt.
    func start() {
        guard central == nil else { return }
        UIDevice.current.isBatteryMonitoringEnabled = true
        central = CBCentralManager(delegate: self, queue: .main)
    }

    // MARK: - Actions

    func startScan() {
        guard let central, central.state == .poweredOn else { return }
        discoveries = []
        isScanning = true
        // Unfiltered: the Ntorq advertises no service UUID, so a filtered scan
        // finds nothing. It is recognised by name.
        central.scanForPeripherals(withServices: nil)
        scanTimeout?.invalidate()
        scanTimeout = Timer.scheduledTimer(withTimeInterval: Self.scanDuration, repeats: false) { [weak self] _ in
            self?.stopScan()
        }
    }

    func stopScan() {
        scanTimeout?.invalidate()
        scanTimeout = nil
        isScanning = false
        if central?.state == .poweredOn { central?.stopScan() }
    }

    func connect(_ discovery: Discovery) {
        stopScan()
        defaults.set(discovery.id.uuidString, forKey: Key.peripheralID)
        defaults.set(discovery.name, forKey: Key.peripheralName)
        savedName = discovery.name
        connect(to: discovery.peripheral)
    }

    func reconnectSaved() {
        guard let central, central.state == .poweredOn,
              let id = defaults.string(forKey: Key.peripheralID).flatMap(UUID.init(uuidString:))
        else { return }
        guard let known = central.retrievePeripherals(withIdentifiers: [id]).first else {
            problem = "Your saved scooter is no longer known to this iPhone. Scan for it again."
            return
        }
        connect(to: known)
    }

    func disconnect() {
        wantsConnection = false
        if let peripheral { central?.cancelPeripheralConnection(peripheral) }
        clearLink()
        phase = .idle
        log.info("Disconnected by rider")
    }

    func forget() {
        disconnect()
        defaults.removeObject(forKey: Key.peripheralID)
        defaults.removeObject(forKey: Key.peripheralName)
        savedName = nil
    }

    func saveRiderName(_ name: String) {
        riderName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        defaults.set(riderName, forKey: Key.riderName)
        sendRiderName()
    }

    // MARK: - Link

    private func connect(to target: CBPeripheral) {
        if let old = peripheral, old.identifier != target.identifier {
            central?.cancelPeripheralConnection(old)
        }
        clearLink()
        problem = nil
        wantsConnection = true
        peripheral = target
        target.delegate = self
        phase = .connecting
        log.info("Connecting")
        // Never times out: iOS completes it whenever the scooter is in range.
        central?.connect(target)
    }

    private func clearLink() {
        ticker?.invalidate()
        ticker = nil
        writeCharacteristic = nil
        servicesAwaitingCharacteristics = 0
        live = Telemetry()
        telemetry = live
    }

    private func fail(_ message: String) {
        log.info(message)
        wantsConnection = false
        if let peripheral { central?.cancelPeripheralConnection(peripheral) }
        clearLink()
        phase = .idle
        problem = message
    }

    private func linkReady() {
        guard phase != .connected else { return }
        phase = .connected
        log.info("Connected")
        sendRiderName()
        sendPingIfDue(force: true)
        ticker?.invalidate()
        ticker = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            self?.sendPingIfDue()
            self?.publishTelemetry()
        }
    }

    private func sendRiderName() {
        // Blank is not sent: the cluster shows its own HELLO RIDER.
        guard phase == .connected, !Outbound.sanitize(riderName).isEmpty else { return }
        write(Outbound.riderName(riderName))
    }

    private func sendPingIfDue(force: Bool = false) {
        let now = Date()
        guard force || now.timeIntervalSince(lastPing) >= Self.pingInterval else { return }
        lastPing = now
        let level = UIDevice.current.batteryLevel // -1 when unknown
        write(Outbound.keepalive(
            now: now,
            signalBars: 4, // iOS does not expose signal strength; Android sends 4 too
            batteryBars: level < 0 ? 0 : min(Int(level * 5), 5)
        ))
    }

    private func write(_ bytes: [UInt8]) {
        guard let peripheral, let characteristic = writeCharacteristic,
              peripheral.state == .connected else { return }
        let type: CBCharacteristicWriteType =
            characteristic.properties.contains(.writeWithoutResponse) ? .withoutResponse : .withResponse
        peripheral.writeValue(Data(bytes), for: characteristic, type: type)
        log.frame("OUT", bytes)
    }

    private func publishTelemetry() {
        lastPublish = Date()
        if telemetry != live { telemetry = live }
    }

    /// CoreBluetooth may report a base-range UUID in short or long form.
    private static func matches(_ uuid: CBUUID, _ full: String) -> Bool {
        let s = uuid.uuidString.uppercased()
        return s == full || (s.count == 4 && "0000\(s)-0000-1000-8000-00805F9B34FB" == full)
    }

    private static func characteristic(_ uuid: String, in service: CBService) -> CBCharacteristic? {
        service.characteristics?.first { matches($0.uuid, uuid) }
    }
}

// MARK: - CBCentralManagerDelegate

extension ClusterLink: CBCentralManagerDelegate {
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        bluetooth = central.state
        if central.state == .poweredOn {
            reconnectSaved()
        } else {
            // iOS invalidates every connection here without a disconnect callback.
            stopScan()
            clearLink()
            phase = .idle
        }
    }

    func centralManager(
        _ central: CBCentralManager, didDiscover peripheral: CBPeripheral,
        advertisementData: [String: Any], rssi RSSI: NSNumber
    ) {
        let advertised = advertisementData[CBAdvertisementDataLocalNameKey] as? String
        guard let name = advertised ?? peripheral.name, !name.isEmpty,
              !discoveries.contains(where: { $0.id == peripheral.identifier }) else { return }
        discoveries.append(Discovery(
            peripheral: peripheral, name: name, looksLikeCluster: ClusterName.matches(name)
        ))
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        guard peripheral === self.peripheral else { return }
        log.info("GATT connected, discovering services")
        peripheral.discoverServices(nil)
    }

    func centralManager(
        _ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?
    ) {
        guard peripheral === self.peripheral, wantsConnection else { return }
        log.info("Connect failed: \(error?.localizedDescription ?? "unknown")")
        DispatchQueue.main.asyncAfter(deadline: .now() + 5) { [weak self] in
            guard let self, self.wantsConnection, self.phase == .connecting,
                  peripheral === self.peripheral, peripheral.state == .disconnected,
                  self.central?.state == .poweredOn else { return }
            self.central?.connect(peripheral)
        }
    }

    func centralManager(
        _ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?
    ) {
        // Deliberate disconnects have already been cleaned up.
        guard peripheral === self.peripheral, wantsConnection else { return }
        log.info("Link lost: \(error?.localizedDescription ?? "closed by cluster"); waiting for the scooter")
        clearLink()
        phase = .connecting
        central.connect(peripheral)
    }
}

// MARK: - CBPeripheralDelegate

extension ClusterLink: CBPeripheralDelegate {
    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        guard peripheral === self.peripheral, wantsConnection else { return }
        let services = peripheral.services ?? []
        guard error == nil, !services.isEmpty else {
            fail("Could not read this device's Bluetooth services.")
            return
        }
        // The exact service wins. Only when it is absent may another service
        // carrying both characteristics stand in for it.
        let exact = services.filter { Self.matches($0.uuid, GATT.service) }
        let candidates = exact.isEmpty ? services : exact
        servicesAwaitingCharacteristics = candidates.count
        candidates.forEach { peripheral.discoverCharacteristics(nil, for: $0) }
    }

    func peripheral(
        _ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?
    ) {
        guard peripheral === self.peripheral, wantsConnection, writeCharacteristic == nil else { return }
        servicesAwaitingCharacteristics -= 1
        if let write = Self.characteristic(GATT.write, in: service),
           let notify = Self.characteristic(GATT.notify, in: service) {
            writeCharacteristic = write
            peripheral.setNotifyValue(true, for: notify)
        } else if servicesAwaitingCharacteristics <= 0 {
            fail("This device is not a supported SmartXonnect cluster.")
        }
    }

    func peripheral(
        _ peripheral: CBPeripheral, didUpdateNotificationStateFor characteristic: CBCharacteristic,
        error: Error?
    ) {
        guard peripheral === self.peripheral, wantsConnection else { return }
        if let error {
            fail("The cluster refused live data: \(error.localizedDescription)")
        } else if characteristic.isNotifying {
            linkReady()
        }
    }

    func peripheral(
        _ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?
    ) {
        guard peripheral === self.peripheral, wantsConnection, error == nil,
              let data = characteristic.value else { return }
        let bytes = [UInt8](data)
        log.frame("IN ", bytes)
        if FrameDecoder.isChallenge(bytes) {
            log.info("Cluster sent a handshake challenge, which this app does not answer")
            return
        }
        if let frame = FrameDecoder.decode(bytes) {
            live.apply(frame, at: Date())
            if Date().timeIntervalSince(lastPublish) >= 0.1 { publishTelemetry() }
        }
        // In the background timers stall, but each inbound frame wakes the app,
        // so the keepalive rides on them too.
        if phase == .connected { sendPingIfDue() }
    }
}

enum ClusterName {
    /// Clusters advertise as `TVSBT…`.
    static func matches(_ name: String) -> Bool {
        name.range(of: #"\bTVS\s*BT"#, options: [.regularExpression, .caseInsensitive]) != nil
    }
}
