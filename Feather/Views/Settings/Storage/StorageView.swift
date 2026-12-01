//
//  StorageView.swift
//  Feather
//

import SwiftUI
import NimbleViews
import Nuke

// MARK: - Model
private struct StorageItem: Identifiable {
	let id: String
	let title: String
	let icon: String
	let color: Color
	var bytes: Int64
}

// MARK: - View
struct StorageView: View {
	@State private var _items: [StorageItem] = []
	@State private var _deviceTotal: Int64 = 0
	@State private var _deviceFree: Int64 = 0
	@State private var _isLoading = true
	
	private var _appTotal: Int64 { _items.reduce(0) { $0 + $1.bytes } }
	
	// MARK: Body
	var body: some View {
		NBList(.localized("Storage")) {
			_overview()
			_breakdown()
			_actions()
		}
		.onAppear { _reload() }
	}
}

// MARK: - View extension
extension StorageView {
	@ViewBuilder
	private func _overview() -> some View {
		Section {
			VStack(alignment: .leading, spacing: 10) {
				HStack(alignment: .firstTextBaseline) {
					Text(_format(_appTotal))
						.font(.title.bold())
					Text(.localized("used by this app"))
						.font(.subheadline)
						.foregroundStyle(.secondary)
				}
				
				_bar()
				
				HStack {
					Text(verbatim: .localized("Free on device") + ": " + _format(_deviceFree))
					Spacer()
					Text(verbatim: .localized("Total") + ": " + _format(_deviceTotal))
				}
				.font(.footnote)
				.foregroundStyle(.secondary)
			}
			.padding(.vertical, 4)
		} footer: {
			Text(.localized("Signed and imported apps are stored inside this app and take up the most space. Delete what you no longer need to free up storage."))
		}
	}
	
	@ViewBuilder
	private func _bar() -> some View {
		GeometryReader { geo in
			let total = max(_appTotal, 1)
			HStack(spacing: 2) {
				ForEach(_items.filter { $0.bytes > 0 }) { item in
					RoundedRectangle(cornerRadius: 3)
						.fill(item.color)
						.frame(width: max(4, geo.size.width * CGFloat(item.bytes) / CGFloat(total)))
				}
				if _appTotal == 0 {
					RoundedRectangle(cornerRadius: 3)
						.fill(Color.secondary.opacity(0.2))
				}
			}
		}
		.frame(height: 14)
		.clipShape(RoundedRectangle(cornerRadius: 5))
	}
	
	@ViewBuilder
	private func _breakdown() -> some View {
		Section {
			ForEach(_items) { item in
				HStack {
					Label {
						Text(item.title)
					} icon: {
						Image(systemName: item.icon)
							.foregroundStyle(item.color)
					}
					Spacer()
					Text(_format(item.bytes))
						.foregroundStyle(.secondary)
				}
			}
		}
	}
	
	@ViewBuilder
	private func _actions() -> some View {
		Section {
			Button(.localized("Clear Work Cache"), systemImage: "xmark.rectangle.portrait") {
				ResetView.resetAlert(title: .localized("Clear Work Cache"), message: _size(of: "work")) {
					ResetView.clearWorkCache()
				}
			}
			Button(.localized("Clear Network Cache"), systemImage: "xmark.rectangle.portrait") {
				ResetView.resetAlert(title: .localized("Clear Network Cache"), message: _size(of: "cache")) {
					ResetView.clearNetworkCache()
				}
			}
			Button(.localized("Delete Imported Apps"), systemImage: "trash") {
				ResetView.resetAlert(
					title: .localized("Delete Imported Apps"),
					message: Storage.shared.countContent(for: Imported.self)
				) {
					ResetView.deleteImportedApps()
				}
			}
			Button(.localized("Delete Signed Apps"), systemImage: "trash") {
				ResetView.resetAlert(
					title: .localized("Delete Signed Apps"),
					message: Storage.shared.countContent(for: Signed.self)
				) {
					ResetView.deleteSignedApps()
				}
			}
			Button(.localized("Delete Certificate Files"), systemImage: "trash") {
				ResetView.resetAlert(
					title: .localized("Delete Certificate Files"),
					message: .localized("This deletes all certificates you added (the .p12 file, its password and the provisioning profile). You will need to add a certificate again to sign apps.")
				) {
					ResetView.resetCertificates()
				}
			}
		} footer: {
			Text(.localized("Deleting apps here also removes them from your library. This action cannot be undone."))
		}
		.foregroundStyle(.red)
	}
}

// MARK: - Calculation
extension StorageView {
	private func _format(_ bytes: Int64) -> String {
		ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
	}
	
	private func _size(of key: String) -> String {
		_format(_items.first(where: { $0.id == key })?.bytes ?? 0)
	}
	
	private func _reload() {
		DispatchQueue.global(qos: .userInitiated).async {
			let fm = FileManager.default
			let imported = Self._directorySize(fm.unsigned)
			let signed = Self._directorySize(fm.signed)
			let archives = Self._directorySize(fm.archives)
			let certs = Self._directorySize(fm.certificates)
			let work = Self._directorySize(fm.temporaryDirectory)
			var cache = Int64(URLCache.shared.currentDiskUsage)
			if let nuke = ImagePipeline.shared.configuration.dataCache as? DataCache {
				cache += Int64(nuke.totalSize)
			}
			
			var total: Int64 = 0
			var free: Int64 = 0
			if let attrs = try? fm.attributesOfFileSystem(forPath: NSHomeDirectory()) {
				total = (attrs[.systemSize] as? NSNumber)?.int64Value ?? 0
				free = (attrs[.systemFreeSize] as? NSNumber)?.int64Value ?? 0
			}
			
			let items: [StorageItem] = [
				StorageItem(id: "imported", title: .localized("Imported Apps"), icon: "square.and.arrow.down", color: .blue, bytes: imported),
				StorageItem(id: "signed", title: .localized("Signed Apps"), icon: "checkmark.seal", color: .green, bytes: signed),
				StorageItem(id: "archives", title: .localized("Archives"), icon: "archivebox", color: .orange, bytes: archives),
				StorageItem(id: "certs", title: .localized("Certificates"), icon: "key", color: .purple, bytes: certs),
				StorageItem(id: "work", title: .localized("Work Cache"), icon: "hammer", color: .pink, bytes: work),
				StorageItem(id: "cache", title: .localized("Network Cache"), icon: "network", color: .gray, bytes: cache)
			]
			
			DispatchQueue.main.async {
				_items = items
				_deviceTotal = total
				_deviceFree = free
				_isLoading = false
			}
		}
	}
	
	private static func _directorySize(_ url: URL) -> Int64 {
		let fm = FileManager.default
		guard let enumerator = fm.enumerator(
			at: url,
			includingPropertiesForKeys: [.totalFileAllocatedSizeKey, .isRegularFileKey],
			options: [],
			errorHandler: nil
		) else {
			return 0
		}
		var total: Int64 = 0
		for case let file as URL in enumerator {
			let values = try? file.resourceValues(forKeys: [.totalFileAllocatedSizeKey, .isRegularFileKey])
			if values?.isRegularFile == true {
				total += Int64(values?.totalFileAllocatedSize ?? 0)
			}
		}
		return total
	}
}
