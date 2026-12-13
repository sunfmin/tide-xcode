# tide-xcode

A command-line tool for agents building SwiftUI apps from the first interactive screen through release and maintenance. This initial TIDE scaffold exposes help and diagnostics. [Design decisions](docs/adr/0001-lifecycle.md) describe the product under development.

## Use

Run `tide-xcode doctor` on a new host. Read `tide-xcode --help` for the current command list and `tide-xcode <command> --help` for inputs and results. [Agent skill](skills/tide-xcode/SKILL.md).

## Develop

Run `./gate.sh` on macOS. See `tide-cli help all` for the toolchain.

- [Vocabulary](GLOSSARY.md)
- [Scenes, native rendering and performance](docs/adr/0002-scenes.md)
- [Apple design guidance and review](docs/adr/0003-design.md)
- [Remote interaction and replay](docs/adr/0004-remote.md)
- [Approval and integration](docs/adr/0005-approval.md)
- [End-to-end acceptance](docs/adr/0006-reference-app.md)
- [The recorded independent review](docs/adr/0007-review-workflow.md)
