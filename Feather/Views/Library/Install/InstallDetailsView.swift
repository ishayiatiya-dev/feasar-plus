//
//  InstallDetailsView.swift
//  Feather
//

import SwiftUI
import IDeviceSwift

// MARK: - View
/// Rectangular install card: app info, progress bar and (optional) technical details.
struct InstallDetailsView: View {
	@AppStorage("Feather.showInstallDetails") private var _showDetails: Bool = true
	@AppStorage("Feather.installationMethod") private var _installationMethod: Int = 0
	@State private var _showRaw = false
	
	var app: AppInfoPresentable
	@ObservedObject var viewModel: InstallerStatusViewModel
	@ObservedObject var liveLog: InstallLiveLog
	var installStalled: Bool = false
	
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
				_summaryView()
				_rawToggle()
				if _showRaw {
					_logView()
				}
			}
		}
		.animation(.smooth, value: _showDetails)
	}
	
	@ViewBuilder
	private func _header() -> some View {
		HStack(spacing: 12) {
			FRAppIconView(app: app, size: 48)
			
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
			GeometryReader { geo in
				ZStack(alignment: .leading) {
					Capsule().fill(Color(.tertiarySystemFill))
					Capsule()
						.fill(Color.accentColor)
						.frame(width: max(geo.size.height, geo.size.width * _progress))
				}
				.animation(.easeInOut(duration: 1.0), value: _progress)
			}
			.frame(height: 6)
			
			Text(verbatim: "\(Int(_progress * 100))%")
				.font(.caption.monospacedDigit())
				.foregroundStyle(.secondary)
			
			if installStalled {
				Label(.localized("Stuck? Close the app you are updating from the app switcher, and the install will finish."), systemImage: "info.circle")
					.font(.caption)
					.foregroundStyle(.secondary)
					.labelStyle(.titleAndIcon)
					.transition(.opacity)
			}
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
	private func _summaryView() -> some View {
		if !liveLog.summary.isEmpty {
			VStack(alignment: .leading, spacing: 2) {
				ForEach(liveLog.summary.suffix(6)) { line in
					Text(verbatim: liveLog.formattedShort(line))
						.font(.system(.caption2, design: .monospaced))
						.foregroundStyle(.secondary)
				}
			}
			.frame(maxWidth: .infinity, alignment: .leading)
		}
	}
	
	@ViewBuilder
	private func _rawToggle() -> some View {
		Button {
			_showRaw.toggle()
		} label: {
			HStack(spacing: 6) {
				Image(systemName: _showRaw ? "chevron.up" : "chevron.down")
				Text(.localized("Technical log"))
			}
			.font(.footnote)
			.frame(maxWidth: .infinity, alignment: .leading)
		}
		.buttonStyle(.plain)
		.foregroundStyle(Color.accentColor)
	}
	
	@ViewBuilder
	private func _logView() -> some View {
		VStack(alignment: .leading, spacing: 6) {
			HStack {
				Spacer()
				Button {
					UIPasteboard.general.string = liveLog.plainText
				} label: {
					Label(.localized("Copy"), systemImage: "doc.on.doc")
						.font(.footnote)
				}
				.buttonStyle(.plain)
				.foregroundStyle(Color.accentColor)
			}
			
			ScrollViewReader { proxy in
				ScrollView {
					LazyVStack(alignment: .leading, spacing: 2) {
						ForEach(liveLog.lines) { line in
							Text(verbatim: liveLog.formatted(line))
								.font(.system(size: 10, design: .monospaced))
								.foregroundStyle(.secondary)
								.frame(maxWidth: .infinity, alignment: .leading)
								.environment(\.layoutDirection, .leftToRight)
								.textSelection(.enabled)
								.id(line.id)
						}
					}
					.padding(8)
				}
				.frame(maxHeight: 180)
				.background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color(.tertiarySystemFill)))
				.onChange(of: liveLog.lines.count) { _ in
					if let last = liveLog.lines.last {
						proxy.scrollTo(last.id, anchor: .bottom)
					}
				}
			}
		}
	}
}
