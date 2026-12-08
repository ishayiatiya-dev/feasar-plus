//
//  SigningAdvisorView.swift
//  Feather
//
//  AI advisor: scans the app's PlugIns, Frameworks and Dylibs and
//  suggests what is safe to remove, with one-tap apply.
//

import SwiftUI
import NimbleViews
import Zsign

// MARK: - Config
private enum AdvisorConfig {
	static let endpoint = URL(string: "https://feasar-advisor.ishyi1223.workers.dev/advise")!
	static let token = "9-Ne1xSKZ9KYKaC4XS27tdB0tghncRVGGy9JiaZUd_0"
}

// MARK: - Models
private struct AdvisorItem: Identifiable {
	enum Kind: String {
		case plugin, framework, dylib
	}
	/// The exact string the signing options use (e.g. "PlugIns/X.appex" or "@rpath/x.dylib")
	let id: String
	let kind: Kind
	let detail: String
	let size: String
}

private struct AdvisorAdvice {
	let verdict: String // keep | remove | caution
	let reason: String
}

private struct AdvisorRequestItem: Encodable {
	let kind: String
	let name: String
	let detail: String
	let size: String
}

private struct AdvisorRequest: Encodable {
	let appName: String
	let goal: String
	let lang: String
	let items: [AdvisorRequestItem]
}

private struct AdvisorResponseEntry: Decodable {
	let name: String
	let verdict: String
	let reason: String
}

private struct AdvisorResponse: Decodable {
	let advice: [AdvisorResponseEntry]
}

// MARK: - View
struct SigningAdvisorView: View {
	private enum LoadState {
		case idle, loading, done, failed
	}

	var app: AppInfoPresentable
	@Binding var options: Options?

	@State private var _items: [AdvisorItem] = []
	@State private var _advice: [String: AdvisorAdvice] = [:]
	@State private var _state: LoadState = .idle
	@State private var _applied = false

	var body: some View {
		NBList(.localized("Advisor")) {
			NBSection(.localized("Contents")) {
				if _items.isEmpty {
					Text(.localized("No Frameworks, PlugIns or Dylibs found."))
						.font(.footnote)
						.foregroundColor(.disabled())
				} else {
					ForEach(_items) { item in
						_row(item)
					}
				}
			} footer: {
				if _state == .done {
					Text(.localized("Suggestions are general advice. Make sure the app works after signing."))
				} else {
					Text(.localized("Advisor checks the app's contents and suggests what is safe to remove."))
				}
			}

			if !_items.isEmpty {
				Section {
					if _state == .loading {
						HStack {
							ProgressView()
							Text(.localized("Analyzing..."))
								.foregroundStyle(.secondary)
						}
					} else {
						Button {
							_analyze()
						} label: {
							Label(.localized("Analyze with AI"), systemImage: "sparkles")
						}
						.disabled(_state == .loading)
					}
				}

				if _state == .done, options != nil {
					Section {
						Button {
							_apply()
						} label: {
							Label(
								_applied
									? .localized("Suggestions applied.")
									: .localized("Apply Suggestions"),
								systemImage: _applied ? "checkmark.circle.fill" : "checkmark.circle"
							)
						}
						.disabled(_applied)
					}
				}

				if _state == .failed {
					Section {
						Text(.localized("The advisor is not available right now. Try again later."))
							.font(.footnote)
							.foregroundColor(.disabled())
					}
				}
			}
		}
		.onAppear(perform: _scan)
		.animation(.smooth, value: _state)
		.animation(.smooth, value: _applied)
	}

	// MARK: - Row
	@ViewBuilder
	private func _row(_ item: AdvisorItem) -> some View {
		VStack(alignment: .leading, spacing: 4) {
			HStack {
				Text(item.id)
					.font(.footnote)
					.lineLimit(1)
					.minimumScaleFactor(0.7)
				Spacer()
				if let advice = _advice[item.id] {
					_badge(advice.verdict)
				}
			}
			if let advice = _advice[item.id], !advice.reason.isEmpty {
				Text(advice.reason)
					.font(.caption)
					.foregroundStyle(.secondary)
			}
		}
	}

	@ViewBuilder
	private func _badge(_ verdict: String) -> some View {
		switch verdict {
		case "keep":
			Text(.localized("Keep"))
				._badgeStyle(.green, "checkmark.circle.fill")
		case "remove":
			Text(.localized("Remove"))
				._badgeStyle(.red, "minus.circle.fill")
		default:
			Text(.localized("Check first"))
				._badgeStyle(.orange, "exclamationmark.triangle.fill")
		}
	}

