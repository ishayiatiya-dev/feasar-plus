//
//  InstallDetailsView.swift
//  Feather
//

import SwiftUI
import IDeviceSwift

// MARK: - Log entry
struct InstallLogEntry: Identifiable {
	let id = UUID()
	let date: Date
	let text: String
}

// MARK: - View
/// Rectangular install card: app info, progress bar and (optional) technical details.
struct InstallDetailsView: View {
	@AppStorage("Feather.showInstallDetails") private var _showDetails: Bool = true
	@AppStorage("Feather.installationMethod") private var _installationMethod: Int = 0
	
	var app: AppInfoPresentable
	@ObservedObject var viewModel: InstallerStatusViewModel
	var log: [InstallLogEntry]
	
	private var _progress: Double {
		min(max(viewModel.overallProgress, 0), 1)
	}
	
	var body: some View {
		VStack(alignment: .leading, spacing: 12) {
			_header()
			_progressBar()
			
			if _showDetails {
				Divider()
				_details()
				_logView()
			}
		}
		.animation(.smooth, value: _showDetails)
	}
	
	@ViewBuilder
	private func _header() -> some View {
		HStack(spacing: 12) {
			FRAppIconView(app: app)
				.frame(width: 48, height: 48)
			
			VStack(alignment: .leading, spacing: 2) {
				Text(app.name ?? "")
					.font(.headline)
					.lineLimit(1)
				Label(viewModel.statusLabel, systemImage: viewModel.statusImage)
					.font(.subheadline)
					.foregroundStyle(.secondary)
					.labelStyle(.titleAndIcon)
			}
			
			Spacer()
			
			Button {
				_showDetails.toggle()
			} label: {
				Image(systemName: _showDetails ? "chevron.up.circle" : "chevron.down.circle")
					.font(.title3)
			}
			.buttonStyle(.plain)
			.foregroundStyle(.secondary)
		}
	}
	
	@ViewBuilder
	private func _progressBar() -> some View {
		VStack(alignment: .leading, spacing: 4) {
			ProgressView(value: _progress)
				.progressViewStyle(.linear)
			Text(verbatim: "\(Int(_progress * 100))%")
				.font(.caption.monospacedDigit())
				.foregroundStyle(.secondary)
		}
	}
	
	@ViewBuilder
	private func _details() -> some View {
		VStack(alignment: .leading, spacing: 6) {
			_row(.localized("Bundle ID"), app.identifier ?? "-")
			_row(.localized("Version"), app.version ?? "-")
			_row(.localized("Type"), app.isSigned ? .localized("Signed") : .localized("Unsigned"))
			_row(.localized("Installation Type"), _installationMethod == 0 ? .localized("Server") : .localized("idevice"))
			_row(.localized("Device"), UIDevice.current.model + " · iOS " + UIDevice.current.systemVersion)
		}
	}
	
	@ViewBuilder
	private func _row(_ title: String, _ value: String) -> some View {
		HStack(alignment: .firstTextBaseline) {
			Text(title)
				.foregroundStyle(.secondary)
			Spacer(minLength: 12)
			Text(value)
				.multilineTextAlignment(.trailing)
				.lineLimit(1)
				.minimumScaleFactor(0.7)
		}
		.font(.footnote)
	}
	
	@ViewBuilder
	private func _logView() -> some View {
		if !log.isEmpty {
			VStack(alignment: .leading, spacing: 2) {
				ForEach(log.suffix(6)) { entry in
					Text(verbatim: Self._time.string(from: entry.date) + "  " + entry.text)
						.font(.system(.caption2, design: .monospaced))
						.foregroundStyle(.secondary)
				}
			}
		}
	}
	
	private static let _time: DateFormatter = {
		let formatter = DateFormatter()
		formatter.dateFormat = "HH:mm:ss"
		return formatter
	}()
}
