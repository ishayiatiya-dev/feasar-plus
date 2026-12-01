//
//  CertificateGuideView.swift
//  feasar ++
//

import SwiftUI

/// Animated step-by-step explanation of the certificate files.
struct CertificateGuideView: View {
	@Environment(\.dismiss) private var dismiss
	@State private var _step = 0
	@State private var _auto = true
	@State private var _pulse = false
	@State private var _appear = false
	
	private let _count = 5
	private let _timer = Timer.publish(every: 5, on: .main, in: .common).autoconnect()
	
	private var _title: String {
		switch _step {
		case 0: return .localized("Two files and a password")
		case 1: return .localized("What are they?")
		case 2: return .localized("Where do I get them?")
		case 3: return .localized("Save them on your iPhone")
		default: return .localized("Import them here")
		}
	}
	
	private var _text: String {
		switch _step {
		case 0: return .localized("To install apps you need a certificate. It is made of two files and one password.")
		case 1: return .localized("The .p12 file is your key. The .mobileprovision file is the permission to use it. The password opens the key.")
		case 2: return .localized("They come from an Apple developer account, or from whoever gave you the certificate. They usually arrive in one ZIP file.")
		case 3: return .localized("Open the ZIP and save both files in the Files app on your iPhone. You can send them with AirDrop or iCloud.")
		default: return .localized("Tap Import, choose both files, type the password, and you are done.")
		}
	}
	
	var body: some View {
		VStack(spacing: 20) {
			Spacer(minLength: 8)
			
			ZStack {
				_illustration
					.id(_step)
					.transition(.asymmetric(insertion: .scale(scale: 0.85).combined(with: .opacity), removal: .opacity))
			}
			.frame(height: 240)
			
			VStack(spacing: 8) {
				Text(verbatim: _title)
					.font(.title2.bold())
					.multilineTextAlignment(.center)
				Text(verbatim: _text)
					.font(.body)
					.foregroundStyle(.secondary)
					.multilineTextAlignment(.center)
					.fixedSize(horizontal: false, vertical: true)
			}
			.padding(.horizontal, 24)
			.id("t\(_step)")
			.transition(.opacity)
			
			HStack(spacing: 8) {
				ForEach(0..<_count, id: \.self) { i in
					Capsule()
						.fill(i == _step ? Color.accentColor : Color.secondary.opacity(0.3))
						.frame(width: i == _step ? 22 : 8, height: 8)
				}
			}
			
			Spacer(minLength: 8)
			
			HStack {
				Button {
					_auto = false
					_go(max(0, _step - 1))
				} label: {
					Image(systemName: "chevron.backward")
						.frame(width: 44, height: 44)
				}
				.disabled(_step == 0)
				Spacer()
				Button {
					if _step == _count - 1 {
						dismiss()
					} else {
						_auto = false
						_go(_step + 1)
					}
				} label: {
					Text(_step == _count - 1 ? .localized("Done") : .localized("Next"))
						.font(.headline)
						.padding(.horizontal, 28)
						.padding(.vertical, 12)
						.background(Capsule().fill(Color.accentColor))
						.foregroundStyle(.white)
				}
				Spacer()
				Image(systemName: "chevron.forward")
					.frame(width: 44, height: 44)
					.opacity(0)
			}
			.padding(.horizontal, 24)
			.padding(.bottom, 16)
		}
		.onReceive(_timer) { _ in
			guard _auto else { return }
			_go(_step == _count - 1 ? 0 : _step + 1)
		}
		.onAppear { _restartAnimation() }
	}
	
	private func _go(_ s: Int) {
		withAnimation(.easeInOut(duration: 0.5)) { _step = s }
		_restartAnimation()
	}
	
