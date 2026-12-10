---
status: closed
last_updated: 2026-12-10
origin: fosline session's question on a Linux service (2026-12-08); David ruled choice a on 2026-12-10
---

`String.random(length:letters:)` is safe to use for secrets by its implementation, but its DocC does not say so. A consumer cannot rely on it, and a later edit could weaken it without breaking any stated promise.

## Goal

A consumer reading the DocC of `String.random(length:letters:)` knows that the result is fit to use as a secret, and how long a secret needs to be.

Done means: the DocC states the promise, the implementation names the generator the promise rests on, tests hold the parts of the promise a test can hold, and the API catalog and CHANGELOG say the same.

## Input

**David's ruling (2026-12-10), choice a:** add the promise to the DocC and a test. The other choices were a separate function for secrets, and no change.

**The function:** `Sources/FOSFoundation/String/String+Utilities.swift:46`. It called `randomElement()`, which draws from `SystemRandomNumberGenerator`.

**What the generator is:** the Swift standard library documents `SystemRandomNumberGenerator` as using a cryptographically secure algorithm whenever possible, and names its sources: `arc4random_buf` on Apple platforms, `getrandom(2)` on Linux, `BCryptGenRandom` on Windows. `randomElement(using:)` chooses with equal chance, with no modulo bias.

**What a test cannot hold:** no test can show that a generator is cryptographically secure. The tests hold length, the set of letters drawn from, that every letter is reachable, and that two results differ.

**Existing callers:** localization ids in `Sources/FOSMVVM/Localization/` and request ids in tests and templates, all `.random(length: 10)`. None changes.

## Suggested actions

1. Rewrite the DocC: example first, the promise, a note on length.
2. Name `SystemRandomNumberGenerator` in the implementation.
3. Add the tests.
4. Update the API catalog entry (and the plugin version with it) and the CHANGELOG.
5. Hand the branch to David for review.

## History

- 2026-12-10: Opened on David's ruling (choice a).
- 2026-12-10: Built on local branch `docs/string-random-secret-contract`, from `main` at `0c6eda5`. The DocC states the promise and the note on length; the implementation names `SystemRandomNumberGenerator`; four tests added to `StringUtilitiesTests`; the catalog entry, CHANGELOG `Unreleased` and plugin version (2.83.0) follow. Verified on macOS 27.2: SwiftFormat and SwiftLint clean on the two Swift files; the 22 `StringUtilitiesTests` pass. Not run: the full suite, any Linux build. Not pushed.
- 2026-12-10: David ruled that the DocC wording stands. Rebased onto `main` at `8e80c9c` after PR #180 merged; the CHANGELOG line now sits under that release's `Changed` heading.
- 2026-12-10: PR #181 merged. CI run 48592482973 passed on every leg; no leg failed, and the legs GitHub cancelled for want of a macOS runner passed when restarted. Closed.
