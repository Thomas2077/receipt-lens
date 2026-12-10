import AVFoundation
import Observation
import Speech

/// 按住说话。
@Observable @MainActor final class SpeechInput {
    var listening = false
    var heard = ""
    var error: String?
    /// 语言跟着界面走，每次现取。
    @ObservationIgnored private var recognizer: SFSpeechRecognizer? { SFSpeechRecognizer(locale: Lang.current.speechLocale) }
    @ObservationIgnored private let engine = AVAudioEngine()
    @ObservationIgnored private var request: SFSpeechAudioBufferRecognitionRequest?
    @ObservationIgnored private var task: SFSpeechRecognitionTask?
    @ObservationIgnored private var holding = false

    func start() async {
        holding = true
        error = nil
        let speech = await Self.requestSpeech()
        let microphone = await AVAudioApplication.requestRecordPermission()
        guard speech, microphone else {
            error = T("请在系统设置里允许使用麦克风和语音识别。")
            return
        }
        // 授权弹窗会打断按住，授权完再按一次。
        guard holding, !listening, let recognizer, recognizer.isAvailable else { return }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.record, mode: .measurement, options: .duckOthers)
            try session.setActive(true, options: .notifyOthersOnDeactivation)
            let request = SFSpeechAudioBufferRecognitionRequest()
            self.request = request
            let input = engine.inputNode
            let format = input.outputFormat(forBus: 0)
            guard format.sampleRate > 0 else { throw AppError("没有可用的麦克风") }
            Self.install(input, format, request)
            try engine.start()
            heard = ""
            listening = true
            task = recognizer.recognitionTask(with: request) { @Sendable [weak self] result, _ in
                guard let text = result?.bestTranscription.formattedString else { return }
                Task { @MainActor in self?.heard = text }
            }
        } catch {
            self.error = T("没法开始录音：\(error.localizedDescription)")
            teardown()
        }
    }

    /// 松手：等最后一点识别结果，返回文字。
    func stop() async -> String {
        holding = false
        guard listening else { return "" }
        engine.stop()
        engine.inputNode.removeTap(onBus: 0)
        request?.endAudio()
        try? await Task.sleep(for: .milliseconds(600))
        let text = heard.trimmingCharacters(in: .whitespacesAndNewlines)
        teardown()
        return text
    }

    private func teardown() {
        task?.cancel()
        task = nil
        request = nil
        listening = false
        heard = ""
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    // 这两个回调在后台线程执行，不能带着主线程隔离。
    private nonisolated static func requestSpeech() async -> Bool {
        await withCheckedContinuation { c in
            SFSpeechRecognizer.requestAuthorization { c.resume(returning: $0 == .authorized) }
        }
    }
    private nonisolated static func install(_ node: AVAudioInputNode, _ format: AVAudioFormat, _ request: SFSpeechAudioBufferRecognitionRequest) {
        node.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in request.append(buffer) }
    }
}
