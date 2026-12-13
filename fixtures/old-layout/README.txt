MacApp: a macOS project `tide-xcode new` wrote at tide-xcode 0.1.5, skeleton 3,
before the hosts moved into tide-xcode (docs/adr/0019-host-in-tide-xcode.md).
Its package, ledger and app sources are as written. Of the hosts it carried
(Sources/TideHost, TideConformance, tide-host, tide-ios-host) one file each is
kept, as written and ledgered: nothing builds them for its scenes library, and
one is enough for `upgrade` to retire and `--rollback` to restore. cmd/main's
tests run the current binary on a copy of it.
