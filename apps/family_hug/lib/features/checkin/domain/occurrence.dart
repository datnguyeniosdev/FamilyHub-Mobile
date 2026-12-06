import 'package:design_system/design_system.dart';

enum OccurrenceStatus { pending, confirmed, expired, cancelled, notDue }

/// One scheduled ask (BR-03). Every due time yields its own id; confirming twice is harmless.
class Occurrence {
  const Occurrence({
    required this.id,
    required this.question,
    required this.actionLabel,
    required this.recipients,
    required this.status,
    this.confirmedAt,
    this.dueLabel,
    this.icon = AppIcon.heart,
  });
  final String id;
  final String question;
  final String actionLabel;
  final List<String> recipients;
  final OccurrenceStatus status;

  /// Server receive time. Never set from the device clock (BR-04).
  final DateTime? confirmedAt;

  /// When a [OccurrenceStatus.notDue] request opens, e.g. "13:00".
  final String? dueLabel;

  /// The routine's own glyph (registry `routine.*`), shown on the hero button. Daily check-in = heart.
  final AppIcon icon;
}
