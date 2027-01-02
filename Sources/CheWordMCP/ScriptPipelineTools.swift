// ScriptPipelineTools.swift
// Spectra change che-word-mcp-script-pipeline-parity, tasks 3.1–3.4
// (`che-word-mcp-script-pipeline-tools`).
//
// Thin wrappers over the ooxml-swift transcoder entry points — the SAME code
// path `macdoc word reverse` rides (design Decision 1): ReverseExtractor /
// ScriptExporter / ScriptImporter / RawPartChannel / PartFidelity. The MCP
// layer reimplements ZERO transcode logic; behavior parity with the CLI is
// structural, and the parity tests in ScriptPipelineParityTests only guard it.
//
// The paragraphs-only reverse (#227) used to be a line-for-line port of the
// macdoc CLI's loop. Since ooxml-swift 3.12.0 it is
// `ReverseExtractor.paragraphsOnly` (PsychQuant/ooxml-swift#172), shared with
// the CLI, so this path is structural parity too.
//
// Registration (Tool entries + handleToolCall cases) lives in Server.swift,
// following the MarkdownExportTools satellite-file precedent.

import Foundation
import CheMCPKit
import OOXMLSwift

// MARK: - Result shapes (design Decision 2 response contracts)

struct ScriptExportSummary: Sendable {
    /// Part paths rebuilt through the typed DSL channel, sorted.
    let dslParts: [String]
    /// True when the reverse extraction reported zero form gaps.
    let formGapsEmpty: Bool
    /// Number of slot designations baked into the exported script.
    let slotCount: Int
}

struct ScriptCoverageRow: Sendable {
    let partPath: String
    /// "dsl" | "raw" (part-level granularity, matching the CLI report).
    let channel: String
    let bytes: Int
    /// DSL share of this part's bytes in [0, 1].
    let dslRatio: Double
    /// Why this part stayed on the raw channel: ReverseExtractor.rawReasons
    /// passed through verbatim (#227). nil when no reason was computed, which
    /// is the case for every DSL part.
    let rawReason: String?
}

/// Summary of a paragraphs-only export (#227). Deliberately a different
/// shape from ScriptExportSummary: this path proves nothing byte-equal and
/// measures no form gaps, so it has no dslParts / formGapsEmpty to report.
struct ParagraphsOnlyExportSummary: Sendable {
    /// Body-level blocks the paragraphs-only reverse skipped, one entry per
    /// occurrence in document order ("table", "contentControl", …), and
    /// content left out of a carried paragraph ("inlineContent:drawing").
    let omittedBodyBlocks: [String]
    /// Number of slot designations baked into the exported script.
    let slotCount: Int
}

/// Summary of an oplog-sourced export (#169 — parity with the CLI's
/// `--from-oplog`). A different shape again, for the same reason
/// `ParagraphsOnlyExportSummary` is: this script comes from the sidecar's
/// recorded edit HISTORY, not from `ReverseExtractor` analyzing the current
/// docx bytes, so it has no `dslParts` / `formGapsEmpty` (those are
/// part-level channel classifications the reverse extraction computes —
/// meaningless for a log nobody derived from the package's XML) — `opCount`
/// is this path's own evidence of what was exported.
struct ScriptExportFromOplogSummary: Sendable {
    /// Number of entries in the sidecar's operation log.
    let opCount: Int
    /// Number of slot designations baked into the exported script.
    let slotCount: Int
}

struct ScriptCoverageReport: Sendable {
    let parts: [ScriptCoverageRow]
    let aggregateRatio: Double
}


// MARK: - Errors


/// TranscodeError is not LocalizedError — without this mapping a script
/// parse failure surfaces as a useless generic message. Task 3.4 contract:
/// parse failures map to MCP errors with the transcoder's location-bearing
/// reason (#134 verify R1, finding B2).
func describeTranscodeError(_ error: TranscodeError) -> String {
    switch error {
    case .unsupportedSyntax(let line, let column, let reason):
        return "腳本解析失敗（line \(line), column \(column)）: \(reason)"
    case .malformedRawOp(let line, let reason):
        return "raw op 解析失敗（line \(line)）: \(reason)"
    case .slotDesignationFailure(let name, let reason):
        return "slot「\(name)」無法建立: \(reason)"
    case .rawSlotExecutionFailure(let name, let reason):
        return "raw slot「\(name)」執行失敗: \(reason)"
    }
}

