import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/theme/app_theme_constant.dart';
import '../../../../core/widgets/base.dart';
import '../../../../core/widgets/load_view.dart';
import '../../../../core/widgets/notebook.dart';
import '../../../../l10n/gen/app_localizations.dart';
import '../../data/auth_api.dart';
import '../../data/passkey_auth.dart';
import '../../domain/passkey.dart';
import '../auth_text.dart';

/// Account > Passkeys: the account's passkeys (GET /auth/passkeys), "Create a passkey" on a phone that can, and
/// Remove. A removed passkey stops signing in at once; the phone's password manager still lists it until deleted there.
class PasskeysPage extends StatefulWidget {
  const PasskeysPage({super.key, this.api, this.passkeys});

  /// Tests pass fakes; the app uses the shared Dio and the provided PasskeyAuth (null = this phone cannot make one).
  final AuthApi? api;
  final PasskeyAuth? passkeys;

  @override
  State<PasskeysPage> createState() => _PasskeysPageState();
}

class _PasskeysPageState extends State<PasskeysPage> {
  /// The API's limit per account.
  static const _max = 10;

  late final AuthApi _api =
      widget.api ?? AuthApi(context.read<ApiClient>().dio);
  late final PasskeyAuth? _phone =
      widget.passkeys ?? context.read<PasskeyAuth?>();
  List<Passkey>? _list;
  Object? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final list = await apiCall(_api.passkeys);
      if (mounted) {
        setState(() {
          _list = list;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  void _say(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  final _addFocus = FocusNode();

  @override
  void dispose() {
    _addFocus.dispose();
    super.dispose();
  }

  Future<void> _add(PasskeyAuth phone) async {
    final l = AppLocalizations.of(context);
    setState(() => _busy = true);
    try {
      final response = await phone.create(
        await apiCall(_api.passkeyRegisterOptions),
      );
      if (response == null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && ModalRoute.of(context)?.isCurrent == true) {
            _addFocus.requestFocus();
          }
        });
        return;
      }
      await apiCall(() => _api.addPasskey(response));
      if (mounted) _say(l.passkeysAdded);
    } catch (e) {
      if (mounted) _say(errorText(l, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    await _load();
  }

  Future<void> _remove(Passkey p) async {
    final l = AppLocalizations.of(context);
    if (!await showBaseDialog(
      context,
      message: l.passkeysRemoveConfirm(p.name ?? l.passkeysUnnamed),
      tone: DialogTone.danger,
      confirmLabel: l.passkeysRemove,
    )) {
      return;
    }
    try {
      await apiCall(() => _api.deletePasskey(p.id));
    } catch (e) {
      if (mounted) _say(errorText(l, e));
    }
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final dates = MaterialLocalizations.of(context);
    final list = _list;
    final phone = _phone;

    return Scaffold(
      appBar: AppBar(toolbarHeight: 76, title: NotebookTitle(l.passkeysTitle)),
      body: LoadView(
        loading: list == null && _error == null,
        error: _error,
        onReload: _load,
        child: list == null
            ? null
            : ListView(
                padding: const EdgeInsets.only(bottom: spaceM),
                children: [
                  if (phone == null)
                    InfoCard(icon: Icons.phone_android, text: l.passkeysNoPhone)
                  else if (list.length < _max)
                    Padding(
                      padding: const EdgeInsets.all(spaceM),
                      child: SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          key: const ValueKey('passkey-add'),
                          focusNode: _addFocus,
                          onPressed: _busy ? null : () => _add(phone),
                          icon: const Icon(Icons.add),
                          label: Text(l.passkeysAdd),
                        ),
                      ),
                    ),
                  InfoCard(icon: Icons.fingerprint, text: l.passkeysInfo),
                  if (list.isEmpty)
                    InfoCard(
                      icon: Icons.key_off_outlined,
                      text: l.passkeysEmpty,
                    ),
                  for (final p in list)
                    BaseTile(
                      title: p.name ?? l.passkeysUnnamed,
                      subtitle: [
                        l.passkeysCreated(dates.formatMediumDate(p.createdAt)),
                        p.lastUsedAt == null
                            ? l.passkeysNeverUsed
                            : l.sessionsLastUsed(
                                dates.formatMediumDate(p.lastUsedAt!),
                              ),
                      ].join(' · '),
                      leading: BaseTile.icon(context, Icons.key_outlined),
                      trailing: TextButton(
                        style: TextButton.styleFrom(
                          foregroundColor: colors.error,
                          minimumSize: const Size(64, 40),
                          padding: const EdgeInsets.symmetric(
                            horizontal: spaceS,
                          ),
                        ),
                        onPressed: () => _remove(p),
                        child: Text(l.passkeysRemove),
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}
