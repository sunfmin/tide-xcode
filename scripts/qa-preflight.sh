#!/bin/sh
# The QA trial's pre-flight (docs/qa/trial.md): finds a trial app's own
# compile errors in seconds, before a build waits in factorium's queue. It
# takes the project's targets, as `tide-xcode new` lays them out, through the
# compiler's diagnostics for each of the manifest's SDKs, so `#if os(iOS)`
# code is read too. It generates no code, links nothing and runs one
# compiler at a time: light enough to run outside the queue, and it needs no
# build before it. `tide-xcode check` is still what builds and tests.
# First it asks `tide-xcode check --no-build` (TIDE_XCODE, default the one
# on PATH) for what `check` refuses before any build, a key the sources use
# that the string catalog has no entry for among it, in check's own words.
#
# A tide-xcode that has no `check --no-build` (it answers `usage`) is said
# so, `preflight: sources skipped: …`, and counts as no failure.
#
# PREFLIGHT_MODULE_CACHE names a module cache several projects share; without
# it each project has its own.
#
# It prints those refusals and the compiler's errors, one line for the
# sources' and one per platform, `preflight: <sources|iOS|macOS> <pass|fail>
# in <n>s`, and exits 1 when one failed.
set -eu
[ $# -eq 1 ] && [ -f "$1/tide-xcode.json" ] || {
    echo "usage: qa-preflight.sh <project dir, holding tide-xcode.json>" >&2
    exit 2
}
cd "$1"
mkdir -p .build/tide/preflight
out_check=$PWD/.build/tide/preflight/check.json
name=$(jq -r .name tide-xcode.json)
platforms=$(jq -r '.platforms | map(if . == "macOS" then . else "iOS" end) | unique[]' tide-xcode.json)
language=$(sed -n 's/.*swiftLanguageModes: \[\.v\([0-9]*\)\].*/\1/p' Package.swift)
# The minimum version project.yml gives a platform.
minimum() { sed -n "s/^ *$1: \"\([0-9.]*\)\"$/\1/p" project.yml; }

# Diagnoses module $1, the sources of directory $2, with the flags after
# them, and leaves its module for those that import it. In one package with
# the rest, as SwiftPM builds them: TideScene has `package` declarations.
module() {
    module=$1 sources=$2
    shift 2
    find "$sources" -name '*.swift' -exec xcrun --sdk "$sdk" swiftc \
        -emit-sil -o /dev/null -wmo -parse-as-library -suppress-warnings \
        -swift-version "$language" -target "$target" -enable-testing \
        -D DEBUG -module-cache-path "${PREFLIGHT_MODULE_CACHE:-$out/cache}" -I "$out" \
        -module-name "$module" -package-name "$name" -emit-module-path "$out/$module.swiftmodule" \
        "$@" {} +
}

targets() {
    module TideScene Sources/TideScene &&
        module "${name}App" "Sources/${name}App" "$out/Bundle.swift" || return 1
    for scenes in Sources/*Scenes; do
        module "$(basename "$scenes")" "$scenes" || return 1
    done
    module "$name" App -D EDITION_MAIN || return 1
    # The host tests build for the Mac wherever the project has it.
    case "$platform $platforms" in iOS*macOS*) return ;; esac
    developer=$(xcrun --sdk "$sdk" --show-sdk-platform-path)/Developer
    module "${name}AppTests" "Tests/${name}AppTests" \
        -F "$developer/Library/Frameworks" -I "$developer/usr/lib"
}

code=0
tide=${TIDE_XCODE:-tide-xcode}
start=$(date +%s)
if "$tide" check . --no-build >"$out_check"; then
    echo "preflight: sources pass in $(($(date +%s) - start))s"
elif jq -e 'any(.faults[]?; .code == "usage")' "$out_check" >/dev/null 2>&1; then
    # A cut made before `check --no-build` (the trial runs a cut, this script
    # is proving's): its compiler steps below still run.
    version=$("$tide" --version 2>/dev/null | sed -n 's/^tide-xcode //p')
    echo "preflight: sources skipped: tide-xcode ${version:-$tide} has no check --no-build"
else
    code=1
    jq -r '.error, (.faults[]? | "  \(.message)")' "$out_check"
    echo "preflight: sources fail in $(($(date +%s) - start))s"
fi
for platform in $platforms; do
    case $platform in
    iOS) sdk=iphoneos target=arm64-apple-ios$(minimum iOS) ;;
    macOS) sdk=macosx target=arm64-apple-macosx$(minimum macOS) ;;
    esac
    out=$PWD/.build/tide/preflight/$platform
    mkdir -p "$out"
    # SwiftPM writes `Bundle.module` for a target with resources.
    echo 'import Foundation
extension Bundle { static var module: Bundle { .main } }' >"$out/Bundle.swift"
    start=$(date +%s) result=pass
    targets 2>&1 || result=fail code=1
    echo "preflight: $platform $result in $(($(date +%s) - start))s"
done
exit "$code"
