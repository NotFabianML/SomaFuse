# Privacy design and data lifecycle

This describes intended behavior. Verify the shipped implementation before publishing a user privacy policy.

- Keep one profile in protected application storage. Collect only fields required by active models. Support weight-only use without a full profile.
- Use a protected directory excluded from backups for health records, SQLite sidecars and temporary exports. Recheck after migration and roll back on protection failures. Do not log packet contents, identifiers, measurements or profile fields.
- Request Bluetooth for a user-started session. Request HealthKit reads by purpose. Minimize retained context and refresh changed or deleted samples. Missing data has unknown cause.
- Allow explicit opt-in for confirmed scale weight writes only. Explain local deletion versus copies in Apple Health and previously shared files. Offer deletion of app-owned records separately where authorized.
- Support individual and full local deletion, including derived values, write queues, caches and profile data. Invalidate outstanding operations before reset. Document any residual limits.
- Show a field preview and warning before CSV or JSON export. Clean up temporary files on completion, cancellation and next launch. No automatic uploads, advertising, telemetry or research enrollment.
- [Apple review rule 5.1.3(ii)](https://developer.apple.com/app-store/review/guidelines/#health-and-health-research) excludes app storage of personal health information in iCloud. Any future iCloud feature must allowlist non-health preferences only, for example appearance. Keep permission and consent state local.
