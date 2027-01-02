#!/usr/bin/env python3
"""docs-check-mutations.py — take the documentation checks apart, one rule at a time, and see
that a test notices (PsychQuant/che-word-mcp#339).

`Issue306ToolCountDocsTests` and `Issue308DirectModeListTests` check documents that are right most
of the time, so a rule that stopped working would go unnoticed. Each entry of MUTATIONS takes
one rule out of a copy of the sources; the two test classes must then fail. An entry that leaves
them passing is a rule without a test ("survived").

The list covers the rules #339 added or found without a test, and a few older ones. It is not a
list of every rule: when a check is added or changed, add its entry here.

Usage:
    python3 scripts/tests/docs-check-mutations.py [--list] [name ...]

Without names, every mutation runs. The working tree is never changed: the sources are copied
to `.build/docs-check-mutations`, where they are also built. The first run builds the whole
package; later ones build only what changed. Do not start two runs at once: they share the copy.

Exits 0 when every mutation makes a test fail, 1 when one survives, 2 when a mutation cannot be
tried: its text is not in the file exactly once, it does not compile, the test process ends
without naming a failed test, or the tests fail already without a mutation.
"""
import argparse
import os
import re
import shutil
import subprocess
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
WORK = os.path.join(ROOT, ".build", "docs-check-mutations")
TREE = os.path.join(WORK, "tree")
FILTER = "Issue306ToolCountDocsTests|Issue308DirectModeListTests"

COUNTS = "Tests/CheWordMCPTests/Issue306ToolCountDocsTests.swift"
DIRECT = "Tests/CheWordMCPTests/Issue308DirectModeListTests.swift"
READING = "Tests/CheWordMCPTests/MarkdownReading.swift"