/// paragraphs-only export refused because an oplog sidecar sits next to the
/// source (#227). `macdoc word reverse` exports the sidecar log whenever one
/// exists, ignoring --paragraphs-only; export_script does not read sidecars,
/// so for this input it cannot produce the script the CLI produces. Refusing
/// keeps the two faces from silently diverging.
struct ParagraphsOnlySidecarConflict: LocalizedError {
    let sidecarPath: String

    var errorDescription: String? {
        "來源檔旁有 oplog sidecar（\(sidecarPath)，或同目錄的 legacy <stem>.oplog.jsonl），未寫出任何檔案。"
            + "macdoc word reverse 在這種情況會改匯出 sidecar 的操作紀錄、忽略 --paragraphs-only；"
            + "export_script 不讀 sidecar，產不出同一份腳本，所以拒絕 paragraphs_only。"
            + "要段落腳本請先移開 sidecar；要 sidecar 的腳本請改用 macdoc word reverse。"
    }
}

/// `from_oplog: true` was given but no oplog sidecar sits next to the
/// source (#169). Strict, matching the CLI's `--from-oplog`: this is an
/// explicit opt-in, so a caller who asked for the sidecar-sourced script
/// never silently gets a reverse-extracted one instead — it is refused,
/// loudly, naming the exact path that was missing.
struct OplogSidecarMissing: LocalizedError {
    let sidecarPath: String

    var errorDescription: String? {
        "from_oplog: true，但來源檔旁沒有 oplog sidecar（找過 \(sidecarPath)，含 legacy <stem>.oplog.jsonl 命名）。"
            + "export_script 不會在缺少 sidecar 時悄悄改用一般的反向擷取——要嘛先產生 sidecar（透過會寫入操作紀錄的編輯流程），要嘛移除 from_oplog。"
    }
}

/// An oplog sidecar exists but cannot be parsed (#346). The library's error
/// is not a `LocalizedError` and counts only non-empty lines, so it reached
/// callers as a generic text with neither the file nor a usable line number.
struct OplogSidecarMalformed: LocalizedError {
    let sidecarPath: String
    /// 1-based line number as a text editor shows it. nil when no single
    /// line can be blamed.
    let line: Int?

    var errorDescription: String? {
        let place = line.map { "第 \($0) 行" } ?? "內容"
        return "oplog sidecar 損毀：\(sidecarPath) \(place)不是有效的操作紀錄，未寫出任何檔案。請修復或移開這個 sidecar。"
    }
}

/// `from_oplog: true` and `paragraphs_only: true` were both given (#169).
/// The two paths disagree about what a sidecar means: paragraphs-only
/// REFUSES when one exists (`ParagraphsOnlySidecarConflict` — it cannot
/// reproduce what the CLI would export instead), while from_oplog REQUIRES
/// one. Letting one silently win would replicate exactly the kind of
/// silent-precedence bug this repo keeps having to remove.
struct FromOplogParagraphsOnlyConflict: LocalizedError {
    var errorDescription: String? {
        "from_oplog 與 paragraphs_only 不能同時為 true：兩者對「旁邊有 sidecar 時該怎麼做」的立場互斥"
            + "（paragraphs_only 遇到 sidecar 會拒絕，from_oplog 則要求一定要有）。請只選一個。"
    }
}

/// A failing Stage-B verdict.
///
/// #180: this MUST be an error rather than a field on a successful response.
/// The old shape returned `verified: false` inside a normal result, so a
/// caller that branched only on call success read a failed rebuild as a pass.
///
/// #182: the differing parts now travel as the `broken_parts` array in a JSON
/// body — the same shape a passing verification uses — rather than folded
/// into prose. `ScriptVerificationFailure` conforms to `StructuredToolFailure`
/// (Server.swift), which `handleToolCall` renders verbatim with `isError: true`.
struct ScriptVerificationFailure: LocalizedError, StructuredToolFailure {
    let brokenParts: [String]

    var errorDescription: String? {
        let parts = brokenParts.map { "  - \($0)" }.joined(separator: "\n")
        return "byte-equal 驗證失敗，未寫出任何檔案。以下 part 與參考檔不符：\n\(parts)"
    }

