import CryptoKit
import Foundation
import Zip
import Zsign

/// The experimental update accepts only the designated newer Feasar++ test build.
struct SelfUpdatePackage: AppInfoPresentable {
	static let expectedIdentifier = "ishayi.feasarplus"
	static let expectedVersion = "1.9.1"
	static let expectedBuild = "1901"
	static let maxBytes = 64 * 1024 * 1024

	private static let releasePublicKey = """
	-----BEGIN PUBLIC KEY-----
	MFkwEwYHKoZIzj0CAQYIKoZIzj0DAQcDQgAEquDh+kemVvRQek4F48SoMNDENuMA
	oCEgs558vmlQB+l8PYphSYiT9qWUF37vVpXTjnWTQo2O3aBt2XzIeRszQA==
	-----END PUBLIC KEY-----
	"""
	private static let releaseMarker = Data("FEASAR-UPDATE-TEST-1:".utf8)

	let name: String? = "feasar ++"
	let version: String? = SelfUpdatePackage.expectedVersion
	let identifier: String? = SelfUpdatePackage.expectedIdentifier
	let date: Date? = nil
	let icon: String? = nil
	let uuid: String? = nil
	let source: URL? = nil
	let isSigned = true
	let build = SelfUpdatePackage.expectedBuild
	let directory: URL
	let ipa: URL
}

extension SelfUpdatePackage {
	struct SigningIdentity: Sendable {
		let provision: URL
		let certificate: URL
		let password: String
	}

