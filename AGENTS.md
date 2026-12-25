# Hocalist release instructions

For an Android release, upload the same signed production APK to the public download and to the compatibility address used by builds through 4210. This address is `https://github.com/Hocalist/Hocalist/releases/download/marketplace-preview-<build>/Hocalist-Android-Preview-<build>.apk`. Keep the normal production release as latest. Update the website metadata only after both assets are available. Run `npm run verify:android` in `public-web` before publishing the website. The production build repeats this check. After deployment verify the live update manifest, the download at `https://www.hocalist.com/download/android` and the in-app download on the previous build.

For each release, review whether the change affects data collection, retention, sharing, permissions, moderation, account deletion, billing, rewards, agreements, or marketplace rules.

When it does, update the affected versioned text in `public-web/app/legal/policies.json` and the related in-app notices in the same release. The Android app bundles that file and the website renders it. Check both against actual behavior and provider settings. Use the release guidance in [README.md](README.md).

## Desktop dashboard design

- Use [the original Action Hub](https://hocalist-dashboard-preview-hocalist-dashboard-3306485ed8b37558.v0.build/dashboard-preview.html?meetup=today&review=multi-photo-offer-test) as the read-only visual reference and Jon’s Dev as the behavior reference. Apply approved changes to the connected private dashboard. Identify the exact preview link when handing back the work.
- Identify the approved screen and state before editing. Keep the change in the requested component and scope its styles. If a change affects another screen or a feature works differently on desktop, explain the difference and show the affected design in a mockup for approval before applying it.
- Capture the affected screen and neighboring screens before and after the edit at the same viewport, on the same role and comparable test data. For a deal change, include Chats and Home for the affected roles. For Home, compare the locked, same-day and pending-change meetup states separately. Start a fresh same-day demo when comparing against v0, since a tab left open overnight keeps its old sample meetup date.
- Run the dashboard design guard as part of `npm test` in `public-web`. Keep the fingerprints for unrelated files intact. Refresh only the fingerprints for approved edits after reviewing the diff and checking the affected and neighboring screens. A source fingerprint is a change detector. Complete the visual comparisons too.
