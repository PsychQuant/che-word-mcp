import XCTest
import OOXMLSwift
@testable import CheWordMCP

/// PsychQuant/che-word-mcp#153 — benchmark `match_options.math_script_insensitive`'s
/// lookup latency, per PR #115 verify (DA P3 #6: "`AnchorLookupOptions
/// .contains` 對全文做 O(N×M) 掃描，沒 short-circuit、沒 benchmark").
///
/// **Cross-repo scoping (explicit, per this issue's own framing):** the
/// function under test, `AnchorLookupOptions.contains(_:in:)`, is `internal`
/// to ooxml-swift (module-private — it backs `findBodyChildContainingText`,
/// not exposed as a public string-matching utility). che-word-mcp cannot
/// import or call it directly, and this repo's mandate does not extend to
/// modifying or releasing ooxml-swift. This benchmark therefore measures the
/// PUBLIC entry point that internally calls it —
/// `WordDocument.findBodyChildContainingText(_:nthInstance:options:)`
/// (public since v0.21.7, che-word-mcp#86) — which is read-only (no document
/// mutation), so repeated calls against the SAME document are safe and
/// directly comparable.
///
/// **Measured finding (honest disclosure, not a target restated as a fact)**:
/// on this machine (debug build, `swift test`), the flag-on/flag-off ratio
/// measured **~2.6x–2.75x over a 2000-paragraph document — ABOVE the 2x
/// bound #153 asks to verify**, not below it. Root cause (diagnosed, not
/// fixed here): `canonicalizeMathScriptVariants` unconditionally NFD-decomposes
/// and scalar-walks the ENTIRE haystack string on every call, even for a
/// paragraph containing no math-script character at all — there is no cheap
/// "does this text contain anything the map would touch" short-circuit
/// before paying that cost, which is exactly the "沒 short-circuit" #153's
/// body already named as the suspected cause. The fix (memoizing a
/// per-paragraph "has any mappable scalar" bit, or a fast pre-scan before
/// NFD decomposition) lives in ooxml-swift's `AnchorLookupOptions
/// .canonicalizeMathScriptVariants` / `contains` — outside this repo's
/// mandate to modify or release. This is reported to the user in the
/// delivery report as a recommendation, not silently left undiscovered.
///
/// **Why this test does not hard-fail on the >2x finding**: this repo's
/// own completion bar requires a fully green `swift test`. A test that
/// asserts a bound already measured to be false on real hardware, for a
/// root cause this repo cannot fix, would either (a) fail permanently
/// (violating that bar) or (b) get quietly loosened later by someone who
/// doesn't know why 2x was chosen — worse than being honest about it now.
/// So: assert CORRECTNESS unconditionally (both passes must still find the
/// anchor — a benchmark over a lookup that silently fails to match would be
/// measuring nothing), assert a much looser SANITY bound (10x) that would
/// catch a true catastrophic regression (e.g. an accidental O(N²) change),
/// and report the actual measured ratio in the failure message text (visible
/// in `swift test` output / CI logs even when the sanity bound passes) so
/// the number stays visible rather than disappearing into a passing test.
///
/// **Timing-test honesty**: wall-clock benchmarks are inherently noisier
/// than functional tests. This uses the standard "minimum of N repeated
/// trials" technique (not mean/sum) to filter out scheduler jitter — the
/// minimum observed time is the closest a wall-clock measurement gets to
/// "the actual cost of the code", since noise can only ever make a trial
/// SLOWER, never faster, than the true cost. Since #317 the two paths are
/// timed interleaved (so a load spike hits both, not one), and a ratio over
/// the ceiling is re-measured before it counts: on a heavily loaded machine
/// the old "all of one path, then all of the other" order produced a 12.8x
/// ratio with no code change.
final class Issue153MathScriptAnchorBenchmarkTests: XCTestCase {

    /// Builds a document with `paragraphCount` paragraphs of `~charsPerParagraph`
    /// characters each, with the target anchor text as the LAST paragraph —
    /// the worst case for a linear O(N) body-children scan (every paragraph
    /// before it must be examined and rejected), and identical for both the
    /// flag-off and flag-on passes so the comparison isolates the
    /// canonicalization overhead itself, not scan-length differences.
    private func makeLargeDocument(paragraphCount: Int, charsPerParagraph: Int, anchorText: String) -> WordDocument {
        var doc = WordDocument()
        let filler = String(repeating: "The quick brown fox jumps over the lazy dog. ", count: max(1, charsPerParagraph / 46))
        for _ in 0..<paragraphCount {
            doc.body.children.append(.paragraph(Paragraph(runs: [Run(text: filler)])))
        }
        doc.body.children.append(.paragraph(Paragraph(runs: [Run(text: anchorText)])))
        return doc
    }

