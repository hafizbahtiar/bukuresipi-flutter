import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:google_mlkit_document_scanner/google_mlkit_document_scanner.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/utils/image_fit.dart';
import '../../../core/utils/lost_photo.dart';
import '../../../core/theme/app_theme_constant.dart';
import '../../../core/widgets/base.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../../auth/presentation/auth_text.dart';
import '../../receipts/domain/receipts_repository.dart';
import '../../receipts/presentation/pages/meal_page.dart';
import '../../recipes/domain/recipe.dart';
import '../../recipes/presentation/pages/recipe_edit_page.dart';
import '../../shares/presentation/share_intake.dart';
import 'pages/home_page.dart';

/// The bottom bar's "+": every way to add something, in one sheet. Paste a link, Receipt and Meal go on to their next
/// step in that same sheet ([SheetSwitcher]), never a second one. A link and a screenshot go through the same intake
/// as the phone's share sheet; a receipt is uploaded and opened; a meal photo is estimated, and once saved the day's
/// calories show; a typed recipe opens the editor. [step] opens it on that row's next step ('receipt').
Future<void> showAddSheet(BuildContext context, {String? step}) async {
  final pick = await showBaseSheet<_Pick>(
    context,
    builder: (_) => _AddSheet(step: step),
  );
  if (pick == null || !context.mounted) return;
  switch (pick) {
    case (kind: 'link', value: final String link):
      context.read<ShareIntake>().add(Incoming.text(link));
    case (kind: 'screenshot', value: _):
      final image = await pickScreenshot();
      if (image != null && context.mounted) {
        context.read<ShareIntake>().add(Incoming.image(image.path));
      }
    case (kind: 'receipt', value: final ImageSource source):
      await _addReceipt(context, source);
    case (kind: 'meal', value: final ImageSource source):
      await _addMeal(context, source);
    case (kind: 'recipe', value: _):
      final saved = await Navigator.of(context).push<RecipeDetail>(
        MaterialPageRoute(builder: (_) => const RecipeEditPage()),
      );
      if (saved != null && context.mounted) {
        unawaited(context.push('/recipes/${saved.id}'));
      }
  }
}

/// What the sheet closed with: the row, and its link or photo source.
typedef _Pick = ({String kind, Object? value});

/// The menu, then (in the same sheet) the link field or camera/photos. The sheet owns the link field, so it lives
/// until the sheet has finished closing.
class _AddSheet extends StatefulWidget {
  const _AddSheet({this.step});

  final String? step;

  @override
  State<_AddSheet> createState() => _AddSheetState();
}

class _AddSheetState extends State<_AddSheet> {
  /// null = the menu; 'link', 'receipt' or 'meal' = that row's next step.
  late String? _step = widget.step;

  /// false = Back to the menu (the steps slide the other way).
  bool _forward = true;

  void _go(String? step) => setState(() {
    _forward = step != null;
    _step = step;
  });
  final _field = TextEditingController();

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  void _close(String kind, [Object? value]) =>
      Navigator.pop<_Pick>(context, (kind: kind, value: value));

  Future<void> _paste() async {
    final text = (await Clipboard.getData(Clipboard.kTextPlain))?.text?.trim();
    if (text != null && text.isNotEmpty && mounted) {
      setState(() => _field.text = text);
    }
  }

  void _addLink() {
    final link = _field.text.trim();
    if (link.isNotEmpty) _close('link', link);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return SheetSwitcher(
      forward: _forward,
      child: switch (_step) {
        null => _menu(l),
        'link' => _link(l),
        final step => Column(
          key: ValueKey('add-step-$step'),
          mainAxisSize: MainAxisSize.min,
          children: [
            SheetStepTitle(
              title: step == 'meal' ? l.addMeal : l.addReceipt,
              onBack: () => _go(null),
            ),
            PhotoSourceTiles(
              camera: step == 'meal' ? l.mealSnap : l.receiptSnap,
              onPick: (source) => _close(step, source),
            ),
          ],
        ),
      },
    );
  }

