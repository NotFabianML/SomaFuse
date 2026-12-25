# From personal builds to review

Start with a free Xcode Personal Team. Use a unique local bundle identifier and automatic signing. Check the HealthKit capability on physical hardware. Record renewal requirements and preserve the local container on updates. Maintain an entitlement-free build if unavailable. No paid enrollment, TestFlight or submission is part of setup.

## For every release candidate

- [ ] Verify clean build and tests, iOS 26 minimum, current supported SDK and a physical iPhone. Target test configuration is iPhone 17 Pro on reported iOS 27.0.1, pending verification.
- [ ] Test English and Spanish permission prompts, VoiceOver, large text, reduced transparency, offline launch, Bluetooth interruption and denied Health access.
- [ ] Audit dependencies, data flows, backup exclusions, permission purposes, privacy manifests, required reason APIs, export and deletion behavior. Review notices and signing.
- [ ] Recheck [Apple guidelines](https://developer.apple.com/app-store/review/guidelines/) including 1.4, 5.1 and 5.1.3. Supply evidence for accuracy claims. Review human research restrictions before involving participants.
- [ ] Consider [mjmirza/app-store-compliance](https://github.com/mjmirza/app-store-compliance) as an optional audit skill. Review code and hooks before use. Compare findings against current Apple requirements.
- [ ] Before distribution, verify program membership, license compatibility, support and privacy URLs, App Privacy answers, screenshots with synthetic data, hardware review instructions and demo access. Resolve or document each finding. No approval guarantee.

[Apple account guide](https://developer.apple.com/help/account/basics/about-your-developer-account/) · [Provisioning capabilities](https://developer.apple.com/help/account/reference/supported-capabilities-ios/) · [HealthKit setup](https://developer.apple.com/documentation/Xcode/configuring-healthkit-access)
