const buyerDirectDealReminder =
    'Rewards are only earned when deals are confirmed inside Hocalist.';
const sellerDirectDealWarning =
    'Don’t encourage buyers to avoid confirming deals inside Hocalist. You may get reported.';

final _explicitBypass = RegExp(
  r'\b(?:we can (?:skip|avoid|bypass) (?:the )?(?:pin|confirmation)|'
  r'(?:let\x27s )?skip (?:the )?(?:purchase pin|in-app confirmation)|'
  r'no need to confirm (?:it|the (?:deal|sale|purchase))|'
  r'(?:take (?:this|it)|make the deal|handle (?:this|it)) off[ -](?:app|platform|hocalist))\b',
);
final _actionableTrade = RegExp(
  r'\b(?:i(?:\x27ll| will| can) (?:buy|take|sell|pay|pick up)|'
  r'(?:can you|would you) (?:sell|buy|take|pay)|'
  r'(?:sell|buy) (?:it |this )?(?:to|from) (?:me|you)|'
  r'how much (?:for|do you want)|(?:for sale|cash only)|'
  r'(?:meet|pick (?:it )?up) (?:at|today|tomorrow)|deal (?:directly|privately))\b|'
  r'\$\s*\d',
);
final _privateArrangement = RegExp(
  r'\b(?:(?:dm|pm|text|call|message|email|whatsapp) (?:me|you)|'
  r'(?:send|drop|share) (?:me )?(?:your|my) (?:number|email|whatsapp)|'
  r'(?:pay|deal|arrange) (?:with me |with you )?(?:directly|privately)|'
  r'(?:off[ -](?:app|platform|hocalist)|outside (?:of )?(?:hocalist|the app))|'
  r'(?:zelle|venmo|cash ?app|paypal) (?:me|you))\b|'
  r'(?:\+?1[ .-]?)?\(?\d{3}\)?[ .-]?\d{3}[ .-]?\d{4}\b',
);

bool suggestsCommunityDirectDeal(String text) {
  final normalized = text
      .toLowerCase()
      .replaceAll('’', "'")
      .replaceAll(RegExp(r'\s+'), ' ');
  return _explicitBypass.hasMatch(normalized) ||
      (_actionableTrade.hasMatch(normalized) &&
          _privateArrangement.hasMatch(normalized));
}
