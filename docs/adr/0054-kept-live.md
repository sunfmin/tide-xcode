# 0054 · tide-xcode keeps a live project up

Accepted 2026-12-16. Each project in Moonlight's 现场 hung on a shell someone had left running: a reboot lost them all, and after an upgrade sixteen endpoints ran on at the old version until a person replaced them. It amends [ADR 0032](0032-live.md).

Felix decided that a project once live stays so until it is taken off, and that tide-xcode keeps it, because only it knows builds and signing. Moonlight starting the hosts, and a person running `live` after each boot, were not chosen.

## The list and the service

`tide-xcode live <dir>` puts its project on a list, and `--off` takes it off. A launchd agent in the user's desktop session, where the iOS host's app opens, runs `tide-xcode service run`, which keeps every listed project's endpoints up. With the agent installed `live` hands the project to it; with none `live` serves as ADR 0032 has it, and says so.

An endpoint that ends is started again after a wait that doubles while it keeps failing, and costs only its own platforms. A project whose directory is gone is not tried until it is back.

The list is a file a project, each written whole. Each state directory has a list, a registry, a service and an agent label of its own: a test's never meets the user's.

The service owns its project's endpoints in the `live` pool ([ADR 0034](0034-identifier-pools.md)): it stops any other there, and never one of the `host` pool.

## An upgrade

Felix chose to swap at once though a session is open: 「不管开不开，直接换」.

When the installed program says another version, the service replaces itself by `exec`, in the same process. Its endpoints end when their parent does, not when their stdin closes, so they serve on. The new service starts its own beside them, and stops an old one only once its successor is registered: an endpoint builds without an identifier or a host ([ADR 0033](0033-host-on-use.md)), so both can stand. One whose successor does not start serves on at its old version, and the list says why.

Ending the service for launchd to start it anew was not chosen: every app would be away while its endpoint built.

## Signing

The iOS credentials are read as before, only by the shell that becomes the endpoint. The agent's PATH is made from the program's own directory, Homebrew's and the system's, never copied from the installing shell.

## Limits

For a moment in an upgrade Moonlight lists both endpoints of a host. An endpoint's log is written anew at each start, and grows with its requests until then.
