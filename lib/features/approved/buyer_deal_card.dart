import '../../theme/marketplace_ui_foundation.dart';
import 'package:flutter/material.dart';
import 'dart:typed_data';
import '../../theme/adaptive_palette.dart';
import '../../theme/buyer_ui_foundation.dart';
import '../../domain/phase2/commercial/commercial.dart' show PlanCode;
import '../../domain/phase2/offers.dart';
import '../../data/phase2/meetings/meeting_codecs.dart' show MeetingView;
import '../media/private_remote_image.dart';
import '../media/listing_image_placeholder.dart';
import 'approved_replica_metrics.dart';

/// Public, server-provided seller information. Missing data never becomes a
/// fabricated rating, verified badge or sales count.
class BuyerDealSeller {
  const BuyerDealSeller({this.avatarId, this.verified = false,
    this.rating, this.reviewCount, this.sales, this.plan});
  final String? avatarId;
  final bool verified;
  final double? rating;
  final int? reviewCount, sales;
  final PlanCode? plan;
}

typedef BuyerDealSellerLoader = Future<BuyerDealSeller> Function(String profileId);

ApprovedReplicaMetrics _dealMetrics(BuildContext context) =>
  ApprovedReplicaScope.maybeOf(context) ?? ApprovedReplicaMetrics.resolve(
    availableWidth: MediaQuery.sizeOf(context).width,
    textScaler: MediaQuery.textScalerOf(context), brightness: Theme.of(context).brightness);
TextStyle dealText(BuildContext context, double size, {bool bold = false, Color? color, FontWeight? weight}) {
  final metrics = _dealMetrics(context);
  return BuyerTypography.homeStyle(context, metrics, size: size,
    weight: weight ?? (bold ? FontWeight.w800 : FontWeight.w400),
    color: color ?? BuyerUiTokens.text);
}

Widget dealArtwork(String name, {double size = 20}) => BuyerAssetIcon(
  asset: 'assets/approved_offers_chat/$name.png', slotSize: size);

bool isHomeDealInProgress(Offer offer, MeetingView? meeting, {DateTime? now}) =>
    offer.buyerHasReplied && !offer.requestClosed &&
    meeting?.isCancelled != true &&
    meeting?.isPastAcceptedAt(now ?? DateTime.now()) != true &&
    (offer.status == OfferStatus.submitted || offer.status == OfferStatus.selected);

String homeDealStatus(MeetingView? meeting) {
  if (meeting?.hasPendingSchedule == true) return 'Meetup change requested';
  if (meeting?.hasAcceptedSchedule == true) return 'Meetup confirmed';
  return 'In conversation';
}

class HomeDealCards extends StatelessWidget {
  const HomeDealCards({super.key, required this.cards});

  final List<Widget> cards;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      const gap = 10.0;
      const minCardWidth = 155.0;
      final fittingCards = (constraints.maxWidth + gap) ~/ (minCardWidth + gap);
      final columns = fittingCards < 1 ? 1 : fittingCards;
      final width = ((constraints.maxWidth - gap * (columns - 1)) / columns)
          .clamp(0.0, 190.0).toDouble();
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: gap,
          children: [
            for (final card in cards) SizedBox(width: width, child: card),
          ],
        ),
      );
    },
  );
}

class HomeDealCard extends StatelessWidget {
  const HomeDealCard({
    super.key,
    required this.title,
    required this.counterpart,
    required this.price,
    required this.status,
    this.photoId,
    this.loadAvatar,
    this.onDetails,
  });

  final String title, counterpart, price, status;
  final String? photoId;
  final Future<String?> Function()? loadAvatar;
  final VoidCallback? onDetails;

