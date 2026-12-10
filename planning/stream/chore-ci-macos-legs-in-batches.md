---
status: open
last_updated: 2026-12-10
origin: David, 2026-12-10, on the PR #181 CI run ("Weird, why so many canceled tests in the CI run?"); he ruled to open this item the same day
---

CI runs on pull requests end as failed although nothing failed. GitHub cancels macOS legs that wait too long in its queue for a runner, and a run with a cancelled leg is not green.

## Goal

A CI run on a pull request ends green when every leg passes, without a leg being cancelled for want of a runner, on the GitHub plan the repository has.

Done means: three pull-request runs in a row, each with the full matrix, finish with no leg cancelled by GitHub.

## Input

**What GitHub reports on each cancelled leg:** "The job was not acquired by Runner of type hosted even after multiple attempts" and "Due to capacity constraints, jobs targeting macOS arm64 runners may experience longer queue times." A cancelled leg has no runner and no steps.

**How many legs wait at once:** `.github/workflows/ci.yml` starts every job that needs `changes` at the same moment. About 19 of them target macOS runners: `run_xcodebuild_tests` (a matrix), `macos_package_tests`, the SDK 27 preview matrix, `overload_sweep_staleness`, `bootstrap_fast_suite`, `bootstrap_skeletons`, `bootstrap_generated_app_tests` (a matrix) and `probe_ui_tests` (a matrix). `lint` targets macOS too.

**Measured on run 48592482973 (PR #181, 2026-12-10):** queued at 16:25 UTC. GitHub ran three or four macOS legs at a time, and one or none for some stretches (none from 16:59 to 17:03). Six legs were cancelled between 46 and 62 minutes after queueing.

**Earlier runs with the same result:** run 48141120134 (PR #180), three legs cancelled; run 48584430698 (PR #180), the `lint` leg cancelled on a run that skipped the whole matrix.

**Which legs are cancelled is chance:** three on PR #180, a different six on PR #181.

**GitHub's documented limits (read 2026-12-10, https://docs.github.com/en/actions/reference/limits):** the Free plan runs 20 jobs at once, of which at most 5 on macOS. The page gives no limit on how long a job may wait for a GitHub-hosted runner; the only queue limit it states is 24 hours, for self-hosted runners. It says: "During periods of high demand, jobs that run on macOS runners may take longer to start."

**The plan's limit of 5 was not what held the legs back.** On run 48592482973, with up to 19 macOS legs waiting, GitHub ran between none and three at a time for most of the run; five ran at once for only a few minutes near 17:16 UTC. A new leg started about every four to five minutes. No other run on the organization was active. So the shortage is GitHub's own macOS capacity for the `macos-26` and `xcode-27` runners.

**The queue window, measured:** the six cancelled legs were cancelled 46, 48, 49, 57, 62 and 62 minutes after they were queued. That fits a window of about 45 minutes with retries; it is not documented.

**A leg held by `needs` is not queued.** In the same run every matrix leg shows a start time of 16:25:22 to 16:25:40, the moment `changes` finished, not 16:25:11 when the run was created; `record_green`, which needs every leg, was never queued while they ran. So a leg behind `needs` has no queue clock running.

**What follows for batching:** at one start every four to five minutes, a leg waits under 45 minutes only if fewer than about eight legs are waiting ahead of it. Batches no larger than that would keep each leg inside the window at the capacity seen on this run. Batching does not make a run shorter or longer: the legs already start one at a time.

**Not known:** whether capacity is this short at other hours, or was short only on these two days; whether an older runner image would have more capacity; whether `strategy.max-parallel` holds matrix legs out of the queue the way `needs` does.

**History of the matrix:** the legs were fanned out for speed in 0.15.2. Batching gives some of that back.

## Suggested actions

1. Find GitHub's documented queue window and the plan's macOS concurrency, and record both here.
2. Test the assumption: hold some macOS legs behind others and see whether the held legs are still cancelled.
3. If it holds, group the macOS legs so that no more wait for a runner at once than the plan runs; put the legs that prove the most first.
4. If it does not hold, bring the choices to David: fewer macOS legs per run, a self-hosted Mac runner, or a different plan.
5. Until this is done, a cancelled leg is restarted by hand with a rerun of the failed jobs, which needs no push.

## History

- 2026-12-10: Opened on David's ruling.
- 2026-12-10: Research done on David's word: GitHub's limits read, run 48592482973 measured leg by leg. Findings are under Input. The assumption about `needs` holds, from the run's own timings; no experiment was run. Nothing in `.github/workflows/ci.yml` is changed yet.
- 2026-12-10: On David's word, `.github/workflows/ci.yml` releases the macOS legs in four waves through `needs`: (1) `macos_package_tests`, `bootstrap_fast_suite`, `overload_sweep_staleness`, `sdk27_preview_build`, five legs, with `lint` beside them; (2) `run_xcodebuild_debug` and `probe_ui_tests`, six legs; (3) `run_xcodebuild_release` and `bootstrap_skeletons`, six legs; (4) `bootstrap_generated_app_tests`, four legs. `run_xcodebuild_tests` is split by configuration into the two jobs named, which share one list of steps through a YAML anchor; the check names are unchanged. A later wave carries `!cancelled()` so it runs when an earlier leg fails. `record_green` needs both new jobs. Verified: the file parses and the two jobs' steps are equal. Not verified, and only a run on GitHub can show it: that GitHub accepts the anchor; that a later wave runs when GitHub cancels an earlier leg for want of a runner; that no leg is cancelled.
- 2026-12-10: Two costs of the waves, for David. When GitHub's capacity is good, a run takes longer than before, because each wave waits for the slowest leg of the one before (`Probe UI tests (iOS)` took 29 minutes on run 48592482973). And a re-run of a failed leg re-runs every wave after it.
- 2026-12-10: A measurement against the wave design. The six cancelled legs of run 48592482973 were restarted alone at 17:52 UTC, with nothing else running on the organization. Two started at 17:57 and passed. The other four were cancelled after 15 and 20 minutes in the queue, with no steps run and the same message. So the window is not a fixed 45 minutes, and six legs waiting is not few enough: GitHub ran one or two macOS legs at a time and gave up on the rest. The estimate under Input ("fewer than about eight legs") does not hold at this capacity. Whether waves cure the cancellations is now doubtful; smaller waves would wait less, and no measurement here says how small is small enough.
- 2026-12-10: A second measurement. The four legs still cancelled were restarted alone at about 18:30 UTC. GitHub started them one at a time: 18:30, 18:46, 18:56. Three passed; the fourth was cancelled after 15 minutes in the queue. So at this capacity four legs waiting together is still too many, and a wave would have to be about two legs to be safe, which makes a 20-leg run a chain of ten waves.
- 2026-12-10: David ruled choice a: CI stays as it is, and a leg GitHub cancels is restarted by hand with a rerun of the failed jobs. The wave change to `.github/workflows/ci.yml` is not adopted; it is kept on local branch `archive/ci-macos-waves` (commit `d77f4d9`). The other choices put to him were a self-hosted Mac runner, fewer macOS legs per run, and pushing the waves to observe them. This item stays open to record whether GitHub's capacity is this short on other days.
