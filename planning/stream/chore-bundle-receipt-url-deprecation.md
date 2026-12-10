---
status: open
last_updated: 2026-12-08
origin: David, 2026-12-08, on the deprecation warning the OS 26 platform floor exposed ("new work item, yes")
---

`Bundle.isSimulator` and `Bundle.isTestFlightInstall` read `Bundle.appStoreReceiptURL`, which Apple deprecated from macOS 15 and iOS 18. With every platform floor at OS 26 the compiler now warns on both.

## Goal

FOSFoundation tells a simulator run and a TestFlight install apart without a deprecated API, and the package builds without this warning.

Done means: neither property reads `appStoreReceiptURL`, `Deployment`'s TestFlight detection still resolves to staging, and the build shows no deprecation warning from `Bundle.swift`.

## Input

**The code:** `Sources/FOSFoundation/Extensions/Bundle.swift:31` (`isSimulator`: the receipt path contains "CoreSimulator") and `:44` (`isTestFlightInstall`: the receipt path contains "sandboxReceipt"). Both are public and synchronous.

**The warning:** "'appStoreReceiptURL' was deprecated in macOS 15.0: Use AppTransaction.shared and Transaction.all from StoreKit.framework instead".

**Who depends on it:** `Sources/FOSMVVM/Versioning/Deployment.swift:153` reads `Bundle.main.isTestFlightInstall` to pick the staging deployment at start-up, synchronously. The API catalog lists both properties (`.claude/skills/shared/api-catalog/FOSFoundation.md:183`).

**The difficulty:** Apple's replacement, StoreKit's `AppTransaction.shared`, is asynchronous and can throw, so a like-for-like replacement changes two public synchronous properties and the start-up path in `Deployment`.

**Not yet looked into:** whether `isSimulator` needs a receipt at all (a compile-time `targetEnvironment(simulator)` check may answer it), and what `AppTransaction` reports for a TestFlight install on each platform.

## Suggested actions

1. Establish what each property must answer and on which platforms, from the catalog entry and `Deployment`'s DocC.
2. Find a non-deprecated source for each answer; measure it on a simulator and on a TestFlight install.
3. Bring the API consequence (synchronous or asynchronous, and what `Deployment` does at start-up) to David before changing a public signature.

## History

- 2026-12-08: Opened at David's word. Not scheduled.
