//
//  CrashLog.swift
//  feasar ++
//

import Foundation
import Darwin

/// Records crashes to a text file at crash time. Does nothing during normal use.
enum CrashLog {
	nonisolated(unsafe) private static var _path: UnsafeMutablePointer<CChar>?
	nonisolated(unsafe) private static var _num = UnsafeMutablePointer<CChar>.allocate(capacity: 32)
	
	static var url: URL {
		let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
		try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
		return dir.appendingPathComponent("crash-log.txt")
	}
	
	static func read() -> String {
		(try? String(contentsOf: url, encoding: .utf8)) ?? ""
	}
	
	static func clear() {
		try? FileManager.default.removeItem(at: url)
	}
	
	static var size: Int {
		((try? FileManager.default.attributesOfItem(atPath: url.path))?[.size] as? Int) ?? 0
	}
	
	static func install() {
		_path = strdup(url.path)
		
		NSSetUncaughtExceptionHandler { ex in
			var text = "\n== EXCEPTION t=\(Int(Date().timeIntervalSince1970))\n"
			text += "\(ex.name.rawValue): \(ex.reason ?? "")\n"
			text += ex.callStackSymbols.joined(separator: "\n") + "\n"
			if let data = text.data(using: .utf8) {
				if let h = try? FileHandle(forWritingTo: CrashLog.url) {
					_ = try? h.seekToEnd()
					try? h.write(contentsOf: data)
					try? h.close()
				} else {
					try? data.write(to: CrashLog.url)
				}
			}
		}
		
		let size = 64 * 1024
		var ss = stack_t(ss_sp: malloc(size), ss_size: size, ss_flags: 0)
		sigaltstack(&ss, nil)
		
		for sig in [SIGABRT, SIGSEGV, SIGBUS, SIGILL, SIGFPE, SIGTRAP] {
			var act = sigaction()
			act.__sigaction_u.__sa_handler = { s in CrashLog._handle(s) }
			act.sa_flags = SA_ONSTACK
			sigemptyset(&act.sa_mask)
			sigaction(sig, &act, nil)
		}
	}
	
	private static func _w(_ fd: Int32, _ s: StaticString) {
		_ = write(fd, s.utf8Start, s.utf8CodeUnitCount)
	}
	
	private static func _wnum(_ fd: Int32, _ value: Int) {
		var v = value < 0 ? 0 : value
		var i = 31
		_num[i] = 0
		if v == 0 { i -= 1; _num[i] = 48 }
		while v > 0 && i > 0 {
			i -= 1
			_num[i] = CChar(48 + v % 10)
			v /= 10
		}
		_ = write(fd, _num + i, strlen(_num + i))
	}
	
	private static func _handle(_ sig: Int32) {
		if let p = _path {
			let fd = open(p, O_WRONLY | O_CREAT | O_APPEND, 0o644)
			if fd >= 0 {
				_w(fd, "\n== CRASH t=")
				_wnum(fd, Int(time(nil)))
				_w(fd, "\nSignal: ")
				switch sig {
				case SIGABRT: _w(fd, "SIGABRT (the app stopped itself)")
				case SIGSEGV: _w(fd, "SIGSEGV (bad memory access)")
				case SIGBUS: _w(fd, "SIGBUS (bad memory access)")
				case SIGILL: _w(fd, "SIGILL (the app hit an internal error)")
				case SIGFPE: _w(fd, "SIGFPE (math error)")
				case SIGTRAP: _w(fd, "SIGTRAP (the app hit an internal error)")
				default: _w(fd, "other")
				}
				_w(fd, "\n")
				var frames = [UnsafeMutableRawPointer?](repeating: nil, count: 64)
				let n = backtrace(&frames, 64)
				backtrace_symbols_fd(&frames, n, fd)
				close(fd)
			}
		}
		signal(sig, SIG_DFL)
		raise(sig)
	}
}
