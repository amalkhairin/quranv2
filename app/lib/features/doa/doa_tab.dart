import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/text/normalize.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../data/models.dart';
import '../../data/quran_repository.dart';
import '../settings/settings_store.dart';

class DoaTab extends StatefulWidget {
  const DoaTab({super.key, required this.bottomSpace});
  final double bottomSpace;

  @override
  State<DoaTab> createState() => _DoaTabState();
}

class _DoaTabState extends State<DoaTab> {
  late final Future<List<Doa>> _future = context.read<QuranRepository>().doa();
  String? _group;
  String _query = '';
  final Set<int> _open = {};

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return FutureBuilder<List<Doa>>(
      future: _future,
      builder: (context, snap) {
        final all = snap.data;
        if (all == null) return const Center(child: CircularProgressIndicator());
        final groups = <String>[];
        for (final d in all) {
          if (!groups.contains(d.group)) groups.add(d.group);
        }
        final q = normWords(_query);
        final list = all.where((d) {
          if (_group != null && d.group != _group) return false;
          if (q.isEmpty) return true;
          return normWords('${d.title} ${d.group} ${d.meaning}').contains(q);
        }).toList();

        return CustomScrollView(
          slivers: [
            SliverPadding(
              padding: EdgeInsets.fromLTRB(18, MediaQuery.paddingOf(context).top + 10, 18, 0),
              sliver: SliverList.list(
                children: [
                  Text('${all.length} doa dari equran.id', style: TextStyle(fontSize: 12, color: c.muted)),
                  const Text('Doa Harian', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 12),
                  TextField(
                    onChanged: (v) => setState(() => _query = v),
                    decoration: InputDecoration(
                      hintText: 'Cari doa, misalnya tidur atau perjalanan',
                      prefixIcon: Icon(Icons.search_rounded, color: c.muted),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
              ),
            ),
            SliverToBoxAdapter(
              child: SizedBox(
                height: 40,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  children: [
                    _Chip(label: 'Semua', selected: _group == null, onTap: () => setState(() => _group = null)),
                    for (final g in groups) _Chip(label: g, selected: _group == g, onTap: () => setState(() => _group = g)),
                  ],
                ),
              ),
            ),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(18, 10, 18, widget.bottomSpace),
              sliver: list.isEmpty
                  ? SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 30),
                        child: Text(
                          'Tidak ada doa yang cocok. Coba kata lain atau pilih "Semua".',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: c.muted),
                        ),
                      ),
                    )
                  : SliverList.separated(
                      itemCount: list.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, i) {
                        final d = list[i];
                        return _DoaCard(
                          doa: d,
                          open: _open.contains(d.id),
                          onToggle: () => setState(() => _open.contains(d.id) ? _open.remove(d.id) : _open.add(d.id)),
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(right: 6, top: 3, bottom: 3),
      child: Material(
        color: selected ? c.primary : c.surface,
        shape: StadiumBorder(side: BorderSide(color: selected ? c.primary : c.line)),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Center(
              child: Text(
                label,
                style: TextStyle(fontSize: 12, fontWeight: selected ? FontWeight.w700 : FontWeight.w500, color: selected ? c.onPrimary : c.muted),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DoaCard extends StatelessWidget {
  const _DoaCard({required this.doa, required this.open, required this.onToggle});
  final Doa doa;
  final bool open;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final s = context.watch<SettingsStore>();
    return Material(
      color: c.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: c.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          InkWell(
            onTap: onToggle,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(doa.title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                        Text(doa.group, style: TextStyle(fontSize: 11.5, color: c.muted)),
                      ],
                    ),
                  ),
                  AnimatedRotation(
                    turns: open ? 0.25 : 0,
                    duration: const Duration(milliseconds: 220),
                    child: Icon(Icons.chevron_right_rounded, color: c.muted),
                  ),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: !open
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          doa.arabic,
                          textAlign: TextAlign.right,
                          textDirection: TextDirection.rtl,
                          style: TextStyle(fontFamily: kFontArab, fontSize: s.arabicSize - 3, height: 2.0),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          doa.latin,
                          style: TextStyle(fontSize: s.textSize - 1, fontStyle: FontStyle.italic, color: c.primary, height: 1.5),
                        ),
                        const SizedBox(height: 6),
                        Text(doa.meaning, style: TextStyle(fontSize: s.textSize, height: 1.6)),
                        if (doa.about.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(doa.about, style: TextStyle(fontSize: 11.5, color: c.muted, height: 1.5)),
                        ],
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton.icon(
                            onPressed: () {
                              Clipboard.setData(ClipboardData(text: '${doa.title}\n\n${doa.arabic}\n\n${doa.latin}\n\n${doa.meaning}'));
                              showToast(context, 'Doa disalin');
                            },
                            icon: const Icon(Icons.copy_rounded, size: 16),
                            label: const Text('Salin'),
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