  @override
  Widget build(BuildContext context) {
    const radius = BorderRadius.all(Radius.circular(12));
    final pending = status == 'Pending Approval' || status == 'Meetup change requested';
    final ink = HocalistPalette.text(context, const Color(0xff0d1751));
    return Material(
      color: HocalistPalette.surface(context, Colors.white),
      borderRadius: radius,
      elevation: 2,
      clipBehavior: Clip.antiAlias,
      child: Semantics(
        button: onDetails != null,
        child: InkWell(
          onTap: onDetails,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AspectRatio(
                aspectRatio: 1,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    LayoutBuilder(builder: (context, constraints) {
                      final size = constraints.maxWidth;
                      return photoId == null
                          ? ListingImagePlaceholder(size: size)
                          : PrivateRemoteImage(
                              id: photoId!,
                              size: size,
                              dashboardThumbnail: true,
                              previewOnTap: false,
                            );
                    }),
                    Positioned(
                      top: 6, right: 6, left: 6,
                      child: Align(
                        alignment: Alignment.topRight,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0xff101c54),
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: Text(price, maxLines: 1, overflow: TextOverflow.ellipsis,
                            style: dealText(context, 12, bold: true, color: Colors.white)
                                .copyWith(color: Colors.white)),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 8, 9),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      FutureBuilder<String?>(
                        future: loadAvatar?.call(),
                        builder: (context, snapshot) => ClipOval(
                          child: snapshot.data != null
                              ? PrivateRemoteImage(id: snapshot.data!, size: 25, dashboardThumbnail: true, previewOnTap: false)
                              : Container(width: 25, height: 25, color: HocalistPalette.surface(context, BuyerUiTokens.softSurface),
                                  child: Icon(Icons.person_outline, size: 16, color: ink)),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(counterpart, maxLines: 1, softWrap: false, overflow: TextOverflow.fade,
                            style: dealText(context, 10, color: BuyerUiTokens.muted)),
                          Text(title, maxLines: 1, softWrap: false, overflow: TextOverflow.fade,
                            style: dealText(context, 12, bold: true)),
                        ],
                      )),
                    ]),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
                      decoration: BoxDecoration(
                        color: HocalistPalette.surface(context,
                          pending ? const Color(0xfffff3d3) : const Color(0xffe4f6f0)),
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: Text(status, maxLines: 1, softWrap: false, overflow: TextOverflow.fade,
                        style: dealText(context, 10, bold: true,
                          color: pending ? const Color(0xff795208) : const Color(0xff08715f))),
                    ),
                    const SizedBox(height: 4),
                    Text('View details', style: dealText(context, 11, bold: true, color: ink)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class BuyerDealSellerHeader extends StatelessWidget {
  const BuyerDealSellerHeader({super.key, required this.name, this.profileId,
    this.load, this.onProfile, this.trailing, this.showSales = true, this.compact = false,
    this.prominent = false, this.dense = false, this.stackedIdentity = false,
    this.sellerLabelBelow = false});
  final String name;
  final String? profileId;
  final BuyerDealSellerLoader? load;
  final VoidCallback? onProfile;
  final Widget? trailing;
  final bool showSales, compact, prominent, dense, stackedIdentity, sellerLabelBelow;

  @override
  Widget build(BuildContext context) => FutureBuilder<BuyerDealSeller>(
    future: profileId == null ? null : load?.call(profileId!),
    builder: (context, snapshot) {
      final seller = snapshot.data;
      final initials = name.trim().split(RegExp(r'\s+')).where((s) => s.isNotEmpty)
        .take(2).map((s) => s[0]).join().toUpperCase();
      final large = prominent && !compact;
      final avatarSize = stackedIdentity ? 40.0 : sellerLabelBelow ? 36.0 : compact ? 32.0 : dense ? 36.0 : large ? 56.0 : 44.0;
      final avatar = ClipOval(
        child: seller?.avatarId != null
            ? PrivateRemoteImage(id: seller!.avatarId!, size: avatarSize)
            : Container(width: avatarSize, height: avatarSize, alignment: Alignment.center,
                color: HocalistPalette.surface(context, BuyerUiTokens.softSurface),
                child: Text(initials, style: dealText(context, 15, bold: true, color: BuyerUiTokens.action))),
      );
      if (stackedIdentity) {
        return Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            foregroundDecoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: Theme.of(context).brightness == Brightness.dark
                    ? const Color(0xff201e33) : Colors.white,
                width: 2,
              ),
            ),
            child: avatar,
          ),
          const SizedBox(height: 3),
          Text(name, textAlign: TextAlign.center, maxLines: 2,
            overflow: TextOverflow.ellipsis, style: MarketplaceTypography.text(context, 12, MarketplaceColors.of(context, surface: MarketplaceSurface.meetup).ink, height: 1.35, weight: FontWeight.w700)),
        ]);
      }
      final salesStyle = dealText(context, large && !dense ? 11 : 10, bold: true);
      final salesWord = TextPainter(text: TextSpan(text: 'Confirmed', style: salesStyle),
        textDirection: Directionality.of(context), textScaler: MediaQuery.textScalerOf(context))..layout();
      final baseSalesWidth = dense ? 64.0 : large ? 82.0 : 76.0;
      final salesWidth = salesWord.width + 1 > baseSalesWidth ? salesWord.width + 1 : baseSalesWidth;
      return Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
        Semantics(button: onProfile != null, label: 'View $name profile', child: InkWell(
          onTap: onProfile, borderRadius: BorderRadius.circular(24),
          child: avatar)),
        const SizedBox(width: 10),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (compact && !sellerLabelBelow) Text('Seller', style: dealText(context, 9, color: BuyerUiTokens.muted)),
          Row(children: [
            Flexible(child: Text(name, maxLines: 2, overflow: TextOverflow.ellipsis,
              style: dealText(context, compact && !sellerLabelBelow ? 11 : 14, bold: true))),
          ]),
          if (sellerLabelBelow) Text('Seller', style: dealText(context, 10, color: BuyerUiTokens.muted)),
          if (!compact && seller?.verified == true) Wrap(spacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
            dealArtwork('detail-verified', size: 14),
            Text('Verified seller', style: dealText(context, 11, weight: FontWeight.w700, color: BuyerUiTokens.action)),
          ]),
          if (!compact && seller?.reviewCount != null) Wrap(spacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
            if (seller?.rating != null) dealArtwork('detail-star', size: 13),
            Text(seller!.rating == null ? 'No reviews yet' :
              '${seller.rating!.toStringAsFixed(1)} (${seller.reviewCount} ${seller.reviewCount == 1 ? 'review' : 'reviews'})',
              style: dealText(context, large && !dense ? 12 : 11, color: BuyerUiTokens.muted)),
          ]),
          if (!compact && snapshot.hasError) Text('Seller details unavailable', style: dealText(context, 10, color: BuyerUiTokens.muted)),
        ])),
        if (trailing != null) trailing!
        else if (showSales && seller?.sales != null) ...[
          const SizedBox(width: 10),
          Container(padding: EdgeInsets.only(left: large ? 10 : 0),
            decoration: large ? BoxDecoration(border: Border(left: BorderSide(
              color: HocalistPalette.border(context, BuyerUiTokens.border)))) : null,
            child: ConstrainedBox(constraints: BoxConstraints(maxWidth: salesWidth), child: Column(children: [
              Text('${seller!.sales}', style: dealText(context, 20, bold: true)),
              Text('Confirmed sales', textAlign: TextAlign.center, style: salesStyle),
            ]))),
        ],
      ]);
    });
}

