import AVFoundation
import LAME

/// Creates MP3 files, which macOS can play but not write, with the LAME encoder.
struct MP3Encoder {
    /// MP3 allows these and their halves; anything else is resampled to 44.1 kHz.
    private static let sampleRates: Set<Double> = [22050, 24000, 32000, 44100, 48000]

    let job: ConversionJob

    func run() async throws -> [URL] {
        let asset = AVURLAsset(url: job.source)
        guard let tracks = try? await asset.loadTracks(withMediaType: .audio) else { throw ConversionError.unreadable }
        guard let track = tracks.first else { throw ConversionError.noSound }
        let length = try await asset.load(.duration).seconds
        let format = try await track.load(.formatDescriptions).first?.audioStreamBasicDescription
        let rate = format.map(\.mSampleRate).flatMap { Self.sampleRates.contains($0) ? $0 : nil } ?? 44100
        let channels = min(max(Int(format?.mChannelsPerFrame ?? 2), 1), 2)
        let tags = await (try? asset.load(.commonMetadata)) ?? []

        let reader = try AVAssetReader(asset: asset)
        let output = AVAssetReaderTrackOutput(track: track, outputSettings: [
            AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: rate, AVNumberOfChannelsKey: channels,
            AVLinearPCMBitDepthKey: 32, AVLinearPCMIsFloatKey: true, AVLinearPCMIsNonInterleaved: false,
            AVLinearPCMIsBigEndianKey: false,
        ])
        reader.add(output)
        let destination = job.destination()
        let encoder = try await Encoder(rate: rate, channels: channels, quality: job.quality, tags: ID3Tags(tags))
        do {
            guard reader.startReading() else { throw ConversionError.unreadable }
            try write(to: destination, encoder: encoder, output: output, length: length)
            guard reader.status == .completed else { throw ConversionError.unreadable }
        } catch {
            reader.cancelReading()
            try? FileManager.default.removeItem(at: destination)
            throw error
        }
        return [destination]
    }

    private func write(
        to destination: URL, encoder: Encoder, output: AVAssetReaderTrackOutput, length: TimeInterval
    ) throws {
        guard FileManager.default.createFile(atPath: destination.path, contents: nil) else {
            throw ConversionError.notWritable
        }
        let file = try FileHandle(forWritingTo: destination)
        defer { try? file.close() }
        let header = encoder.header()
        try file.write(contentsOf: header)
        while let sample = output.copyNextSampleBuffer() {
            try Task.checkCancellation()
            try sample.withAudioBufferList { buffers, _ in
                for buffer in buffers { try file.write(contentsOf: encoder.encode(buffer)) }
            }
            if length > 0 { job.report(min(sample.presentationTimeStamp.seconds / length, 1)) }
        }
        try file.write(contentsOf: encoder.finish())
        // The first frame holds the length and the seek table, known only at the end.
        try file.seek(toOffset: UInt64(header.count))
        try file.write(contentsOf: encoder.seekTable())
    }
}

private struct ID3Tags {
    private static let frames: [(AVMetadataKey, String)] = [
        (.commonKeyTitle, "TIT2"), (.commonKeyArtist, "TPE1"), (.commonKeyAlbumName, "TALB"),
    ]
    private(set) var texts: [String: String] = [:]
    private(set) var artwork: Data?

    init(_ items: [AVMetadataItem]) async {
        for item in items {
            if item.commonKey == .commonKeyArtwork {
                artwork = try? await item.load(.dataValue)
            } else if let frame = Self.frames.first(where: { $0.0 == item.commonKey })?.1 {
                texts[frame] = try? await item.load(.stringValue)
            }
        }
    }
}

private final class Encoder {
    private let lame: lame_t
    private let channels: Int

    init(rate: Double, channels: Int, quality: Quality, tags: ID3Tags) throws {
        guard let lame = lame_init() else { throw ConversionError.notWritable }
        self.lame = lame
        self.channels = channels
        lame_set_in_samplerate(lame, Int32(rate))
        lame_set_out_samplerate(lame, Int32(rate))
        lame_set_num_channels(lame, Int32(channels))
        lame_set_VBR(lame, vbr_default)
        lame_set_VBR_quality(lame, quality.pick(6, 3, 0))
        lame_set_write_id3tag_automatic(lame, 0)
        id3tag_init(lame)
        id3tag_add_v2(lame)
        for (frame, text) in tags.texts {
            // UTF-16 with its byte order mark is what the format expects for text beyond Latin.
            let units = [0xFEFF] + Array(text.utf16) + [0]
            id3tag_set_textinfo_utf16(lame, frame, units)
        }
        if let artwork = tags.artwork {
            _ = artwork.withUnsafeBytes { bytes in
                id3tag_set_albumart(lame, bytes.bindMemory(to: CChar.self).baseAddress, bytes.count)
            }
        }
        guard lame_init_params(lame) >= 0 else {
            lame_close(lame)
            throw ConversionError.notWritable
        }
    }

    deinit { lame_close(lame) }

    func header() -> Data {
        collect(capacity: lame_get_id3v2_tag(lame, nil, 0)) { lame_get_id3v2_tag(lame, $0, $1) }
    }

    func encode(_ buffer: AudioBuffer) throws -> Data {
        let samples = Int(buffer.mDataByteSize) / MemoryLayout<Float>.size
        guard samples > 0, let data = buffer.mData?.assumingMemoryBound(to: Float.self) else { return Data() }
        let frames = Int32(samples / channels)
        // The worst case given in LAME's documentation.
        var bytes = Data(count: Int(frames) * 5 / 4 + 7200)
        let count = bytes.withUnsafeMutableBytes { raw in
            let target = raw.bindMemory(to: UInt8.self)
            return channels == 2
                ? lame_encode_buffer_interleaved_ieee_float(lame, data, frames, target.baseAddress, Int32(target.count))
                : lame_encode_buffer_ieee_float(lame, data, data, frames, target.baseAddress, Int32(target.count))
        }
        guard count >= 0 else { throw ConversionError.notWritable }
        return bytes.prefix(Int(count))
    }

    func finish() -> Data {
        collect(capacity: 7200) { Int(lame_encode_flush(lame, $0, Int32($1))) }
    }

    func seekTable() -> Data {
        collect(capacity: lame_get_lametag_frame(lame, nil, 0)) { lame_get_lametag_frame(lame, $0, $1) }
    }

    private func collect(capacity: Int, _ write: (UnsafeMutablePointer<UInt8>?, Int) -> Int) -> Data {
        var bytes = Data(count: capacity)
        let count = bytes.withUnsafeMutableBytes { write($0.bindMemory(to: UInt8.self).baseAddress, $0.count) }
        return bytes.prefix(max(min(count, capacity), 0))
    }
}
