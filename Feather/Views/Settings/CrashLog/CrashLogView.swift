//
//  CrashLogView.swift
//  feasar ++
//

import SwiftUI
import NimbleViews

struct CrashLogView: View {
	@State private var _text: String = Self._pretty(CrashLog.read())
	@State private var _copied = false
	
	private static func _pretty(_ raw: String) -> String {
		var out: [String] = []
		for line in raw.components(separatedBy: "\n") {
			if let r = line.range(of: " t="), line.hasPrefix("== "), let t = Double(line[r.upperBound...]) {
				let f = DateFormatter()
				f.dateStyle = .medium
				f.timeStyle = .medium
				out.append(String(line[..<r.lowerBound]) + " " + f.string(from: Date(timeIntervalSince1970: t)))
			} else {
				out.append(line)
			}
		}
		return out.joined(separator: "\n")
	}
	
	var body: some View {
		Form {
			if _text.isEmpty {
				Section {
					Text(.localized("No crashes recorded."))
						.foregroundStyle(.secondary)
				} footer: {
					Text(.localized("If the app closes by itself, the details are saved here so they can be copied and sent."))
				}
			} else {
				Section {
					ScrollView(.horizontal) {
						Text(verbatim: _text)
							.font(.system(size: 11, design: .monospaced))
							.textSelection(.enabled)
							.environment(\.layoutDirection, .leftToRight)
					}
				}
				Section {
					Button {
						UIPasteboard.general.string = _text
						_copied = true
					} label: {
						Label(_copied ? .localized("Copied") : .localized("Copy"), systemImage: "doc.on.doc")
					}
					ShareLink(item: _text) {
						Label(.localized("Share"), systemImage: "square.and.arrow.up")
					}
					Button(role: .destructive) {
						CrashLog.clear()
						_text = ""
					} label: {
						Label(.localized("Clear Log"), systemImage: "trash")
					}
				}
			}
		}
		.navigationTitle(.localized("Crash Log"))
		.onAppear {
			UserDefaults.standard.set(CrashLog.size, forKey: "feasar.crashlog.seenSize")
		}
	}
}
