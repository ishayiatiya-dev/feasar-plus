//
//  PairingPrompt.swift
//  Feather
//

import UIKit
import UniformTypeIdentifiers
import IDeviceSwift

// MARK: - Pairing file prompt
final class PairingPrompt: NSObject, UIDocumentPickerDelegate {
	static let shared = PairingPrompt()
	
	static var hasPairingFile: Bool {
		FileManager.default.fileExists(atPath: HeartbeatManager.pairingFile())
	}
	
	/// Explains that a pairing file is needed and offers import, guide, or the Server method.
	static func presentMissing(offerServerMethod: Bool = true, onImported: (() -> Void)? = nil) {
		shared._onImported = onImported
		
		var actions: [UIAlertAction] = [
			UIAlertAction(title: .localized("Import Pairing File"), style: .default) { _ in
				shared.presentPicker()
			},
			UIAlertAction(title: .localized("Pairing File Guide"), style: .default) { _ in
				UIApplication.open("https://github.com/StikDebug/StikDebug/blob/main/PAIRING.md")
			}
		]
		if offerServerMethod {
			actions.append(UIAlertAction(title: .localized("Use Server Method"), style: .default) { _ in
				UserDefaults.standard.set(0, forKey: "Feather.installationMethod")
			})
		}
		
		UIAlertController.showAlertWithCancel(
			title: .localized("No pairing file yet"),
			message: .localized("To install without a computer, the app needs a pairing file once. If you used the original Feather, pick its file in Files: On My iPhone > Feather > pairingFile.plist. Otherwise open the guide to create one on your phone."),
			actions: actions
		)
	}
	
	private var _onImported: (() -> Void)?
	
	func presentPicker() {
		let types: [UTType] = [.xmlPropertyList, .plist, .mobiledevicepairing]
		let picker = UIDocumentPickerViewController(forOpeningContentTypes: types, asCopy: true)
		picker.delegate = self
		picker.allowsMultipleSelection = false
		DispatchQueue.main.async {
			UIApplication.topViewController()?.present(picker, animated: true)
		}
	}
	
	func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
		guard let url = urls.first else { return }
		FR.movePairing(url)
		_onImported?()
		_onImported = nil
	}
}
