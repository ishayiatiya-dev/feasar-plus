//
//  InstallLiveLog.swift
//  Feather
//

import SwiftUI
import OSLog

// MARK: - Process output capture
/// Captures everything the app prints to stdout/stderr (signer and installer output) once, at launch,
/// and passes it through to the original descriptors so Xcode/console output keeps working.
final class StdCapture {
	static let shared = StdCapture()
	var handler: ((String) -> Void)?
	
	private var _active = false
	private var _pipe: Pipe?
	private var _savedOut: Int32 = -1
	private var _savedErr: Int32 = -1
	private var _pending = ""
	private let _lock = NSLock()
	
	/// Starts capturing stdout/stderr. Only active while an install card is on screen.
	func begin() {
		_lock.lock(); defer { _lock.unlock() }
		guard !_active else { return }
		signal(SIGPIPE, SIG_IGN)
		
		let pipe = Pipe()
		_pipe = pipe
		_savedOut = dup(STDOUT_FILENO)
		_savedErr = dup(STDERR_FILENO)
		setvbuf(stdout, nil, _IOLBF, 0)
		dup2(pipe.fileHandleForWriting.fileDescriptor, STDOUT_FILENO)
		dup2(pipe.fileHandleForWriting.fileDescriptor, STDERR_FILENO)
		_active = true
		
		let savedOut = _savedOut
		pipe.fileHandleForReading.readabilityHandler = { [weak self] handle in
			let data = handle.availableData
			guard !data.isEmpty else { return }
			if savedOut >= 0 {
				data.withUnsafeBytes { buffer in
					if let base = buffer.baseAddress { _ = write(savedOut, base, data.count) }
				}
			}
			guard let self, let text = String(data: data, encoding: .utf8) else { return }
			self._pending += text
			var lines = self._pending.components(separatedBy: "\n")
			self._pending = lines.removeLast()
			for line in lines where !line.trimmingCharacters(in: .whitespaces).isEmpty {
				self.handler?(line)
			}
		}
	}
	
	/// Restores the original stdout/stderr.
	func end() {
		_lock.lock(); defer { _lock.unlock() }
		guard _active else { return }
		fflush(stdout)
		if _savedOut >= 0 { dup2(_savedOut, STDOUT_FILENO); close(_savedOut) }
		if _savedErr >= 0 { dup2(_savedErr, STDERR_FILENO); close(_savedErr) }
		_pipe?.fileHandleForReading.readabilityHandler = nil
		_pipe = nil
		_savedOut = -1
		_savedErr = -1
		_active = false
	}
}

// MARK: - Live install log
/// Real log stream for one install: app log messages (OSLog), signer/installer output (stdout/stderr)
/// and status changes.
final class InstallLiveLog: ObservableObject {
	struct Line: Identifiable {
		let id = UUID()
		let date: Date
		let text: String
	}
	
	@Published private(set) var lines: [Line] = []
	/// Short readable steps (status changes).
	@Published private(set) var summary: [Line] = []
	
	private var _timer: Timer?
	private var _lastOSDate = Date()
	private static let _formatter: DateFormatter = {
		let formatter = DateFormatter()
		formatter.dateFormat = "HH:mm:ss.SSS"
		return formatter
	}()
	
	var plainText: String {
		lines.map { Self._formatter.string(from: $0.date) + "  " + $0.text }.joined(separator: "\n")
	}
	
	func formatted(_ line: Line) -> String {
		Self._formatter.string(from: line.date) + "  " + line.text
	}
	
	func start() {
		guard _timer == nil else { return }
		_lastOSDate = Date()
		StdCapture.shared.handler = { [weak self] line in
			self?.append(line)
		}
		StdCapture.shared.begin()
		_timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
			self?._pollOSLog()
		}
	}
	
	func stop() {
		_pollOSLog()
		_timer?.invalidate()
		_timer = nil
		StdCapture.shared.handler = nil
		StdCapture.shared.end()
	}
	
	func appendStatus(_ text: String) {
		let line = Line(date: Date(), text: text)
		DispatchQueue.main.async {
			self.summary.append(line)
		}
	}
	
	func formattedShort(_ line: Line) -> String {
		Self._short.string(from: line.date) + "  " + line.text
	}
	
	private static let _short: DateFormatter = {
		let formatter = DateFormatter()
		formatter.dateFormat = "HH:mm:ss"
		return formatter
	}()
	
	func append(_ text: String) {
		let line = Line(date: Date(), text: text)
		DispatchQueue.main.async {
			self.lines.append(line)
			if self.lines.count > 3000 { self.lines.removeFirst(self.lines.count - 3000) }
		}
	}
	
	private func _pollOSLog() {
		let since = _lastOSDate
		DispatchQueue.global(qos: .utility).async { [weak self] in
			guard
				let self,
				let store = try? OSLogStore(scope: .currentProcessIdentifier),
				let entries = try? store.getEntries(at: store.position(date: since))
			else { return }
			
			let subsystem = Bundle.main.bundleIdentifier ?? ""
			var newest = since
			var collected: [Line] = []
			for case let entry as OSLogEntryLog in entries where entry.subsystem == subsystem && entry.date > since {
				collected.append(Line(date: entry.date, text: "[\(entry.category)] \(entry.composedMessage)"))
				newest = max(newest, entry.date)
			}
			guard !collected.isEmpty else { return }
			DispatchQueue.main.async {
				self._lastOSDate = newest
				self.lines.append(contentsOf: collected)
				self.lines.sort { $0.date < $1.date }
			}
		}
	}
}
