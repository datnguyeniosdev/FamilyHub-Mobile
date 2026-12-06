import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// What to do with one incoming SOS push.
enum SosAction { showAlert, showCancelled, ignore }

class SosPushDecision {
  const SosPushDecision(
    this.action, {
    this.threadId,
    this.requestId,
    this.helper = false,
  });
  final SosAction action;
  final String? threadId;
  final String? requestId;

  /// true when this is the "nearby helper" alert (different wording/permissions in the UI).
  final bool helper;
  static const ignore = SosPushDecision(SosAction.ignore);
}

/// Remembers the newest `seq` seen per SOS thread (survives app restarts).
abstract interface class SeqStore {
  int? get(String thread);
  Future<void> put(String thread, int seq);
}

class PrefsSeqStore implements SeqStore {
  PrefsSeqStore(this._p);
  final SharedPreferences _p;
  static const _key = 'fh.sosSeq';
  Map<String, dynamic> _read() =>
      jsonDecode(_p.getString(_key) ?? '{}') as Map<String, dynamic>;

  @override
  int? get(String thread) => (_read()[thread] as num?)?.toInt();

  @override
  Future<void> put(String thread, int seq) async {
    final m = _read()..[thread] = seq;
    if (m.length > 30) {
      // keep the 30 newest threads (largest seq)
      final keep = m.entries.toList()
        ..sort((a, b) => (b.value as num).compareTo(a.value as num));
      m
        ..clear()
        ..addEntries(keep.take(30));
    }
    await _p.setString(_key, jsonEncode(m));
  }
}

/// THE client rule that makes SOS notifications converge (docs: SOS_Cancel_Algorithm.md in the server repo):
/// per thread, only a message whose `seq` is greater than the newest one seen is applied. Duplicates, reordering and
/// late arrivals (an old alert that shows up after the cancel) are ignored, so the screen always matches the server.
class SosThreadTracker {
  SosThreadTracker(this._store);
  final SeqStore _store;

  Future<SosPushDecision> apply(Map<String, String> data) async {
    final thread = data['thread'];
    final seq = int.tryParse(data['seq'] ?? '');
    final category = data['category'];
    if (thread == null || !thread.startsWith('sos:') || seq == null)
      return SosPushDecision.ignore;
    final action = switch (category) {
      'emergency_request' || 'emergency_nearby' => SosAction.showAlert,
      'emergency_cancelled' => SosAction.showCancelled,
      _ => null,
    };
    if (action == null) return SosPushDecision.ignore;
    final seen = _store.get(thread);
    if (seen != null && seq <= seen) return SosPushDecision.ignore;
    await _store.put(thread, seq);
    return SosPushDecision(
      action,
      threadId: thread,
      requestId: data['request_id'],
      helper: category == 'emergency_nearby',
    );
  }
}

/// Draws the decision on the device. Implemented with local notifications once FCM is wired.
/// An alert is audible and high priority; a cancellation REPLACES it silently (same notification id, no sound).
abstract interface class SosAlertPresenter {
  Future<void> showAlert({
    required int notificationId,
    required String requestId,
    required bool helper,
  });
  Future<void> showCancelled({required int notificationId});
}

/// Stable notification id for a thread, so a later message replaces the earlier one instead of stacking.
int notificationIdForThread(String thread) {
  var h = 0x811c9dc5; // FNV-1a
  for (final c in thread.codeUnits) {
    h = ((h ^ c) * 0x01000193) & 0x7fffffff;
  }
  return h;
}

class RemoteSosHandler {
  RemoteSosHandler(this._tracker, this._presenter);
  final SosThreadTracker _tracker;
  final SosAlertPresenter _presenter;

  /// Entry point for a data message from FCM (foreground or background isolate).
  Future<void> onMessage(Map<String, String> data) async {
    final d = await _tracker.apply(data);
    final id = d.threadId == null ? 0 : notificationIdForThread(d.threadId!);
    switch (d.action) {
      case SosAction.showAlert:
        await _presenter.showAlert(
          notificationId: id,
          requestId: d.requestId ?? '',
          helper: d.helper,
        );
      case SosAction.showCancelled:
        await _presenter.showCancelled(notificationId: id);
      case SosAction.ignore:
        break;
    }
  }
}
