//
//  IconMemory.swift
//  Feather
//

import UIKit

/// Remembers the first custom icon a user picked for an app (same bundle id and same certificate),
/// so an update of that app gets the same icon back automatically.
enum IconMemory {
	private static var _directory: URL {
		URL.documentsDirectory.appendingPathComponent("IconMemory")
	}
	
	private static func _file(bundleID: String, certificateID: String) -> URL {
		let raw = "\(bundleID)|\(certificateID)"
		let safe = raw.unicodeScalars.map { CharacterSet.alphanumerics.contains($0) ? String($0) : "_" }.joined()
		return _directory.appendingPathComponent(safe + ".png")
	}
	
	/// The remembered icon, if any.
	static func icon(bundleID: String?, certificateID: String?) -> UIImage? {
		guard let bundleID, let certificateID else { return nil }
		let url = _file(bundleID: bundleID, certificateID: certificateID)
		guard let data = try? Data(contentsOf: url) else { return nil }
		return UIImage(data: data)
	}
	
	/// Saves the icon only if nothing was remembered yet (the first icon wins).
	static func rememberFirst(_ image: UIImage?, bundleID: String?, certificateID: String?) {
		guard let image, let bundleID, let certificateID else { return }
		let url = _file(bundleID: bundleID, certificateID: certificateID)
		guard !FileManager.default.fileExists(atPath: url.path) else { return }
		try? FileManager.default.createDirectory(at: _directory, withIntermediateDirectories: true)
		try? image.pngData()?.write(to: url)
	}
	
	/// Forget the remembered icon.
	static func forget(bundleID: String?, certificateID: String?) {
		guard let bundleID, let certificateID else { return }
		try? FileManager.default.removeItem(at: _file(bundleID: bundleID, certificateID: certificateID))
	}
}
