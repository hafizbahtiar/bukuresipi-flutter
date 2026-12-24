import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../../core/theme/app_theme_constant.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/base.dart';
import '../../../../core/widgets/cover_app_bar.dart';
import '../../../../core/widgets/notebook.dart';
import '../../../../core/widgets/photo_editor_page.dart';
import '../../../../core/widgets/photo_sheet.dart';
import '../../../../l10n/gen/app_localizations.dart';
import '../auth_controller.dart';
import '../../../family/presentation/ask.dart';
import '../../../family/presentation/family_controller.dart';
import '../auth_text.dart';
import '../widgets/avatar.dart';

class AccountPage extends StatefulWidget {
  const AccountPage({super.key});

  @override
  State<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<AccountPage> {
  static const _profileAvatarSize = 80.0;

  bool _sending = false;
  String? _profileAvatarBytesId;
  Uint8List? _profileAvatarBytes;

  // Called after awaits: the page may be gone by then.
  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  bool _avatarBusy = false;
  static const _avatarHero = 'photo:account-avatar';

  /// Tapping the picture: with one, it opens full size with Change and Remove under it; with none, straight to
  /// picking one.
  Future<void> _avatarTap() async {
    final l = AppLocalizations.of(context);
    final auth = context.read<AuthController>();
    final user = auth.user!;
    if (user.avatar == null) return _changeAvatar();
    final avatarId = user.avatar!;
    final bytes = await auth
        .avatar(user.id, avatarId)
        .catchError((Object _) => null);
    if (!mounted) return;
    if (bytes == null) return _snack(l.errUnknown);
    setState(() {
      _profileAvatarBytesId = avatarId;
      _profileAvatarBytes = bytes;
    });
    return showPhotoDialog(
      context,
      bytes,
      heroTag: _avatarHero,
      heroRadius: _profileAvatarSize / 2,
      aspectRatio: 1, // avatars are cropped square
      actions: [
        MenuAction(
          icon: Icons.edit_outlined,
          label: l.avatarActionChange,
          onTap: _changeAvatar,
        ),
        MenuAction(
          icon: Icons.delete_outline,
          label: l.avatarActionRemove,
          danger: true,
          onTap: _removeAvatar,
        ),
      ],
    );
  }

  /// Camera or photos, then the square crop, then upload. An upload error shows; the old picture stays.
  Future<void> _changeAvatar() async {
    final l = AppLocalizations.of(context);
    final source = await showPhotoSourceSheet(context, camera: l.coverCamera);
    if (source == null || !mounted) return;
    final path = await pickPhoto(
      context,
      ratios: [('1:1', 1)],
      maxSide: 1024,
      source: source,
    );
    if (path == null || !mounted) return;
    await _saveAvatar(() => context.read<AuthController>().setAvatar(path));
  }

  Future<void> _removeAvatar() async {
    final l = AppLocalizations.of(context);
    final sure = await showBaseDialog(
      context,
      message: l.avatarRemoveConfirm,
      tone: DialogTone.danger,
      confirmLabel: l.avatarActionRemove,
    );
    if (!sure || !mounted) return;
    await _saveAvatar(() => context.read<AuthController>().removeAvatar());
  }

  Future<void> _saveAvatar(Future<void> Function() save) async {
    final l = AppLocalizations.of(context);
    setState(() => _avatarBusy = true);
    try {
      await save();
    } catch (e) {
      _snack(errorText(l, e));
    } finally {
      if (mounted) setState(() => _avatarBusy = false);
    }
  }

  Future<void> _resend() async {
    final l = AppLocalizations.of(context);
    setState(() => _sending = true);
    try {
      await context.read<AuthController>().resendVerification();
      _snack(l.resendDone);
    } catch (e) {
      if (mounted) _snack(errorText(l, e));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final auth = context.watch<AuthController>();
    final user = auth.user;
    if (user == null) return const Scaffold();
    final colors = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final verified = user.emailVerified;
    final size = MediaQuery.sizeOf(context);
    final coverHeight = size.height < 480
        ? 144.0
        : (size.width * .55).clamp(190.0, 220.0);
    final status = _VerifiedChip(
      verified: verified,
      sending: _sending,
      onResend: _resend,
    );
    final coverWidth =
        (MediaQuery.sizeOf(context).width *
                MediaQuery.devicePixelRatioOf(context))
            .round()
            .clamp(600, 1600)
            .toInt();
    Widget mark(IconData icon, [Color? color]) =>
        BaseTile.icon(context, icon, color: color ?? colors.primary);

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: () => auth.refreshUser().catchError(
          (Object e) => _snack(errorText(l, e)),
        ),
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            CoverAppBar(
              photo: Image.asset(
                'assets/images/account_cover_chander_mohan_unsplash.jpg',
                fit: BoxFit.cover,
                alignment: const Alignment(0, -.45),
                cacheWidth: coverWidth,
              ),
              title: l.accountTitle,
              showBack: false,
              fadeToBackground: true,
              height: coverHeight,
              actions: [
                IconButton(
                  key: const ValueKey('account-settings'),
                  tooltip: l.settingsTitle,
                  icon: const Icon(Icons.settings_outlined),
                  onPressed: () => context.push('/settings'),
                ),
              ],
              overlay: Material(
                color: colors.surface,
                shape: const CircleBorder(),
                clipBehavior: Clip.antiAlias,
                child: Padding(
                  padding: const EdgeInsets.all(spaceXs),
                  child: Semantics(
                    button: true,
                    label: user.avatar == null ? l.avatarAdd : l.avatarView,
                    child: InkWell(
                      key: const ValueKey('account-avatar'),
                      customBorder: const CircleBorder(),
                      onTap: _avatarBusy ? null : _avatarTap,
                      child: _avatarBusy
                          ? SizedBox.square(
                              dimension: _profileAvatarSize,
                              child: const Padding(
                                padding: EdgeInsets.all(spaceL),
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ),
                            )
                          : PhotoHero(
                              tag: _avatarHero,
                              child: Avatar(
                                userId: user.id,
                                avatar: user.avatar,
                                name: user.name ?? user.email,
                                size: _profileAvatarSize,
                                preloadedBytes:
                                    user.avatar != null &&
                                        user.avatar == _profileAvatarBytesId
                                    ? _profileAvatarBytes
                                    : null,
                              ),
                            ),
                    ),
                  ),
                ),
              ),
            ),
            // Name and email under the cover, in the flow: a long name, an email or big system text pushes the
            // sections down instead of running into them.
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(spaceM, spaceS, spaceM, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              Flexible(
                                child: Text(
                                  user.name ?? l.nameNotSet,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: Notebook.of(context).hand
                                      .copyWith(fontSize: 34, height: 1.1),
                                ),
                              ),
                              if (verified) ...[
                                const SizedBox(width: spaceXs),
                                status,
                              ],
                            ],
                          ),
                        ),
                        IconButton(
                          key: const ValueKey('account-edit-name'),
                          tooltip: l.accountEditName,
                          onPressed: () => askName(context),
                          icon: const Icon(Icons.edit_outlined),
                        ),
                      ],
                    ),
                    const SizedBox(height: spaceXs),
                    Text(
                      user.email,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodyMedium?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    if (!verified) status,
                  ],
                ),
              ),
            ),
            SliverPadding(
              padding: EdgeInsets.only(bottom: navRoom(context)),
              sliver: SliverList.list(
                children: [
                  SectionHeader(l.accountProfileSection),
                  TileGroup([
                    ListTile(
                      key: const ValueKey('account-saved'),
                      leading: mark(Icons.bookmark_outline),
                      title: Text(l.savedTitle),
                      trailing: const TileChevron(),
                      onTap: () => context.push('/saved'),
                    ),
                    ListTile(
                      key: const ValueKey('account-shopping'),
                      leading: mark(Icons.shopping_basket_outlined),
                      title: Text(l.shoppingTitle),
                      trailing: const TileChevron(),
                      onTap: () => context.push('/shopping'),
                    ),
                    ListTile(
                      leading: mark(Icons.people_outline),
                      title: Text(l.familyTitle),
                      subtitle: switch (context.watch<FamilyController?>()) {
                        FamilyController(:final family?) => Text(family.name),
                        FamilyController(error: _?) => null, // not known
                        _ => Text(l.familyStart),
                      },
                      trailing: const TileChevron(),
                      onTap: () => context.push('/family'),
                    ),
                  ]),
                  SectionHeader(l.accountActivitySection),
                  TileGroup([
                    ListTile(
                      key: const ValueKey('account-badges'),
                      leading: mark(Icons.military_tech_outlined),
                      title: Text(l.badgesTitle),
                      trailing: const TileChevron(),
                      onTap: () => context.push('/badges'),
                    ),
                    ListTile(
                      key: const ValueKey('account-usage'),
                      leading: mark(Icons.speed_outlined),
                      title: Text(l.usageTitle),
                      trailing: const TileChevron(),
                      onTap: () => context.push('/usage'),
                    ),
                  ]),
                  SectionHeader(l.accountDetailsSection),
                  TileGroup([
                    ListTile(
                      key: const ValueKey('account-brands'),
                      leading: mark(Icons.storefront_outlined),
                      title: Text(l.brandsTitle),
                      trailing: const TileChevron(),
                      onTap: () => context.push('/account/brands'),
                    ),
                    ListTile(
                      key: const ValueKey('account-einvoice'),
                      leading: mark(Icons.request_quote_outlined),
                      title: Text(l.einvoiceDetailsTitle),
                      trailing: const TileChevron(),
                      onTap: () => context.push('/account/einvoice'),
                    ),
                  ]),
                  if (user.isOwner) ...[
                    SectionHeader(l.accountManagementSection),
                    TileGroup([
                      ListTile(
                        leading: mark(Icons.admin_panel_settings_outlined),
                        title: Text(l.ownerTitle),
                        trailing: const TileChevron(),
                        onTap: () => context.push('/owner'),
                      ),
                    ]),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Shows the verified mark beside the name; an unverified mark stays actionable and resends the link.
class _VerifiedChip extends StatelessWidget {
  const _VerifiedChip({
    required this.verified,
    required this.sending,
    required this.onResend,
  });

  final bool verified;
  final bool sending;
  final VoidCallback onResend;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    if (verified) {
      return Tooltip(
        message: l.emailVerifiedChip,
        child: Icon(
          Icons.verified_rounded,
          key: const ValueKey('account-email-verified-badge'),
          size: 18,
          color: colors.primary,
        ),
      );
    }

    final color = colors.error;
    final chip = Container(
      padding: const EdgeInsets.symmetric(horizontal: spaceS, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (sending)
            SizedBox.square(
              dimension: 12,
              child: CircularProgressIndicator.adaptive(
                strokeWidth: 1.5,
                valueColor: AlwaysStoppedAnimation(color),
              ),
            )
          else
            Icon(Icons.mail_outline, size: 14, color: color),
          const SizedBox(width: spaceXs),
          Text(
            l.emailNotVerifiedChip,
            style: Theme.of(context).textTheme.labelSmall
                ?.copyWith(color: color, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
    return Tooltip(
      message: l.resendVerification,
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: sending ? null : onResend,
        // A small chip in a full-height target.
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: kMinInteractiveDimension,
          ),
          child: Center(widthFactor: 1, heightFactor: 1, child: chip),
        ),
      ),
    );
  }
}