    /// Same field names and encoding options (`sortedKeys`,
    /// `withoutEscapingSlashes`) as `scriptPipelineJSON` uses for a PASSING
    /// verification (`executeScriptTool`'s payload) — a caller parses both
    /// outcomes the same way, branching only on `isError` / `verified`.
    /// `try!` is safe here: the object is a fixed `[String: Any]` of only
    /// `Bool` and `[String]`, both always-encodable JSON types.
    var jsonPayload: String {
        let data = try! JSONSerialization.data(
            withJSONObject: ["verified": false, "broken_parts": brokenParts] as [String: Any],
            options: [.sortedKeys, .withoutEscapingSlashes])
        return String(decoding: data, as: UTF8.self)
    }
}

// MARK: - #322 output-path-is-source guard

/// True when the two paths name the same file on disk.
///
/// Compared after `..` and symlinks are resolved, and — when both paths
/// exist — by file identity (device + file number), which is what catches a
/// differently-cased spelling on a case-insensitive volume. Hard links to the
/// source compare equal too; refusing those is the conservative side.
func pathsNameSameFile(_ lhs: String, _ rhs: String) -> Bool {
    let left = URL(fileURLWithPath: lhs).standardizedFileURL.resolvingSymlinksInPath()
    let right = URL(fileURLWithPath: rhs).standardizedFileURL.resolvingSymlinksInPath()
    if left.path == right.path { return true }
    let fileManager = FileManager.default
    guard let leftAttributes = try? fileManager.attributesOfItem(atPath: left.path),
          let rightAttributes = try? fileManager.attributesOfItem(atPath: right.path),
          let leftFile = leftAttributes[.systemFileNumber] as? NSNumber,
          let rightFile = rightAttributes[.systemFileNumber] as? NSNumber,
          let leftDevice = leftAttributes[.systemNumber] as? NSNumber,
          let rightDevice = rightAttributes[.systemNumber] as? NSNumber else {
        return false
    }
    return leftFile == rightFile && leftDevice == rightDevice
}

/// #322 — an export that would write its output over the document it reads
/// from is refused before anything is written. `export_script` and
/// `export_markdown` take a `source_path` and are documented as read-only
/// access to it; with the output path equal to the source they used to
/// report success and leave the `.docx` replaced by script or Markdown text.
func refuseOutputOverSource(
    outputPath: String, outputParameter: String,
    sourcePath: String, sourceDescription: String = "source_path"
) throws {
    guard pathsNameSameFile(outputPath, sourcePath) else { return }
    throw WordError.invalidParameter(
        outputParameter,
        "解析後與 \(sourceDescription) 是同一個檔案（\(sourcePath)）；匯出會覆寫來源，已拒絕、未寫入任何內容。請改用其他輸出路徑")
}

/// The oplog sidecar paths `SidecarStore.loadLog(alongside:)` may read for a
/// document: the canonical `<name>.docx.oplog.jsonl`, then the legacy
/// `<name>.oplog.jsonl` it falls back to.
func oplogSidecarCandidatePaths(for docxURL: URL) -> [String] {
    [
        SidecarStore.oplogURL(for: docxURL).path,
        docxURL.deletingPathExtension().appendingPathExtension("oplog.jsonl").path,
    ]
}

/// `SidecarStore.loadLog`, with a parse failure reported as the sidecar's path
/// and line (#346). Failing to read the file at all (permissions) stays the
/// system error, which already names the file.
func loadOplogSidecar(for docxURL: URL) throws -> OperationLog? {
    do {
        return try SidecarStore.loadLog(alongside: docxURL)
    } catch {
        // Same pick as `loadLog`: the canonical name wins when it exists.
        let candidates = oplogSidecarCandidatePaths(for: docxURL)
        guard let path = candidates.first(where: { FileManager.default.fileExists(atPath: $0) }),
              let data = FileManager.default.contents(atPath: path) else { throw error }
        // Entries decode independently, so the first line that fails alone is
        // the line `loadLog` stopped at.
        let lines = data.split(separator: 0x0A, omittingEmptySubsequences: false)
        let badIndex = lines.firstIndex { line in
            (try? OperationLog.decodeJSONL(Data(line))) == nil
        }
        throw OplogSidecarMalformed(sidecarPath: path, line: badIndex.map { $0 + 1 })
    }
}

// MARK: - Handlers (pure functions; MCP plumbing stays in Server.swift)

