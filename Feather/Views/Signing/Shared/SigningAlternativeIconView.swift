//
//  SigningAppAlternativeIconView.swift
//  Feather
//
//  Created by samara on 18.04.2025.
//

import SwiftUI
import NimbleViews

// MARK: - View
struct SigningAlternativeIconView: View {
	@Environment(\.dismiss) var dismiss
	
	@State private var _alternateIcons: [(name: String, path: String)] = []
	
	var app: AppInfoPresentable
	@Binding var appIcon: UIImage?
	@Binding var isModifing: Bool
	
	// MARK: Body
	var body: some View {
		NBNavigationView(.localized("Alternative Icons"), displayMode: .inline) {
			List {
				if !_alternateIcons.isEmpty {
					ForEach(_alternateIcons, id: \.name) { icon in
						if isModifing {
							Button {
								if let image = _iconUrl(icon.path) {
									appIcon = image
									dismiss()
								} else {
									UIAlertController.showAlertWithOk(
										title: .localized("Couldn't Load Icon"),
										message: .localized("The icon image could not be read from the app package.")
									)
								}
							} label: {
								_icon(icon)
							}
						} else {
							// Info view: read-only list, no dead buttons.
							_icon(icon)
						}
					}
				} else {
					Text(.localized("No Icons Found."))
						.font(.footnote)
						.foregroundColor(.disabled())
				}
				
				if !isModifing, !_alternateIcons.isEmpty {
					Section {} footer: {
						Text(.localized("You can change these when signing the app."))
					}
				}
			}
			.onAppear(perform: _loadAlternateIcons)
			.toolbar {
				if isModifing {
					NBToolbarButton(role: .close)
				}
			}
		}
	}
}

// MARK: - Extension: View
extension SigningAlternativeIconView {
	@ViewBuilder
	private func _icon(_ icon: (name: String, path: String)) -> some View {
		HStack(spacing: 12) {
			if let image = _iconUrl(icon.path) {
				Image(uiImage: image)
					.appIconStyle(size: 32)
			}
			
			Text(icon.name)
				.font(.headline)
				.foregroundColor(.primary)
		}
		.padding(.vertical, 4)
	}
	
	
	private func _iconUrl(_ path: String) -> UIImage? {
		guard let app = Storage.shared.getAppDirectory(for: app) else {
			return nil
		}
		// Info.plist icon entries have no extension or scale suffix
		// (e.g. "AppIcon-Alt" for "AppIcon-Alt@2x.png"), so probe the
		// realistic on-disk names instead of trusting the raw entry.
		let candidates = [
			path,
			path + ".png",
			path + "@3x.png",
			path + "@2x.png",
			path + "@3x~iphone.png",
			path + "@2x~iphone.png",
			path + "@2x~ipad.png",
			path + "~ipad.png"
		]
		for candidate in candidates {
			let url = app.appendingPathComponent(candidate)
			if let image = UIImage(contentsOfFile: url.relativePath) {
				return image.resizeToSquare()
			}
		}
		return nil
	}
	
	private func _loadAlternateIcons() {
		guard let appDirectory = Storage.shared.getAppDirectory(for: app) else { return }
		
		let infoPlistPath = appDirectory.appendingPathComponent("Info.plist")
		guard
			let infoPlist = NSDictionary(contentsOf: infoPlistPath),
			let iconDict = infoPlist["CFBundleIcons"] as? [String: Any],
			let alternateIconsDict = iconDict["CFBundleAlternateIcons"] as? [String: [String: Any]]
		else {
			return
		}
		
		_alternateIcons = alternateIconsDict.compactMap { (name, details) in
			if let files = details["CFBundleIconFiles"] as? [String], let path = files.first {
				return (name, path)
			}
			if let iconName = details["CFBundleIconName"] as? String {
				return (name, iconName)
			}
			return nil
		}
	}
}
