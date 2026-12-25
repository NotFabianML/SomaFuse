# Continuous integration

Workflow: [`.github/workflows/ios.yml`](../.github/workflows/ios.yml). Tracks [#2](https://github.com/NotFabianML/SomaFuse/issues/2).

## Check

- Required check name: **`iOS CI`** (job name `ios`). Configure branch protection on `develop` to require this check.
- Runs on pull requests targeting `develop` and on pushes to `develop`. Fork pull requests run with a read-only token and no secrets.
- Runner label: `xcode-27`. Job timeout: 25 minutes.
- Toolchain: Xcode 27.2 (build 27B52) at `/Applications/Xcode_27.2.app`, iOS 27.2 simulator runtime, device `iPhone 18 Pro`. The job records `xcodebuild -version` and available runtimes in its log.
- Checkout uses `actions/checkout` at commit `3d3c42e5aac5ba805825da76410c181273ba90b1` (v7.0.1).

## Steps

1. Check out the pinned commit without persisted credentials.
2. Select Xcode and record the toolchain.
3. Resolve the `iPhone 18 Pro` simulator on iOS 27.2. The job fails if it is missing.
4. Run `swift test` for each `Packages/*/Package.swift`. Packages that do not exist are skipped; a test failure fails the job.
5. Run the `SomaFuse` scheme's UI smoke test on that simulator with signing disabled.

Every `run` step uses `bash -eo pipefail`; any failing command fails the job.

## Negative proof

Before relying on the gate, confirm a failing test blocks integration:

1. Push a throwaway branch from `develop` that changes an assertion in `Tests/SomaFuseUITests/LaunchSmokeTests.swift` to fail.
2. Open a pull request into `develop` and confirm `iOS CI` is red and merge is blocked.
3. Close the pull request and delete the branch without merging.

Record the run URL and Xcode version in issue #2.

## Local equivalent

```sh
DEVELOPER_DIR=/Applications/Xcode_27.2.app/Contents/Developer xcodebuild test \
  -project SomaFuse.xcodeproj -scheme SomaFuse \
  -destination "platform=iOS Simulator,id=$SIMULATOR_UDID" \
  -parallel-testing-enabled NO CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO
```

## Limits

- No signing, secrets, HealthKit, Bluetooth or physical device checks run in CI.
