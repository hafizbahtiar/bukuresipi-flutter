import 'package:extended_image/extended_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../../core/widgets/photo_preview.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_theme_constant.dart';
import '../../../../core/utils/time_format.dart';
import '../../../../core/widgets/base.dart';
import '../../../../core/widgets/load_view.dart';
import '../../../../core/widgets/notebook.dart' show NotebookTitle;
import '../../../../core/widgets/system_pages.dart';
import '../../../../core/widgets/wide_page.dart';
import '../../../../l10n/gen/app_localizations.dart';
import '../../../auth/presentation/auth_text.dart';
import '../../../push/push_controller.dart';
import '../../../push/push_routes.dart';
import '../../data/notifications_api.dart';
import '../../domain/inbox.dart';

/// Home's bell: every push the phone got, and the owner's messages, newest first. Opening it marks all read; a tap
/// opens what the push opens.
class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key, this.api});

  /// Tests pass a fake; the app builds one from the shared Dio.
  final NotificationsApi? api;

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  final _newIds = <int>{};
  late final NotificationsApi _api =
      widget.api ?? NotificationsApi(context.read<ApiClient>().dio);
  late Future<({List<InboxItem> items, int unread})> _inbox = _load();

  Future<({List<InboxItem> items, int unread})> _load() async {
    final r = await apiCall(_api.list);
    // Read now; a failed mark only leaves the dot on until the next open.
    if (r.unread > 0) {
      _newIds.addAll(r.items.take(r.unread).map((n) => n.id));
      apiCall(_api.seen).ignore();
    }
    return r;
  }

  Future<void> _reload() async {
    final next = _load();
    setState(() {
      _inbox = next; // a block: an arrow would return the Future, which setState refuses
    });
    await next;
  }

  Future<void> _remove(InboxItem n) async {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await apiCall(() => _api.hide(n.id));
      messenger.showSnackBar(SnackBar(content: Text(l.inboxRemoved)));
      if (!mounted) return; // left the inbox while the server answered
      await _reload();
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(errorText(l, e))));
    }
  }

  void _open(InboxItem n) {
    if (n.data['type'] == 'update') {
      updateApp(context);
      return;
    }
    if (n.data['shareId'] case final id?) {
      return context.read<PushController?>()?.onTap?.call(id);
    }
    if (_path(n) case final path?) context.push(path);
  }

  // The owner's message opens nothing more: it is all here.
  String? _path(InboxItem n) => switch (n.data['type']) {
    'message' || null => null,
    final type => pushPath(type, n.data),
  };

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final nb = Notebook.of(context);
    final loc = MaterialLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(toolbarHeight: 76, title: NotebookTitle(l.inboxTitle)),
      body: FutureBuilder(
        future: _inbox,
        builder: (context, s) {
          if (s.hasError) {
            return LoadView(
              loading: false,
              error: s.error,
              onReload: () async => _reload().catchError((_) {}),
              child: null,
            );
          }
          final r = s.data;
          if (r == null) {
            return const Center(child: CircularProgressIndicator.adaptive());
          }
          return RefreshIndicator(
            onRefresh: () => _reload().catchError((_) {}),
            child: WidePage(
              child: r.items.isEmpty
                  ? ListView(
                      padding: const EdgeInsets.all(spaceL),
                      children: [
                        Icon(
                          Icons.notifications_none,
                          size: 48,
                          color: nb.inkSoft,
                        ),
                        const SizedBox(height: spaceS),
                        Text(
                          l.inboxEmpty,
                          key: const ValueKey('inbox-empty'),
                          textAlign: TextAlign.center,
                          style: TextStyle(color: nb.inkSoft),
                        ),
                      ],
                    )
                  : ListView.builder(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.symmetric(vertical: spaceS),
                      itemCount: r.items.length,
                      itemBuilder: (context, i) {
                        final n = r.items[i];
                        final tappable =
                            n.data['shareId'] != null ||
                            n.data['type'] == 'update' ||
                            _path(n) != null;
                        final date = n.createdAt.toLocal();
                        final first =
                            i == 0 ||
                            !DateUtils.isSameDay(
                              date,
                              r.items[i - 1].createdAt.toLocal(),
                            );
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (first)
                              Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  spaceM,
                                  spaceM,
                                  spaceM,
                                  spaceS,
                                ),
                                child: Semantics(
                                  header: true,
                                  child: Text(
                                    loc.formatMediumDate(date),
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleSmall
                                        ?.copyWith(color: nb.pandanDeep),
                                  ),
                                ),
                              ),
                            BaseTile(
                              key: ValueKey('inbox-$i'),
                              dense: true,
                              trailing: tappable
                                  ? Icon(
                                      n.data['type'] == 'update'
                                          ? Icons.open_in_new
                                          : Icons.chevron_right_rounded,
                                      color: nb.inkSoft,
                                    )
                                  : null,
                              leading: Icon(
                                n.fromOwner
                                    ? Icons.campaign_outlined
                                    : Icons.notifications_outlined,
                                color: _newIds.contains(n.id)
                                    ? nb.margin
                                    : nb.inkSoft,
                              ),
                              title: n.title,
                              subtitle: formatTime(context, date),
                              // The whole text: the tile's subtitle stops at 2 lines.
                              footer: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Text(n.body, style: TextStyle(color: nb.ink)),
                                  if (n.image case final url?)
                                    Padding(
                                      padding: const EdgeInsets.only(
                                        top: spaceS,
                                      ),
                                      child: Align(
                                        alignment: Alignment.centerLeft,
                                        child: ConstrainedBox(
                                          constraints: const BoxConstraints(
                                            maxWidth: 420,
                                          ),
                                          child: ClipRRect(
                                            key: ValueKey('inbox-image-$i'),
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                            // On disk: downloaded once, not at every app open (each is a Worker request).
                                            child: PhotoPreview(
                                              builder: (pixels) =>
                                                  ExtendedImage.network(
                                                    url,
                                                    cacheWidth: pixels,
                                                    gaplessPlayback: true, // resize: no blank while it re-decodes
                                                    cache: true,
                                                    printError: false, // gone or offline: the blank shows; no error log
                                                    height: 160,
                                                    fit: BoxFit.cover,
                                                    // Loading: its space, quietly; gone or offline: the text is enough.
                                                    loadStateChanged: (s) => switch (s
                                                        .extendedImageLoadState) {
                                                      LoadState.loading =>
                                                        const SizedBox(
                                                          height: 160,
                                                        ),
                                                      LoadState.failed =>
                                                        const SizedBox.shrink(),
                                                      LoadState.completed =>
                                                        null,
                                                    },
                                                  ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              onTap: tappable ? () => _open(n) : null,
                              actions: [
                                MenuAction(
                                  icon: Icons.delete_outline,
                                  label: l.inboxRemove,
                                  danger: true,
                                  onTap: () => _remove(n),
                                ),
                              ],
                            ),
                          ],
                        );
                      },
                    ),
            ),
          );
        },
      ),
    );
  }
}
