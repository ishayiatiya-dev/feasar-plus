#if !targetEnvironment(macCatalyst)
import SwiftUI
import UIKit
import UniformTypeIdentifiers
import IDeviceSwift
import NimbleViews

struct SelfUpdateView: View {
	@AppStorage("feather.selectedCert") private var selectedCertificate = 0
	@FetchRequest(
		entity: CertificatePair.entity(),
		sortDescriptors: [NSSortDescriptor(keyPath: \CertificatePair.date, ascending: false)]
	) private var certificates: FetchedResults<CertificatePair>

	@StateObject private var test = InstallSession()
	@StateObject private var status = InstallerStatusViewModel(isIdevice: false)
	@State private var pickerShowing = false
	@State private var safariShowing = false
	@State private var errorShowing = false
	@State private var message = ""
	@State private var busy = false
	@State private var handedOff = false
	@State private var remoteURL = ""

	private let installedBuild = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String
	private let installedVersion = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String

	var body: some View {
		Form {
			Section {
				LabeledContent(.localized("Version"), value: installedVersion ?? "?")
				if Bundle.main.bundleIdentifier == SelfUpdatePackage.expectedIdentifier,
					installedVersion == SelfUpdatePackage.expectedVersion,
					installedBuild == SelfUpdatePackage.expectedBuild {
					Label(.localized("The Feasar++ 1.9.1 test update is installed."), systemImage: "checkmark.circle")
				}
			}
			Section {
				updateSources
			}
			updateStatus
		}
		.navigationTitle(.localized("Update Feasar++"))
		.sheet(isPresented: $pickerShowing) {
			FileImporterRepresentableView(allowedContentTypes: [.item]) { urls in
				pickerShowing = false
				if let file = urls.first { prepare(file: file) }
			}
			.ignoresSafeArea()
		}
		.sheet(isPresented: $safariShowing) {
			if let url = test.server?.pageEndpoint {
				SafariRepresentableView(url: url).ignoresSafeArea()
			}
		}
		.alert(.localized("Update Feasar++"), isPresented: $errorShowing) {
			Button(.localized("OK"), role: .cancel) {}
		} message: { Text(message) }
		.onReceive(status.$status) { newStatus in
			switch newStatus {
			case .installing:
				handedOff = true
				test.endBackgroundTask()
				safariShowing = false
			case .broken:
				test.endBackgroundTask()
				safariShowing = false
				fail(SelfUpdatePackage.Failure.start)
			default: break
			}
		}
	}