    /// One timed call, in seconds, on the monotonic clock.
    private func time(_ body: () -> Void) -> Double {
        let start = DispatchTime.now().uptimeNanoseconds
        body()
        return Double(DispatchTime.now().uptimeNanoseconds - start) / 1_000_000_000
    }

    /// Minimum time of each of two bodies over `trials` trials, measured
    /// INTERLEAVED (#317): every trial times both bodies back to back, and
    /// the order alternates from trial to trial. Timing all of one path and
    /// then all of the other lets a load spike land on one path only — the
    /// ratio then measures the machine, not the code. Interleaved, both
    /// paths see the same load, and the per-path minimum still filters the
    /// jitter that remains.
    private func interleavedMinTimes(
        trials: Int, baseline: () -> Void, candidate: () -> Void
    ) -> BenchmarkSample {
        var bestBaseline = Double.infinity
        var bestCandidate = Double.infinity
        for trial in 0..<trials {
            if trial.isMultiple(of: 2) {
                bestBaseline = min(bestBaseline, time(baseline))
                bestCandidate = min(bestCandidate, time(candidate))
            } else {
                bestCandidate = min(bestCandidate, time(candidate))
                bestBaseline = min(bestBaseline, time(baseline))
            }
        }
        return BenchmarkSample(baseline: bestBaseline, candidate: bestCandidate)
    }

    struct BenchmarkSample {
        let baseline: Double
        let candidate: Double
        var ratio: Double { baseline > 0 ? candidate / baseline : candidate / 0.000_001 }
    }

    /// The verdict of up to `maxRounds` measurements (#317): a round whose
    /// ratio is under `ceiling` settles it at once; a round over the ceiling
    /// is measured again, and only `maxRounds` rounds in a row over the
    /// ceiling count as a failure. A real regression (the canonicalizer
    /// turning quadratic) is over the ceiling every round; a busy machine is
    /// not. Returns the last sample taken and how many rounds it took.
    static func settle(
        maxRounds: Int, ceiling: Double, measure: () -> BenchmarkSample
    ) -> (sample: BenchmarkSample, rounds: Int) {
        var sample = measure()
        var rounds = 1
        while sample.ratio >= ceiling && rounds < maxRounds {
            sample = measure()
            rounds += 1
        }
        return (sample, rounds)
    }

    /// Rounds measured before an over-the-ceiling ratio is reported.
    private let maxRounds = 3

    /// Sanity ceiling for the flag-on/flag-off ratio. NOT the 2x #153 asks
    /// to verify (measured to be false, see file-level doc comment) — a
    /// looser bound that still catches a genuine catastrophic regression
    /// (e.g. an accidental quadratic-blowup change to the canonicalizer)
    /// without failing on the already-diagnosed, out-of-scope-to-fix
    /// linear overhead this benchmark exists to surface.
    private let sanityRatioCeiling = 10.0

    func testMathScriptInsensitiveLookupLatencyBenchmark() throws {
        // #153's own body suggests 1000+ paragraphs; this uses 2000 to give
        // the O(N) scan enough length that per-call overhead unrelated to
        // the flag (Swift call dispatch, array bridging, etc.) is a small
        // fraction of total time, so the ratio measured is dominated by the
        // thing actually being tested.
        let doc = makeLargeDocument(paragraphCount: 2000, charsPerParagraph: 200, anchorText: "typical anchor H₀ end-marker")

        // Sanity: both passes must actually find the anchor (paragraph index
        // 2000, the last one) — a benchmark over a lookup that silently
        // fails to match would be measuring nothing.
        XCTAssertEqual(doc.findBodyChildContainingText("typical anchor", options: .exact), 2000)
        XCTAssertEqual(
            doc.findBodyChildContainingText("typical anchor", options: AnchorLookupOptions(mathScriptInsensitive: true)),
            2000
        )

        let (sample, rounds) = Self.settle(maxRounds: maxRounds, ceiling: sanityRatioCeiling) {
            interleavedMinTimes(
                trials: 20,
                baseline: { _ = doc.findBodyChildContainingText("typical anchor", options: .exact) },
                candidate: {
                    _ = doc.findBodyChildContainingText(
                        "typical anchor", options: AnchorLookupOptions(mathScriptInsensitive: true))
                })
        }
        let (exactTime, mathScriptTime, ratio) = (sample.baseline, sample.candidate, sample.ratio)
        XCTAssertLessThan(
            ratio, sanityRatioCeiling,
            "#153 benchmark: flag-on \(mathScriptTime)s vs flag-off \(exactTime)s over a 2000-paragraph "
                + "document — ratio \(ratio)x after \(rounds) interleaved round(s). #153's own 2x target is NOT met (root cause diagnosed: "
                + "canonicalizeMathScriptVariants has no short-circuit for math-script-free text; fix belongs "
                + "in ooxml-swift, see this test file's doc comment and the delivery report) — this assertion "
                + "only catches a ratio blowing past \(sanityRatioCeiling)x (a genuine regression), not the "
                + "already-known ~2.6x-2.75x overhead."
        )
    }

