//
//  Server+Compute.swift
//  feather
//
//  Created by samara on 22.08.2024.
//  Copyright © 2024 Lakr Aream. All Rights Reserved.
//  ORIGINALLY LICENSED UNDER GPL-3.0, MODIFIED FOR USE FOR FEATHER
//

import Foundation
import UIKit

extension ServerInstaller {
	var plistEndpoint: URL {
		var comps = URLComponents()
		comps.scheme = self.getServerMethod() == 1 ? "http" : "https"
		comps.host = sni()
		comps.path = "/\(id).plist"
		comps.port = port
		return comps.url!
	}

	var payloadEndpoint: URL {
		var comps = URLComponents()
		comps.scheme = self.getServerMethod() == 1 ? "http" : "https"
		comps.host = sni()
		comps.path = "/\(id).ipa"
		comps.port = port
		return comps.url!
	}
	
	var pageEndpoint: URL {
		var comps = URLComponents()
		comps.scheme = self.getServerMethod() == 1 ? "http" : "https"
		comps.host = sni()
		comps.path = "/install"
		comps.port = port
		return comps.url!
	}
	
	var externalServerLink: String {
		let baseUrl = "https://api.palera.in/genPlist?bundleid=\(app.identifier!)&name=\(app.name!)&version=\(app.version!)&fetchurl=\(self.payloadEndpoint.absoluteString)"
		let encodedBaseUrl = baseUrl.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed)!
		let finalEncodedUrl = encodedBaseUrl.addingPercentEncoding(withAllowedCharacters: .alphanumerics)!
		
		return finalEncodedUrl
	}

	var iTunesLink: String {
		_iTunesLink(with: plistEndpoint.absoluteString)
	}
	
	var iTunesLinkExternal: String {
		_iTunesLink(with: externalServerLink)
	}
	
	private func _iTunesLink(with url: String) -> String {
		return "itms-services://?action=download-manifest&url=\(url)"
	}

	var displayImageSmallEndpoint: URL {
		var comps = URLComponents()
		comps.scheme = "https"
		comps.host = sni()
		comps.path = "/app57x57.png"
		comps.port = port
		return comps.url!
	}

	var displayImageLargeEndpoint: URL {
		var comps = URLComponents()
		comps.scheme = "https"
		comps.host = sni()
		comps.path = "/app512x512.png"
		comps.port = port
		return comps.url!
	}
	
	var displayImageSmallData: Data {
		_createIcon(57)
	}
	
	var displayImageLargeData: Data {
		_createIcon(512)
	}
	
	private func _createIcon(_ r: CGFloat) -> Data {
		let renderer = UIGraphicsImageRenderer(size: .init(width: r, height: r))
		let image = renderer.image { ctx in
			UIColor.tintColor.setFill()
			ctx.fill(.init(x: 0, y: 0, width: r, height: r))
		}
		return image.pngData()!
	}

	/// Logo as PNG bytes. Only images with a real bitmap are used: an image without one makes
	/// UIKit throw "Need an imageRef" (the crash seen while opening the install page).
	private static func _safeLogoPNG() -> Data? {
		guard
			let image = UIImage(named: "Glyph"),
			let cg = image.cgImage,
			cg.width > 0, cg.height > 0
		else { return nil }
		let side: CGFloat = 240
		let format = UIGraphicsImageRendererFormat()
		format.scale = 1
		let rendered = UIGraphicsImageRenderer(size: .init(width: side, height: side), format: format).image { ctx in
			UIColor.white.setFill()
			ctx.fill(.init(x: 0, y: 0, width: side, height: side))
			UIImage(cgImage: cg).withRenderingMode(.alwaysOriginal).draw(in: .init(x: 20, y: 20, width: side - 40, height: side - 40))
		}
		return rendered.pngData()
	}

	var html: String {
		// Show the feasar ++ logo instead of an empty black page; the install redirect still fires.
		var logoTag = ""
		if let data = Self._safeLogoPNG() {
			let b64 = data.base64EncodedString()
			logoTag = "<img src=\"data:image/png;base64,\(b64)\" style=\"width:120px;height:120px;border-radius:26%;\"/>"
		}
		
		return """
		<html style="background-color: black;">
		<head><meta name="viewport" content="width=device-width, initial-scale=1"></head>
		<body style="margin:0;background-color:black;display:flex;flex-direction:column;align-items:center;justify-content:center;height:100vh;">
		\(logoTag)
		<div style="color:white;font-family:-apple-system,Helvetica,sans-serif;font-size:20px;font-weight:600;margin-top:18px;">feasar ++</div>
		<script type="text/javascript">window.location="\(iTunesLinkExternal)"</script>
		</body>
		</html>
		"""
	}

	var installManifest: [String: Any] {[
		"items": [[
			"assets": [
				[
					"kind": "software-package",
					"url": payloadEndpoint.absoluteString,
				],
				[
					"kind": "display-image",
					"url": displayImageSmallEndpoint.absoluteString,
				],
				[
					"kind": "full-size-image",
					"url": displayImageLargeEndpoint.absoluteString,
				],
			],
			"metadata": [
				"bundle-identifier": app.identifier,
				"bundle-version": app.version,
				"kind": "software",
				"title": app.name,
			],
		],],
	]}

	var installManifestData: Data {
		(try? PropertyListSerialization.data(
			fromPropertyList: installManifest,
			format: .xml,
			options: .zero
		)) ?? .init()
	}
}
