---
status: closed
last_updated: 2026-12-10
origin: fosline session's questions on a Linux service at TLS 1.3 (2026-12-08); David ruled choice A the same day
---

The package cannot resolve swift-crypto 5.x. The advisory GHSA-rch3-xxjq-365j, as fosline reports it, is fixed only in swift-crypto 5.1.2 and affects non-Apple platforms, so a consumer on Linux cannot take the fix while it depends on FOSUtilities.

## Goal

A consumer of FOSUtilities resolves swift-crypto 5.1.2 or later, with the `APNs` trait on or off, on every platform the package supports.

Done means: `Package.swift` requires swift-crypto from 5.1.2 and APNSwift from 8.0.0, every platform floor is OS 26, the scaffolder's floors and fixtures agree with the manifest, and CI is green on every leg.

## Input

**David's ruling (2026-12-08), choice A:** raise swift-crypto to `from: "5.1.2"`, APNSwift to 8, and the platform floor to OS 26.

**The floor ruling it rests on (2026-10-01, relayed by fosline, confirmed by choice A):** "We can set a floor of xxxOS 26 for all libraries" and "There is *zero* reason to maintain backwards compatibility, we are the only customers right now."

**What holds swift-crypto below 5:** `Package.swift:96`, `.upToNextMajor(from: "4.1.0")`, set in `d090868` (2025-11-06), and APNSwift 7.x, which declares swift-crypto `"3.0.0" ..< "5.0.0"`. APNSwift 8.0.0 declares `..< "6.0.0"`. Vapor 4.122.3 and swift-certificates 1.21.1 already allow 5.x.

**Why the floor moves with it:** APNSwift 8.0.0 requires macOS 15, iOS 18, tvOS 18 and watchOS 11. The package floor was macOS 14, iOS 17, macCatalyst 17, tvOS 17, watchOS 10, visionOS 1.

**Trial builds (2026-12-08, scratch clones of `0c6eda5`, macOS 27.2, Swift 6.4.2):**

- swift-crypto raised alone, `APNs` off: resolves to 5.2.0; package and tests build.
- swift-crypto raised alone, `APNs` on: resolution fails on APNSwift 7's cap.
- swift-crypto 5 and APNSwift 8 at the old floor: fails, "requires minimum platform version 15.0 for the macOS platform".
- swift-crypto 5.2.0, APNSwift 8 and the floor at macOS 15 / iOS 18, `APNs` on: package and tests build with no source change; the 46 crypto, push, pinning and mutual-TLS tests pass.

**What the library uses from swift-crypto:** `SHA256`, `HMAC<SHA256>`, `SymmetricKey` (`Sources/FOSFoundation/String/String+Crypto.swift`, `Sources/FOSNetworkSecurity/ServerCertPinning.swift`) and `P256.Signing.PrivateKey(pemRepresentation:)` (`Sources/FOSMVVMVapor/PushNotifications/APNSPushTransport.swift:34`).

**The manifest spelling:** `.v26` was introduced in PackageDescription 6.2 and the manifest's tools version was 6.1. David ruled the same day: "Bump the tools version". It moves to 6.2, the lowest that declares `.v26`. The README's source floor is Xcode 26.3 and CI builds at that floor (`floor_build`, `.github/workflows/ci.yml`), so a tools version above what Xcode 26.3 ships would break that leg.

**The scaffolder follows the manifest:** `Sources/FOSMVVMBootstrap/FOSPlatformFloor.swift:30` holds the floors a generated project is checked against, and `ReleaseConsistencyTests.floorsMatchThisPackagesPlatforms` holds the two together.

**Not verified:** the advisory itself (affected range, fixed version); a Linux build against swift-crypto 5.x.

## Suggested actions

1. Raise the two dependency ranges and the six platform floors in `Package.swift`; update `Package.resolved`.
2. Raise `FOSPlatformFloor.floors` to match, with its tests, the emitted-project fixtures and the UI testing probe's deployment targets.
3. Record the change under `Upgrading` in the CHANGELOG.
4. Build and test on macOS with the `APNs` trait on and off; let CI prove Linux.
5. Hand the branch to David for review.

