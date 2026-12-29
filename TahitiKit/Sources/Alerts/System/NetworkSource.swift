import Network

final class NetworkSource: StatusSource {
    private(set) var current: NetworkReading?
    private var monitor: NWPathMonitor?

    func start(onChange: @escaping @MainActor () -> Void) {
        stop()
        let monitor = NWPathMonitor()
        monitor.pathUpdateHandler = { [weak self] path in
            let reading = NetworkReading(path: path)
            MainActor.assumeIsolated {
                guard let self, self.monitor != nil, self.current != reading else { return }
                self.current = reading
                onChange()
            }
        }
        self.monitor = monitor
        monitor.start(queue: .main)
    }

    func stop() {
        monitor?.cancel()
        monitor = nil
        current = nil
    }
}

private extension NetworkReading {
    init(path: NWPath) {
        guard path.status == .satisfied else {
            self = .offline
            return
        }
        if path.usesInterfaceType(.wifi) {
            self = .wifi
        } else if path.usesInterfaceType(.wiredEthernet) {
            self = .ethernet
        } else {
            self = .other
        }
    }
}
