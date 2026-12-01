//
//  FeaturedSourcesSection.swift
//  Feather
//

import SwiftUI
import NimbleViews
import AltSourceKit
import NimbleJSON
import OSLog

// MARK: - View
struct FeaturedSourcesSection: View {
	typealias RepositoryDataHandler = Result<ASRepository, Error>
	private let _dataService = NBFetchService()
	
	@State private var _data: [(url: URL, data: ASRepository)] = []
	@State private var _visible: [(url: URL, data: ASRepository)] = []
	@State private var _pending: (url: URL, data: ASRepository)?
	@State private var _loaded = false
	private let _confirmBeforeAdding = ["repository.apptesters.org"]
	
	private let recommendedSources: [URL] = [
		"https://raw.githubusercontent.com/claration/Feather/refs/heads/main/app-repo.json",
		"https://raw.githubusercontent.com/Aidoku/Aidoku/altstore/apps.json",
		"https://github.com/chachillie/Flycast-iOS/raw/main/flycast-ios.json",
		"https://xitrix.github.io/iTorrent/AltStore.json",
		"https://altstore.oatmealdome.me/",
		"https://raw.githubusercontent.com/LiveContainer/LiveContainer/refs/heads/main/apps.json",
		"https://pokemmo.com/altstore",
		"https://provenance-emu.com/apps.json",
		"https://community-apps.sidestore.io/sidecommunity.json",
		"https://alt.getutm.app",
		"https://raw.githubusercontent.com/paigely/Navic/refs/heads/master/app-repo.json",
		"https://stikdebug.xyz/index.json",
		"https://apps.manicemu.site/altstore",
		"https://alt.crystall1ne.dev",
		"https://mikevillarroel.github.io/mikebuilds-source/originals.json",
		"https://cdn.altstore.io/file/altstore/apps.json",
		"https://wuxu1.github.io/wuxu-complete.json",
		"https://theodyssey.dev/altstore/odysseysource.json",
		"https://repository.apptesters.org/",
		"https://quarksources.github.io/quantumsource.json",
		"https://quarksources.github.io/altstore-complete.json",
		"https://sidestore.io/apps-v2.json",
		"https://ish.app/altstore.json",
		"https://raw.githubusercontent.com/Balackburn/YTLitePlusAltstore/main/apps.json",
		"https://burritosoftware.github.io/altstore/channels/burritosource.json"
	].map { URL(string: $0)! }
	
	private func _refresh() {
		_visible = _data
			.filter { (url, data) in !Storage.shared.sourceExists(data.id ?? url.absoluteString) }
			.sorted { ($0.data.name ?? "").localizedCaseInsensitiveCompare($1.data.name ?? "") == .orderedAscending }
	}
	
	var onAdded: (() -> Void)?
	init(onAdded: (() -> Void)? = nil) { self.onAdded = onAdded }
	
	// MARK: Body
	var body: some View {
		NBSection(.localized("Featured")) {
			if !_loaded {
				HStack {
					Spacer()
					ProgressView()
					Spacer()
				}
			} else if _data.isEmpty {
				Text(.localized("Couldn't load featured repositories."))
					.font(.footnote)
					.foregroundStyle(.secondary)
			}
			ForEach(_visible, id: \.url) { (url, source) in
				HStack(spacing: 2) {
					FRIconCellView(
						title: source.name ?? .localized("Unknown"),
						subtitle: url.absoluteString,
						iconUrl: source.currentIconURL
					)
					Button {
						if _confirmBeforeAdding.contains(url.host ?? "") {
							_pending = (url, source)
						} else {
							Storage.shared.addSource(url, repository: source) { _ in
								_refresh()
								onAdded?()
							}
						}
					} label: {
						NBButton(.localized("Add"), systemImage: "arrow.down", style: .text)
					}
					.buttonStyle(.plain)
				}
			}
		} footer: {
			Text(.localized("Open an [issue](https://github.com/claration/Feather/issues) on GitHub if you want your source to be featured."))
		}
		.alert(
			.localized("Add this source?"),
			isPresented: Binding(get: { _pending != nil }, set: { if !$0 { _pending = nil } })
		) {
			Button(.localized("Cancel"), role: .cancel) { _pending = nil }
			Button(.localized("Add")) {
				if let p = _pending {
					Storage.shared.addSource(p.url, repository: p.data) { _ in
						_refresh()
						onAdded?()
					}
				}
				_pending = nil
			}
		} message: {
			Text(.localized("This source is run by a third party and lists a very large number of apps. Only add it if you trust it."))
		}
		.animation(.default, value: _visible.map { $0.data.id ?? "" })
		.task {
			let fetched = await _fetch(from: recommendedSources)
			await MainActor.run {
				_data = fetched
				_refresh()
				_loaded = true
			}
		}
	}
	
	private func _fetch(from urls: [URL]) async -> [(url: URL, data: ASRepository)] {
		var results: [(url: URL, data: ASRepository)] = []
		let dataService = _dataService
		await withTaskGroup(of: Void.self) { group in
			for url in urls {
				group.addTask {
					await withCheckedContinuation { continuation in
						dataService.fetch<ASRepository>(from: url) { (result: RepositoryDataHandler) in
							switch result {
							case .success(let repo):
								Task { @MainActor in
									results.append((url: url, data: repo))
								}
							case .failure(let error):
								Logger.misc.error("Failed to fetch \(url): \(error.localizedDescription)")
							}
							continuation.resume()
						}
					}
				}
			}
			await group.waitForAll()
		}
		return results
	}
}