# (name, file, text to take out, text to put in its place)
MUTATIONS = [
    # Rules the requirement states and no Example shows (#339, item 18).
    ("fence-indent", DIRECT, "} else if indent <= 3, let first = body.first,", "} else if let first = body.first,"),
    ("fence-close-indent", DIRECT, "if indent <= 3, run >= open.length,", "if run >= open.length,"),
    ("fence-close-text", DIRECT,
     'body.dropFirst(run).allSatisfy({ $0 == " " || $0 == "\\t" })', "true"),
    ("fence-close-length", DIRECT, "run >= open.length,", "run >= 1,"),
    ("fence-other-backtick", DIRECT, 'if run >= 3, first == "~" || !body.dropFirst(run).contains("`") {', "if run >= 3 {"),
    ("label-full-width-digit", COUNTS, '"[(（][0-9０-９]"', '"[(（][0-9]"'),
    ("label-full-width-bracket", COUNTS, '"[(（][0-9０-９]"', '"[(][0-9０-９]"'),
    ("label-no-colon-full-width", COUNTS,
     'where characters[open] == "(" || characters[open] == "（" {', 'where characters[open] == "(" {'),
    ("separator-colons", COUNTS, '"^:?-+:?\\\\z"', '"^-+\\\\z"'),
    ("total-chinese-form", COUNTS, '"（共 ([0-9]+) 個）"', '"[（(]共? ?([0-9]+) ?個"'),
    ("heading-under-table", COUNTS, '"^#{1,6}[ \\t]"', '"^#{1,3}[ \\t]"'),
    ("version-needs-a-dot", COUNTS, '"^[vV]?[0-9０-９]+\\\\.[0-9０-９]"', '"^[vV]?[0-9０-９]+"'),
    ("version-nested-quotes", COUNTS, 'while body.hasPrefix(">")', 'if body.hasPrefix(">")'),
    # Items 8, 15, 16 and 17.
    ("near-line-above-table", DIRECT, "aboveTable ?? phraseLines", "phraseLines"),
    ("near-line-letter-case", DIRECT, 'line.lowercased().contains("direct mode")', 'line.contains("Direct Mode")'),
    ("direct-mode-mark", DIRECT, 'if row.dropFirst().contains(where: { $0.contains("Direct Mode") }) {', "if !row.isEmpty {"),
    ("label-under-table", COUNTS, "continue  // refused: not read as a label either", ""),
    ("stale-total-as-written", COUNTS,
     "statedTotalsAsWritten(in: text).filter { $0.number != count }.map(\\.text)",
     "statedTotals(in: text).filter { $0 != count }.map(String.init)"),
    ("version-full-width", COUNTS, '"^[vV]?[0-9０-９]+\\\\.[0-9０-９]"', '"^[vV]?[0-9]+\\\\.[0-9]"'),
    # The second reading, by a Markdown parser.
    ("parser-underlined-heading", READING, "blocks[$0] is Heading && !isWritten(starts[$0])", "false && $0 < 0"),
    ("parser-hidden-heading", READING, "isWritten($0) && !read.contains($0)", "isWritten($0) && false"),
    ("parser-details", READING, "indices.contains(index), closedAtFirst.contains(true) {", "indices.contains(index), false {"),
    ("parser-details-closed", READING, "_ = closedAtFirst.popLast()", ""),
    ("parser-details-open", READING, 'closedAtFirst.append(names.range(of: "(?i)\\\\sopen(?=[\\\\s=/>])", options: .regularExpression) == nil)',
     "closedAtFirst.append(names.isEmpty == false)"),
    ("parser-details-open-in-a-value", READING, "names.range(of:", "tag.range(of:"),
    ("parser-details-comment", READING, "(?i)<!--[", "(?i)<!--never["),
    ("parser-details-content", READING, "blocks[$0] is Heading || blocks[$0] is Table", "blocks[$0] is Heading"),
    ("parser-no-position", READING, "next = Self.firstLine(of: block) ?? next", "next = Self.firstLine(of: block) ?? -1"),
    ("parser-heading-in-a-list", READING, "blocks.flatMap { Self.all(Heading.self, in: $0) }", "blocks.filter { $0 is Heading }"),
    ("parser-carriage-return", READING, 'lines.filter { $0.contains("\\r") }', "lines.filter { _ in false }"),
    ("parser-html-block", READING, "content.flatMap({ Self.all(HTMLBlock.self, in: blocks[$0]) })", "[HTMLBlock]()"),
    ("parser-tools", READING, 'problems += Self.differences(read: read, byRules: section.allTools, place: "a table of the tool section")', ""),
    ("parser-labels", READING, "problems += labelProblems(in: range)", ""),
    ("parser-labels-prose", READING, "if hasRows == true { problems += ofCategory }", "problems += ofCategory"),
    ("parser-labels-with-a-colon", READING, '(end.hasSuffix(":") || end.hasSuffix("：")) && ', ""),
    ("parser-changelog-link", READING, "if linked.isEmpty {", "if false {"),
    ("parser-picture", READING, 'if markup is Image { return "" }', ""),
    ("parser-version-row", READING,
     "if text.range(of: Issue306ToolCountDocsTests.versionPattern, options: .regularExpression) != nil {", "if false {"),
    ("parser-table-under-count-line", READING, "guard position + 1 < blocks.count, let table = blocks[position + 1] as? Table else {",
     "guard let table = blocks[position...].first(where: { $0 is Table }) as? Table else {"),
    ("parser-count-line-bold", READING, "last is Strong && ", ""),
    ("parser-label-definitions", READING, '([line, ""] + definitions)', '([line, ""])'),
    ("parser-direct-mode-tools", READING, 'problems += Self.differences(read: read, byRules: tools, place: "the Direct Mode table")', ""),
]


