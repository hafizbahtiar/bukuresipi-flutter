import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../core/router/base_page_transitions.dart';
import '../../../../core/theme/app_theme_constant.dart';
import '../../../../core/widgets/base.dart';
import '../../../../core/widgets/notebook.dart' show NotebookTitle;
import '../../../../l10n/gen/app_localizations.dart';
import '../../../auth/presentation/auth_text.dart';
import '../../domain/place.dart';
import '../places_controller.dart';
import '../widgets/cover_picker_sheet.dart';
import '../widgets/jakim_check.dart';
import '../widgets/place_category.dart';

/// Owner: edit mode of the main place (shared by every user): its name, category + type and (food only) cuisine and
/// halal (the quoted claim read only, JAKIM checked here). Branches have their own page.
class PlaceEditPage extends StatefulWidget {
  const PlaceEditPage({super.key, required this.restaurant});

  final PlaceRestaurant restaurant;

  /// The standard page transition, not the book flip (as the branch pages).
  static Future<void> open(BuildContext context, PlaceRestaurant r) =>
      Navigator.of(context)
          .push(standardRoute<void>((_) => PlaceEditPage(restaurant: r)));

  @override
  State<PlaceEditPage> createState() => _PlaceEditPageState();
}

class _PlaceEditPageState extends State<PlaceEditPage> {
  late final _name = TextEditingController(text: widget.restaurant.name);
  late final _cuisine = TextEditingController(
    text: widget.restaurant.cuisine ?? '',
  );
  late String _category = widget.restaurant.category;
  late String? _subcategory = widget.restaurant.subcategory;
  bool _saving = false;
  bool _tried = false;

  /// The cover picked here; applied by Save (null = unchanged).
  CoverChoice? _cover;

  /// An AI photo URL, selected for review and applied with the rest of the form on Save.
  String? _coverAiUrl;

  bool _dirty() {
    final r = widget.restaurant;
    return !_saving &&
        (_name.text.trim() != r.name.trim() ||
            _cuisine.text.trim() != (r.cuisine ?? '').trim() ||
            _category != r.category ||
            _subcategory != r.subcategory ||
            _cover != null ||
            _coverAiUrl != null);
  }

  Future<void> _pickCategory() async {
    final l = AppLocalizations.of(context);
    final picked = await showBasePicker<String>(
      context,
      title: l.placeCategory,
      options: PlaceRestaurant.categories.keys.toList(),
      selected: _category,
      label: (c) => placeCategoryLabel(l, c),
      search: false,
    );
    // Another category: the old type belongs to the old one.
    if (picked != null && picked != _category) {
      setState(() {
        _category = picked;
        _subcategory = null;
      });
    }
  }

