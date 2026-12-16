# Repository notes

## Layout
- `prisma/` app sources, `prisma/dnsproxy/Extension/` DNS proxy app extension,
  `tests/` XCTest unit tests, `project.yml` XcodeGen spec (the `.xcodeproj` is
  generated, never edit or commit it), `tools/linux-test/` Linux verification.

## Verification without Xcode
- `./tools/linux-test/run.sh` runs the core unit tests (needs Swift on Linux).
- `./tools/linux-test/run.sh typecheck` compiles every app and extension file
  against the stubs in `tools/linux-test/stubs/`.
- Stubs must mirror the real Apple API exactly (optionality, class vs instance
  methods, designated vs convenience initializers). A stub that is "easier"
  than the SDK hides Xcode-only errors; every past CI failure here came from
  such a mismatch.

## CI
- `.github/workflows/build-ipa.yml` builds, tests, archives and publishes the
  IPA as a release asset on every push to `main`.
- The extension Info.plist must keep a non-empty `CFBundleName`, otherwise the
  appex builds but cannot be installed.
