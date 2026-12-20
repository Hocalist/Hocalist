import '../../data/phase2/meetings/meeting_codecs.dart';

/// A read that began before a successful response can return an older revision.
/// Preserve newer snapshots only for meetings present in this participant read.
List<MeetingView> newestConversationMeetings(
  List<MeetingView> read,
  Iterable<MeetingView> known,
) {
  final latest = {for (final meeting in read) meeting.meetingId: meeting};
  for (final meeting in known) {
    final current = latest[meeting.meetingId];
    if (current != null && current.conversationId == meeting.conversationId &&
        meeting.revision > current.revision) {
      latest[meeting.meetingId] = meeting;
    }
  }
  return latest.values.toList(growable: false);
}

/// Expired unconfirmed appointments are shown in Past meetings. A past
/// appointment is never evidence of purchase completion.
class ConversationDealGroups {
  ConversationDealGroups(List<MeetingView> meetings, Set<String>? completed,
      {Set<String> closedRequests = const {}, DateTime? now}) {
    final asOf = now ?? DateTime.now();
    active = List.unmodifiable(
      meetings.where(
        (meeting) =>
            !closedRequests.contains(meeting.requestId) && !meeting.isCancelled &&
            !meeting.isPastAcceptedAt(asOf) &&
            !(completed?.contains(meeting.meetingId) ?? false),
      ),
    );
    previous = completed == null && closedRequests.isEmpty
        ? null
        : List.unmodifiable(
            meetings.where(
              (meeting) =>
                  closedRequests.contains(meeting.requestId) || meeting.isCancelled || (completed?.contains(meeting.meetingId) ?? false),
            ),
          );
  }
  late final List<MeetingView> active;
  late final List<MeetingView>? previous;
}
