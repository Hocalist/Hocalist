// Both website download routes and the Android updater use this signed APK.
const releaseAsset = {
  assetUrl: 'https://github.com/Hocalist/Hocalist/releases/download/android-4241/Hocalist-Android-4241.apk',
  bytes: 121352183,
  sha256: '0866554233ff113aa5ce326fac11bb5da615115e3f2ba7713935b065aa0571c6',
} as const;

const changes = {
  build: 4241,
  sections: {
    'Voice and video calls': [
      'When calling is enabled, choose Voice or Video from chat or a confirmed meetup. Both people need a compatible app.',
      'Video calls show the other person as soon as their video arrives. The picture clears if the connection drops.',
      'Calls can reconnect automatically when you switch between Wi-Fi and mobile data.',
      'A new call can ring while the previous call has ended or shows Connection lost.',
      'Voice calls use the microphone only. You can answer a video call without turning on your camera.',
      'Keep Hocalist open to receive calls. Use the ongoing call notification to return to the call or hang up.',
      'Locking your phone pauses the camera while audio continues. Video can resume after unlocking if your camera was on.',
    ],
    'Meetups': [
      'See the other person’s photo, name, date and time together on the meeting card.',
      'Use Details, Maps, Message, Call and Reschedule from the card. Maps opens directions to the meeting destination.',
      'Choose a new date and time or cancel from Reschedule. Review the invoice warning before canceling.',
    ],
    'Edit Profile': [
      'Buyers and sellers can change their photo and create, edit or copy their username from the same card.',
    ],
    'Buyer rewards': [
      'Home shows rewards available toward your next payout. Rewards shows your total earned and payout history.',
    ],
    'Permissions': [
      'Review the microphone, camera and screen-lock behavior in Legal & Privacy under Permissions & Authorizations.',
    ],
  },
} as const;

export const marketplacePreviewRelease = {
  build: 4241,
  date: '27 December 2026',
  version: '1.0.0',
  changes,
  notes: Object.values(changes.sections).flat(),
  arm64: releaseAsset,
  arm32: releaseAsset,
} as const;
