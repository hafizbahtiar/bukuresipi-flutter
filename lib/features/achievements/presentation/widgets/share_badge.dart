import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/log.dart';
import '../../../../core/widgets/base.dart';
import '../../../../l10n/gen/app_localizations.dart';
import '../../domain/achievement.dart';
import 'achievement_badge.dart';
import 'badge_text.dart';

/// Shares one earned [tier] as a picture through the phone's share sheet. The picture has the medal, its name and the
/// app's name only: no person's name and no count.
Future<void> shareBadge(
  BuildContext context,
  AchievementCategory category,
  AchievementTier tier,
) async {
  final l = AppLocalizations.of(context);
  final box = context.findRenderObject() as RenderBox?; // the iPad popover
  final origin = box == null ? null : box.localToGlobal(Offset.zero) & box.size;
  final name = '${categoryName(l, category)} · ${tierName(l, tier)}';
  try {
    final png = await badgePicture(
      category,
      tier,
      title: categoryName(l, category),
      subtitle: tierName(l, tier),
    );
    await SharePlus.instance.share(
      ShareParams(
        text: l.badgeShareText(name),
        files: [XFile.fromData(png, mimeType: 'image/png')],
        fileNameOverrides: ['bukuresipi-${category.name}-${tier.name}.png'],
        sharePositionOrigin: origin,
      ),
    );
  } catch (e) {
    log('badge share failed: $e');
    // A dialog, not a snack bar: the sheet or the full screen this was tapped on covers those.
    if (context.mounted) {
      await showBaseDialog(
        context,
        message: l.badgeShareFailed,
        tone: DialogTone.info,
      );
    }
  }
}

/// A 1080 x 1350 PNG (a portrait post): the medal on white paper.
Future<Uint8List> badgePicture(
  AchievementCategory category,
  AchievementTier tier, {
  required String title,
  required String subtitle,
}) async {
  const size = Size(1080, 1350);
  const nb = Notebook.light;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)..drawColor(nb.paper, BlendMode.src);
  canvas.save();
  canvas.translate(260, 230);
  MedalPainter.earned(category, tier).paint(canvas, const Size.square(560));
  canvas.restore();
  void write(String text, double top, double fontSize, Color color) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: 'FamiljenGrotesk',
          fontSize: fontSize,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
    )..layout(minWidth: size.width - 120, maxWidth: size.width - 120);
    painter.paint(canvas, Offset(60, top));
    painter.dispose();
  }

  write(title, 870, 88, nb.ink);
  write(subtitle, 985, 48, nb.inkSoft);
  write('Bukuresipi', 1220, 40, nb.pandan);
  final picture = recorder.endRecording();
  final image = await picture.toImage(1080, 1350);
  final png = await image.toByteData(format: ui.ImageByteFormat.png);
  picture.dispose();
  image.dispose();
  return png!.buffer.asUint8List();
}