def refresh_tree():
    """Make TREE equal to the sources, touching only the files that differ (so that the build
    stays incremental)."""
    listed = subprocess.run(
        ["git", "-C", ROOT, "ls-files", "-z", "--cached", "--others", "--exclude-standard"],
        check=True, capture_output=True).stdout.decode().split("\0")
    wanted = {path for path in listed if path and os.path.isfile(os.path.join(ROOT, path))}
    for directory, _, names in os.walk(TREE):
        for name in names:
            path = os.path.relpath(os.path.join(directory, name), TREE)
            if path not in wanted:
                os.remove(os.path.join(TREE, path))
    for path in wanted:
        source, target = os.path.join(ROOT, path), os.path.join(TREE, path)
        with open(source, "rb") as f:
            content = f.read()
        if os.path.exists(target):
            with open(target, "rb") as f:
                if f.read() == content:
                    continue
        os.makedirs(os.path.dirname(target), exist_ok=True)
        shutil.copy(source, target)


def swift(*arguments):
    result = subprocess.run(
        ["swift", *arguments[:1], "--package-path", TREE, "--scratch-path", os.path.join(WORK, "build"), *arguments[1:]],
        stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    return result.returncode, result.stdout.decode("utf-8", "replace")


def run_tests():
    """(what happened, detail): 'build', 'pass' or 'fail' with the names of the failing tests."""
    status, output = swift("build", "--build-tests")
    if status != 0:
        return "build", output
    status, output = swift("test", "--skip-build", "--filter", FILTER)
    # `-[Module.Class test]` on macOS, `Class.test` on Linux.
    failed = sorted(set(re.findall(r"error: (?:-\[\w+\.)?\w+[ .](test\w+)", output)))
    if status == 0:
        return "pass", output
    return ("fail", failed) if failed else ("build", output)


def write(path, text):
    with open(os.path.join(TREE, path), "w", encoding="utf-8", newline="") as f:
        f.write(text)


def main():
    parser = argparse.ArgumentParser(description="Take the documentation checks apart, one rule at a time.")
    parser.add_argument("--list", action="store_true", help="print the names of the mutations and stop")
    parser.add_argument("names", nargs="*", metavar="name", help="run only these mutations")
    options = parser.parse_args()
    names = [mutation[0] for mutation in MUTATIONS]
    if options.list:
        print("\n".join(names))
        return 0
    unknown = [name for name in options.names if name not in names]
    if unknown:
        print(f"no such mutation: {', '.join(unknown)}", file=sys.stderr)
        return 2
    chosen = [m for m in MUTATIONS if not options.names or m[0] in options.names]

    refresh_tree()
    outcome, detail = run_tests()
    if outcome == "pass" and not re.search(r"Executed [1-9][0-9]* tests", detail):
        outcome = "build"  # the filter matched nothing: every mutation would survive
    if outcome != "pass":
        print("the tests do not pass without a mutation:", file=sys.stderr)
        print("\n".join(detail) if outcome == "fail" else detail[-4000:], file=sys.stderr)
        return 2

    survived, unusable = [], []
    for name, path, old, new in chosen:
        with open(os.path.join(TREE, path), encoding="utf-8", newline="") as f:
            original = f.read()
        if original.count(old) != 1:
            print(f"UNUSABLE  {name}: its text stands {original.count(old)} times in {path}", flush=True)
            unusable.append(name)
            continue
        try:
            write(path, original.replace(old, new))
            outcome, detail = run_tests()
        finally:
            write(path, original)
        if outcome == "fail":
            print(f"caught    {name}: {', '.join(detail)}", flush=True)
        elif outcome == "pass":
            print(f"SURVIVED  {name}", flush=True)
            survived.append(name)
        else:
            errors = [line for line in detail.splitlines() if "error:" in line][:3]
            print(f"UNUSABLE  {name}: " + " / ".join(errors or ["the test run ended without naming a failed test"]), flush=True)
            unusable.append(name)
    print(f"{len(chosen)} mutations: {len(chosen) - len(survived) - len(unusable)} caught, "
          f"{len(survived)} survived, {len(unusable)} unusable")
    return 2 if unusable else 1 if survived else 0


if __name__ == "__main__":
    sys.exit(main())