/// docx → full-fidelity `.mdocx.swift` rebuild script. Strict mode: slot
/// designation failures throw (TranscodeError.slotDesignationFailure), and
/// the script file is NOT written on failure. The caller-supplied output
/// path is overwritten when it exists (explicit path = explicit intent) —
/// except when it is the source document itself, which is refused (#322).
func scriptPipelineExport(
    sourcePath: String,
    outputPath: String,
    slots: [SlotDesignation] = []
) throws -> ScriptExportSummary {
    let sourceURL = URL(fileURLWithPath: sourcePath)
    guard FileManager.default.fileExists(atPath: sourceURL.path) else {
        throw ScriptPipelineError.fileNotFound(sourcePath)
    }
    // #322: never write the script over the document it is exported from.
    try refuseOutputOverSource(
        outputPath: outputPath, outputParameter: "output_path", sourcePath: sourcePath)
    // Same sequence as MacDoc+Word.swift's full-fidelity default branch.
    let parts = try RawPartChannel.readAllParts(from: sourceURL)
    let result = try ReverseExtractor.reverse(parts: parts)
    // exportSwift(log:slots:) delegates to the canonical exporter on empty
    // slots — single call site keeps the CLI-identical code path.
    let source = try ScriptExporter.exportSwift(log: result.log, slots: slots)
    try source.write(to: URL(fileURLWithPath: outputPath),
                     atomically: true, encoding: .utf8)
    return ScriptExportSummary(
        dslParts: result.dslParts.sorted(),
        formGapsEmpty: result.formGaps.isEmpty,
        slotCount: slots.count)
}

/// Dual-track coverage of a docx — the same numbers as the CLI --coverage
/// report (part-level granularity via RawPartChannel.partLevelCoverage).
func scriptPipelineCoverage(sourcePath: String) throws -> ScriptCoverageReport {
    let sourceURL = URL(fileURLWithPath: sourcePath)
    guard FileManager.default.fileExists(atPath: sourceURL.path) else {
        throw ScriptPipelineError.fileNotFound(sourcePath)
    }
    let parts = try RawPartChannel.readAllParts(from: sourceURL)
    let result = try ReverseExtractor.reverse(parts: parts)
    let report = RawPartChannel.partLevelCoverage(parts: parts, dslParts: result.dslParts)
    return ScriptCoverageReport(
        parts: report.parts.sorted { $0.partPath < $1.partPath }.map { part in
            ScriptCoverageRow(
                partPath: part.partPath,
                channel: part.dslBytes > 0 ? "dsl" : "raw",
                bytes: part.dslBytes + part.rawBytes,
                dslRatio: part.coverageRatio,
                rawReason: result.rawReasons[part.partPath])
        },
        aggregateRatio: report.aggregateRatio)
}

/// docx → paragraphs-only `.mdocx.swift` script, the MCP face of
/// `macdoc word reverse --paragraphs-only` (#227). Paragraph text + styleId
/// only; everything else is omitted and the rebuild is not guaranteed to be
/// byte-equal to the source. Strict slots and write-nothing-on-failure as on
/// the default path.
func scriptPipelineExportParagraphsOnly(
    sourcePath: String,
    outputPath: String,
    slots: [SlotDesignation] = []
) throws -> ParagraphsOnlyExportSummary {
    let sourceURL = URL(fileURLWithPath: sourcePath)
    guard FileManager.default.fileExists(atPath: sourceURL.path) else {
        throw ScriptPipelineError.fileNotFound(sourcePath)
    }
    // #322: never write the script over the document it is exported from.
    try refuseOutputOverSource(
        outputPath: outputPath, outputParameter: "output_path", sourcePath: sourcePath)
    // Same lookup the CLI uses to decide it will export the sidecar instead.
    if try loadOplogSidecar(for: sourceURL) != nil {
        throw ParagraphsOnlySidecarConflict(
            sidecarPath: SidecarStore.oplogURL(for: sourceURL).path)
    }
    let reversed = try ReverseExtractor.paragraphsOnly(url: sourceURL, slots: slots)
    try reversed.script.write(to: URL(fileURLWithPath: outputPath),
                              atomically: true, encoding: .utf8)
    return ParagraphsOnlyExportSummary(
        omittedBodyBlocks: reversed.omittedBlocks.map { omittedBlockLabel($0.reason) },
        slotCount: slots.count)
}

