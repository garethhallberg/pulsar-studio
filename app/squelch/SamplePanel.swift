import SwiftUI
import AudioToolbox
import UniformTypeIdentifiers

struct Recording: Sendable, Codable {
    let name: String
    let pcm: Data
    static let limit = 24_000 * 900

    static func decode(_ url: URL) throws -> Recording {
        guard let bytes = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize, bytes <= 128*1024*1024 else {
            throw CocoaError(.fileReadTooLarge)
        }
        var file: ExtAudioFileRef?
        guard ExtAudioFileOpenURL(url as CFURL, &file) == noErr, let file else { throw CocoaError(.fileReadCorruptFile) }
        defer { ExtAudioFileDispose(file) }
        var format = AudioStreamBasicDescription(mSampleRate: 24000, mFormatID: kAudioFormatLinearPCM,
            mFormatFlags: kAudioFormatFlagIsSignedInteger | kAudioFormatFlagIsPacked, mBytesPerPacket: 2,
            mFramesPerPacket: 1, mBytesPerFrame: 2, mChannelsPerFrame: 1, mBitsPerChannel: 16, mReserved: 0)
        guard ExtAudioFileSetProperty(file, kExtAudioFileProperty_ClientDataFormat,
            UInt32(MemoryLayout.size(ofValue: format)), &format) == noErr else { throw CocoaError(.fileReadCorruptFile) }
        var data = Data()
        var buffer = [Int16](repeating: 0, count: 8192)
        while data.count < limit*2 {
            try Task.checkCancellation()
            var frames = UInt32(min(buffer.count, limit-data.count/2))
            try buffer.withUnsafeMutableBytes { bytes in
                var list = AudioBufferList(mNumberBuffers: 1, mBuffers: AudioBuffer(mNumberChannels: 1,
                    mDataByteSize: frames*2, mData: bytes.baseAddress))
                guard ExtAudioFileRead(file, &frames, &list) == noErr else { throw CocoaError(.fileReadCorruptFile) }
                data.append(contentsOf: bytes.prefix(Int(frames)*2))
            }
            if frames == 0 { break }
        }
        guard !data.isEmpty else { throw CocoaError(.fileReadCorruptFile) }
        return Recording(name: url.lastPathComponent, pcm: data)
    }

    func upload(_ slot: Int) -> Bool {
        guard pcm.count <= Self.limit*2, pcm.count.isMultiple(of: 2) else { return false }
        return pcm.withUnsafeBytes { bytes in
            rack_sample(UInt32(slot), bytes.bindMemory(to: Int16.self).baseAddress, pcm.count / 2)
        }
    }

    static func location(_ slot: Int) -> URL {
        URL.applicationSupportDirectory.appending(path: "Pulsar Native/Sample-\(slot).plist")
    }
}

struct SamplePanel: View {
    @Environment(Studio.self) private var studio
    let slot: Int
    @State private var picking = false
    @State private var busy = false
    @State private var problem: String?
    private var loop: UInt32 { 358 + UInt32(slot) }
    private var fire: UInt32 { 360 + UInt32(slot) }

    var body: some View {
        VStack(spacing: 6) {
            Text(busy ? "Reading…" : studio.recordings[slot]?.name ?? "No recording").lineLimit(1)
            if let recording = studio.recordings[slot] {
                Text(String(format: "%.1f s", Double(recording.pcm.count)/48000)).foregroundStyle(aqua)
            }
            HStack {
                key("LOAD", height: 26) { picking = true }
                key("OUT 2", height: 26) { studio.wire(.second, to: slot == 0 ? .sampleAOut : .sampleBOut) }
                    .help("Replace the lead at Output 2 with this sample")
                key("CLEAR", height: 26) { install(nil) }
            }.disabled(busy)
            HStack {
                key("PLAY", height: 26) {
                    if !studio.running { studio.transport() }
                    studio.send(rack_setting(fire, 1))
                }
                key("CUT", height: 26) { studio.send(rack_setting(fire, 0)) }
                key("LOOP", active: studio.rack.setting(loop) == 1, height: 26) {
                    studio.setRack(loop, 1-studio.rack.setting(loop))
                }
            }.disabled(studio.recordings[slot] == nil)
        }
        .fileImporter(isPresented: $picking, allowedContentTypes: [.audio]) { result in
            guard case let .success(url) = result else { return }
            busy = true
            studio.files.importCount += 1
            let session = studio.files.sessionID
            Task {
                defer { busy = false; studio.files.importCount -= 1 }
                do {
                    let recording = try await Task.detached(priority: .userInitiated) {
                        let access = url.startAccessingSecurityScopedResource()
                        defer { if access { url.stopAccessingSecurityScopedResource() } }
                        return try Recording.decode(url)
                    }.value
                    if session == studio.files.sessionID { install(recording) }
                } catch { problem = "Choose a readable audio file up to 128 MiB. The first 15 minutes are kept." }
            }
        }
        .alert("Sample", isPresented: Binding(get: { problem != nil }, set: { _ in problem = nil })) {
            Button("OK") { problem = nil }
        } message: { Text(problem ?? "") }
    }

    private func install(_ recording: Recording?) {
        guard recording?.upload(slot) ?? rack_sample(UInt32(slot), nil, 0) else {
            problem = "Could not send the recording to the engine."
            return
        }
        studio.recordings[slot] = recording
        if studio.files.document != nil { studio.changed(); return }
        if studio.files.saving { studio.changed() }
        let url = Recording.location(slot)
        do {
            if let recording {
                try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
                try PropertyListEncoder().encode(recording).write(to: url, options: .atomic)
            } else if FileManager.default.fileExists(atPath: url.path) {
                try FileManager.default.removeItem(at: url)
            }
        } catch { problem = "Could not save the sample change for next time." }
    }
}
