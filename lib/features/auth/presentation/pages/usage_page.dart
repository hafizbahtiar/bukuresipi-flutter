import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../../core/utils/time_format.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/notebook.dart';
import '../../../../l10n/gen/app_localizations.dart';
import '../../data/auth_api.dart';
import '../../domain/usage.dart';
import '../auth_controller.dart';
import '../../../../core/widgets/load_view.dart';

/// Account > Usage: the caller's own limits (links shared, receipt and meal photos, reports, recipes made, Find location
/// today; the shopping list size).
/// The owner also gets the service meters (AI, maps, email).
class UsagePage extends StatefulWidget {
  const UsagePage({super.key, this.api});

  /// Tests pass a fake; the app builds one from the shared Dio.
  final AuthApi? api;

  @override
  State<UsagePage> createState() => _UsagePageState();
}

class _UsagePageState extends State<UsagePage> {
  late final AuthApi _api =
      widget.api ?? AuthApi(context.read<ApiClient>().dio);
  late Future<Usage> _usage = apiCall(_api.usage);

  Future<void> _reload() async {
    final next = apiCall(_api.usage);
    setState(() {
      _usage = next;
    });
    // FutureBuilder renders the failed request and offers a retry.
    await next.then<void>((_) {}, onError: (Object _) {});
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final nb = Notebook.of(context);
    final text = Theme.of(context).textTheme;
    final owner = context.watch<AuthController>().user?.isOwner ?? false;
    String label(String code) => switch (code) {
      'shares' => l.usageShares,
      'receipts' => l.usageReceipts,
      'meals' => l.usageMeals,
      'reports' => l.usageReports,
      'recipes' => l.usageRecipes,
      'locates' => l.usageLocates,
      'shopping' => l.usageShopping,
      _ => code,
    };
    return Scaffold(
      appBar: AppBar(toolbarHeight: 76, title: NotebookTitle(l.usageTitle)),
      body: NotebookPage(
        child: FutureBuilder(
          future: _usage,
          builder: (context, s) {
            if (s.hasError) {
              return LoadView(
                loading: false,
                error: s.error,
                onReload: _reload,
                child: null,
              );
            }
            final u = s.data;
            if (u == null) {
              return const Center(child: CircularProgressIndicator.adaptive());
            }
            final resets = formatTime(context, u.resetsAt);
            return RefreshIndicator(
              onRefresh: _reload,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.only(bottom: 24),
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      notebookGutter + 10,
                      8,
                      20,
                      8,
                    ),
                    child: Text(
                      l.usageResets(resets),
                      style: text.bodyMedium?.copyWith(color: nb.inkSoft),
                    ),
                  ),
                  for (final i in u.items)
                    NotebookRow(
                      key: ValueKey('usage-${i.code}'),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          OverflowBar(
                            alignment: MainAxisAlignment.spaceBetween,
                            overflowAlignment: OverflowBarAlignment.start,
                            spacing: 8,
                            children: [
                              Text(label(i.code), style: text.titleMedium),
                              Text(
                                '${i.used} / ${i.limit}',
                                style: text.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: i.used >= i.limit ? nb.ink : null,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          LinearProgressIndicator(
                            value: i.limit == 0
                                ? 0
                                : (i.used / i.limit).clamp(0, 1),
                            color: i.used >= i.limit ? nb.kunyit : nb.pandan,
                            backgroundColor: nb.line,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ],
                      ),
                    ),
                  if (owner)
                    NotebookRow(
                      key: const ValueKey('usage-meters'),
                      onTap: () => context.push('/owner/usage'),
                      trailing: const Icon(Icons.chevron_right),
                      child: Text(l.usageMeters, style: text.titleMedium),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
