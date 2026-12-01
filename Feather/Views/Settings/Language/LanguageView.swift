//
//  LanguageView.swift
//  Feather
//

import SwiftUI
import NimbleViews

// MARK: - View
struct LanguageView: View {
	@State private var _selected: String = Self._current()
	@State private var _showRestart = false
	
	private var _codes: [String] {
		Bundle.main.localizations
			.filter { $0 != "Base" }
			.sorted { _name($0) < _name($1) }
	}
	
	private func _name(_ code: String) -> String {
		let locale = Locale(identifier: code)
		return (locale.localizedString(forIdentifier: code) ?? code).capitalized(with: locale)
	}
	
	private static func _current() -> String {
		(UserDefaults.standard.array(forKey: "Feather.appLanguageOverride") as? [String])?.first ?? ""
	}
	
	// MARK: Body
	var body: some View {
		NBList(.localized("Language")) {
			Section {
				_row(title: .localized("System Default"), code: "")
				ForEach(_codes, id: \.self) { code in
					_row(title: _name(code), code: code)
				}
			} footer: {
				Text(.localized("Close and reopen the app to apply the new language."))
			}
		}
		.alert(.localized("Restart required"), isPresented: $_showRestart) {
			Button(.localized("Close App")) {
				UIApplication.shared.suspend()
			}
			Button(.localized("Do It Later"), role: .cancel) {}
		} message: {
			Text(.localized("The language changes only after the app restarts. Close the app and open it again to apply it."))
		}
	}
	
	@ViewBuilder
	private func _row(title: String, code: String) -> some View {
		Button {
			_selected = code
			if code.isEmpty {
				UserDefaults.standard.removeObject(forKey: "AppleLanguages")
				UserDefaults.standard.removeObject(forKey: "Feather.appLanguageOverride")
			} else {
				UserDefaults.standard.set([code], forKey: "AppleLanguages")
				UserDefaults.standard.set([code], forKey: "Feather.appLanguageOverride")
			}
			_showRestart = true
		} label: {
			HStack {
				Text(verbatim: title).foregroundStyle(.primary)
				Spacer()
				if _selected == code {
					Image(systemName: "checkmark").foregroundStyle(Color.accentColor)
				}
			}
		}
	}
}
