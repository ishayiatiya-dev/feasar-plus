//
//  LenientURL.swift
//  feasar ++
//

import Foundation

extension URL {
	/// Builds a URL from text a person typed or pasted. Handles Hebrew and other non-ASCII
	/// characters, spaces, hidden direction marks (RTL/LTR), quotes and a missing "https://".
	static func lenient(_ raw: String) -> URL? {
		let hidden: Set<Unicode.Scalar> = [
			"\u{200B}", "\u{200C}", "\u{200D}", "\u{200E}", "\u{200F}",
			"\u{202A}", "\u{202B}", "\u{202C}", "\u{202D}", "\u{202E}",
			"\u{2066}", "\u{2067}", "\u{2068}", "\u{2069}", "\u{FEFF}", "\u{00A0}"
		]
		var s = String(String.UnicodeScalarView(raw.unicodeScalars.filter { !hidden.contains($0) }))
		s = s.trimmingCharacters(in: .whitespacesAndNewlines)
		s = s.trimmingCharacters(in: CharacterSet(charactersIn: "\"'<>«»“”‘’"))
		s = s.trimmingCharacters(in: .whitespacesAndNewlines)
		guard !s.isEmpty else { return nil }
		
		if !s.contains("://") {
			s = "https://" + s
		}
		
		// Encode everything that is not allowed in a URL, without touching existing %XX codes.
		var allowed = CharacterSet.urlQueryAllowed
		allowed.formUnion(.urlPathAllowed)
		allowed.formUnion(.urlHostAllowed)
		allowed.formUnion(CharacterSet(charactersIn: "%#:/?&=+@!$'()*,;[]~"))
		guard let encoded = s.addingPercentEncoding(withAllowedCharacters: allowed) else { return nil }
		
		guard
			let url = URL(string: encoded),
			let scheme = url.scheme?.lowercased(),
			["http", "https"].contains(scheme),
			let host = url.host, !host.isEmpty
		else {
			return nil
		}
		return url
	}
}