  Widget _menu(AppLocalizations l) => ListView(
    key: const ValueKey('add-step-menu'),
    shrinkWrap: true, // as tall as its rows; scrolls on a small screen
    padding: EdgeInsets.zero,
    children: [
      Padding(
        padding: const EdgeInsets.only(bottom: spaceXs),
        child: Center(
          child: Text(
            l.addTitle,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
      ),
      for (final (key, icon, title, hint, next) in [
        ('link', Icons.link, l.addLink, l.addLinkHint, true),
        (
          'screenshot',
          Icons.image_outlined,
          l.addScreenshot,
          l.addScreenshotHint,
          false,
        ),
        (
          'receipt',
          Icons.receipt_long_outlined,
          l.addReceipt,
          l.addReceiptHint,
          true,
        ),
        ('meal', Icons.restaurant_outlined, l.addMeal, l.addMealHint, true),
        ('recipe', Icons.edit_note, l.addRecipe, l.addRecipeHint, false),
      ])
        ListTile(
          key: ValueKey('add-$key'),
          leading: Icon(icon),
          title: Text(title),
          subtitle: Text(hint),
          onTap: () => next ? _go(key) : _close(key),
        ),
    ],
  );

  Widget _link(AppLocalizations l) {
    final material = MaterialLocalizations.of(context);
    return Column(
      key: const ValueKey('add-step-link'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetStepTitle(title: l.addLink, onBack: () => _go(null)),
        Padding(
          padding: const EdgeInsets.fromLTRB(spaceM, spaceS, spaceM, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                key: const ValueKey('add-link-field'),
                controller: _field,
                autofocus: true,
                keyboardType: TextInputType.url,
                textInputAction: TextInputAction.go,
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) => _addLink(),
                decoration: InputDecoration(
                  labelText: l.linkFieldLabel,
                  helperText: l.addLinkHint,
                  helperMaxLines: 2,
                  prefixIcon: const Icon(Icons.link, size: 20),
                  suffixIcon: TextButton.icon(
                    key: const ValueKey('add-link-paste'),
                    onPressed: _paste,
                    icon: const Icon(Icons.content_paste, size: 18),
                    label: Text(material.pasteButtonLabel),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: Text(material.cancelButtonLabel),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      key: const ValueKey('add-link-submit'),
                      onPressed: _field.text.trim().isEmpty ? null : _addLink,
                      child: Text(l.linkAdd),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

Future<void> _addReceipt(BuildContext context, ImageSource source) async {
  final upload = _uploadReceipt(context);
  final path = source == ImageSource.camera
      ? await _scan()
      : (await _pick(ImageSource.gallery))?.path;
  if (path != null) await upload(path);
}

/// Uploads the receipt photo (says so meanwhile) and opens it; failed = asks to send the same photo again. Takes what it needs from [context] now: the photo may come later.
Future<void> Function(String path) _uploadReceipt(BuildContext context) {
  final l = AppLocalizations.of(context);
  final repo = context.read<ReceiptsRepository>();
  final messenger = ScaffoldMessenger.of(context);
  final router = GoRouter.of(context);
  return (path) async {
    while (true) {
      messenger.showSnackBar(
        SnackBar(
          duration: const Duration(minutes: 5), // hidden when the upload ends
          content: Text(l.receiptSending),
        ),
      );
      try {
        final id = await repo.upload(path);
        messenger.hideCurrentSnackBar();
        unawaited(router.push('/receipts/$id', extra: path));
        return;
      } catch (e) {
        messenger.hideCurrentSnackBar();
        if (ApiException.from(e) case ApiException(
          code: 'duplicate_receipt',
          data: {'existingId': final String had},
        )) {
          messenger.showSnackBar(SnackBar(content: Text(errorText(l, e))));
          unawaited(router.push('/receipts/$had'));
          return;
        }
        final status = ApiException.from(e).status;
        final page = router.routerDelegate.navigatorKey.currentContext;
        // A refusal (the day's limit, not a photo) stays refused; anything else may pass with the same photo.
        final passing = status == null || status == 429 || status >= 500;
        if (page == null ||
            !page.mounted ||
            !passing ||
            ApiException.from(e).code == 'receipt_limit') {
          messenger.showSnackBar(SnackBar(content: Text(errorText(l, e))));
          return;
        }
        if (!await showBaseDialog(
          page,
          title: l.receiptNotSent,
          message: errorText(l, e),
          confirmLabel: l.tryAgain,
        )) {
          return;
        }
      }
    }
  };
}

/// The estimate page for the photo; a saved meal lands on the Calories side, reloaded.
Future<void> _addMeal(BuildContext context, ImageSource source) async {
  // 1600 px is plenty to tell dishes apart and keeps the upload small.
  final picked = source == ImageSource.camera
      ? await takePhoto('meal', maxSide: 1600, quality: photoQuality)
      : await ImagePicker().pickImage(
          source: source,
          maxWidth: 1600,
          maxHeight: 1600,
          imageQuality: photoQuality,
        );
  if (picked == null || !context.mounted) return;
  await _openMeal(context, picked.path);
}

Future<void> _openMeal(BuildContext context, String path) async {
  final saved = await Navigator.of(context)
      .push<bool>(MaterialPageRoute(builder: (_) => MealPage(path: path)));
  if (saved == true && context.mounted) {
    context.go('/', extra: HomePage.caloriesTab);
  }
}

/// Home's start: a photo the camera took for a meal or a receipt while Android closed the app (a phone short of
/// memory) carries on where it was going, instead of being lost.
Future<void> recoverLostPhoto(BuildContext context) async {
  final lost = await lostPhoto();
  if (lost == null || !context.mounted) return;
  switch (lost.purpose) {
    case 'meal':
      await _openMeal(context, lost.path);
    case 'receipt':
      await _uploadReceipt(context)(lost.path);
  }
}

// 2000 px keeps small print readable and the upload under the 3 MB cap (image_fit.dart).
Future<XFile?> _camera() =>
    takePhoto('receipt', maxSide: 2000, quality: photoQuality);

Future<XFile?> _pick(ImageSource source) => ImagePicker().pickImage(
  source: source,
  maxWidth: 2000,
  maxHeight: 2000,
  imageQuality: photoQuality,
);

/// The phone's document scanner (Android, Google Play services): finds the receipt's edges, crops and
/// straightens it, so less background reaches the read. No scanner (iOS, no Play services) = the plain camera.
Future<String?> _scan() async {
  final scanner = DocumentScanner(options: DocumentScannerOptions());
  try {
    final pages = (await scanner.scanDocument()).images;
    return pages == null || pages.isEmpty ? null : pages.first;
  } on PlatformException catch (e) {
    if (e.message == 'Operation cancelled') return null;
    return (await _camera())?.path;
  } on MissingPluginException {
    return (await _camera())?.path;
  } finally {
    unawaited(scanner.close().catchError((Object _) {}));
  }
}
