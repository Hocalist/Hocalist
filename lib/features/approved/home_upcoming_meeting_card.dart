import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../components/hocalist_motion.dart';
import '../../data/phase2/meetings/meeting_codecs.dart';
import '../../domain/phase2/offers.dart';
import '../../theme/adaptive_palette.dart';
import '../../theme/buyer_ui_foundation.dart';
import '../media/listing_image_placeholder.dart';
import '../media/private_remote_image.dart';
import 'buyer_deal_card.dart';
import 'offers_chat_pages.dart' show BuyerOfferView;

bool homeMeetupNeedsReview(MeetingView meeting, String? viewerUserId) {
  final otherUserId = switch (viewerUserId) {
    final id? when id == meeting.buyerUserId => meeting.sellerUserId,
    final id? when id == meeting.sellerUserId => meeting.buyerUserId,
    _ => null,
  };
  return meeting.purchaseSelected &&
      !meeting.isCancelled &&
      meeting.hasAcceptedSchedule &&
      otherUserId != null &&
      meeting.pendingSchedule?.proposedByUserId == otherUserId;
}

enum _MeetupMotionEvent { proposal, accepted, declined }

/// Holds one-time feedback across Home and Meeting Details navigation.
class HomeMeetupMotion {
  final _seenProposals = <(String, String, int)>{};
  ({String user, String meeting, int revision, bool accepted})? _decision;

  void recordDecision(
    String user,
    MeetingView meeting, {
    required bool accepted,
  }) {
    _decision = (
      user: user,
      meeting: meeting.meetingId,
      revision: meeting.revision,
      accepted: accepted,
    );
  }

  bool _firstProposal(String user, MeetingView meeting) => _seenProposals.add((
    user,
    meeting.meetingId,
    meeting.pendingSchedule!.sequence,
  ));

  bool? _takeDecision(String user, MeetingView meeting) {
    final decision = _decision;
    if (decision == null ||
        decision.user != user ||
        decision.meeting != meeting.meetingId ||
        decision.revision != meeting.revision ||
        meeting.hasPendingSchedule) {
      return null;
    }
    _decision = null;
    return decision.accepted;
  }
}

class HomeUpcomingMeetingCard extends StatefulWidget {
  const HomeUpcomingMeetingCard({
    super.key,
    required this.meeting,
    this.viewerUserId,
    this.offer,
    this.onOpen,
    this.motion,
  });

  final MeetingView meeting;
  final String? viewerUserId;
  final Offer? offer;
  final VoidCallback? onOpen;
  final HomeMeetupMotion? motion;

  @override
  State<HomeUpcomingMeetingCard> createState() =>
      _HomeUpcomingMeetingCardState();
}