/// docx → full-fidelity `.mdocx.swift`, sourced from an oplog SIDECAR's
/// recorded edit history (#169 — parity with `macdoc word reverse
/// --from-oplog`). Unlike `scriptPipelineExport`, this never calls
/// `ReverseExtractor.reverse` — the script comes straight from the log
/// `SidecarStore.loadLog` returns, the same call the CLI's oplog branch
/// makes. Strict, explicit opt-in: no sidecar → `OplogSidecarMissing`, never
/// a silent fallback to the reverse-extracted script (that fallback is what
/// the CLI's DEFAULT, no-flag path does; `from_oplog` does not replicate it,
/// per the issue's own framing — the CLI's silent default preference is a
/// separate, already-shipped behavior this tool does not need to copy to
/// close the parity gap #169 names).
func scriptPipelineExportFromOplog(
    sourcePath: String,
    outputPath: String,
    slots: [SlotDesignation] = []
) throws -> ScriptExportFromOplogSummary {
    let sourceURL = URL(fileURLWithPath: sourcePath)
    guard FileManager.default.fileExists(atPath: sourceURL.path) else {
        throw ScriptPipelineError.fileNotFound(sourcePath)
    }
    // #322: never write the script over the document it is exported from.
    try refuseOutputOverSource(
        outputPath: outputPath, outputParameter: "output_path", sourcePath: sourcePath)
    // The oplog sidecar is this mode's other input — same rule. `loadLog`
    // reads the canonical `<name>.docx.oplog.jsonl` and falls back to the
    // legacy `<name>.oplog.jsonl`, so both spellings are refused.
    for sidecarPath in oplogSidecarCandidatePaths(for: sourceURL) {
        try refuseOutputOverSource(
            outputPath: outputPath, outputParameter: "output_path",
            sourcePath: sidecarPath,
            sourceDescription: "source_path 的 oplog sidecar")
    }
    guard let log = try loadOplogSidecar(for: sourceURL) else {
        throw OplogSidecarMissing(sidecarPath: SidecarStore.oplogURL(for: sourceURL).path)
    }
    let source = try ScriptExporter.exportSwift(log: log, slots: slots)
    try source.write(to: URL(fileURLWithPath: outputPath),
                     atomically: true, encoding: .utf8)
    return ScriptExportFromOplogSummary(opCount: log.entries.count, slotCount: slots.count)
}

/// The `omitted_body_blocks` label the MCP response has carried since #227:
/// the `BodyChild` case name. Kept byte-for-byte so existing clients see no
/// change now that the reason comes from a closed enum. No `default`: a new
/// upstream case must be given a label here at compile time.
func omittedBlockLabel(_ reason: ReverseExtractor.OmittedBodyBlockReason) -> String {
    switch reason {
    case .table: return "table"
    case .contentControl: return "contentControl"
    case .bookmarkMarker: return "bookmarkMarker"
    case .rawBlockElement: return "rawBlockElement"
    case .inlineContent(let name): return "inlineContent:\(name)"
    }
}


// MARK: - MCP arg-parsing wrappers (dispatch cases live in Server.swift)

/// Deterministic JSON encoding for tool responses (sortedKeys → stable output).
private func scriptPipelineJSON(_ object: [String: Any]) throws -> String {
    let data = try JSONSerialization.data(
        withJSONObject: object, options: [.sortedKeys, .withoutEscapingSlashes])
    return String(decoding: data, as: UTF8.self)
}

extension WordMCPServer {

