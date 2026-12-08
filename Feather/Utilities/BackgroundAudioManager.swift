//
//  BackgroundAudioManager.swift
//  Feather
//
//  Created by Nagata Asami on 12/10/25.
//

#if !targetEnvironment(macCatalyst)

import AVFoundation

class BackgroundAudioManager {
	static let shared = BackgroundAudioManager()
	private let _engine = AVAudioEngine()
	private var _refCount = 0
	

	private init() {}
	
	// Ref-counted: a download finishing must not kill the keep-alive while an install still needs it.
	func start() {
		DispatchQueue.main.async { self._start() }
	}
	
	func stop() {
		DispatchQueue.main.async { self._stop() }
	}
	
	private func _start() {
		_refCount += 1
		guard !_engine.isRunning else { return }
		do {
			let session = AVAudioSession.sharedInstance()
			
			try session.setCategory(.playback, options: [.mixWithOthers])
			try session.setActive(true)
			let silence = AVAudioSourceNode { _, _, frameCount, audioBufferList -> OSStatus in
				let ablPointer = UnsafeMutableAudioBufferListPointer(audioBufferList)
				for buffer in ablPointer {
					memset(buffer.mData, 0, Int(buffer.mDataByteSize))
				}
				return noErr
			}
			
			_engine.attach(silence)
			_engine.connect(silence, to: _engine.mainMixerNode, format: nil)
			try _engine.start()
		} catch {
			print("failed to start engine:", error)
		}
	}
	
	private func _stop() {
		_refCount = max(0, _refCount - 1)
		guard _refCount == 0 else { return }
		_engine.stop()
		try? AVAudioSession.sharedInstance().setActive(false)
	}
}

#endif
