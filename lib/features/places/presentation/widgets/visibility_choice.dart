import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_theme_constant.dart';
import '../../../../core/widgets/base.dart';
import '../../../../l10n/gen/app_localizations.dart';
import '../../../auth/presentation/auth_text.dart';
import '../../../family/presentation/family_controller.dart';
import '../../domain/place.dart';
import '../../domain/saver.dart';
import '../places_controller.dart';
import '../save_prefs.dart';

/// Who sees a save: Everyone / Family / Only me, and under Everyone a "Show my name" switch (off = anonymous).
/// [onChanged] gets the anonymous flag only under Everyone (null otherwise: the server keeps it).
class VisibilityChoice extends StatelessWidget {
  const VisibilityChoice({
    super.key,
    required this.value,
    required this.anonymous,
    required this.inFamily,
    required this.onChanged,
  });

  final SaveVisibility value;
  final bool anonymous;
  final bool inFamily;

  /// Throws when the server said no: the choice shows the error and remembers nothing.
  final Future<void> Function(SaveVisibility v, bool? anonymous) onChanged;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final nb = Notebook.of(context);
    final messenger = ScaffoldMessenger.of(context);
    // True when the change went through.
    Future<bool> apply(SaveVisibility v, bool? a) async {
      try {
        await onChanged(v, a);
        return true;
      } catch (e) {
        messenger.showSnackBar(SnackBar(content: Text(errorText(l, e))));
        return false;
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: double.infinity,
          child: SegmentedButton<SaveVisibility>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(
                value: SaveVisibility.public,
                label: Text(l.visibilityEveryone),
              ),
              ButtonSegment(
                value: SaveVisibility.family,
                label: Text(l.visibilityFamily),
                enabled: inFamily,
              ),
              ButtonSegment(
                value: SaveVisibility.private,
                label: Text(l.visibilityOnlyMe),
              ),
            ],
            selected: {value},
            onSelectionChanged: (s) => apply(
              s.first,
              s.first == SaveVisibility.public ? anonymous : null,
            ),
          ),
        ),
        if (!inFamily)
          Padding(
            padding: const EdgeInsets.only(top: spaceXs),
            child: Text(
              l.visibilityFamilyHint,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: nb.inkSoft),
            ),
          ),
        if (value == SaveVisibility.public)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l.visibilityShowName),
            value: !anonymous,
            onChanged: (show) async {
              if (await apply(SaveVisibility.public, !show)) {
                rememberAnonymous(
                  await SharedPreferences.getInstance(),
                  'save',
                  !show,
                );
              }
            },
          ),
      ],
    );
  }
}

/// The choice for one saved place, live from the book (the sheet behind a first-save note's Change).
class SaveChoiceSheet extends StatelessWidget {
  const SaveChoiceSheet({
    super.key,
    required this.places,
    required this.id,
    required this.inFamily,
  });

  final PlacesController places;
  final String id;
  final bool inFamily;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: places,
      builder: (context, _) {
        final Place? p = places.places.where((p) => p.id == id).firstOrNull;
        if (p == null) return const SizedBox.shrink();
        return ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(spaceM, 0, spaceM, spaceM),
          children: [
            Text(
              l.visibilityTitle,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: spaceS),
            VisibilityChoice(
              value: p.visibility,
              anonymous: p.anonymous,
              inFamily: inFamily,
              onChanged: (v, a) => places.setVisibility(id, v, anonymous: a),
            ),
          ],
        );
      },
    );
  }
}

/// A save the user makes from the app: [save] gets their remembered "Show my name" switch (sent with visibility
/// public). The first save ever then says who sees it, with Change. A failed save throws and shows nothing.
/// [savedText] = a plain "saved" snackbar, for a caller that wants one when the note is not due.
Future<Place> saveAsMine(
  BuildContext context,
  Future<Place> Function(bool anonymous) save, {
  String? savedText,
}) async {
  // Everything off the context before the first await: the sheet that started the save may be gone by the end.
  final l = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final page = Navigator.of(context, rootNavigator: true).overlay!.context;
  final places = context.read<PlacesController>();
  final inFamily = context.read<FamilyController?>()?.inFamily ?? false;
  final prefs = await SharedPreferences.getInstance();
  final anonymous = lastAnonymous(prefs, 'save');
  final place = await save(anonymous);
  // The server ignores visibility on a re-save, so what it returned decides: only a public save has a note to give.
  if (place.visibility == SaveVisibility.public &&
      prefs.getBool(firstNoteKey) != true) {
    await prefs.setBool(firstNoteKey, true);
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          place.anonymous ? l.saveFirstNoteAnonymous : l.saveFirstNote,
        ),
        duration: const Duration(seconds: 8),
        action: SnackBarAction(
          label: l.saveFirstNoteChange,
          onPressed: () => showBaseSheet<void>(
            page,
            builder: (_) => SaveChoiceSheet(
              places: places,
              id: place.id,
              inFamily: inFamily,
            ),
          ),
        ),
      ),
    );
  } else if (savedText != null) {
    messenger.showSnackBar(SnackBar(content: Text(savedText)));
  }
  return place;
}
