//
//  AudioPlayerManager.swift
//  ela
//
//  Created by Bastien Falcou on 4/14/16.
//  Copyright © 2016 Fueled. All rights reserved.
//

import Foundation
import AVFoundation
import UIKit

final class AudioPlayerManager: NSObject {
	static let shared = AudioPlayerManager()

	var isRunning: Bool {
		guard let audioPlayer = self.audioPlayer, audioPlayer.isPlaying else {
			return false
		}
		return true
	}

	private var audioPlayer: AVAudioPlayer?
	private var audioMeteringLevelTimer: Timer?

	// MARK: - Reinit and play from the beginning

	func play(at url: URL, with audioVisualizationTimeInterval: TimeInterval = 0.05) throws -> TimeInterval {
		if AudioRecorderManager.shared.isRunning {
			CometChatLogger.error("Audio Player did fail to start: AVFoundation is recording")
			throw AudioErrorType.alreadyRecording
		}

		if self.isRunning {
			CometChatLogger.error("Audio Player did fail to start: already playing a file")
			throw AudioErrorType.alreadyPlaying
		}

		if !URL.checkPath(url.path) {
			CometChatLogger.error("Audio Player did fail to start: file doesn't exist")
			throw AudioErrorType.audioFileWrongPath
		}

		try self.audioPlayer = AVAudioPlayer(contentsOf: url)
		self.setupPlayer(with: audioVisualizationTimeInterval)
		
		return self.audioPlayer!.duration
	}

	func play(_ data: Data, with audioVisualizationTimeInterval: TimeInterval = 0.05) throws -> TimeInterval {
		try self.audioPlayer = AVAudioPlayer(data: data)
		self.setupPlayer(with: audioVisualizationTimeInterval)

		return self.audioPlayer!.duration
	}
	
	private func setupPlayer(with audioVisualizationTimeInterval: TimeInterval) {
		if let player = self.audioPlayer {
			player.play()
			player.isMeteringEnabled = true
			player.delegate = self
			
			self.audioMeteringLevelTimer = Timer.scheduledTimer(timeInterval: audioVisualizationTimeInterval, target: self,
				selector: #selector(AudioPlayerManager.timerDidUpdateMeter), userInfo: nil, repeats: true)
		}
	}

	// MARK: - Resume and pause current if exists

	func resume() throws -> TimeInterval {
		guard let audioPlayer = self.audioPlayer else {
			CometChatLogger.error("Audio Player did fail to resume: no audio player instance")
			throw AudioErrorType.notCurrentlyPlaying
		}
		
		if audioPlayer.isPlaying {
			CometChatLogger.debug("Audio Player is already playing, cannot resume")
			throw AudioErrorType.alreadyPlaying
		}
		
		audioPlayer.play()
		return audioPlayer.duration
	}

	func pause() throws {
		guard let audioPlayer = self.audioPlayer else {
			CometChatLogger.error("Audio Player did fail to pause: no audio player instance")
			throw AudioErrorType.notCurrentlyPlaying
		}
		
		if !audioPlayer.isPlaying {
			CometChatLogger.error("Audio Player did fail to pause: not currently playing")
			throw AudioErrorType.notCurrentlyPlaying
		}
		
		audioPlayer.pause()
	}

	func stop() throws {
		if !self.isRunning {
			CometChatLogger.error("Audio Player did fail to stop: there is nothing currently playing")
			throw AudioErrorType.notCurrentlyPlaying
		}
		
		self.audioPlayer?.stop()
	}
	
	// MARK: - Private

	@objc private func timerDidUpdateMeter() {
		if self.isRunning {
			self.audioPlayer!.updateMeters()
			let averagePower = self.audioPlayer!.averagePower(forChannel: 0)
			let percentage: Float = pow(10, (0.05 * averagePower))
			NotificationCenter.default.post(name: .audioPlayerManagerMeteringLevelDidUpdateNotification, object: self, userInfo: [audioPercentageUserInfoKey: percentage])
		}
	}
}

extension AudioPlayerManager: AVAudioPlayerDelegate {
	func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
		NotificationCenter.default.post(name: .audioPlayerManagerMeteringLevelDidFinishNotification, object: self)
	}
}

extension Notification.Name {
	static let audioPlayerManagerMeteringLevelDidUpdateNotification = Notification.Name("AudioPlayerManagerMeteringLevelDidUpdateNotification")
	static let audioPlayerManagerMeteringLevelDidFinishNotification = Notification.Name("AudioPlayerManagerMeteringLevelDidFinishNotification")
}



enum AudioErrorType: Error {
    case alreadyRecording
    case alreadyPlaying
    case notCurrentlyPlaying
    case audioFileWrongPath
    case recordFailed
    case playFailed
    case recordPermissionNotGranted
    case internalError
}

extension AudioErrorType: LocalizedError {
     var errorDescription: String? {
        switch self {
        case .alreadyRecording:
            return "CURRENTLY_RECORDING".localize()
        case .alreadyPlaying:
            return "CURENTLY_PLAYING".localize()
        case .notCurrentlyPlaying:
            return "CURENTLY_NOT_PLAYING".localize()
        case .audioFileWrongPath:
            return "INVALID_PATH_FOR_AUDIO".localize()
        case .recordFailed:
            return "UNABLE_TO_RECORD_ERROR".localize()
        case .playFailed:
            return "UNABLE_TO_PLAY_ERROR".localize()
        case .recordPermissionNotGranted:
            return "UNABLE_TO_RECORD_PERMISSION".localize()
        case .internalError:
            return "ERROR_OCCOURD_DURING_RECORD".localize()
        }
    }
}


extension URL {
    static func checkPath(_ path: String) -> Bool {
        let isFileExist = FileManager.default.fileExists(atPath: path)
        return isFileExist
    }
    
    static func documentsPath(forFileName fileName: String) -> URL? {
        let documents = NSSearchPathForDirectoriesInDomains(.documentDirectory, .userDomainMask, true)[0]
        let writePath = URL(string: documents)!.appendingPathComponent(fileName)
        
        var directory: ObjCBool = ObjCBool(false)
        if FileManager.default.fileExists(atPath: documents, isDirectory:&directory) {
            return directory.boolValue ? writePath : nil
        }
        return nil
    }
}

extension UIViewController {
    /// `overlay` is the direction of the kit component that asks for the alert; a kit screen
    /// that shows its own alert needs none (ENG-41328).
    func showAlert(message: String? = nil, error: Error? = nil, overlay: CometChatOverlayDirection? = nil) {
        let alertMessage = message ?? error?.localizedDescription ?? ""
        let alertController = UIAlertController(
            title: "ERROR".localize(),
            message: alertMessage,
            preferredStyle: .alert
        )
        alertController.addAction(UIAlertAction(
            title: "OK".localize(),
            style: .cancel,
            handler: { _ in
                alertController.dismiss(animated: true, completion: nil)
            })
        )
        alertController.view.tintColor = CometChatTheme_v4.palatte.primary
        let direction = overlay ?? (self as? CometChatLayoutDirectionHost)?.kitOverlayDirection
        DispatchQueue.main.async { [weak self] in
            guard let this = self else { return }
            CometChatLayoutDirectionStore.present(alertController, from: this, overlay: direction, animated: true)
        }
    }
}
