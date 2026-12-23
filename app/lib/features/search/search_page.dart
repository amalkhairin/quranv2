import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/painted_icons.dart';
import '../../data/models.dart';
import '../../data/quran_repository.dart';
import '../reader/reader_page.dart';

/// Pencarian surat, nomor ayat (2:255), teks Arab, latin, dan terjemahan.
class SearchPage extends StatefulWidget {
  const SearchPage({super.key});

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final TextEditingController _input = TextEditingController();
  Timer? _debounce;
  String _query = '';
  List<Surah> _surahs = const [];
  List<AyahHit> _ayat = const [];
  bool _loading = false;
  bool _hasMore = false;
  int _token = 0;

  static const int _pageSize = 50;
  static final RegExp _ref = RegExp(r'^(\d{1,3})\s*[:.\s]\s*(\d{1,3})$');

  @override
  void dispose() {
    _debounce?.cancel();
    _input.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), () => _search(value));
  }

  Future<void> _search(String value) async {
    final repo = context.read<QuranRepository>();
    final q = value.trim();
    final token = ++_token;
    setState(() {
      _query = q;
      _surahs = repo.searchSurah(q);
      _loading = q.isNotEmpty;
      _ayat = const [];
      _hasMore = false;
    });
    if (q.isEmpty) return;
    final hits = await repo.searchAyat(q, limit: _pageSize);
    if (!mounted || token != _token) return;
    setState(() {
      _ayat = hits;
      _hasMore = hits.length == _pageSize;
      _loading = false;
    });
  }

  Future<void> _loadMore() async {
    final repo = context.read<QuranRepository>();
    final token = _token;
    setState(() => _loading = true);
    final hits = await repo.searchAyat(_query, limit: _pageSize, offset: _ayat.length);
    if (!mounted || token != _token) return;
    setState(() {
      _ayat = [..._ayat, ...hits];
      _hasMore = hits.length == _pageSize;
      _loading = false;
    });
  }

  void _open(int surah, int ayah) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ReaderPage.surah(surah: surah, initialAyah: ayah),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final repo = context.read<QuranRepository>();
    final match = _ref.firstMatch(_query);
    (int, int)? ref;
    if (match != null) {
      final s = int.parse(match.group(1)!);
      final a = int.parse(match.group(2)!);
      if (s >= 1 && s <= 114 && a >= 1 && a <= repo.surah(s).ayahCount) ref = (s, a);
    }

    final children = <Widget>[];
    if (_query.isEmpty) {
      children.addAll([
        _SectionLabel('Coba cari'),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final s in const ['kahf', 'yasin', 'jalan yang lurus', 'الرحمن', '2:255', 'sabar'])
              ActionChip(
                label: Text(s, style: TextStyle(fontFamily: s.contains(RegExp('[؀-ۿ]')) ? kFontArab : kFontLatin)),
                onPressed: () {
                  _input.text = s;
                  _search(s);
                },
              ),
          ],
        ),
        const SizedBox(height: 16),
        Text(
          'Pencarian bekerja tanpa internet. Bisa memakai nama surat, nomor ayat seperti 2:255, potongan teks Arab, bacaan latin, atau kata dalam terjemahan.',
          style: TextStyle(fontSize: 12.5, color: c.muted, height: 1.5),
        ),
      ]);
    } else {
      if (ref != null) {
        final (s, a) = ref;
        children.addAll([
          _SectionLabel('Nomor ayat'),
          _ResultTile(
            leading: StarNumber(text: '$s:$a', color: c.primary, size: 40),
            title: 'Buka ${repo.surah(s).latin} ayat $a',
            subtitle: 'Langsung menuju ayat',
            onTap: () => _open(s, a),
          ),
        ]);
      }
      if (_surahs.isNotEmpty) {
        children.add(_SectionLabel('Surat'));
        for (final s in _surahs) {
          children.add(
            _ResultTile(
              leading: StarNumber(text: '${s.number}', color: c.primary),
              title: s.latin,
              subtitle: '${s.meaning} · ${s.ayahCount} ayat',
              trailing: Text(s.arabic, style: const TextStyle(fontFamily: kFontArab, fontSize: 19)),
              onTap: () => _open(s.number, 1),
            ),
          );
        }
      }
      if (_ayat.isNotEmpty) {
        children.add(_SectionLabel('Ayat (${_ayat.length}${_hasMore ? '+' : ''})'));
        for (final h in _ayat) {
          children.add(
            _ResultTile(
              leading: StarNumber(text: '${h.surah}:${h.ayah}', color: c.primary, size: 40),
              title: '${repo.surah(h.surah).latin} ayat ${h.ayah}',
              subtitleWidget: _Highlighted(text: h.text, query: _query),
              onTap: () => _open(h.surah, h.ayah),
            ),
          );
        }
        if (_hasMore && !_loading) {
          children.add(
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Center(
                child: TextButton(onPressed: _loadMore, child: const Text('Tampilkan lebih banyak')),
              ),
            ),
          );
        }
      }
      if (_loading) {
        children.add(
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          ),
        );
      } else if (ref == null && _surahs.isEmpty && _ayat.isEmpty) {
        children.add(
          Padding(
            padding: const EdgeInsets.only(top: 32),
            child: Text(
              'Tidak ada hasil untuk “$_query”. Coba nama surat seperti kahf, kata dalam terjemahan seperti lurus, atau nomor ayat seperti 2:255.',
              textAlign: TextAlign.center,
              style: TextStyle(color: c.muted, height: 1.5),
            ),
          ),
        );
      }
    }

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayFor(context),
      child: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 6, 16, 6),
                child: Row(
                  children: [
                    IconButton(tooltip: 'Kembali', onPressed: () => Navigator.of(context).maybePop(), icon: const Icon(Icons.arrow_back_rounded)),
                    Expanded(
                      child: TextField(
                        controller: _input,
                        autofocus: true,
                        textInputAction: TextInputAction.search,
                        onChanged: _onChanged,
                        onSubmitted: _search,
                        decoration: InputDecoration(
                          hintText: 'Surat, terjemahan, Arab, atau 2:255',
                          prefixIcon: Icon(Icons.search_rounded, color: c.muted),
                          suffixIcon: _input.text.isEmpty
                              ? null
                              : IconButton(
                                  tooltip: 'Hapus',
                                  onPressed: () {
                                    _input.clear();
                                    _search('');
                                  },
                                  icon: Icon(Icons.close_rounded, color: c.muted),
                                ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: EdgeInsets.fromLTRB(16, 4, 16, 24 + MediaQuery.paddingOf(context).bottom),
                  children: children,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 14, 2, 6),
      child: Text(
        text.toUpperCase(),
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 0.6, color: AppColors.of(context).muted),
      ),
    );
  }
}

class _ResultTile extends StatelessWidget {
  const _ResultTile({required this.leading, required this.title, this.subtitle, this.subtitleWidget, this.trailing, required this.onTap});
  final Widget leading;
  final String title;
  final String? subtitle;
  final Widget? subtitleWidget;
  final Widget? trailing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            leading,
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 2),
                  if (subtitleWidget != null) subtitleWidget! else if (subtitle != null) Text(subtitle!, style: TextStyle(fontSize: 12, color: c.muted)),
                ],
              ),
            ),
            if (trailing != null) ...[const SizedBox(width: 8), trailing!],
          ],
        ),
      ),
    );
  }
}

/// Potongan terjemahan dengan kata kunci ditandai.
class _Highlighted extends StatelessWidget {
  const _Highlighted({required this.text, required this.query});
  final String text;
  final String query;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final style = TextStyle(fontSize: 12.5, color: c.muted, height: 1.45);
    final i = query.isEmpty ? -1 : text.toLowerCase().indexOf(query.toLowerCase());
    if (i < 0) return Text(text, maxLines: 3, overflow: TextOverflow.ellipsis, style: style);
    final start = i > 60 ? i - 50 : 0;
    return Text.rich(
      TextSpan(
        style: style,
        children: [
          TextSpan(text: '${start > 0 ? '… ' : ''}${text.substring(start, i)}'),
          TextSpan(
            text: text.substring(i, i + query.length),
            style: TextStyle(color: c.ink, fontWeight: FontWeight.w700, backgroundColor: c.highlight),
          ),
          TextSpan(text: text.substring(i + query.length)),
        ],
      ),
      maxLines: 3,
      overflow: TextOverflow.ellipsis,
    );
  }
}
