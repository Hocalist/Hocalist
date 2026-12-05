export const reportReasons = {
  buyer: {
    fraud: 'Suspected scam or fraud',
    illegal_listing: 'Illegal or prohibited item or service',
    off_platform_evasion: 'Asked to take the deal off Hocalist',
    threats_or_harassment: 'Threats or harassment',
    pin_abuse: 'Misuse of the purchase PIN',
    missed_meetup: 'Missed the meetup',
    changed_terms: 'Changed the agreed terms',
    price_disagreement: 'Price disagreement',
    other_conduct: 'Other concern',
  },
  seller: {
    fraud: 'Suspected scam or fraud',
    off_platform_evasion: 'Asked to take the deal off Hocalist',
    threats_or_harassment: 'Threats or harassment',
    pin_abuse: 'Misuse of the purchase PIN',
    missed_meetup: 'Missed the meetup',
    changed_terms: 'Changed the agreed terms',
    spam: 'Spam or repeated unwanted messages',
    other_conduct: 'Other concern',
  },
} as const;

export const seriousChatReasons = new Set(['fraud', 'illegal_listing', 'off_platform_evasion', 'threats_or_harassment', 'pin_abuse']);
