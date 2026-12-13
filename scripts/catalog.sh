#!/bin/sh
# Writes the design catalog (design/apple.jsonl), line for line, into a
# generated .mbt as one MoonBit string, so the binary answers `guidance`
# offline. Run by design's pre-build; the same input writes the same bytes.
set -eu
in=$1
out=$2
{
    printf '///|\n/// The catalog as written in apple.jsonl, one entry per line: generated\n/// by scripts/catalog.sh, never edited.\nlet source : String =\n'
    sed 's/^/  #|/' "$in"
} > "$out.tmp"
mv "$out.tmp" "$out"