class _HomeUpcomingMeetingCardState extends State<HomeUpcomingMeetingCard>
    with SingleTickerProviderStateMixin {
  late final _animation = AnimationController(vsync: this, value: 1);
  _MeetupMotionEvent? _event;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _updateMotion();
  }

  @override
  void didUpdateWidget(HomeUpcomingMeetingCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    _updateMotion();
  }

  void _updateMotion() {
    final motion = widget.motion;
    final viewer = widget.viewerUserId;
    if (motion == null || viewer == null) return;
    final meeting = widget.meeting;
    final decision = motion._takeDecision(viewer, meeting);
    final newProposal =
        decision == null &&
        widget.onOpen != null &&
        homeMeetupNeedsReview(meeting, viewer) &&
        motion._firstProposal(viewer, meeting);
    if (decision == null && !newProposal) return;
    final reduced = HocalistMotion.reduced(context);
    if (decision != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Scrollable.ensureVisible(context, alignment: .35);
      });
    }
    _event = newProposal
        ? _MeetupMotionEvent.proposal
        : decision == true
        ? _MeetupMotionEvent.accepted
        : _MeetupMotionEvent.declined;
    _animation.duration = Duration(milliseconds: newProposal ? 390 : 780);
    if (reduced) {
      _animation.value = 1;
    } else {
      _animation.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _animation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _animation,
    builder: (context, _) => _buildCard(context),
  );

  Widget _buildCard(BuildContext context) {
    const months = [
      'JAN',
      'FEB',
      'MAR',
      'APR',
      'MAY',
      'JUN',
      'JUL',
      'AUG',
      'SEP',
      'OCT',
      'NOV',
      'DEC',
    ];
    final meeting = widget.meeting;
    final offer = widget.offer;
    final schedule = meeting.acceptedSchedule ?? meeting.pendingSchedule;
    final needsReview =
        widget.onOpen != null &&
        homeMeetupNeedsReview(meeting, widget.viewerUserId);
    final progress = HocalistMotion.reduced(context) ? 1.0 : _animation.value;
    final settle = Curves.easeOutCubic.transform(
      (progress * 2).clamp(0.0, 1.0).toDouble(),
    );
    final tint = _event == _MeetupMotionEvent.proposal && needsReview
        ? settle
        : _event != null &&
              _event != _MeetupMotionEvent.proposal &&
              !needsReview
        ? 1 - settle
        : needsReview
        ? 1.0
        : 0.0;
    final showCheck =
        _event == _MeetupMotionEvent.accepted && progress < 1 && !needsReview;
    final terms = offer?.acceptedRevision?.terms ?? offer?.latestRevision.terms;
    final photoId = terms?.imageMediaIds.firstOrNull;
    final title =
        meeting.offerSummary?.title ?? offer?.requestTitle ?? 'Meeting';
    final localizations = MaterialLocalizations.of(context);
    final date = schedule?.date;
    final time = schedule == null
        ? 'Time to be confirmed'
        : localizations.formatTimeOfDay(
            TimeOfDay(
              hour: schedule.startTime.hour,
              minute: schedule.startTime.minute,
            ),
            alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
          );
    final place = BuyerOfferView.formatPlaceLabel(
      address: schedule?.placeAddress,
      label: schedule?.placeLabel,
    );
    final timeStyle = dealText(context, 14, bold: true).copyWith(height: 1.22);
    final titleStyle = dealText(context, 14, bold: true).copyWith(height: 1.22);
    final placeStyle = dealText(context, 12).copyWith(height: 1.22);
    final textScaler = MediaQuery.textScalerOf(context);
    final detailsHeight =
        1.22 *
            (textScaler.scale(timeStyle.fontSize!) +
                textScaler.scale(titleStyle.fontSize!) +
                2 * textScaler.scale(placeStyle.fontSize!)) +
        10;
    final side = MediaQuery.sizeOf(context).width < 340 ? 54.0 : 62.0;
    final actionColor = HocalistPalette.text(context, BuyerUiTokens.action);
    final image = ClipRRect(
      key: ValueKey('upcoming-meeting-photo-${meeting.meetingId}'),
      borderRadius: BorderRadius.circular(8),
      child: photoId == null
          ? ListingImagePlaceholder(size: side)
          : PrivateRemoteImage(
              id: photoId,
              size: side,
              dashboardThumbnail: true,
              previewOnTap: false,
            ),
    );
    return Material(
      color: Color.lerp(
        HocalistPalette.surface(context, Colors.white),
        HocalistPalette.surface(context, const Color(0xfffff6e8)),
        tint,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: Color.lerp(
            HocalistPalette.border(context, const Color(0xffdcd8f2)),
            HocalistPalette.border(context, const Color(0xffefbd62)),
            tint,
          )!,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: widget.onOpen,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          child: SizedBox(
            height: math.max(side + 4, detailsHeight),
            child: Row(
              spacing: 10,
              children: [
                Container(
                  width: side,
                  height: side + 4,
                  padding: const EdgeInsets.all(5),
                  decoration: BoxDecoration(
                    color: HocalistPalette.surface(
                      context,
                      BuyerUiTokens.softSurface,
                    ),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Semantics(
                    label: date == null
                        ? 'Date to be confirmed'
                        : localizations.formatFullDate(
                            DateTime(date.year, date.month, date.day),
                          ),
                    excludeSemantics: true,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (date != null)
                            Text(
                              months[date.month - 1],
                              style: dealText(
                                context,
                                11,
                                bold: true,
                                color: actionColor,
                              ),
                            ),
                          Text(
                            date?.day.toString().padLeft(2, '0') ?? '—',
                            style: dealText(
                              context,
                              26,
                              bold: true,
                              color: actionColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 3,
                    children: [
                      Transform.translate(
                        offset: Offset(0, showCheck ? 7 * (1 - settle) : 0),
                        child: Row(
                          spacing: 5,
                          children: [
                            Flexible(
                              child: Text(
                                time,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: timeStyle,
                              ),
                            ),
                            if (showCheck)
                              Opacity(
                                opacity: ((1 - progress) * 4)
                                    .clamp(0.0, 1.0)
                                    .toDouble(),
                                child: Icon(
                                  Icons.check_circle_outline,
                                  size: 15,
                                  color: HocalistPalette.text(
                                    context,
                                    const Color(0xff08715f),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      Text(
                        title,
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.fade,
                        style: titleStyle,
                      ),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 4,
                        children: [
                          Icon(
                            Icons.location_on_outlined,
                            size: 15,
                            color: actionColor,
                          ),
                          Expanded(
                            child: Text(
                              place,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: placeStyle,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (needsReview)
                  Opacity(
                    opacity: _event == _MeetupMotionEvent.proposal ? settle : 1,
                    child: SizedBox(
                      width: side + 12,
                      height: 44,
                      child: FilledButton(
                        key: ValueKey(
                          'upcoming-meeting-review-${meeting.meetingId}',
                        ),
                        onPressed: widget.onOpen,
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xff101c54),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 3,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        child: const FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            'Review\nchange',
                            semanticsLabel: 'Review change',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              height: 1.12,
                            ),
                          ),
                        ),
                      ),
                    ),
                  )
                else
                  image,
              ],
            ),
          ),
        ),
      ),
    );
  }
}
