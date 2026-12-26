# Continuous integration

Workflow: [`.github/workflows/ios.yml`](../.github/workflows/ios.yml). Tracks [#2](https://github.com/NotFabianML/SomaFuse/issues/2).

## Check

- Required check name: **`iOS CI`** (job name `ios`). Already configured on `develop` to require this check.
- Runs on pull requests targeting `develop` and on manual dispatch. Pushes to `develop` no longer rerun the suite, because every squash merge already passed it on its pull request and duplicate runs queued behind open pull requests. Fork pull requests run with a read-only token and no secrets.
- A pull request that only changes `docs/`, `Research/`, top-level Markdown or agent tooling skips the build and tests but still reports `iOS CI`.
- Repository admins may merge a pull request without waiting for hosted CI (ruleset bypass for pull requests only) when it is documentation-only, or when the exact head passed every package test and the UI flows locally on a simulator. Comment the evidence on the pull request before merging. Workflow changes still wait for hosted CI.
- SwiftPM checkouts and package builds are cached by manifest and lockfile hash. Booting the simulator during package tests was tried and removed: it slowed package tests from 145 s to 974 s on the hosted runner. Indexing is disabled for the app build.
- Runner label: `xcode-27`. Job timeout: 25 minutes.
- Toolchain: Xcode 27.2 (build 27B52) at `/Applications/Xcode_27.2.app`, iOS 27.2 simulator runtime, device `iPhone 18 Pro`. The job records `xcodebuild -version` and available runtimes in its log.
- Checkout uses `actions/checkout` at commit `3d3c42e5aac5ba805825da76410c181273ba90b1` (v7.0.1).

## Steps

1. Check out the pinned commit without persisted credentials.
2. Select Xcode and record the toolchain.
3. Resolve the `iPhone 18 Pro` simulator on iOS 27.2. The job fails if it is missing.
4. Select affected packages, then run their `swift test` in parallel (see below). A failure in any package fails the job.
5. Run the `SomaFuse` scheme's UI smoke test on that simulator with signing disabled.

Every `run` step uses `bash -eo pipefail`; any failing command fails the job.

## Package selection

On pull requests the job diffs against the base branch and tests a package when its directory changed or when any package it depends on changed, transitively. The graph is read from the `.package(path:)` entries of each `Package.swift`, so it is never hard-coded. Any change outside `Packages/` that is not documentation-only (workflow, `App/`, `Tests/`, project file, `Config/`), or a file under `Packages/` that belongs to no package, tests every package, as does `workflow_dispatch`. Selected packages run as background `swift test` jobs capped at `sysctl -n hw.ncpu`, with one log each; the step prints PASS or FAIL per package, dumps the log of each failure and fails if any failed. The UI smoke test still runs whenever code changed.

The UI tests are split into `CaptureUITests`, `LabUITests`, `TrendsUITests` and `ProfileUITests`, which share `SomaFuseUITestCase`. Pull requests run a smoke tier of four tests: the fake-scale weigh-in, the English Lab flow, the Spanish save-and-relaunch flow and the accessibility audit. A package-only pull request runs only the first two. Manual runs and the weekly Monday run (06:00 UTC) run the full suite. Each change still runs its own new or affected UI tests locally before merge.

CI boots the simulator while package tests run, and retries a failed UI test once (`-retry-tests-on-failure -test-iterations 2`), because a cold first launch and the accessibility audit are sometimes flaky on a fresh simulator. CI runs UI tests serially. On 2026-12-26 two parallel workers were slower than one, because the second simulator clone booted about 10 minutes after the first. The full suite then passed the 25-minute job limit, which is now 45 minutes.

Baseline on 2026-12-26: about 19 minutes for a full run, with package tests at 111 seconds and the UI suite at 1000 seconds. After the V2 tests landed, the full UI suite took over 1,340 seconds.

## Negative proof

Verified (T002 acceptance):

- Hosted smoke passed: https://github.com/NotFabianML/SomaFuse/actions/runs/51813203534
- A deliberately failing Core package test run blocked integration: https://github.com/NotFabianML/SomaFuse/actions/runs/51814238869. PR #29 reported `mergeStateStatus` BLOCKED.
- PR #29 and its branches were cleaned up afterwards.

Reusable proof procedure (repeat after changing the required check or workflow):

1. Push a throwaway branch from `develop` that makes one test fail: a package test under `Packages/*` or a UI test assertion under `Tests/SomaFuseUITests/`.
2. Open a pull request into `develop`, confirm `iOS CI` is red, and confirm `mergeStateStatus` is BLOCKED.
3. Record the run URL and Xcode version in issue #2.
4. Close the pull request and delete the branch without merging.

## Local equivalent

```sh
DEVELOPER_DIR=/Applications/Xcode_27.2.app/Contents/Developer xcodebuild test \
  -project SomaFuse.xcodeproj -scheme SomaFuse \
  -destination "platform=iOS Simulator,id=$SIMULATOR_UDID" \
  -parallel-testing-enabled NO \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO
```

## Limits

- No signing, secrets, HealthKit, Bluetooth or physical device checks run in CI.

## Local workflow for parallel agents

Run `.claude/scripts/affected.sh` to print the package and UI test commands for branch and uncommitted changes. The base defaults to `origin/develop` and the simulator slot defaults to `1`. Override them with `BASE` and `SLOT`, and pass `--run` to execute the commands in order and stop at the first failure.

- `.claude/scripts/sims.sh` clones the dedicated `SomaFuse T001` simulator into `SomaFuse W1` through `W4`, so agents run UI tests in parallel instead of queuing on one device.
- `.claude/scripts/uitest.sh <slot> [-only-testing:...]` runs the app tests on the slot's clone. Each slot reuses one derived-data folder, and all slots share one package checkout under `.claude/worktrees/`. Set `PARALLEL=1` to run with 2 workers; the default is serial. Iterate with `-only-testing`, then run the full suite once before opening a pull request.
- `.claude/scripts/adminmerge.sh <pr>` squash-merges a locally verified pull request, then cancels that branch's hosted runs.
- `.claude/agents/somafuse-worker.md` holds the standing rules for implementation agents. Agents leave the shared status docs (`tasks.md`, `quickstart.md`, `RELEASE.md`, `PRIVACY.md`) to one batched docs update per merge round, which avoids repeated merge conflicts.
- `.claude/scripts/xcstrings-merge.py` resolves `App/Localizable.xcstrings` conflicts during a merge with a key-level three-way merge. Run it from the conflicted worktree, then build and run the UI suite before committing.
- `.claude/scripts/board.sh "<Status>" <issues...>` moves items on the SomaFuse Roadmap board (Todo, In Progress, Done). Run it when work starts and after each merge.

## Watch

The `SomaFuse` app target embeds the `SomaFuseWatch` app and builds it for the matching watchOS SDK. The test action and UI tests need no watch simulator or pairing. The build needs the watchOS SDK shipped with Xcode. If the hosted image lacks the watchOS platform, the app build fails before tests run.
