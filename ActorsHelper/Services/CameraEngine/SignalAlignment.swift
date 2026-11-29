import Foundation

/// Finds how far a processed recording lags behind its source by matching
/// their loudness envelopes: coarse 10 ms steps over ±1 s, then 1 ms steps.
enum SignalAlignment {
    static func delay(of delayed: [Float], behind reference: [Float], sampleRate: Double) -> Int {
        let window = min(reference.count, Int(sampleRate * 60))
        guard window > 0 else { return 0 }
        let coarseBin = Int(sampleRate / 100)
        let coarse = bestLag(reference, delayed, bin: coarseBin, window: window, lags: 0...100)
        let fineBin = Int(sampleRate / 1000)
        let start = max(0, coarse * 10 - 10)
        let fine = bestLag(reference, delayed, bin: fineBin, window: window, lags: start...(coarse * 10 + 10))
        return fine * fineBin
    }

    /// The lag, in bins, where the envelopes line up best.
    private static func bestLag(_ a: [Float], _ b: [Float], bin: Int, window: Int, lags: ClosedRange<Int>) -> Int {
        let ea = envelope(a, bin: bin, count: window / bin)
        let eb = envelope(b, bin: bin, count: window / bin + lags.upperBound)
        var best = (lag: lags.lowerBound, score: -Float.infinity)
        for lag in lags {
            var score: Float = 0
            for i in ea.indices where i + lag < eb.count { score += ea[i] * eb[i + lag] }
            if score > best.score { best = (lag, score) }
        }
        return best.lag
    }

    private static func envelope(_ x: [Float], bin: Int, count: Int) -> [Float] {
        (0..<count).map { i in
            let range = (i * bin)..<min((i + 1) * bin, x.count)
            return range.isEmpty ? 0 : range.reduce(0) { $0 + abs(x[$1]) }
        }
    }
}
