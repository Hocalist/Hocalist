# Hocalist release instructions

For each release, review whether the change affects data collection, retention, sharing, permissions, moderation, account deletion, billing, rewards, agreements, or marketplace rules.

When it does, update the affected versioned text in `public-web/app/legal/policies.json` and the related in-app notices in the same release. The Android app bundles that file and the website renders it. Check both against actual behavior and provider settings. Use the release guidance in [README.md](README.md).