## History

- 2026-12-08: Opened on David's ruling (choice A) after the trial builds above.
- 2026-12-08: Built on branch `chore/swift-crypto-5-platform-floor-26`. `Package.swift`: swift-crypto from 5.1.2, APNSwift from 8.0.0, six floors at `"26.0"`; `Package.resolved` moves swift-crypto 4.5.2 to 5.2.0. `FOSPlatformFloor.floors`, the bootstrap tests, the four fixtures and the probe's `project.yml` follow. `ReleaseConsistencyTests.floorsMatchThisPackagesPlatforms` now matches the string-literal spelling. CHANGELOG `Unreleased` carries the upgrade notes.
- 2026-12-08: Verified on macOS 27.2, Swift 6.4.2: the package and its tests build with `APNs` off and on; 113 bootstrap tests pass; the crypto, pinning, mutual-TLS and push tests pass (46 with the trait on). Not run locally: the full suite, the bootstrap `IntegrationTests`, any Linux build, any xcodebuild leg.
- 2026-12-08: New warning from the raised floor, left for David's ruling: `Bundle.appStoreReceiptURL` is deprecated from macOS 15.0 and `Sources/FOSFoundation/Extensions/Bundle.swift:31` and `:44` (`isSimulator`, `isTestFlightInstall`) read it. Apple's replacement, `AppTransaction`, is asynchronous, so replacing it changes two public synchronous properties.
- 2026-12-08: Not done, outside the ruling: removing the `#available` and `@available` checks the 26 floor makes redundant (141 lines mention one under `Sources`).
- 2026-12-08: On David's word, tools version 6.1 to 6.2 and the floors spelled `.v26`; `ReleaseConsistencyTests.floorsMatchThisPackagesPlatforms` is back to the constant spelling. `Package.resolved` no longer lists APNSwift, as on `main` (it is pinned only when the trait is on). Rebuilt with `APNs` off and on; 113 bootstrap tests and the push tests pass. Not verified: that Xcode 26.3's toolchain accepts tools version 6.2; the `floor_build` leg will show it.
- 2026-12-08: David ruled to drop Xcode 26.3 and keep the last Xcode 26. Tools version 6.3, the Swift that Xcode 26.6 ships (6.3.3 by the Swift 6.3.3 announcement; not measured on a runner). README floor is Xcode 26.6; `declaredSDKFloor` in `scripts/localizable-overload-sweep.swift` is 26.5, equal to the tree's stamp; the `floor_build` CI leg is removed, because every pinned leg already builds at Xcode 26.6; the deferral "The generated overloads have never been swept at the declared SDK floor" is removed from `docs/deferrals.md`, the floor having moved to where the tree was swept.
- 2026-12-08: The `appStoreReceiptURL` warning has its own work item: `planning/stream/chore-bundle-receipt-url-deprecation.md`.
- 2026-12-08: Opened as PR #180. The first full CI run (on `9617813`) failed two ways. The demo-app generation step in `.github/workflows/ci.yml` still asked for macOS 14.0 and iOS 17.0; it now asks for 26.0. `Format and lint` failed on SwiftFormat 0.64.8, which flags `throws` on test functions that never throw; 26 functions in 11 test files lost the keyword in a `style:` commit (`a22a1be`).
- 2026-12-10: CI run 48512334601 on `a22a1be` is green on all 26 legs. That run verifies what was open above: Linux tests and the release build pass on Swift 6.4.0 with swift-crypto 5.x, and the macOS package tests pass on Xcode 26.6 at tools version 6.3. Closed.
- 2026-12-10: The advisory is verified against the record apple/swift-crypto published on 2026-11-19. GHSA-rch3-xxjq-365j is critical: X25519 key agreement accepts low-order public keys and returns an all-zero shared secret. It affects 5.1.1 and every version below it, on non-Apple platforms only, and is fixed in 5.1.2. The library does not call X25519 key agreement.