    func exportScriptTool(args: [String: Value]) async throws -> String {
        guard let sourcePath = args["source_path"]?.stringValue else {
            throw WordError.missingParameter("source_path")
        }
        guard let outputPath = args["output_path"]?.stringValue else {
            throw WordError.missingParameter("output_path")
        }
        var slots: [SlotDesignation] = []
        if let rawSlotsValue = args["slots"], rawSlotsValue != .null {
            // Strict typing (#134 verify R1, F1): a present-but-mistyped
            // `slots` must error, never silently degrade to "no slots".
            // Explicit JSON null counts as absent (verify R2 #11), not a
            // type error.
            guard let rawSlots = rawSlotsValue.arrayValue else {
                throw WordError.invalidParameter(
                    "slots", "必須是陣列（收到非陣列型別）")
            }
            for (index, raw) in rawSlots.enumerated() {
                guard let object = raw.objectValue,
                      let name = object["name"]?.stringValue,
                      let paraId = object["para_id"]?.stringValue else {
                    throw WordError.invalidParameter(
                        "slots", "slots[\(index)] 需要 {name, para_id} 物件")
                }
                let after: String?
                switch object["after"] {
                case nil, .null?: after = nil
                case .string(let label)?: after = label
                default: throw WordError.invalidParameter("slots", "slots[\(index)].after 必須是字串")
                }
                let isList = try optionalBool(object, "list") ?? false
                guard after == nil || !isList else {
                    throw WordError.invalidParameter("slots", "slots[\(index)] 的 after 與 list 不能並用")
                }
                slots.append(SlotDesignation(name: name, paraId: paraId, after: after, isList: isList))
            }
        }
        // #227: same strict typing as the other optional parameters —
        // present-but-mistyped errors, explicit null counts as absent.
        var paragraphsOnly = false
        if let rawFlag = args["paragraphs_only"], rawFlag != .null {
            guard let flag = rawFlag.boolValue else {
                throw WordError.invalidParameter(
                    "paragraphs_only", "必須是布林值（收到非布林型別）")
            }
            paragraphsOnly = flag
        }
        // #169: same strict typing as the other optional parameters —
        // present-but-mistyped errors, explicit null counts as absent.
        // Unlike `paragraphs_only` above (a pre-#232 hand-rolled reader kept
        // as-is per that issue's documented exception list), `from_oplog`
        // is new code with no reason not to use the shared #232 helper.
        let fromOplog = try optionalBool(args, "from_oplog") ?? false
        guard !(fromOplog && paragraphsOnly) else {
            throw FromOplogParagraphsOnlyConflict()
        }

        if fromOplog {
            let summary = try Self.mappingTranscodeErrors {
                try scriptPipelineExportFromOplog(
                    sourcePath: sourcePath, outputPath: outputPath, slots: slots)
            }
            // A separate response shape on purpose, matching the
            // paragraphs_only precedent above: no dsl_parts / form_gaps_empty
            // (those are ReverseExtractor's part-level channel classification
            // — this script never went through that path), op_count is this
            // path's own evidence of what was exported.
            return try scriptPipelineJSON([
                "from_oplog": true,
                "op_count": summary.opCount,
                "slot_count": summary.slotCount,
                "output_path": outputPath,
            ])
        }

        if paragraphsOnly {
            let summary = try Self.mappingTranscodeErrors {
                try scriptPipelineExportParagraphsOnly(
                    sourcePath: sourcePath, outputPath: outputPath, slots: slots)
            }
            // A separate response shape on purpose: no dsl_parts (nothing is
            // byte-equal-proven) and no form_gaps_empty (not measured), plus
            // an explicit byte_equal:false so no caller can read this as the
            // full-fidelity result.
            return try scriptPipelineJSON([
                "paragraphs_only": true,
                "byte_equal": false,
                "omitted_body_blocks": summary.omittedBodyBlocks,
                "slot_count": summary.slotCount,
                "output_path": outputPath,
            ])
        }

        let summary = try Self.mappingTranscodeErrors {
            try scriptPipelineExport(
                sourcePath: sourcePath, outputPath: outputPath, slots: slots)
        }
        return try scriptPipelineJSON([
            "dsl_parts": summary.dslParts,
            "form_gaps_empty": summary.formGapsEmpty,
            "slot_count": summary.slotCount,
            "output_path": outputPath,
        ])
    }

    /// Strict mode: surface the transcoder's location/name-bearing reason
    /// (B2). Attribution split per verify R2 #1: only a designation failure
    /// is a `slots` problem — any other TranscodeError came from processing
    /// the SOURCE document. Shared by both export_script paths (#227).
    private static func mappingTranscodeErrors<T>(_ body: () throws -> T) throws -> T {
        do {
            return try body()
        } catch let error as TranscodeError {
            if case .slotDesignationFailure = error {
                throw WordError.invalidParameter("slots", describeTranscodeError(error))
            }
            throw WordError.invalidParameter("source_path", describeTranscodeError(error))
        }
    }

