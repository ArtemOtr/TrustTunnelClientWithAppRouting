import 'package:flutter/material.dart';
import 'package:trusttunnel/common/localization/localization.dart';
import 'package:trusttunnel/widgets/custom_app_bar.dart';
import 'package:trusttunnel/widgets/scaffold_wrapper.dart';
import 'package:vpn_plugin/app_routing.dart';

/// Settings are edited locally, then atomically saved for the next VPN connection.
class AppRoutingScreen extends StatefulWidget {
  final AppRoutingApi api;

  const AppRoutingScreen({super.key, this.api = const AppRoutingApi()});

  @override
  State<AppRoutingScreen> createState() => _AppRoutingScreenState();
}

class _AppRoutingScreenState extends State<AppRoutingScreen> {
  List<RoutingApp>? _apps;
  Set<String> _selected = {};
  AppRoutingMode _mode = AppRoutingMode.bypass;
  String _query = '';
  bool _showSystem = false;
  bool _saving = false;
  bool _dirty = false;
  bool _saved = false;
  bool _loadError = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loadError = false);
    try {
      final settings = await widget.api.load();
      final apps = await widget.api.apps();
      if (!mounted) return;
      setState(() {
        _apps = apps;
        // Removed apps are dropped on the next explicit Save, never while just viewing.
        _selected = settings.packages.intersection(apps.map((app) => app.packageName).toSet());
        _mode = settings.mode;
      });
    } catch (_) {
      if (mounted) setState(() => _loadError = true);
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await widget.api.save(AppRoutingSettings(mode: _mode, packages: _selected));
      if (!mounted) return;
      setState(() {
        _dirty = false;
        _saved = true;
      });
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.ln.appRoutingSaved)));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.ln.appRoutingSaveError)));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _confirmDiscard() async {
    if (_saving) return;
    final discard = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.ln.appRoutingDiscard),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(context.ln.cancel)),
          TextButton(onPressed: () => Navigator.pop(context, true), child: Text(context.ln.appRoutingDiscardAction)),
        ],
      ),
    );
    if (discard == true && mounted) {
      setState(() => _dirty = false);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.of(context).pop();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final ln = context.ln;
    final visible = _apps
        ?.where((app) => (_showSystem || !app.system || _selected.contains(app.packageName)) && app.matches(_query))
        .toList();
    final canSave = !_saving && _apps != null && (_mode != AppRoutingMode.only || _selected.isNotEmpty);
    return PopScope(
      canPop: !_dirty && !_saving,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmDiscard();
      },
      child: ScaffoldWrapper(
        child: Scaffold(
          appBar: CustomAppBar(
            title: ln.appRouting,
            leadingIconType: AppBarLeadingIconType.back,
            // Navigator.pop bypasses PopScope; maybePop respects unsaved edits.
            onBackPressed: () => Navigator.of(context).maybePop(),
          ),
          body: _loadError
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(ln.appRoutingLoadError),
                      TextButton(onPressed: _load, child: Text(ln.appRoutingRetry)),
                    ],
                  ),
                )
              : _apps == null
              ? const Center(child: CircularProgressIndicator())
              : Column(
                  children: [
                    Expanded(
                      child: CustomScrollView(
                        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                        slivers: [
                          SliverToBoxAdapter(
                            child: Column(
                              children: [
                                Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: Text(ln.appRoutingDescription),
                                ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 16),
                                  child: DropdownButtonFormField<AppRoutingMode>(
                                    initialValue: _mode,
                                    isExpanded: true,
                                    items: [
                                      DropdownMenuItem(
                                        value: AppRoutingMode.bypass,
                                        child: Text(ln.appRoutingBypass, maxLines: 2),
                                      ),
                                      DropdownMenuItem(
                                        value: AppRoutingMode.only,
                                        child: Text(ln.appRoutingOnly, maxLines: 2),
                                      ),
                                    ],
                                    onChanged: _saving
                                        ? null
                                        : (value) => setState(() {
                                            _mode = value!;
                                            _dirty = true;
                                            _saved = false;
                                          }),
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: TextField(
                                    decoration: InputDecoration(
                                      prefixIcon: const Icon(Icons.search),
                                      hintText: ln.appRoutingSearch,
                                    ),
                                    onChanged: (value) => setState(() => _query = value),
                                  ),
                                ),
                                SwitchListTile(
                                  title: Text(ln.appRoutingSystem),
                                  value: _showSystem,
                                  onChanged: (value) => setState(() => _showSystem = value),
                                ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 16),
                                  child: Row(
                                    children: [
                                      Expanded(child: Text(ln.appRoutingSelected(_selected.length))),
                                      TextButton(
                                        onPressed: _saving || _selected.isEmpty
                                            ? null
                                            : () => setState(() {
                                                _selected = {};
                                                _dirty = true;
                                                _saved = false;
                                              }),
                                        child: Text(ln.appRoutingClear),
                                      ),
                                    ],
                                  ),
                                ),
                                if (_mode == AppRoutingMode.only && _selected.isEmpty)
                                  Padding(padding: const EdgeInsets.all(16), child: Text(ln.appRoutingEmptyOnly)),
                                const Divider(height: 1),
                              ],
                            ),
                          ),
                          if (visible!.isEmpty)
                            SliverToBoxAdapter(
                              child: Padding(padding: const EdgeInsets.all(24), child: Text(ln.appRoutingNoApps)),
                            )
                          else
                            SliverList.builder(
                              itemCount: visible.length,
                              itemBuilder: (context, index) {
                                final app = visible[index];
                                return CheckboxListTile(
                                  key: ValueKey(app.packageName),
                                  title: Text(app.name),
                                  subtitle: Text(app.packageName),
                                  value: _selected.contains(app.packageName),
                                  onChanged: _saving
                                      ? null
                                      : (checked) => setState(() {
                                          if (checked!) {
                                            _selected.add(app.packageName);
                                          } else {
                                            _selected.remove(app.packageName);
                                          }
                                          _dirty = true;
                                          _saved = false;
                                        }),
                                );
                              },
                            ),
                        ],
                      ),
                    ),
                    SafeArea(
                      top: false,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(_saved ? ln.appRoutingSaved : ln.appRoutingReconnect),
                            const SizedBox(height: 8),
                            FilledButton(onPressed: canSave ? _save : null, child: Text(ln.save)),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
