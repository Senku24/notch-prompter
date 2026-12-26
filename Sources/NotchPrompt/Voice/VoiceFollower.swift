import AVFoundation
import Observation
import Speech

/// Listens while the prompter is reading and reports the words it heard. Off unless the user turns it on.
/// Recognition runs on this Mac (SpeechAnalyzer, macOS 26 and later); audio and transcripts are never stored or sent anywhere.
@MainActor @Observable
final class VoiceFollower {
    enum State: Equatable {
        case idle
        case needsNewerSystem
        case unsupportedLanguage
        case microphoneDenied
        /// The script has nothing to say aloud (only punctuation or emoji), so no speech could ever move it.
        case nothingToRead
        case preparing
        case downloading(Double)
        case ready
        case listening
        case failed(String)

        var isProblem: Bool {
            switch self {
            case .needsNewerSystem, .unsupportedLanguage, .microphoneDenied, .nothingToRead, .failed: true
            default: false
            }
        }
    }

    private(set) var state: State = isSupported ? .idle : .needsNewerSystem
    private(set) var languages: [Locale] = []
    /// The latest words heard, oldest first. Answers whether they moved the script.
    @ObservationIgnored var onHeard: ([String]) -> Bool = { _ in false }

    @ObservationIgnored private var session: AnyObject?
    /// Bumped the moment anything new is asked for, so work still under way for an older request ends without touching the microphone.
    @ObservationIgnored private var generation = 0

    private static func microphoneAllowed() async -> Bool {
        #if DEBUG
        if UserDefaults.standard.string(forKey: "voiceFile") != nil { return true }
        #endif
        return await AVCaptureDevice.requestAccess(for: .audio)
    }