/// Shared approved offer composition for Offers and Deals in progress.
/// Width controls the photo size; text scales progressively and actions reflow
/// only when two readable buttons cannot fit.
class BuyerDealCard extends StatefulWidget {
  const BuyerDealCard({super.key, required this.sellerName, required this.title,
    required this.price, required this.meeting, required this.place,
    required this.message, required this.onChat, this.onDecline, this.onAccept,
    this.onOptions, this.onProfile, this.sellerProfileId, this.loadSeller,
    this.photos = const [], this.busy = false, this.readImage, this.distanceLabel,
    this.comparison = false, this.availability});
  final String sellerName, title, price, meeting, place, message;
  final String? sellerProfileId;
  final String? distanceLabel;
  final String? availability;
  final bool comparison;
  final BuyerDealSellerLoader? loadSeller;
  final List<String> photos;
  final VoidCallback? onChat, onDecline, onAccept, onOptions, onProfile;
  final bool busy;
  final Future<Uint8List> Function(String)? readImage;
  @override
  State<BuyerDealCard> createState() => _BuyerDealCardState();
}

class _BuyerDealCardState extends State<BuyerDealCard> {
  bool expanded = false;
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, constraints) {
    if (widget.comparison) {
      return _BuyerOfferComparison(
        offer: widget, expanded: expanded,
        onTogglePhotos: () => setState(() => expanded = !expanded),
      );
    }
    final width = constraints.maxWidth;
    final metrics = _dealMetrics(context);
    final receivedOffer = widget.onAccept == null;
    final hasDetails = widget.photos.length > 1;
    final photoSize = (width * .22).clamp(64.0, 84.0);
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final stackActions = width < 330 && scale > 1.2 || scale >= 1.5;
    final primary = BuyerPrimaryButton(label: widget.busy ? 'Opening…' : widget.onAccept != null
      ? 'Accept offer and meet' : 'Chat with seller', fontSize: 13,
      minimumHeight: 48,
      onLongPress: widget.onAccept == null ? null : widget.onOptions,
      onPressed: widget.busy ? null : widget.onAccept ?? widget.onChat);
    final secondary = Theme(data: Theme.of(context).copyWith(
      visualDensity: VisualDensity.standard, materialTapTargetSize: MaterialTapTargetSize.shrinkWrap),
      child: BuyerSecondaryButton(label: 'Decline offer', fontSize: 13,
        minimumHeight: 48, onPressed: widget.busy ? null : widget.onDecline));
    return Container(margin: const EdgeInsets.only(bottom: 12), padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: HocalistPalette.surface(context, BuyerUiTokens.surface),
        borderRadius: BorderRadius.circular(receivedOffer ? 22 : 18),
        border: Border.all(color: HocalistPalette.border(context, BuyerUiTokens.border)),
        boxShadow: receivedOffer ? [BoxShadow(color: BuyerUiTokens.action.withValues(alpha: .06),
          blurRadius: 12, offset: const Offset(0, 4))] : null),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        BuyerDealSellerHeader(name: widget.sellerName, profileId: widget.sellerProfileId,
          load: widget.loadSeller, onProfile: widget.onProfile, prominent: receivedOffer, dense: true,
          trailing: widget.onAccept == null ? null : IconButton(
            tooltip: 'Chat with seller', onPressed: widget.busy ? null : widget.onChat,
            icon: dealArtwork('nav-chats', size: 24))),
        const Divider(height: 16),
        Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          ClipRRect(borderRadius: BorderRadius.circular(10), child: widget.photos.isEmpty
            ? ListingImagePlaceholder(size: photoSize)
            : PrivateRemoteImage(id: widget.photos.first, size: photoSize, showWholeImage: true, read: widget.readImage)),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(widget.title, maxLines: 2, overflow: TextOverflow.ellipsis,
              style: dealText(context, 14, bold: true)),
            const SizedBox(height: 6),
            Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(color: HocalistPalette.surface(context, BuyerUiTokens.softSurface),
                borderRadius: BorderRadius.circular(12)),
              child: Wrap(spacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
                const BuyerAssetIcon(asset: 'assets/post_request/field-title-tag.png', slotSize: 20),
                Text(widget.price, style: dealText(context, 20, bold: true, color: BuyerUiTokens.action)),
              ])),
          ])),
        ]),
        const SizedBox(height: 8),
        Container(padding: metrics.geometryInsets(const EdgeInsets.symmetric(horizontal: 8, vertical: 7)), decoration: BoxDecoration(
          color: HocalistPalette.surface(context, BuyerUiTokens.softSurface), borderRadius: BorderRadius.circular(metrics.geometry(12))),
          child: LayoutBuilder(builder: (context, factConstraints) {
            final facts = [
              _DealFact('offers-calendar', 'Meet-up', widget.meeting),
              _DealFact('detail-location', receivedOffer ? 'Meet-up place' : 'Available',
                receivedOffer ? widget.place : widget.meeting),
              _DealFact('detail-clock', receivedOffer ? 'Available' : 'Distance',
                receivedOffer ? widget.meeting : widget.distanceLabel ?? 'Unavailable'),
            ];
            // Keep the approved row at normal/slightly enlarged text sizes.
            // Larger accessibility settings can reflow if measured space needs it.
            final minimumWidth = facts.map((fact) => fact.minimumWidth(context))
              .reduce((a, b) => a > b ? a : b);
            var columns = 3;
            while (metrics.accessibilityReflow && columns > 1 &&
                (factConstraints.maxWidth - (columns - 1) * metrics.geometry(8)) / columns < minimumWidth) {
              columns--;
            }
            return Column(children: [
              for (var start = 0; start < facts.length; start += columns) ...[
                if (start > 0) SizedBox(height: metrics.geometry(8)),
                IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  for (var index = start; index < start + columns && index < facts.length; index++) ...[
                    if (index > start) VerticalDivider(width: metrics.geometry(8), thickness: metrics.geometry(1), indent: metrics.geometry(3), endIndent: metrics.geometry(3),
                      color: HocalistPalette.border(context, BuyerUiTokens.border)),
                    Expanded(child: facts[index]),
                  ],
                ])),
              ],
            ]);
          })),
        const SizedBox(height: 8),
        if (widget.onAccept != null) primary
        else if (widget.onDecline != null)
          if (stackActions) Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            primary, const SizedBox(height: 8), secondary])
          else IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [Expanded(child: primary), const SizedBox(width: 8), Expanded(child: secondary)]))
        else primary,
        if (hasDetails) ...[
        const SizedBox(height: 4),
        Align(alignment: Alignment.center, child: TextButton(
            style: TextButton.styleFrom(
              foregroundColor: BuyerUiTokens.action,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ).copyWith(overlayColor: WidgetStateProperty.resolveWith((states) =>
              states.any({WidgetState.hovered, WidgetState.focused, WidgetState.pressed}.contains)
                ? BuyerUiTokens.action.withValues(alpha: .06) : Colors.transparent)),
            onPressed: () => setState(() => expanded = !expanded),
            child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
              Text(expanded ? 'Less details' : 'More details', style: dealText(context, 13, weight: FontWeight.w700, color: BuyerUiTokens.action)),
              const SizedBox(width: 6), RotatedBox(quarterTurns: expanded ? 2 : 0, child: dealArtwork('offers-sort-down', size: 18)),
            ]))),
        ],
        if (expanded && hasDetails) ...[
          if (widget.photos.length > 1) Padding(padding: const EdgeInsets.only(top: 10),
            child: Wrap(spacing: 8, runSpacing: 8, children: widget.photos.skip(1).map((id) =>
              ClipRRect(borderRadius: BorderRadius.circular(10), child: PrivateRemoteImage(id: id, size: 76, read: widget.readImage))).toList())),
        ],
      ]));
  });
}