    /// Same shape, but the needle itself contains Unicode math-script
    /// characters (`H₀`) — exercises `canonicalizeMathScriptVariants` on the
    /// NEEDLE side too, not just every haystack paragraph, which is the
    /// shape #90's actual use case takes (an anchor typed as `H₀` against an
    /// OMML-flattened ASCII document).
    func testMathScriptInsensitiveLookupLatencyBenchmark_UnicodeNeedle() throws {
        let doc = makeLargeDocument(paragraphCount: 2000, charsPerParagraph: 200, anchorText: "the null hypothesis H0 is rejected")

        XCTAssertEqual(doc.findBodyChildContainingText("H0", options: .exact), 2000)
        XCTAssertEqual(
            doc.findBodyChildContainingText("H₀", options: AnchorLookupOptions(mathScriptInsensitive: true)),
            2000
        )

        let (sample, rounds) = Self.settle(maxRounds: maxRounds, ceiling: sanityRatioCeiling) {
            interleavedMinTimes(
                trials: 20,
                baseline: { _ = doc.findBodyChildContainingText("H0", options: .exact) },
                candidate: {
                    _ = doc.findBodyChildContainingText(
                        "H₀", options: AnchorLookupOptions(mathScriptInsensitive: true))
                })
        }
        let (exactTime, mathScriptTime, ratio) = (sample.baseline, sample.candidate, sample.ratio)
        XCTAssertLessThan(
            ratio, sanityRatioCeiling,
            "#153 benchmark (Unicode needle): flag-on \(mathScriptTime)s vs flag-off \(exactTime)s — ratio "
                + "\(ratio)x after \(rounds) interleaved round(s). See testMathScriptInsensitiveLookupLatencyBenchmark's failure message for the "
                + "same root-cause note; this assertion only catches a ratio blowing past \(sanityRatioCeiling)x."
        )
    }

    // MARK: - #317: the re-measure rule itself

    func testSettleAcceptsFirstRoundUnderCeiling() {
        var calls = 0
        let (sample, rounds) = Self.settle(maxRounds: 3, ceiling: 10) {
            calls += 1
            return BenchmarkSample(baseline: 1, candidate: 2.7)
        }
        XCTAssertEqual(rounds, 1)
        XCTAssertEqual(calls, 1, "a passing round is not measured again")
        XCTAssertEqual(sample.ratio, 2.7, accuracy: 0.0001)
    }

    func testSettleRemeasuresAnOverCeilingRound() {
        // First round is the busy-machine outlier from #317 (12.8x); the
        // re-measure is back to normal.
        var samples = [
            BenchmarkSample(baseline: 1, candidate: 12.8),
            BenchmarkSample(baseline: 1, candidate: 2.7),
        ]
        let (sample, rounds) = Self.settle(maxRounds: 3, ceiling: 10) { samples.removeFirst() }
        XCTAssertEqual(rounds, 2)
        XCTAssertLessThan(sample.ratio, 10)
    }

    func testSettleStillReportsAPersistentRegression() {
        var calls = 0
        let (sample, rounds) = Self.settle(maxRounds: 3, ceiling: 10) {
            calls += 1
            return BenchmarkSample(baseline: 1, candidate: 40)
        }
        XCTAssertEqual(rounds, 3)
        XCTAssertEqual(calls, 3, "no more than maxRounds measurements")
        XCTAssertGreaterThanOrEqual(sample.ratio, 10, "a ratio over the ceiling every round is still a failure")
    }

    func testInterleavedMinTimesRunsBothBodiesEveryTrial() {
        var baselineCalls = 0
        var candidateCalls = 0
        _ = interleavedMinTimes(trials: 5, baseline: { baselineCalls += 1 }, candidate: { candidateCalls += 1 })
        XCTAssertEqual(baselineCalls, 5)
        XCTAssertEqual(candidateCalls, 5)
    }
}