    static var isSupported: Bool { if #available(macOS 26, *) { true } else { false } }

    /// Ask for the microphone if needed and make sure the language model is installed. Called when the user turns the feature on.
    func prepare(locale id: String?) {
        guard #available(macOS 26, *) else { state = .needsNewerSystem; return }
        let mine = begin()
        Task { if await recognizer(id, mine) != nil, mine == generation { state = .ready } }
    }

    /// Ends whatever was going on, releasing the microphone, and claims the next session.
    private func begin() -> Int {
        stop()
        state = .preparing
        return generation
    }

    @available(macOS 26, *)
    private func recognizer(_ id: String?, _ mine: Int) async -> Recognizer? {
        if languages.isEmpty { languages = await Recognizer.languages() }
        guard mine == generation else { return nil }
        guard await Self.microphoneAllowed() else {
            if mine == generation { state = .microphoneDenied }
            return nil
        }
        guard let recognizer = await Recognizer(locale: id.map(Locale.init(identifier:)) ?? .current) else {
            if mine == generation { state = .unsupportedLanguage }
            return nil
        }
        do {
            try await recognizer.install { [weak self] fraction in
                Task { @MainActor in if let self, mine == self.generation { self.state = .downloading(fraction) } }
            }
            return mine == generation ? recognizer : nil
        } catch {
            if mine == generation { state = .failed(error.localizedDescription) }
            return nil
        }
    }

    func start(locale id: String?, hints: [String]) {
        guard #available(macOS 26, *) else { return }
        let mine = begin()
        Task { if let r = await recognizer(id, mine) { await listen(with: r, hints: hints, mine) } }
    }

    @available(macOS 26, *)
    private func listen(with recognizer: Recognizer, hints: [String], _ mine: Int) async {
        guard mine == generation else { return }
        session = recognizer        // from here on stop() reaches it, even while it is still starting
        do {
            try await recognizer.start(hints: hints) { [weak self] words in
                guard let self, mine == self.generation else { return false }
                return self.onHeard(words)
            } onFailure: { [weak self] message in
                guard let self, mine == self.generation else { return }
                self.stop()
                self.state = .failed(message)
            }
            if mine == generation { state = .listening }
        } catch {
            guard mine == generation else { return }
            stop()
            state = .failed(error.localizedDescription)
        }
    }

    /// Releases the microphone straight away.
    func stop() {
        generation += 1
        if #available(macOS 26, *) { (session as? Recognizer)?.stop() }
        session = nil
        switch state {
        case .listening, .preparing, .downloading, .nothingToRead: state = .idle
        default: break
        }
    }

    /// Keeps the microphone off for a script no speech can match.
    func refuseEmptyScript() {
        stop()
        state = .nothingToRead
    }

    /// The user moved the script by hand: forget what was heard before that.
    func forget() { if #available(macOS 26, *) { (session as? Recognizer)?.forget() } }
}

/// One listening session: microphone → SpeechAnalyzer → words.
@available(macOS 26, *)
@MainActor
private final class Recognizer {
    /// Two of the system's transcribers listen at once. Dictation reports each word 0.1 to 0.2 s after it is said, so it sets the pace.
    /// The other hands over its words about once a second but mishears less, so it catches what dictation missed.
    private var quick: DictationTranscriber?
    private var careful: SpeechTranscriber?
    private var modules: [any SpeechModule] { (quick.map { [$0] } ?? []) + (careful.map { [$0] } ?? []) }
    private var analyzer: SpeechAnalyzer?
    private var tasks: [Task<Void, Never>] = []
    private var burst: Task<Void, Never>?
    private var microphone: Microphone?
    private var observer: NSObjectProtocol?
    /// The last finished words of each transcriber.
    private var quicklyConfirmed: [String] = [], carefullyConfirmed: [String] = []
    private var ignoreBefore = 0.0
    /// The point in the audio up to which dictation has moved the script, and the number of words it had heard by then.
    private var movedUntil = 0.0, movedCount = 0
    /// Words dictation has heard in finished utterances, and in all.
    private var finishedCount = 0, heardCount = 0
    /// What the careful transcriber had heard while dictation was up to date: the same speech, maybe in other words ("we're" for "we are").
    private var accountedFor: [String] = []
    /// Words in dictation's utterance so far, how many of them came before the last `forget()`, and whether nothing said after it was heard yet.
    private var uttered = 0, forgotten = 0, hasForgotten = false
    private var isStopped = false

    /// The script is paced and matched word by word, which needs spaces between words.
    private static func hasSpaces(_ l: Locale) -> Bool { !["zh", "yue", "ja", "th", "lo", "km", "my"].contains(l.language.languageCode?.identifier) }

    static func languages() async -> [Locale] {
        let all = await DictationTranscriber.supportedLocales + (SpeechTranscriber.isAvailable ? SpeechTranscriber.supportedLocales : [])
        return Dictionary(all.filter(hasSpaces).map { ($0.identifier(.bcp47), $0) }) { first, _ in first }.values
            .sorted { ($0.localizedName ?? "") < ($1.localizedName ?? "") }
    }

    init?(locale: Locale) async {
        guard Self.hasSpaces(locale) else { return nil }
        if let l = await DictationTranscriber.supportedLocale(equivalentTo: locale) {
            quick = DictationTranscriber(locale: l, contentHints: [], transcriptionOptions: [],
                                         reportingOptions: [.volatileResults, .frequentFinalization], attributeOptions: [.audioTimeRange])
        }
        if SpeechTranscriber.isAvailable, let l = await SpeechTranscriber.supportedLocale(equivalentTo: locale) {
            careful = SpeechTranscriber(locale: l, transcriptionOptions: [], reportingOptions: [.volatileResults, .fastResults],
                                        attributeOptions: [.audioTimeRange])
        }
        if quick == nil, careful == nil { return nil }
    }

    /// The system downloads the language model if it isn't there yet; the app itself makes no network requests.
    func install(progress: @escaping @Sendable (Double) -> Void) async throws {
        do {
            guard let request = try await AssetInventory.assetInstallationRequest(supporting: modules) else { return }
            progress(0)
            let watch = request.progress.observe(\.fractionCompleted) { p, _ in progress(p.fractionCompleted) }
            defer { watch.invalidate() }
            try await request.downloadAndInstall()
        } catch {       // offline, say: one transcriber that is already here is enough
            if let m = quick, await AssetInventory.status(forModules: [m]) != .installed { quick = nil }
            if let m = careful, await AssetInventory.status(forModules: [m]) != .installed { careful = nil }
            if modules.isEmpty { throw error }
        }
    }

    func start(hints: [String], onHeard: @escaping @MainActor ([String]) -> Bool, onFailure: @escaping @MainActor (String) -> Void) async throws {
        let analyzer = SpeechAnalyzer(modules: modules, options: .init(priority: .userInitiated, modelRetention: .lingering))
        self.analyzer = analyzer
        if !hints.isEmpty {
            let context = AnalysisContext()
            context.contextualStrings[.general] = hints
            try? await analyzer.setContext(context)
        }
        guard let format = await SpeechAnalyzer.bestAvailableAudioFormat(compatibleWith: modules) else { throw VoiceError.noAudioFormat }
        guard !isStopped else { throw CancellationError() }
        let mic = Microphone(format: format) { Task { @MainActor in onFailure(L.voiceNoInput) } }
        microphone = mic
        listen(onHeard: onHeard, onFailure: onFailure)
        try await analyzer.start(inputSequence: mic.stream)
        guard !isStopped else { throw CancellationError() }     // paused or minimized meanwhile: never open the microphone
        try mic.start()
        // AirPods in, AirPods out: pick up the new input instead of going silent.
        observer = NotificationCenter.default.addObserver(forName: .AVAudioEngineConfigurationChange, object: mic.engine, queue: .main) { [weak mic] _ in
            MainActor.assumeIsolated { do { try mic?.restart() } catch { onFailure(error.localizedDescription) } }
        }
    }

    private func listen(onHeard: @escaping @MainActor ([String]) -> Bool, onFailure: @escaping @MainActor (String) -> Void) {
        if let quick {
            tasks.append(Task { [weak self] in
                do { for try await r in quick.results { self?.hearQuickly(r.text, until: r.range.end.seconds, final: r.range.end <= r.resultsFinalizationTime, onHeard) } }
                catch is CancellationError {} catch { onFailure(error.localizedDescription) }
            })
        }
        if let careful {
            tasks.append(Task { [weak self] in
                do { for try await r in careful.results { self?.hearCarefully(r.text, until: r.range.end.seconds, final: r.range.end <= r.resultsFinalizationTime, onHeard) } }
                catch is CancellationError {} catch { onFailure(error.localizedDescription) }
            })
        }
    }

    /// Dictation's utterance can run for a minute with only its start time, so words from before a move by hand are left out by count.
    private func hearQuickly(_ text: AttributedString, until end: Double, final: Bool, _ onHeard: @MainActor ([String]) -> Bool) {
        let utterance = ScriptMatcher.tokens(String(text.characters))
        if end <= ignoreBefore {
            forgotten = utterance.count             // said before the move, recognised after it
        } else if hasForgotten {
            hasForgotten = false                    // of several words that arrive together only the last was surely said after it
            forgotten = max(forgotten, utterance.count - 1)
        }
        let words = utterance.dropFirst(forgotten)
        let all = Array((quicklyConfirmed + words).suffix(ScriptMatcher.tail))
        uttered = final ? 0 : utterance.count
        heardCount = finishedCount + utterance.count
        if final { finishedCount = heardCount }
        if final { quicklyConfirmed = all; forgotten = max(0, forgotten - utterance.count) }
        if !words.isEmpty, onHeard(all) { movedUntil = end; movedCount = heardCount }
    }

    /// These words come in bursts that spell out the last second again, so only the end of a burst counts, and dictation gets a head start.
    /// Words said before the one that last moved the script are dropped: the reader may have skipped since.
    /// So is the same speech in other words, unless dictation heard something it could not place.
    private func hearCarefully(_ text: AttributedString, until end: Double, final: Bool, _ onHeard: @escaping @MainActor ([String]) -> Bool) {
        var words: [String] = []
        for run in text.runs where run.audioTimeRange?.start.seconds ?? .infinity >= ignoreBefore {
            words += ScriptMatcher.tokens(String(text[run.range].characters))
        }
        let all = Array((carefullyConfirmed + words).suffix(ScriptMatcher.tail))
        if final { carefullyConfirmed = all }
        guard !words.isEmpty else { return }
        burst?.cancel()
        if quick == nil { _ = onHeard(all); return }
        burst = Task {
            try? await Task.sleep(for: .milliseconds(200))
            if Task.isCancelled || end <= movedUntil { return }
            if heardCount <= movedCount {
                if end <= movedUntil + 0.6 { accountedFor = all }
                if all == accountedFor { return }
            }
            _ = onHeard(all)
        }
    }

    func forget() {
        quicklyConfirmed = []
        carefullyConfirmed = []
        accountedFor = []
        ignoreBefore = microphone?.secondsHeard ?? 0
        forgotten = uttered
        hasForgotten = true
        burst?.cancel()
    }

    func stop() {
        isStopped = true
        if let observer { NotificationCenter.default.removeObserver(observer) }
        observer = nil
        microphone?.stop()
        microphone = nil
        burst?.cancel()
        tasks.forEach { $0.cancel() }
        tasks = []
        if let analyzer { Task { await analyzer.cancelAndFinishNow() } }
        analyzer = nil
    }
}

private enum VoiceError: LocalizedError {
    case noAudioFormat, noInput
    var errorDescription: String? {
        switch self {
        case .noAudioFormat: L.voiceNoFormat
        case .noInput: L.voiceNoInput
        }
    }
}

/// Microphone capture converted to the format the analyzer wants.
@available(macOS 26, *)
private final class Microphone: @unchecked Sendable {
    let engine = AVAudioEngine()
    let stream: AsyncStream<AnalyzerInput>
    private let feed: AsyncStream<AnalyzerInput>.Continuation
    private let format: AVAudioFormat
    private let lock = NSLock()
    private var frames: AVAudioFramePosition = 0
    /// Used on the capture thread only. Follows the buffers' own format, which changes with the input device.
    private var converter: AVAudioConverter?

    private let onFailure: @Sendable () -> Void

    init(format: AVAudioFormat, onFailure: @escaping @Sendable () -> Void) {
        self.format = format
        self.onFailure = onFailure
        (stream, feed) = AsyncStream.makeStream(bufferingPolicy: .bufferingNewest(100))
    }

    var secondsHeard: Double { lock.withLock { Double(frames) / format.sampleRate } }

    func start() throws {
        #if DEBUG
        if let path = UserDefaults.standard.string(forKey: "voiceFile") { return try play(path) }
        #endif
        let input = engine.inputNode
        let source = input.outputFormat(forBus: 0)
        guard source.sampleRate > 0, source.channelCount > 0, AVAudioConverter(from: source, to: format) != nil else { throw VoiceError.noInput }
        // No format: naming one that a device switch just made stale is a crash, not an error.
        input.installTap(onBus: 0, bufferSize: AVAudioFrameCount(source.sampleRate / 10), format: nil) { [weak self] buffer, _ in self?.push(buffer) }
        engine.prepare()
        try engine.start()
    }

    func restart() throws {
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
        try start()
    }

    func stop() {
        #if DEBUG
        playback?.cancel()
        #endif
        if engine.isRunning { engine.inputNode.removeTap(onBus: 0); engine.stop() }
        feed.finish()
    }

    #if DEBUG
    private var playback: Task<Void, Never>?
    /// Development: a recording in place of the microphone, at normal speed.
    private func play(_ path: String) throws {
        let file = try AVAudioFile(forReading: URL(fileURLWithPath: path)), source = file.processingFormat
        playback = Task { [weak self] in
            while !Task.isCancelled, let b = AVAudioPCMBuffer(pcmFormat: source, frameCapacity: AVAudioFrameCount(source.sampleRate / 10)) {
                if (try? file.read(into: b)) == nil || b.frameLength == 0 { b.frameLength = b.frameCapacity }     // then silence, as in a room
                self?.push(b)
                try? await Task.sleep(for: .milliseconds(100))
            }
        }
    }
    #endif

    private func push(_ buffer: AVAudioPCMBuffer) {
        if converter?.inputFormat != buffer.format { converter = AVAudioConverter(from: buffer.format, to: format) }
        guard let converter else { return onFailure() }
        let capacity = AVAudioFrameCount(Double(buffer.frameLength) * format.sampleRate / buffer.format.sampleRate) + 32
        guard let out = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: capacity) else { return }
        var given = false
        let result = converter.convert(to: out, error: nil) { _, status in
            if given { status.pointee = .noDataNow; return nil }
            given = true
            status.pointee = .haveData
            return buffer
        }
        guard result != .error else { return onFailure() }
        guard out.frameLength > 0 else { return }
        lock.withLock { frames += AVAudioFramePosition(out.frameLength) }
        feed.yield(AnalyzerInput(buffer: out))
    }
}

extension Locale {
    /// "English (United Kingdom)", in the user's own language.
    var localizedName: String? { Locale.current.localizedString(forIdentifier: identifier) }
}