	private var updateSources: some View {
		Group {
			Button {
				pickerShowing = true
			} label: {
				Label(.localized("Choose update from Files"), systemImage: "folder")
			}
			TextField(.localized("Paste a direct HTTPS link"), text: $remoteURL)
				.keyboardType(.URL)
				.textInputAutocapitalization(.never)
				.autocorrectionDisabled()
			Button {
				prepare()
			} label: {
				Label(.localized("Download and sign update"), systemImage: "link")
			}
			.disabled(remoteURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
		}
		.disabled(busy || test.package != nil)
	}

	@ViewBuilder
	private var updateStatus: some View {
		if busy {
			Section {
				ProgressView(.localized("Preparing the signed update…"))
			}
		} else if test.package != nil {
			Section {
				if handedOff {
					Label(.localized("The package was sent to iOS. Now close Feasar++ from the app switcher, then reopen it once installation finishes."), systemImage: "iphone.and.arrow.forward")
				} else {
					Button {
						startInstall()
					} label: {
						Label(.localized("Install 1.9.1"), systemImage: "arrow.down.app")
					}
					Text(.localized("Confirm the iPhone install prompt. Keep Feasar++ open until it says the package was sent to iOS."))
					Text(.localized("Semi Local uses its usual external manifest service. It receives the app name, identifier, version and loopback address, not the IPA or signing certificate."))
						.font(.footnote)
						.foregroundStyle(.secondary)
				}
			}
		}
	}

	private func prepare(file: URL? = nil) {
		guard !busy, test.package == nil else { return }
		// A different identifier would install a separate app, not replace this copy.
		guard Bundle.main.bundleIdentifier == SelfUpdatePackage.expectedIdentifier else {
			message = .localized("This update is for the original Feasar++ app identifier and cannot replace this copy.")
			errorShowing = true
			return
		}
		guard certificates.indices.contains(selectedCertificate) else {
			fail(SelfUpdatePackage.Failure.identity)
			return
		}
		let cert = certificates[selectedCertificate]
		guard let key = Storage.shared.getFile(.certificate, from: cert),
			let provision = Storage.shared.getFile(.provision, from: cert),
			let installedProfile = CertificateReader(Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision")).decoded,
			let selectedProfile = CertificateReader(provision).decoded,
			selectedProfile.ExpirationDate > Date(),
			!Set(installedProfile.TeamIdentifier).isDisjoint(with: selectedProfile.TeamIdentifier),
			let allowedAppID = selectedProfile.Entitlements?["application-identifier"]?.value as? String,
			Self.isAllowed(appID: SelfUpdatePackage.expectedIdentifier, by: allowedAppID) else {
			fail(SelfUpdatePackage.Failure.identity)
			return
		}

		var url: URL?
		if file == nil {
			guard let parsed = URL.lenient(remoteURL), parsed.scheme?.lowercased() == "https", parsed.host != nil,
				parsed.user == nil, parsed.password == nil else {
				fail(SelfUpdatePackage.Failure.download)
				return
			}
			url = parsed
		}
		busy = true
		let signingIdentity = SelfUpdatePackage.SigningIdentity(provision: provision, certificate: key, password: cert.password ?? "")
		Task { @MainActor in
			defer { busy = false }
			do {
				test.package = try await SelfUpdatePackage.prepare(file: file, remoteURL: url, using: signingIdentity)
				remoteURL = ""
			} catch {
				fail(error)
			}
		}
	}

	private static func isAllowed(appID: String, by provisionAppID: String) -> Bool {
		guard let dot = provisionAppID.firstIndex(of: ".") else { return false }
		let pattern = provisionAppID[provisionAppID.index(after: dot)...]
		if pattern.last == "*" { return appID.hasPrefix(pattern.dropLast()) }
		return pattern == appID
	}

	private func startInstall() {
		guard let package = test.package else { return }
		do {
			let server: ServerInstaller
			if let active = test.server {
				server = active
			} else {
				server = try ServerInstaller(app: package, viewModel: status, selfUpdateOnly: true)
				server.packageUrl = package.ipa
				test.server = server
			}
			status.status = .ready
			test.startBackgroundTask {
				if !handedOff {
					safariShowing = false
					fail(SelfUpdatePackage.Failure.start)
				}
			}
			safariShowing = true
		} catch { fail(SelfUpdatePackage.Failure.start) }
	}

	private func fail(_ error: Error) {
		if let updateError = error as? SelfUpdatePackage.Failure {
			message = updateError.localizedDescription
		} else {
			// Avoid displaying a private download URL or a certificate path on failure.
			message = .localized("Could not prepare the update. Check the selected file or link and try again.")
		}
		errorShowing = true
	}
}

private final class InstallSession: ObservableObject {
	@Published var package: SelfUpdatePackage?
	var server: ServerInstaller?
	private var backgroundTask = UIBackgroundTaskIdentifier.invalid

	@MainActor
	func startBackgroundTask(onExpiration: @escaping () -> Void) {
		endBackgroundTask()
		backgroundTask = UIApplication.shared.beginBackgroundTask(withName: "Feasar update transfer") { [weak self] in
			Task { @MainActor in
				self?.endBackgroundTask()
				onExpiration()
			}
		}
	}

	@MainActor
	func endBackgroundTask() {
		guard backgroundTask != .invalid else { return }
		UIApplication.shared.endBackgroundTask(backgroundTask)
		backgroundTask = .invalid
	}

	deinit {
		server = nil
		let task = backgroundTask
		if task != .invalid {
			Task { @MainActor in UIApplication.shared.endBackgroundTask(task) }
		}
		if let package { try? FileManager.default.removeItem(at: package.directory) }
	}
}
#endif
