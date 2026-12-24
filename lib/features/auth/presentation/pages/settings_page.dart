import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme_constant.dart';
import '../../../../core/widgets/base.dart';

import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../../core/utils/log.dart';
import '../../../../core/settings/locale_controller.dart';
import '../../../../core/settings/theme_controller.dart';
import '../../../../core/theme/theme_reveal.dart';
import '../../../../core/widgets/notebook.dart';
import '../../../../core/widgets/pill_switch.dart';
import '../../../../l10n/gen/app_localizations.dart';
import '../../../push/push_controller.dart';
import '../../data/google_auth.dart';
import '../auth_controller.dart';
import '../auth_text.dart';

/// Account > Settings: sign-in and security (email, password, Google, devices), the app (notifications, language),
/// and about. The Account tab keeps the profile and the user's own things.
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final _themePill = GlobalKey();

  /// The new theme spreads from the theme pill as a circle; a choice that looks the same (System while the phone
  /// already matches) just switches.
  void _setTheme(ThemeMode mode) {
    final theme = context.read<ThemeController>();
    final then = switch (mode) {
      ThemeMode.light => Brightness.light,
      ThemeMode.dark => Brightness.dark,
      ThemeMode.system => MediaQuery.platformBrightnessOf(context),
    };
    final reveal = ThemeReveal.maybeOf(context);
    final pill = _themePill.currentContext?.findRenderObject() as RenderBox?;
    if (then == Theme.of(context).brightness ||
        reveal == null ||
        pill == null) {
      theme.setMode(mode);
      return;
    }
    reveal.change(
      pill.localToGlobal(pill.size.center(Offset.zero)),
      () => theme.setMode(mode),
    );
  }

  // Called after awaits: the page may be gone by then.
  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  /// Account > Google: link asks Google for the account; unlink asks first (they then sign in with the password).
  Future<void> _google(bool linked) async {
    final l = AppLocalizations.of(context);
    final auth = context.read<AuthController>();
    final google = context.read<GoogleAuth?>();
    try {
      if (linked) {
        final yes = await showBaseDialog(
          context,
          message: l.googleUnlinkConfirm,
          tone: DialogTone.danger,
          confirmLabel: l.googleUnlink,
        );
        if (!yes) return;
        await auth.unlinkGoogle();
        _snack(l.googleUnlinked);
      } else {
        final token = await google?.idToken();
        if (token == null) return; // closed the sheet
        await auth.linkGoogle(token);
        log('google: linked');
        _snack(l.googleLinked);
      }
    } catch (e) {
      _snack(errorText(l, e));
    }
  }

  /// Google-only: the reset link sets the first password (the same page as "Forgot password").
  Future<void> _setPassword() async {
    final l = AppLocalizations.of(context);
    final auth = context.read<AuthController>();
    try {
      await auth.forgotPassword(auth.user!.email);
      _snack(l.setPasswordSent);
    } catch (e) {
      _snack(errorText(l, e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final auth = context.watch<AuthController>();
    final locale = context.watch<LocaleController>();
    final theme = context.watch<ThemeController>();
    final user = auth.user;
    if (user == null) return const Scaffold();
    final colors = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    Widget mark(IconData icon, [Color? color]) =>
        BaseTile.icon(context, icon, color: color ?? colors.primary);

    return Scaffold(
      appBar: AppBar(toolbarHeight: 76, title: NotebookTitle(l.settingsTitle)),
      body: ListView(
        padding: const EdgeInsets.only(bottom: spaceL),
        children: [
          SectionHeader(l.settingsSecurity),
          TileGroup([
            ListTile(
              leading: mark(Icons.alternate_email),
              title: Text(l.changeEmailTitle),
              subtitle: user.hasPassword
                  ? null
                  : Text(l.changeEmailNeedsPassword),
              // Changing the email asks for the password: a Google-only account sets one first.
              onTap: user.hasPassword
                  ? () => context.push('/account/email')
                  : null,
              trailing: user.hasPassword ? const TileChevron() : null,
            ),
            ListTile(
              leading: mark(Icons.lock_outline),
              title: Text(
                user.hasPassword ? l.changePasswordTitle : l.setPasswordTitle,
              ),
              subtitle: user.hasPassword ? null : Text(l.setPasswordHint),
              onTap: user.hasPassword
                  ? () => context.push('/account/password')
                  : _setPassword,
              trailing: user.hasPassword ? const TileChevron() : null,
            ),
            // Linked: shown everywhere (with Unlink when there is a password). Not linked: only where Google works.
            if (user.google || context.watch<GoogleAuth?>() != null)
              ListTile(
                leading: mark(Icons.link),
                title: Text(l.googleRow),
                subtitle: Text(
                  user.google
                      ? (user.hasPassword
                            ? l.googleLinkedHint
                            : l.googleOnlyHint)
                      : l.googleLinkHint,
                  style: text.bodyMedium?.copyWith(
                    color: user.google
                        ? colors.primary
                        : colors.onSurfaceVariant,
                  ),
                ),
                onTap: user.google && !user.hasPassword
                    ? null
                    : () => _google(user.google),
                trailing: user.google
                    ? (user.hasPassword
                          ? Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  l.googleUnlink,
                                  style: TextStyle(color: colors.error),
                                ),
                                const SizedBox(width: spaceXs),
                                const TileChevron(),
                              ],
                            )
                          : null)
                    : const TileChevron(),
              ),
            ListTile(
              leading: mark(Icons.fingerprint),
              title: Text(l.passkeysTitle),
              subtitle: Text(l.passkeysRowHint),
              onTap: () => context.push('/account/passkeys'),
              trailing: const TileChevron(),
            ),
            ListTile(
              leading: mark(Icons.devices_outlined),
              title: Text(l.sessionsRow),
              onTap: () => context.push('/account/sessions'),
              trailing: const TileChevron(),
            ),
          ]),
          SectionHeader(l.settingsApp),
          TileGroup([
            if (context.watch<PushController?>() case final push?)
              ListTile(
                leading: mark(Icons.notifications_none),
                title: Text(l.pushRow),
                subtitle: Text(l.pushRowHint),
                onTap: () => push.setEnabled(!push.enabled),
                trailing: Switch(
                  value: push.enabled,
                  onChanged: push.setEnabled,
                ),
              ),
            ListTile(
              leading: mark(Icons.translate),
              onTap: () => locale.setLang(locale.lang == 'ms' ? 'en' : 'ms'),
              title: _PillRow(
                label: l.language,
                pill: PillSwitch(
                  value: locale.lang,
                  onChanged: locale.setLang,
                  options: const [
                    ('ms', Text('BM'), null),
                    ('en', Text('EN'), null),
                  ],
                ),
              ),
            ),
            ListTile(
              leading: mark(Icons.contrast),
              title: _PillRow(
                label: l.theme,
                pill: PillSwitch(
                  key: _themePill,
                  value: theme.mode,
                  onChanged: _setTheme,
                  options: [
                    (
                      ThemeMode.light,
                      const Icon(Icons.light_mode_outlined, size: 18),
                      l.themeLight,
                    ),
                    (
                      ThemeMode.dark,
                      const Icon(Icons.dark_mode_outlined, size: 18),
                      l.themeDark,
                    ),
                    (
                      ThemeMode.system,
                      const Icon(Icons.phone_android, size: 18),
                      l.themeSystem,
                    ),
                  ],
                ),
              ),
            ),
          ]),
          SectionHeader(l.settingsAbout),
          TileGroup([
            ListTile(
              leading: mark(Icons.info_outline),
              title: Text(l.aboutTitle),
              onTap: () => context.push('/about'),
              trailing: const TileChevron(),
            ),
            ListTile(
              leading: mark(Icons.favorite_outline),
              title: Text(l.creditsTitle),
              onTap: () => context.push('/credits'),
              trailing: const TileChevron(),
            ),
          ]),
          const SizedBox(height: spaceS),
          TileGroup([
            ListTile(
              key: const ValueKey('settings-sign-out'),
              leading: mark(Icons.logout, colors.error),
              title: Text(
                l.signOut,
                style: TextStyle(
                  color: colors.error,
                  fontWeight: FontWeight.w600,
                ),
              ),
              onTap: () async {
                final yes = await showBaseDialog(
                  context,
                  title: l.signOutTitle,
                  message: user.hasPassword
                      ? l.signOutConfirm
                      : l.signOutConfirmGoogle,
                  tone: DialogTone.danger,
                  confirmLabel: l.signOut,
                );
                if (yes) await auth.logout();
              },
            ),
          ]),
          if (!user.isOwner) ...[
            const SizedBox(height: spaceL),
            SectionHeader(l.settingsDanger),
            TileGroup([
              ListTile(
                leading: mark(Icons.delete_forever_outlined, colors.error),
                title: Text(
                  l.deleteAccountTitle,
                  style: TextStyle(color: colors.error),
                ),
                onTap: () => context.push('/settings/delete'),
                trailing: const TileChevron(),
              ),
            ]),
          ],
        ],
      ),
    );
  }
}

/// A settings row's label and its [PillSwitch] as one unit: side by side when both fit, the pill under the label on
/// a narrow phone (a theme pill is ~130 px: beside it, "Appearance" would be cut at 320 px). Never squeezed.
class _PillRow extends StatelessWidget {
  const _PillRow({required this.label, required this.pill});

  final String label;
  final Widget pill;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity, // the ListTile's whole title width, so the pill can sit at the end
    child: OverflowBar(
      spacing: spaceM,
      overflowSpacing: spaceS,
      alignment: MainAxisAlignment.spaceBetween,
      overflowAlignment: OverflowBarAlignment.start,
      children: [Text(label), pill],
    ),
  );
}