class _BuyerOfferComparison extends StatelessWidget {
  const _BuyerOfferComparison({
    required this.offer,
    required this.expanded,
    required this.onTogglePhotos,
  });

  final BuyerDealCard offer;
  final bool expanded;
  final VoidCallback onTogglePhotos;

  static const _photoWidth = 76.0;
  static const _photoHeight = 82.0;
  static const _portraitSize = 40.0;

  TextStyle _text(BuildContext context, double size, Color color, {FontWeight weight = FontWeight.w400, double height = 1.4}) =>
      MarketplaceTypography.text(context, size, color, weight: weight, height: height);

  Widget _itemPhoto(String? id) => ClipRRect(
    borderRadius: BorderRadius.circular(9),
    child: id == null
        ? const ListingImagePlaceholder(size: _photoWidth, height: _photoHeight)
        : PrivateRemoteImage(
            id: id, size: _photoWidth, height: _photoHeight,
            showWholeImage: true, read: offer.readImage,
          ),
  );

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final palette = MarketplaceColors.of(context);
    final paper = palette.paper;
    final page = palette.page;
    final ink = palette.ink;
    final sub = palette.muted;
    final border = palette.border;
    final brand = palette.brand;
    final soft = palette.soft;
    final accent = palette.primary;
    final green = dark ? const Color(0xffb1edcd) : const Color(0xff196346);
    final profileId = offer.sellerProfileId;
    final initials = offer.sellerName.trim().split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty).take(2)
        .map((part) => part.characters.first.toUpperCase()).join();

    Widget button(String label, VoidCallback? onPressed, {bool primary = false}) =>
        MarketplaceButton(label: label, onPressed: offer.busy ? null : onPressed,
          background: primary ? accent : paper,
          foreground: primary ? Colors.white : brand,
          border: BorderSide(color: primary ? accent : brand),
          icon: primary ? Icons.chat_bubble_outline_rounded : null);

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: paper, border: Border.all(color: border), borderRadius: BorderRadius.circular(14),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(9, 9, 9, 6),
          child: FutureBuilder<BuyerDealSeller>(
            future: profileId == null ? null : offer.loadSeller?.call(profileId),
            builder: (context, snapshot) {
              final seller = snapshot.data;
              final plan = seller?.plan;
              final premium = plan == PlanCode.pro || plan == PlanCode.elite;
              final elite = plan == PlanCode.elite;
              return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                _itemPhoto(offer.photos.firstOrNull),
                const SizedBox(width: 9),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(offer.price, style: _text(context, 18, brand, weight: FontWeight.w700)),
                  InkWell(
                    onTap: offer.onProfile,
                    child: Text(offer.sellerName, style: _text(context, 17, ink, weight: FontWeight.w700, height: 1.25)
                        .copyWith(letterSpacing: -.28)),
                  ),
                  if (premium) ...[
                    const SizedBox(height: 2),
                    Wrap(
                      spacing: 6, runSpacing: 3, crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: elite ? (dark ? const Color(0xff4b3722) : const Color(0xfffff0d7)) : soft,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Text(elite ? 'Elite' : 'Pro', style: _text(context, 11,
                            elite ? (dark ? const Color(0xffffe2ae) : const Color(0xff6d4217)) : brand,
                            weight: FontWeight.w600)),
                        ),
                        if (seller?.verified == true)
                          Row(mainAxisSize: MainAxisSize.min, children: [
                            Icon(Icons.verified_outlined, size: 14, color: green),
                            const SizedBox(width: 3),
                            Flexible(child: Text('Verified seller', style: _text(context, 11, green, weight: FontWeight.w600))),
                          ]),
                      ],
                    ),
                    if (seller?.sales case final sales?) ...[
                      const SizedBox(height: 2),
                      Text(sales == 1 ? '1 confirmed sale' : '$sales confirmed sales', style: _text(context, 12, sub)),
                    ],
                  ],
                ])),
                const SizedBox(width: 9),
                Container(
                  foregroundDecoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: border)),
                  child: ClipOval(
                    child: seller?.avatarId != null
                        ? PrivateRemoteImage(id: seller!.avatarId!, size: _portraitSize)
                        : Container(
                            width: _portraitSize, height: _portraitSize,
                            color: soft, alignment: Alignment.center,
                            child: Text(initials, style: _text(context, 13, brand, weight: FontWeight.w600)),
                          ),
                  ),
                ),
              ]);
            },
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
          decoration: BoxDecoration(color: page, border: Border(top: BorderSide(color: border))),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _fact(context, Icons.event_outlined, 'Proposed meetup', offer.meeting, sub, ink),
            const SizedBox(height: 4),
            _fact(context, Icons.location_on_outlined, 'Meetup place', offer.place, sub, ink),
            const SizedBox(height: 4),
            _fact(context, Icons.event_available_outlined, 'Available from', offer.availability ?? 'Not specified', sub, ink),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(9, 8, 9, 9),
          child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
            Expanded(flex: 23, child: button(offer.busy ? 'Opening…' : 'Chat with seller', offer.onChat, primary: true)),
            if (offer.onDecline != null) ...[
              const SizedBox(width: 7),
              Expanded(flex: 20, child: button('Decline offer', offer.onDecline)),
            ],
          ]),
        ),
        if (offer.photos.length > 1) ...[
          Center(child: TextButton(
            onPressed: onTogglePhotos,
            style: TextButton.styleFrom(foregroundColor: brand),
            child: Text(expanded ? 'Hide additional photos' : 'More photos'),
          )),
          if (expanded)
            Padding(
              padding: const EdgeInsets.fromLTRB(9, 0, 9, 9),
              child: Wrap(spacing: 8, runSpacing: 8, children: offer.photos.skip(1).map(_itemPhoto).toList()),
            ),
        ],
      ]),
    );
  }

  Widget _fact(BuildContext context, IconData icon, String label, String value, Color sub, Color ink) =>
      Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        runSpacing: 4,
        children: [
          Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 13, color: sub),
            const SizedBox(width: 5),
            Flexible(child: Text(label, style: _text(context, 12, sub))),
          ]),
          Text(value, style: _text(context, 12, ink, weight: FontWeight.w600)),
        ],
      );
}
class _DealFact extends StatelessWidget {
  const _DealFact(this.asset, this.label, this.value);
  final String asset, label, value;
  TextStyle textStyle(BuildContext context, {bool label = false}) {
    final metrics = _dealMetrics(context);
    return BuyerTypography.homeStyle(context, metrics, size: label ? 10 : 11,
      color: label ? BuyerUiTokens.muted : BuyerUiTokens.text);
  }
  double minimumWidth(BuildContext context) {
    double measure(String text, TextStyle style) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
      )..layout();
      final width = painter.width;
      painter.dispose();
      return width;
    }
    final body = textStyle(context);
    var textWidth = measure(label, textStyle(context, label: true));
    for (final word in value.split(RegExp(r'\s+'))) {
      final width = measure(word, body);
      if (width > textWidth) textWidth = width;
    }
    if (value.contains('·')) {
      for (final segment in value.split('·')) {
        final width = measure(segment.trim(), body);
        if (width > textWidth) textWidth = width;
      }
    }
    // Give dates enough space to wrap over two readable lines.
    final halfValue = measure(value, body) / 2;
    if (halfValue > textWidth) textWidth = halfValue;
    return _dealMetrics(context).geometry(20) + textWidth.ceilToDouble() + 2;
  }
  @override
  Widget build(BuildContext context) => Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
    dealArtwork(asset, size: _dealMetrics(context).geometry(16)),
    SizedBox(width: _dealMetrics(context).geometry(4)),
    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: textStyle(context, label: true)),
      SizedBox(height: _dealMetrics(context).geometry(3)),
      Text(value, style: textStyle(context)),
    ])),
  ]);
}
