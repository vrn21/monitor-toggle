import CoreGraphics
import Foundation

final class DisplayObserver {
    private let callbackQueue = DispatchQueue(label: "com.monitortoggle.display-observer")
    private let debounceInterval: TimeInterval

    var onChange: (() -> Void)?

    private var debouncedWorkItem: DispatchWorkItem?
    private var isRegistered = false

    init(debounceInterval: TimeInterval = 1.0) {
        self.debounceInterval = debounceInterval
    }

    func start() {
        guard !isRegistered else { return }

        let userInfo = Unmanaged.passUnretained(self).toOpaque()
        let error = CGDisplayRegisterReconfigurationCallback(displayReconfigurationCallback, userInfo)
        if error == .success {
            isRegistered = true
        }
    }

    func stop() {
        guard isRegistered else { return }

        let userInfo = Unmanaged.passUnretained(self).toOpaque()
        _ = CGDisplayRemoveReconfigurationCallback(displayReconfigurationCallback, userInfo)
        isRegistered = false
    }

    deinit {
        stop()
    }

    fileprivate func handleReconfigurationEvent() {
        callbackQueue.async { [weak self] in
            guard let self else { return }
            self.debouncedWorkItem?.cancel()

            let workItem = DispatchWorkItem { [weak self] in
                guard let self else { return }
                DispatchQueue.main.async {
                    self.onChange?()
                }
            }

            self.debouncedWorkItem = workItem
            self.callbackQueue.asyncAfter(deadline: .now() + self.debounceInterval, execute: workItem)
        }
    }
}

private let displayReconfigurationCallback: CGDisplayReconfigurationCallBack = { _, _, userInfo in
    guard let userInfo else { return }
    let observer = Unmanaged<DisplayObserver>.fromOpaque(userInfo).takeUnretainedValue()
    observer.handleReconfigurationEvent()
}
