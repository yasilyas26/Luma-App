import 'package:flutter/material.dart';

import '../data.dart';
import '../network_status.dart';
import '../theme.dart';
import 'film_detail_screen.dart';
import 'h_scroll.dart';

/// Rak film horizontal dengan judul (mis. Film Teratas, Sedang Tayang).
/// Data dimuat sekali lewat [loader]; saat memuat tampil skeleton.
class FilmShelf extends StatefulWidget {
  const FilmShelf({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.loader,
  });
  final String title;
  final String subtitle;
  final IconData icon;
  final Future<List<Film>> Function() loader;

  @override
  State<FilmShelf> createState() => _FilmShelfState();
}

class _FilmShelfState extends State<FilmShelf> {
  late Future<List<Film>> _future = widget.loader();

  void _retry() => setState(() => _future = widget.loader());

  @override
  void initState() {
    super.initState();
    NetworkStatus.online.addListener(_onNetwork);
  }

  @override
  void dispose() {
    NetworkStatus.online.removeListener(_onNetwork);
    super.dispose();
  }

  bool _failed = false;

  /// Koneksi kembali: muat ulang otomatis jika sebelumnya gagal.
  void _onNetwork() {
    if (NetworkStatus.online.value && _failed && mounted) _retry();
  }

  static const _cardWidth = 116.0;
  static const _posterHeight = 172.0;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Film>>(
      future: _future,
      builder: (context, snap) {
        final loading = snap.connectionState != ConnectionState.done;
        _failed = !loading && snap.hasError;
        // Kosong: sembunyikan rak.
        if (!loading && !snap.hasError && (snap.data?.isEmpty ?? true)) {
          return const SizedBox.shrink();
        }
        return Padding(
          padding: const EdgeInsets.only(top: 26),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Row(
                  children: [
                    Icon(widget.icon, size: 20, color: C.accent),
                    const SizedBox(width: 8),
                    Text(widget.title,
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 3, 4, 12),
                child: Text(widget.subtitle,
                    style: TextStyle(fontSize: 11.5, color: C.muted)),
              ),
              if (_failed)
                ErrorView(
                  compact: true,
                  message: ErrorView.messageOf(snap.error),
                  onRetry: _retry,
                )
              else
                SizedBox(
                  height: _posterHeight + 62,
                  child: loading
                      ? ListView.separated(
                          scrollDirection: Axis.horizontal,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: 6,
                          separatorBuilder: (_, __) =>
                              const SizedBox(width: 12),
                          itemBuilder: (_, __) => const Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Skeleton(
                                  width: _cardWidth,
                                  height: _posterHeight,
                                  radius: 12),
                              SizedBox(height: 10),
                              Skeleton(width: 90, height: 12),
                              SizedBox(height: 6),
                              Skeleton(width: 46, height: 10),
                            ],
                          ),
                        )
                      : HScroll(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              for (final f in snap.data!)
                                Padding(
                                  padding: const EdgeInsets.only(right: 12),
                                  child: _card(context, f),
                                ),
                            ],
                          ),
                        ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _card(BuildContext context, Film f) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => openFilmDetail(context, f),
      child: SizedBox(
        width: _cardWidth,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Poster(f, width: _cardWidth, height: _posterHeight, radius: 12),
            const SizedBox(height: 8),
            Text(f.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontSize: 12.5, height: 1.25, fontWeight: FontWeight.w600)),
            const SizedBox(height: 2),
            Text(f.year > 0 ? '${f.year}' : '',
                style: TextStyle(fontSize: 11, color: C.muted)),
          ],
        ),
      ),
    );
  }
}