	final class HTTPSOnly: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
		func urlSession(
			_ session: URLSession,
			task: URLSessionTask,
			willPerformHTTPRedirection response: HTTPURLResponse,
			newRequest request: URLRequest,
			completionHandler: @escaping (URLRequest?) -> Void
		) {
			completionHandler(request.url?.scheme?.lowercased() == "https" ? request : nil)
		}
	}

	static func prepare(file: URL?, remoteURL: URL?, using identity: SigningIdentity) async throws -> SelfUpdatePackage {
		try await Task.detached(priority: .userInitiated) {
			let fm = FileManager.default
			let work = fm.temporaryDirectory.appendingPathComponent("FeasarUpdate-\(UUID().uuidString)", isDirectory: true)
			try fm.createDirectory(at: work, withIntermediateDirectories: false)
			var succeeded = false
			defer { if !succeeded { try? fm.removeItem(at: work) } }
			let input = work.appendingPathComponent("update.zip")

			if let file {
				let access = file.startAccessingSecurityScopedResource()
				defer { if access { file.stopAccessingSecurityScopedResource() } }
				guard file.pathExtension.lowercased() == "ipa" else { throw Failure.notTestBuild }
				try fm.copyItem(at: file, to: input)
			} else if let remoteURL {
				let configuration = URLSessionConfiguration.ephemeral
				configuration.timeoutIntervalForRequest = 30
				configuration.timeoutIntervalForResource = 120
				let session = URLSession(configuration: configuration)
				defer { session.finishTasksAndInvalidate() }
				let (download, response) = try await session.download(for: URLRequest(url: remoteURL), delegate: HTTPSOnly())
				defer { try? fm.removeItem(at: download) }
				guard let response = response as? HTTPURLResponse,
					response.statusCode == 200, response.url?.scheme?.lowercased() == "https" else { throw Failure.download }
				try fm.moveItem(at: download, to: input)
			} else {
				throw Failure.download
			}

			try verifyReleaseSignature(of: input)
			try Zip.unzipFile(input, destination: work, overwrite: false, password: nil, progress: nil)
			try fm.removeItem(at: input)
			let payload = work.appendingPathComponent("Payload", isDirectory: true)
			let entries = try fm.contentsOfDirectory(at: payload, includingPropertiesForKeys: [.isSymbolicLinkKey, .isDirectoryKey], options: [.skipsHiddenFiles])
			guard entries.count == 1, let app = entries.first, app.pathExtension == "app",
				try app.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey]).isDirectory == true,
				try app.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink == false,
				let bundle = Bundle(url: app), bundle.bundleIdentifier == expectedIdentifier,
				bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String == expectedVersion,
				bundle.object(forInfoDictionaryKey: "CFBundleVersion") as? String == expectedBuild else {
				throw Failure.notTestBuild
			}

			// Preserve the bundle identity and use the app's normal provisioning and signing library.
			try? fm.removeItem(at: app.appendingPathComponent("_CodeSignature"))
			try? fm.removeItem(at: app.appendingPathComponent("embedded.mobileprovision"))
			guard Zsign.sign(
				appPath: app.path,
				provisionPath: identity.provision.path,
				p12Path: identity.certificate.path,
				p12Password: identity.password,
				removeProvision: false
			), fm.fileExists(atPath: app.appendingPathComponent("embedded.mobileprovision").path) else { throw Failure.signing }

			let zip = work.appendingPathComponent("signed.zip")
			try Zip.zipFiles(paths: [payload], zipFilePath: zip, password: nil, compression: ZipCompression.allCases[0], progress: nil)
			let ipa = work.appendingPathComponent("signed.ipa")
			try fm.moveItem(at: zip, to: ipa)
			try fm.removeItem(at: payload)
			succeeded = true
			return SelfUpdatePackage(directory: work, ipa: ipa)
		}.value
	}

	/// The publisher signature is a standard ZIP comment. Verify the exact archive bytes
	/// (with the comment removed) before extracting or signing anything on-device.
	private static func verifyReleaseSignature(of file: URL) throws {
		guard let size = try file.resourceValues(forKeys: [.fileSizeKey]).fileSize,
			size >= 22, size <= maxBytes else { throw Failure.notTestBuild }
		let bytes = try Data(contentsOf: file, options: .mappedIfSafe)
		let minimumComment = releaseMarker.count + 65
		let maximumComment = releaseMarker.count + 75
		let last = bytes.count - 22 - minimumComment
		guard last >= 0 else { throw Failure.badSignature }
		let first = max(0, bytes.count - 22 - maximumComment)
		for offset in stride(from: last, through: first, by: -1) {
			guard bytes[offset] == 0x50, bytes[offset + 1] == 0x4b,
				bytes[offset + 2] == 0x05, bytes[offset + 3] == 0x06 else { continue }
			let commentStart = offset + 22
			let commentLength = Int(bytes[offset + 20]) | (Int(bytes[offset + 21]) << 8)
			guard commentStart + commentLength == bytes.count,
				bytes[commentStart..<(commentStart + releaseMarker.count)].elementsEqual(releaseMarker) else { continue }
			var unsigned = Data(bytes[..<commentStart])
			unsigned[offset + 20] = 0
			unsigned[offset + 21] = 0
			let signature = try P256.Signing.ECDSASignature(derRepresentation: Data(bytes[(commentStart + releaseMarker.count)...]))
			let publicKey = try P256.Signing.PublicKey(pemRepresentation: releasePublicKey)
			guard publicKey.isValidSignature(signature, for: unsigned) else { throw Failure.badSignature }
			return
		}
		throw Failure.badSignature
	}

	enum Failure: LocalizedError {
		case notTestBuild, download, badSignature, signing, identity, start

		var errorDescription: String? {
			switch self {
			case .notTestBuild: .localized("Choose the Feasar++ 1.9.1 test IPA.")
			case .download: .localized("Use a direct HTTPS link to the test IPA.")
			case .badSignature: .localized("This IPA could not be verified as the original test update.")
			case .signing: .localized("Signing failed. Check your certificate and provisioning profile.")
			case .identity: .localized("Select a valid signing certificate from the same team used to install this copy of Feasar++.")
			case .start: .localized("The iPhone install handoff failed. You can try again.")
			}
		}
	}
}
