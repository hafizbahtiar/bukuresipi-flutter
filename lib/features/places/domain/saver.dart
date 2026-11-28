/// Who sees a save: everyone, the family, or only its owner. The wire value is [name].
enum SaveVisibility {
  public,
  family,
  private;

  String get wire => name;

  /// An unknown or missing value is the safe middle: family.
  static SaveVisibility fromWire(Object? v) => values.firstWhere(
    (e) => e.name == v,
    orElse: () => SaveVisibility.family,
  );
}

/// One Everyone save of a place (GET /places/:placeId/saved-by). An anonymous other is already masked by the
/// server (name `sa***h`, no [avatar]).
class Saver {
  const Saver({
    required this.saveId,
    required this.name,
    required this.anonymous,
    required this.mine,
    this.avatar,
    this.note,
    this.userId,
  });

  final String saveId;

  /// The saver's public user id (what the avatar route takes); null when the row is masked.
  final String? userId;
  final String name;
  final String? avatar;
  final String? note;
  final bool anonymous;
  final bool mine;
}

/// [count] = every save of the place (any level); [savers] = only the Everyone ones, newest first.
class SaversPage {
  const SaversPage({required this.count, required this.savers, this.next});

  final int count;
  final List<Saver> savers;
  final String? next;
}