	private func _restartAnimation() {
		_appear = false
		_pulse = false
		DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
			withAnimation(.spring(response: 0.7, dampingFraction: 0.7)) { _appear = true }
			withAnimation(.easeInOut(duration: 1.0).repeatForever(autoreverses: true)) { _pulse = true }
		}
	}
	
	// MARK: Illustrations
	@ViewBuilder
	private var _illustration: some View {
		switch _step {
		case 0:
			VStack(spacing: 14) {
				_file("MyCertificate.p12", "key.fill", .orange, delay: 0)
				_file("MyProfile.mobileprovision", "doc.badge.gearshape.fill", .blue, delay: 0.25)
				_file("Password: ••••••", "lock.fill", .green, delay: 0.5)
			}
		case 1:
			HStack(spacing: 18) {
				_big("key.fill", ".p12", .orange)
				Image(systemName: "plus").font(.title.bold()).foregroundStyle(.secondary)
				_big("doc.badge.gearshape.fill", ".mobileprovision", .blue)
			}
		case 2:
			ZStack {
				Image(systemName: "icloud.and.arrow.down")
					.font(.system(size: 90))
					.foregroundStyle(.tint)
					.offset(y: _pulse ? 6 : -6)
				Image(systemName: "doc.zipper")
					.font(.system(size: 46))
					.foregroundStyle(.orange)
					.offset(x: 70, y: 70)
					.scaleEffect(_appear ? 1 : 0.2)
			}
		case 3:
			ZStack {
				RoundedRectangle(cornerRadius: 28)
					.fill(Color(uiColor: .secondarySystemFill))
					.frame(width: 120, height: 210)
				VStack(spacing: 10) {
					Image(systemName: "folder.fill").font(.system(size: 44)).foregroundStyle(.blue)
					Text(verbatim: "Files").font(.caption.bold())
				}
				_chip("MyCertificate.p12", .orange)
					.offset(x: _appear ? 0 : 140, y: -75)
					.opacity(_appear ? 1 : 0)
				_chip("MyProfile.mobileprovision", .blue)
					.offset(x: _appear ? 0 : -140, y: 75)
					.opacity(_appear ? 1 : 0)
			}
		default:
			VStack(spacing: 16) {
				Text(.localized("Import"))
					.font(.headline)
					.padding(.horizontal, 26).padding(.vertical, 10)
					.background(Capsule().fill(Color(uiColor: .secondarySystemFill)))
					.scaleEffect(_pulse ? 1.08 : 1)
				HStack(spacing: 10) {
					_chip("MyCertificate.p12", .orange)
					_chip("MyProfile.mobileprovision", .blue)
				}
				.scaleEffect(0.9)
				Image(systemName: "checkmark.seal.fill")
					.font(.system(size: 64))
					.foregroundStyle(.green)
					.scaleEffect(_appear ? 1 : 0.1)
			}
		}
	}
	
	private func _file(_ name: String, _ icon: String, _ color: Color, delay: Double) -> some View {
		HStack(spacing: 12) {
			Image(systemName: icon).font(.title2).foregroundStyle(color).frame(width: 30)
			Text(verbatim: name).font(.system(.callout, design: .monospaced))
				.environment(\.layoutDirection, .leftToRight)
		}
		.padding(.horizontal, 16).padding(.vertical, 12)
		.background(RoundedRectangle(cornerRadius: 14).fill(Color(uiColor: .secondarySystemFill)))
		.offset(y: _appear ? 0 : 30)
		.opacity(_appear ? 1 : 0)
		.animation(.spring(response: 0.7, dampingFraction: 0.75).delay(delay), value: _appear)
	}
	
	private func _chip(_ name: String, _ color: Color) -> some View {
		Text(verbatim: name)
			.font(.system(size: 11, weight: .semibold, design: .monospaced))
			.environment(\.layoutDirection, .leftToRight)
			.padding(.horizontal, 10).padding(.vertical, 7)
			.background(Capsule().fill(color.opacity(0.22)))
	}
	
	private func _big(_ icon: String, _ label: String, _ color: Color) -> some View {
		VStack(spacing: 8) {
			Image(systemName: icon).font(.system(size: 46)).foregroundStyle(color)
				.scaleEffect(_pulse ? 1.1 : 0.95)
			Text(verbatim: label).font(.system(.footnote, design: .monospaced).bold())
				.environment(\.layoutDirection, .leftToRight)
		}
		.padding(14)
		.background(RoundedRectangle(cornerRadius: 18).fill(Color(uiColor: .secondarySystemFill)))
	}
}
