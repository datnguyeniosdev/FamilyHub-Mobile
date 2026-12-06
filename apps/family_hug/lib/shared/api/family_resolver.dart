import 'api_client.dart';

final _uuid = RegExp(
  r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
);

/// The app's SelectedFamily starts as a demo slug ('nguyen'). Against the server only real ids are valid, so any
/// non-UUID means "the user's first family". Cached per sign-in; call [reset] on sign-out.
class FamilyResolver {
  FamilyResolver(this._api);
  final ApiClient _api;
  String? _first;

  Future<String> resolve(String id) async {
    if (_uuid.hasMatch(id)) return id;
    if (_first != null) return _first!;
    final j = (await _api.get('/families'))!;
    final list = (j['families'] as List).cast<Map<String, dynamic>>();
    if (list.isEmpty) throw const ApiException(404, 'NOT_FOUND');
    return _first = list.first['id'] as String;
  }

  void reset() => _first = null;
}
