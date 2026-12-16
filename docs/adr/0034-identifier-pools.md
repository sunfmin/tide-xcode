# 0034 · People's hosts and workers' hosts take identifiers of separate pools

Accepted 2026-12-15. A Mac runs one instance of an iOS app, so each iOS host running at once takes an identifier of its own, and all drew on one list of eight. On that day seven served the owner's live views and a worker's tests could not get two. The reverse, a worker's gate refusing the owner's live view, was as possible. It amends [ADR 0022](0022-ios-host-lifecycle.md) and [ADR 0032](0032-live.md).

Felix asked for separate pools. Raising the eight and sharing one pool was not chosen, because either side can starve the other however large the pool is.

## Two pools

What a person looks at takes `dev.tidexcode.live.<n>`: the endpoints of `tide-xcode live`, and `webdriver --pool live`. Everything else takes `dev.tidexcode.host` and `dev.tidexcode.host.<n>`: evidence, captures, tests, and `webdriver` unless told. Neither ever takes the other's. Claims work in each as ADR 0022 has them, and a refusal names the pool and who holds each of its identifiers.

A registration names its endpoint's pool in a field of ours, `pool`, which other readers ignore. `live` does not reuse an iOS endpoint of the `host` pool: it leaves it running and starts its own beside it, so Moonlight shows both.

## Minted, not listed

The team's development profile on the Studio is a wildcard, `HL27PWAKDF.*`, so it signs any identifier with no registration. An identifier is its pool's name and a number.

Memory alone bounds a pool, at 16 hosts at once (`Pool.most`). An idle host's app was measured at 20 to 40 MB and at its peak at up to 322 MB, so both pools full at their peaks take about 10 GB.

## Limits

A Mac whose only profiles name one identifier each runs only the hosts they name; the refusal names a wildcard profile as a fix.

A tide-xcode older than this one knows only the first eight of the `host` pool.

The kept simulators and a device run one app at a time, always the first of the `host` pool.
