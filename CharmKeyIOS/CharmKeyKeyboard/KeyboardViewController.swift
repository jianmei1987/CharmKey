import UIKit
import SwiftUI
import CharmKeyCore

final class KeyboardViewController: UIInputViewController {
    private var viewModel: KeyboardViewModel!
    private var hostingController: UIHostingController<CharmKeyKeyboardView>?

    override func viewDidLoad() {
        super.viewDidLoad()
        viewModel = KeyboardViewModel()
        setupKeyboardUI()
        registerDarwinSnapshotObserver()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        viewModel.reloadFromAppGroup()
        let access = hasFullAccess
        Task { @MainActor in
            await viewModel.syncLatestFromCloud(hasFullAccess: access)
        }
    }

    deinit {
        let center = CFNotificationCenterGetDarwinNotifyCenter()
        CFNotificationCenterRemoveEveryObserver(center, Unmanaged.passUnretained(self).toOpaque())
    }

    private func setupKeyboardUI() {
        let rootView = CharmKeyKeyboardView(
            viewModel: viewModel,
            hasFullAccess: hasFullAccess,
            needsInputModeSwitchKey: needsInputModeSwitchKey,
            onInsertText: { [weak self] text in
                self?.textDocumentProxy.insertText(text)
                if text.count >= 4 {
                    self?.viewModel.recordSentReply(text)
                }
            },
            onDeleteBackward: { [weak self] in
                self?.textDocumentProxy.deleteBackward()
            },
            onNextKeyboard: { [weak self] in
                self?.advanceToNextInputMode()
            }
        )

        let host = UIHostingController(rootView: rootView)
        host.view.translatesAutoresizingMaskIntoConstraints = false
        host.view.backgroundColor = .clear

        addChild(host)
        view.addSubview(host.view)
        host.didMove(toParent: self)

        NSLayoutConstraint.activate([
            host.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            host.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            host.view.topAnchor.constraint(equalTo: view.topAnchor),
            host.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            view.heightAnchor.constraint(equalToConstant: 292)
        ])

        hostingController = host
    }

    private func registerDarwinSnapshotObserver() {
        let center = CFNotificationCenterGetDarwinNotifyCenter()
        let observer = Unmanaged.passUnretained(self).toOpaque()
        let callback: CFNotificationCallback = { _, observer, _, _, _ in
            guard let observer else { return }
            let controller = Unmanaged<KeyboardViewController>.fromOpaque(observer).takeUnretainedValue()
            DispatchQueue.main.async {
                controller.viewModel.reloadFromAppGroup()
            }
        }
        CFNotificationCenterAddObserver(
            center,
            observer,
            callback,
            CharmKeyConstants.snapshotUpdatedNotification as CFString,
            nil,
            .deliverImmediately
        )
    }
}