	// MARK: - Scan
	private func _scan() {
		guard let path = Storage.shared.getAppDirectory(for: app) else { return }
		var items: [AdvisorItem] = []

		let fm = FileManager.default
		let pluginsPath = path.appendingPathComponent("PlugIns")
		for name in (try? fm.contentsOfDirectory(atPath: pluginsPath.path)) ?? [] {
			let dir = pluginsPath.appendingPathComponent(name)
			var detail = ""
			if
				let plist = NSDictionary(contentsOf: dir.appendingPathComponent("Info.plist")),
				let ext = plist["NSExtension"] as? [String: Any],
				let point = ext["NSExtensionPointIdentifier"] as? String
			{
				detail = point
			}
			items.append(AdvisorItem(
				id: "PlugIns/\(name)",
				kind: .plugin,
				detail: detail,
				size: Self._sizeString(of: dir)
			))
		}

		let frameworksPath = path.appendingPathComponent("Frameworks")
		for name in (try? fm.contentsOfDirectory(atPath: frameworksPath.path)) ?? [] {
			items.append(AdvisorItem(
				id: "Frameworks/\(name)",
				kind: .framework,
				detail: "",
				size: Self._sizeString(of: frameworksPath.appendingPathComponent(name))
			))
		}

		let bundle = Bundle(url: path)
		let execPath = path.appendingPathComponent(bundle?.exec ?? "").relativePath
		let dylibs = Zsign.listDylibs(appExecutable: execPath).map { $0 as String }
		for dylib in dylibs where dylib.hasPrefix("@rpath") || dylib.hasPrefix("@executable_path") {
			items.append(AdvisorItem(id: dylib, kind: .dylib, detail: "", size: ""))
		}

		_items = items
	}

	private static func _sizeString(of url: URL) -> String {
		let fm = FileManager.default
		var total: Int64 = 0
		if let enumerator = fm.enumerator(at: url, includingPropertiesForKeys: [.fileSizeKey]) {
			for case let file as URL in enumerator {
				total += Int64((try? file.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0)
			}
		}
		guard total > 0 else { return "" }
		return ByteCountFormatter.string(fromByteCount: total, countStyle: .file)
	}

	// MARK: - Analyze
	private func _analyze() {
		_state = .loading
		_applied = false

		let lang = Bundle.main.preferredLocalizations.first ?? "en"
		let requestBody = AdvisorRequest(
			appName: app.name ?? "",
			goal: "keep the app fully working, reduce size where safe",
			lang: lang,
			items: _items.map {
				AdvisorRequestItem(kind: $0.kind.rawValue, name: $0.id, detail: $0.detail, size: $0.size)
			}
		)

		Task.detached {
			do {
				var request = URLRequest(url: AdvisorConfig.endpoint, timeoutInterval: 45)
				request.httpMethod = "POST"
				request.setValue("application/json", forHTTPHeaderField: "Content-Type")
				request.setValue(AdvisorConfig.token, forHTTPHeaderField: "x-advisor-token")
				request.httpBody = try JSONEncoder().encode(requestBody)

				let (data, response) = try await URLSession.shared.data(for: request)
				guard
					let http = response as? HTTPURLResponse, http.statusCode == 200
				else { throw URLError(.badServerResponse) }

				let decoded = try JSONDecoder().decode(AdvisorResponse.self, from: data)
				var advice: [String: AdvisorAdvice] = [:]
				for entry in decoded.advice {
					advice[entry.name] = AdvisorAdvice(verdict: entry.verdict, reason: entry.reason)
				}

				await MainActor.run {
					_advice = advice
					_state = advice.isEmpty ? .failed : .done
				}
			} catch {
				await MainActor.run {
					_state = .failed
				}
			}
		}
	}

	// MARK: - Apply
	private func _apply() {
		guard var opts = options else { return }
		for item in _items {
			guard let advice = _advice[item.id] else { continue }
			switch item.kind {
			case .plugin, .framework:
				switch advice.verdict {
				case "remove":
					if !opts.removeFiles.contains(item.id) { opts.removeFiles.append(item.id) }
				case "keep":
					opts.removeFiles.removeAll { $0 == item.id }
				default:
					break
				}
			case .dylib:
				switch advice.verdict {
				case "remove":
					if !opts.disInjectionFiles.contains(item.id) { opts.disInjectionFiles.append(item.id) }
				case "keep":
					opts.disInjectionFiles.removeAll { $0 == item.id }
				default:
					break
				}
			}
		}
		options = opts
		_applied = true
	}
}

// MARK: - Badge style helper
private extension Text {
	func _badgeStyle(_ color: Color, _ systemImage: String) -> some View {
		Label {
			self
		} icon: {
			Image(systemName: systemImage)
		}
		.font(.caption.weight(.medium))
		.foregroundStyle(color)
		.labelStyle(.titleAndIcon)
	}
}
