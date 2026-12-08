//
//  SigningFrameworksView.swift
//  Feather
//
//  Created by samara on 20.04.2025.
//

import SwiftUI
import NimbleViews

// MARK: - View
struct SigningFrameworksView: View {
	@State private var _frameworks: [String] = []
	@State private var _plugins: [String] = []
	
	// Real folder names inside the .app bundle - never localize these.
	private let _frameworksPath = "Frameworks"
	private let _pluginsPath = "PlugIns"
	
	var app: AppInfoPresentable
	@Binding var options: Options?
	
	// MARK: Body
	var body: some View {
		NBList(.localized("Frameworks & PlugIns")) {
			Group {
				if !_frameworks.isEmpty {
					NBSection(.localized("Frameworks")) {
						ForEach(_frameworks, id: \.self) { framework in
							_row("\(self._frameworksPath)/\(framework)")
						}
					}
				}
				
				if !_plugins.isEmpty {
					NBSection(.localized("PlugIns")) {
						ForEach(_plugins, id: \.self) { plugin in
							_row("\(self._pluginsPath)/\(plugin)")
						}
					}
				}
				
				if
					_frameworks.isEmpty,
					_plugins.isEmpty
				{
					Text(.localized("No Frameworks or PlugIns Found."))
						.font(.footnote)
						.foregroundColor(.disabled())
				}
			}
			
			if options == nil, !_frameworks.isEmpty || !_plugins.isEmpty {
				Section {} footer: {
					Text(.localized("You can change these when signing the app."))
				}
			}
		}
		.onAppear(perform: _listFrameworksAndPlugins)
	}
	
	@ViewBuilder
	private func _row(_ title: String) -> some View {
		if options != nil {
			SigningToggleCellView(
				title: title,
				options: $options,
				arrayKeyPath: \.removeFiles
			)
		} else {
			// Info view: read-only list, no dead toggles.
			Text(title)
		}
	}
}

// MARK: - Extension: View
extension SigningFrameworksView {
	private func _listFrameworksAndPlugins() {
		guard let path = Storage.shared.getAppDirectory(for: app) else { return }
		
		_frameworks = _listFiles(at: path.appendingPathComponent(_frameworksPath))
		_plugins = _listFiles(at: path.appendingPathComponent(_pluginsPath))
	}
	
	private func _listFiles(at path: URL) -> [String] {
		(try? FileManager.default.contentsOfDirectory(atPath: path.path)) ?? []
	}
}
