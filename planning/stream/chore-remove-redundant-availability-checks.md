---
status: closed
last_updated: 2026-12-11
origin: left outside David's ruling when the platform floor moved to OS 26 (PR #180, released 0.23.0); David ruled to open this item on 2026-12-10
---

The platform floor is OS 26 on every Apple platform, so an availability check for a version at or below 26.0 can never be false. The tree still carries such checks, and the script that generates most of them still holds the old floors.

## Goal

No availability annotation or runtime check in the package names a version at or below the platform floor, and the overload generator reads floors that agree with `Package.swift`.

Done means: the generator's floors are 26 on every platform, the generated overloads are regenerated and carry no annotation the floor makes redundant, the two hand-written runtime checks are reduced to the branch that can run, and CI is green, the overload staleness gate included.

## Input

**What is in the tree (measured 2026-12-10 on `main` at `835cbfc`, under `Sources`, `Tests` and `Tools`):** 561 lines carry an availability attribute or check. Most are not redundant and stay: 418 say a platform is `unavailable`, and 35 mark a deprecation.

**The generator's floors are stale.** `scripts/localizable-overload-sweep.swift:741` holds iOS 17, macOS 14, macCatalyst 17, tvOS 17, watchOS 10 and visionOS 1. Its own comment calls this "the deployment floor from `Package.swift`" and "the single source of the floors". PR #180 raised `Package.swift` and did not raise this table. Nothing fails because of it: the annotations it keeps are true, only redundant, and the staleness gate compares SDK versions, not floors.

**Generated annotations the floor makes redundant:** 85 lines under `Sources/FOSMVVM/SwiftUI Support/Generated/` name a version, and none names 27 or later. Examples: `@available(iOS 18.0, macOS 15.0, tvOS 18.0, watchOS 11.0, visionOS 2.0, *)` (35 lines), `@available(iOS 18.0, *)` (13), `@available(iOS 26.0, macOS 26.0, tvOS 26.0, watchOS 26.0, visionOS 26.0, *)` (2). The generator already drops an `introduced` at or below its floor, so raising the table and regenerating removes them. These files are generated; the change is made in the script, never in the output.

**Hand-written runtime checks that can no longer be false:**

- `Sources/FOSMVVM/Localization/YamlLocalizationStore.swift:254`, `#available(macOS 15, iOS 16, tvOS 16, watchOS 9, visionOS 1, macCatalyst 16, *)`, with an `else` branch that cannot run.
- `Tools/UITestingProbe/App/ProbeApp.swift:879`, `#available(iOS 26.0, macOS 26.0, visionOS 26.0, *)`, in `GlassCapsule`, with a pre-26 fallback that cannot run.

**Hand-written annotations that are partly redundant:** `Sources/FOSMVVM/SwiftUI Support/TabContent+Testing.swift:34` and `Tools/UITestingProbe/App/ProbeApp.swift:572` and `:1120` name iOS 27.0 beside versions at or below the floor. The iOS 27.0 part stays; the rest can go.

**Checks that stay:** every check for iOS 27 or 27.1 in `Tools/UITestingProbe/App/ProbeApp.swift` and the DocC example in `TabContent+Testing.swift:99`.

**Not measured:** whether regenerating changes anything beyond the annotations; how the generator spells an annotation when every `introduced` is dropped; whether DocC or the API catalog quotes any of the removed annotations.

## Suggested actions

1. Raise the generator's floor table to 26 on every platform. Consider a test that holds it to `Package.swift`, as `ReleaseConsistencyTests.floorsMatchThisPackagesPlatforms` holds the scaffolder's floors.
2. Regenerate the overloads and read the diff: only availability annotations should change.
3. Reduce the two hand-written runtime checks to the branch that can run, and trim the partly redundant annotations.
4. Build on every platform and run the suites; let CI prove the staleness gate and the probe.
5. Hand the branch to David for review.

## History

- 2026-12-10: Opened on David's ruling.
- 2026-12-10: On David's word, built on local branch `chore/redundant-availability-checks-work`. The generator's floor table is 26 on every platform, and `ReleaseConsistencyTests.overloadGeneratorFloorsMatchThisPackagesPlatforms` holds it to the scaffolder's floors. `YamlLocalizationStore.translate` and the probe's `GlassCapsule` keep only the branch that can run. `TabContent.uiTestingIdentifier`'s extension, `ProbeTabs` and the probe's root check name iOS 27.0 alone. Verified on macOS 27.2: SwiftFormat and SwiftLint clean, the package builds, `ReleaseConsistencyTests` and the 36 localization store and string tests pass. Not built: the probe app.
- 2026-12-10: Measured what the floor change does to the generated tree, in two scratch copies at this Mac's SDK 27.2, one with the old table and one with the new. Sixteen generated files differ, and only by availability lines: 85 annotations removed, and two `@available(iOS 27.0, macOS 15.0, *)` shortened to `@available(iOS 27.0, *)`. `SweepCoverage.md` and every other line are the same.
- 2026-12-10: Blocked: the generated overloads are NOT regenerated. The tree is stamped at SDK 26.5 and must be swept at 26.5; this Mac has Xcode 27.2 only (all five SDKs at 27.2). Until the tree is regenerated at 26.5 this branch fails the staleness gate in CI, which regenerates at Xcode 26.6 and compares byte for byte. It must not be pushed as it stands.
- 2026-12-10: David has no Xcode 26 and ruled to regenerate on GitHub's runner. A temporary workflow on the pushed work branch ran the generator on `macos-26` with Xcode 26.6 (run 48634519255; all five SDKs reported 26.5) and uploaded the result as a patch. The patch touches 16 generated files and removes 85 lines, each a version annotation naming only versions at or below 26.0; it adds none. That equals the measurement made here at SDK 27.2. Applied as produced; the temporary workflow is deleted. No version annotation remains under `Generated/`. Verified here after applying: SwiftFormat and SwiftLint clean, the package builds on macOS 27.2. Not verified until CI: the staleness gate's byte comparison, the device-platform builds, the probe app.
- 2026-12-11: PR #185 merged. CI run 48654493936 passed on every leg, the staleness gate, the device-platform builds and the probe app among them; no leg failed, and the three legs GitHub cancelled for want of a macOS runner passed when restarted. The pushed work branch that carried the temporary workflow is deleted. Closed.
