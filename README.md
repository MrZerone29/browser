# Prisma

A fast, privacy-first iOS browser built on WKWebView, plus a DNS proxy
extension that routes the whole device through DNS over HTTPS (Cloudflare
1.1.1.1 by default) with ad and tracker blocking.

- iOS 15 and later, iPhone and iPad
- No browsing history is stored: history lives only inside a tab and is
  discarded when the tab closes. Cookies and other web data are kept, so
  logins survive.
- Content blocking through a compiled WebKit content rule list plus a host
  blocklist.
- Userscript support (Tampermonkey-style metadata, `@match` / `@exclude`,
  `GM.*` value storage) with JavaScript injection at document start and end.
- DNS proxy extension (`com.prisma.browser.dnsproxy`) with DoH upstreams,
  a reverse-lookup cache, and per-query stats.

## Downloads

Every push to `main` runs the **Build IPA** workflow, which builds the app and
publishes the IPA on the [Releases](../../releases) page as `build-<run number>`.
Set the signing secrets listed below if you want a signed IPA; otherwise the
release contains an unsigned IPA that you re-sign before installing.

## Layout

```
prisma/
  AppDelegate.swift        app and scene entry points
  Info.plist               app bundle info, ATS, scene manifest
  Prisma.entitlements      network extension entitlement (dns-proxy)
  browser/                 BrowserEngine, AddressBar, Blocklist
  blocklist/               host blocklist + loader
  dns/                     DNS codec and DoH resolver
  dnsproxy/                NEDNSProxyProvider implementation + Extension/
  settings/                AppConfig and its persistence
  tabs/                    tab model, per-tab history, snapshot store
  ui/                      browser screen, web view host, tab switcher,
                           settings screen, start page
  userscripts/             parser, models, GM value store, bundled scripts
  Resources/               asset catalog (AppIcon, launch color)
tests/                     XCTest suites for the platform-independent core
tools/linux-test/          Linux verification harness (see below)
project.yml                XcodeGen spec
.github/workflows/         IPA build workflow
```

## Building

The Xcode project is generated, not checked in:

```sh
brew install xcodegen
xcodegen generate
open Prisma.xcodeproj
```

Requirements: Xcode 15 or later, XcodeGen. The app group
`group.com.prisma.browser` and the `Network Extensions` capability
(DNS Proxy) must be enabled for both targets in your Apple developer account.

## CI: building an IPA

`.github/workflows/build-ipa.yml` runs on every push:

1. generates the project with XcodeGen,
2. builds for the simulator and runs the unit tests,
3. archives for a device and exports an IPA,
4. uploads it as the `Prisma-ipa` artifact.

Without signing secrets the workflow produces an **unsigned** IPA, which is
useful for inspection but has to be re-signed (for example with Sideloadly or
AltStore) before it can be installed. To get a signed IPA, add these
repository secrets:

| Secret | Purpose |
| --- | --- |
| `BUILD_CERTIFICATE_BASE64` | Apple distribution certificate (`.p12`), base64 encoded |
| `P12_PASSWORD` | Password of the `.p12` |
| `PROVISIONING_PROFILE_BASE64` | Provisioning profile, base64 encoded |
| `KEYCHAIN_PASSWORD` | Any temporary password for the CI keychain |
| `APPLE_TEAM_ID` | Your 10-character team identifier |

The export method defaults to `ad-hoc`; set a repository variable
`EXPORT_METHOD` (`app-store`, `development`, `enterprise`, ...) to change it.

## Verifying without Xcode

`tools/linux-test/run.sh` checks the sources with a Linux Swift toolchain:

```sh
./tools/linux-test/run.sh            # unit tests for the shared core
./tools/linux-test/run.sh typecheck  # type-checks every file against stubs
```

The type-check mode compiles the UIKit/WebKit/NetworkExtension code against
minimal stubs in `tools/linux-test/stubs/`, which stand in for the Apple
frameworks and are never shipped. This catches API mistakes across files but
does not replace building in Xcode.

## Dependencies

- Shared code: Foundation only.
- App and UI: UIKit, WebKit.
- Extension: NetworkExtension.
- Tests: XCTest.