  Future<void> _pickSubcategory() async {
    final l = AppLocalizations.of(context);
    final picked = await showBasePicker<String>(
      context,
      title: l.placeSubcategory,
      // '' = not set.
      options: ['', ...?PlaceRestaurant.categories[_category]],
      selected: _subcategory ?? '',
      label: (s) => placeSubcategoryLabel(l, s),
      search: false,
    );
    if (picked != null) {
      setState(() => _subcategory = picked.isEmpty ? null : picked);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _cuisine.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _tried = true);
      return;
    }
    final cuisine = _cuisine.text.trim();
    setState(() => _saving = true);
    final places = context.read<PlacesController>();
    try {
      await places.updateRestaurant(
        widget.restaurant.id,
        name: name,
        category: _category,
        subcategory: _subcategory,
        // Cuisine is for food: another category clears it.
        cuisine: cuisine.isEmpty || !_food ? null : cuisine,
      );
      try {
        if (_coverAiUrl != null) {
          await places.setRestaurantCoverUrl(
            widget.restaurant.id,
            _coverAiUrl!,
          );
        } else {
          switch (_cover) {
            case (cover: _, path: final path?):
              await places.uploadRestaurantCover(widget.restaurant.id, path);
            case (cover: final cover, path: null):
              await places.setRestaurantCover(widget.restaurant.id, cover);
            case null:
          }
        }
      } catch (_) {
        if (!mounted) return;
        // The place details were saved. Close now so Save cannot submit them twice.
        messenger.showSnackBar(SnackBar(content: Text(l.placeCoverSaveFailed)));
        if (mounted && isOnTop(context)) nav.pop();
        return;
      }
      if (!mounted) return;
      messenger.showSnackBar(SnackBar(content: Text(l.placeSaved)));
      if (mounted && isOnTop(context)) nav.pop();
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(errorText(l, e))));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  bool get _food =>
      PlaceRestaurant(id: '', name: '', category: _category).isFood;

  /// A read-only field that opens a picker (no typing a value the server does not know).
  Widget _pickerField({
    required Key key,
    required String label,
    required IconData icon,
    required String value,
    required VoidCallback onTap,
  }) => InkWell(
    key: key,
    onTap: onTap,
    child: InputDecorator(
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon),
        suffixIcon: const Icon(Icons.arrow_drop_down),
      ),
      child: Text(value),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return UnsavedGuard(
      dirty: _dirty,
      fields: [_name, _cuisine],
      child: Scaffold(
        appBar: AppBar(
          toolbarHeight: 76,
          title: NotebookTitle(l.placeEdit),
          bottom: OwnerStrip(l.ownerEditsEveryone),
          actions: [
            _saving
                ? const Padding(
                    padding: EdgeInsets.all(spaceM),
                    child: SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                : IconButton(
                    key: const ValueKey('place-save'),
                    tooltip: l.saveForEveryone,
                    icon: const Icon(Icons.check),
                    onPressed: _save,
                  ),
          ],
        ),
        // The standard segments (as the place page): Place, and Halal for a food place.
        body: EditTabs(
          sections: [
            DetailSection(
              id: 'place-edit-tab-details',
              label: l.placeEditTabDetails,
              rows: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(spaceM, 0, spaceM, spaceM),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      PlaceCoverField(
                        restaurantId: widget.restaurant.id,
                        choice: _cover,
                        aiUrl: _coverAiUrl,
                        onChanged: (c) => setState(() => _cover = c),
                        onAiUrlChanged: (url) => setState(() {
                          _coverAiUrl = url;
                          if (url != null) _cover = null;
                        }),
                      ),
                      const SizedBox(height: spaceM),
                      InfoCard(
                        text: l.placeEditShared,
                        icon: Icons.groups_outlined,
                      ),
                      const SizedBox(height: spaceM),
                      TextField(
                        key: const ValueKey('place-name'),
                        controller: _name,
                        textCapitalization: TextCapitalization.words,
                        textInputAction: TextInputAction.next,
                        maxLength: 120,
                        onChanged: (_) {
                          if (_tried) setState(() {});
                        },
                        decoration: InputDecoration(
                          labelText: l.placeName,
                          errorText: _tried && _name.text.trim().isEmpty
                              ? l.placeNameRequired
                              : null,
                        ),
                      ),
                      const SizedBox(height: spaceS),
                      _pickerField(
                        key: const ValueKey('place-category'),
                        label: l.placeCategory,
                        icon: placeCategoryIcon(_category),
                        value: placeCategoryLabel(l, _category),
                        onTap: _pickCategory,
                      ),
                      if (PlaceRestaurant.categories[_category]?.isNotEmpty ??
                          false) ...[
                        const SizedBox(height: spaceM),
                        _pickerField(
                          key: const ValueKey('place-subcategory'),
                          label: l.placeSubcategory,
                          icon: placeCategoryIcon(_category, _subcategory),
                          value: placeSubcategoryLabel(l, _subcategory ?? ''),
                          onTap: _pickSubcategory,
                        ),
                      ],
                      const SizedBox(height: spaceM),
                      if (_food)
                        TextField(
                          key: const ValueKey('place-cuisine'),
                          controller: _cuisine,
                          textCapitalization: TextCapitalization.sentences,
                          textInputAction: TextInputAction.done,
                          maxLength: 100,
                          onSubmitted: (_) => _save(),
                          decoration: InputDecoration(
                            labelText: l.placeCuisine,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            if (_food)
              DetailSection(
                id: 'place-edit-tab-halal',
                label: l.halalEditTitle,
                rows: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: spaceM),
                    child: PlaceHalalEditor(restaurant: widget.restaurant),
                  ),
                ],
              ),
            if (_food)
              DetailSection(
                id: 'place-edit-tab-company',
                label: l.companyTab,
                rows: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: spaceM),
                    child: PlaceCompanyPanel(placeId: widget.restaurant.id),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
