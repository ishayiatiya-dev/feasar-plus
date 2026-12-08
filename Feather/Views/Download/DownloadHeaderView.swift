//
//  DownloadHeaderView.swift
//  Feather
//
//  Created by samara on 16.05.2025.
//

import SwiftUI
import Combine
import NimbleExtensions

struct DownloadHeaderView: View {
	@ObservedObject var downloadManager: DownloadManager
	
	var body: some View {
		ZStack {
			if !downloadManager.manualDownloads.isEmpty {
				VStack {
					VStack(spacing: 12) {
						if let firstDownload = downloadManager.manualDownloads.first {
							DownloadItemView(download: firstDownload)
							
							if downloadManager.manualDownloads.count > 1 {
								HStack {
									Spacer()
									Text(verbatim: "+\(downloadManager.manualDownloads.count - 1)")
										.font(.caption)
										.foregroundColor(.secondary)
										.padding(.vertical, 4)
								}
							}
						}
					}
					.padding(.horizontal)
				}
				.transition(.move(edge: .top).combined(with: .opacity))
			}
		}
		.animation(.spring(), value: downloadManager.manualDownloads.count)
	}
}

struct DownloadItemView: View {
	let download: Download
	@State private var progress: Double = 0
	@State private var bytesDownloaded: Int64 = 0
	@State private var totalBytes: Int64 = 0
	@State private var unpackageProgress: Double = 0
	@State private var _shimmer = false
	
	private var _phase: String {
		if download.onlyArchiving { return .localized("Packaging") }
		return unpackageProgress > 0 ? .localized("Packaging") : .localized("Downloading")
	}
	
	var body: some View {
		VStack(alignment: .leading, spacing: 10) {
			HStack(spacing: 10) {
				Image(systemName: unpackageProgress > 0 || download.onlyArchiving ? "shippingbox.fill" : "arrow.down.circle.fill")
					.font(.title3)
					.foregroundStyle(.tint)
				VStack(alignment: .leading, spacing: 2) {
					Text(download.fileName)
						.font(.subheadline.weight(.semibold))
						.lineLimit(1)
					Text(_phase)
						.font(.caption)
						.foregroundColor(.secondary)
				}
				Spacer()
				Text(verbatim: "\(Int(overallProgress * 100))%")
					.font(.title3.weight(.bold).monospacedDigit())
					.contentTransition(.numericText())
			}
			
			GeometryReader { geo in
				ZStack(alignment: .leading) {
					Capsule().fill(Color.secondary.opacity(0.2))
					Capsule()
						.fill(LinearGradient(colors: [Color.accentColor, Color.accentColor.opacity(0.55), Color.accentColor], startPoint: .leading, endPoint: .trailing))
						.frame(width: max(12, geo.size.width * overallProgress))
						.overlay(
							Capsule()
								.fill(LinearGradient(colors: [.clear, .white.opacity(0.45), .clear], startPoint: .leading, endPoint: .trailing))
								.frame(width: 60)
								.offset(x: _shimmer ? geo.size.width : -60)
								.mask(alignment: .leading) { Capsule().frame(width: max(12, geo.size.width * overallProgress)) }
						)
						.animation(.smooth, value: overallProgress)
				}
			}
			.frame(height: 10)
			
			if totalBytes > 0 && !download.onlyArchiving {
				Text(verbatim: "\(bytesDownloaded.formattedByteCount) / \(totalBytes.formattedByteCount)")
					.font(.caption.monospacedDigit())
					.foregroundColor(.secondary)
					.contentTransition(.numericText())
			}
		}
		.padding(14)
		.background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
		.onAppear {
			withAnimation(.linear(duration: 1.4).repeatForever(autoreverses: false)) { _shimmer = true }
		}
		.onReceive(download.$progress) { self.progress = $0 }
		.onReceive(download.$bytesDownloaded) { self.bytesDownloaded = $0 }
		.onReceive(download.$totalBytes) { self.totalBytes = $0 }
		.onReceive(download.$unpackageProgress) { self.unpackageProgress = $0 }
	}
	
	private var overallProgress: Double {
		min(1, max(0, download.onlyArchiving
			? unpackageProgress
			: (unpackageProgress > 0 ? unpackageProgress : progress)))
	}
}