    func getScriptCoverageTool(args: [String: Value]) async throws -> String {
        guard let sourcePath = args["source_path"]?.stringValue else {
            throw WordError.missingParameter("source_path")
        }
        let report = try scriptPipelineCoverage(sourcePath: sourcePath)
        return try scriptPipelineJSON([
            "parts": report.parts.map { row in
                var entry: [String: Any] = [
                    "part_path": row.partPath,
                    "channel": row.channel,
                    "bytes": row.bytes,
                    "dsl_ratio": row.dslRatio,
                ]
                // #227: absent, never null, when no reason was computed —
                // DSL rows keep exactly their pre-#227 shape.
                if let reason = row.rawReason {
                    entry["raw_reason"] = reason
                }
                return entry
            },
            "aggregate_ratio": report.aggregateRatio,
        ])
    }

    /// `slot_values` for the library: a string, or a list of strings for a
    /// list slot. Names and kinds are checked there, against the script.
    private static func scriptSlotValues(_ args: [String: Value]) throws -> [String: SlotValue] {
        guard let raw = args["slot_values"], raw != .null else { return [:] }
        guard let object = raw.objectValue else {
            throw WordError.invalidParameter("slot_values", "必須是物件（收到非物件型別）")
        }
        return try object.mapValues { value in
            if let text = value.stringValue { return .text(text) }
            if let items = value.arrayValue {
                let texts = items.compactMap(\.stringValue)
                if texts.count == items.count { return .list(texts) }
            }
            throw WordError.invalidParameter("slot_values", "每個值必須是字串或字串陣列")
        }
    }

    func executeScriptTool(args: [String: Value]) async throws -> String {
        let profile = try resolveDocumentProfile(args: args, context: .existingDocument)
        guard let scriptPath = args["script_path"]?.stringValue else {
            throw WordError.missingParameter("script_path")
        }
        guard let outputPath = args["output_path"]?.stringValue else {
            throw WordError.missingParameter("output_path")
        }
        // Strict typing (#134 verify R1, F1): present-but-mistyped
        // verification parameter must error, never silently skip verification.
        var verifyAgainst: String?
        if let rawVerify = args["verify_byte_equal_against"], rawVerify != .null {
            guard let path = rawVerify.stringValue else {
                throw WordError.invalidParameter(
                    "verify_byte_equal_against", "必須是字串路徑（收到非字串型別）")
            }
            verifyAgainst = path
        }
        // #181: the overwrite gate itself lives in the shared entry point, so
        // this only parses the argument and hands it over. Adding a
        // file-existence check here would rebuild the very defect being
        // fixed — a guard on one wrapper that the other face does not share.
        var overwrite = false
        if let rawOverwrite = args["overwrite"], rawOverwrite != .null {
            guard let flag = rawOverwrite.boolValue else {
                throw WordError.invalidParameter(
                    "overwrite", "必須是布林值（收到非布林型別）")
            }
            overwrite = flag
        }
        let slotValues = try Self.scriptSlotValues(args)
        let result: ScriptExecuteResult
        do {
            result = try scriptPipelineExecute(
                scriptPath: scriptPath, outputPath: outputPath,
                verifyAgainst: verifyAgainst, overwrite: overwrite,
                formattingProfile: profile, slotValues: slotValues)
        } catch let error as TranscodeError {
            // B2: parse failures surface the transcoder's location-bearing
            // reason (task 3.4 contract). A value the caller gave can be the
            // cause too, and the reason names the slot.
            throw WordError.invalidParameter(
                slotValues.isEmpty ? "script_path" : "script_path / slot_values", describeTranscodeError(error))
        }
        // #180: a failing verdict is a FAILED call, not a successful one
        // carrying bad news. Nothing was published, so there is no result to
        // report either way.
        if result.verified == false {
            throw ScriptVerificationFailure(brokenParts: result.brokenParts)
        }
        var payload: [String: Any] = [:]
        if let written = result.written {
            // Absent, never null: assigning the Optional straight into the
            // payload emits `"written":null`, a shape no caller was told to
            // expect. Absence already means "did not happen" here, matching
            // the verdict fields below.
            payload["written"] = written
        }
        if let verified = result.verified {
            // F2: verdict fields ride the response ONLY when verification
            // actually ran — an unconditional broken_parts: [] reads as a
            // false green light to clients that only check that field.
            payload["verified"] = verified
            payload["broken_parts"] = result.brokenParts
        }
        return try scriptPipelineJSON(payload)
    }
}
