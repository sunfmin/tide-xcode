#!/bin/sh
# The suite's test names, one per line, for truefit.toml's `[promises]
# tests`: the MoonBit tests (scripts/test-names.sh), then each XCTest of
# the Swift runtime and the app template as XCTest names it, `<Case>/<testMethod>`, read from the
# sources git knows. Nothing is built or run: the gate's `slimfit check`
# runs them.
set -eu
cd "$(dirname "$0")/.."
sh scripts/test-names.sh
git ls-files --cached --others --exclude-standard -- 'runtime/*Tests/*.swift' 'templates/app/Tests/*/*.swift' |
    xargs awk '
        /^(final )?class [A-Za-z0-9_]+: XCTestCase/ { match($0, /class [A-Za-z0-9_]+/); name = substr($0, RSTART + 6, RLENGTH - 6) }
        /^extension [A-Za-z0-9_]+ \{/ { match($0, /extension [A-Za-z0-9_]+/); name = substr($0, RSTART + 10, RLENGTH - 10) }
        /^    func test[A-Za-z0-9_]*\(\)/ { match($0, /test[A-Za-z0-9_]*/); print name "/" substr($0, RSTART, RLENGTH) }
    '
