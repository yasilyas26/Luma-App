import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'theme.dart';

/// Memantau koneksi internet.
///
/// Dua sumber:
/// 1. Sinyal perangkat/browser (`connectivity_plus`, di web = `navigator.onLine`)
///    -> cepat, tapi hanya tahu "ada jaringan", bukan "internet jalan".
/// 2. Cek nyata: mencoba mengambil berkas kecil dari server Luma.
///    Dipakai saat sinyal berubah, saat ada request yang gagal karena jaringan
///    ([reportFailure]), dan berkala selama offline sampai tersambung lagi.
class NetworkStatus {
  NetworkStatus._();

  /// `true` = internet bisa dipakai.
  static final online = ValueNotifier<bool>(true);

  static StreamSubscription<List<ConnectivityResult>>? _sub;
  static Timer? _poll;
  static Future<bool>? _probing;

  static Uri get _probeUri {
    final base = kIsWeb ? Uri.base.origin : 'https://luma-app-3d8b7.web.app';
    return Uri.parse(
        '$base/manifest.json?ping=${DateTime.now().millisecondsSinceEpoch}');
  }

  static Future<void> start() async {
    final c = Connectivity();
    try {
      final r = await c.checkConnectivity();
      if (!_hasNetwork(r)) _set(false);
    } catch (_) {
      // Plugin gagal: andalkan cek nyata saja.
    }
    _sub ??= c.onConnectivityChanged.listen(
      (r) => _hasNetwork(r) ? recheck() : _set(false),
      onError: (_) {},
    );
  }

  /// Dipanggil saat sebuah request gagal karena jaringan.
  static void reportFailure() {
    if (online.value) recheck();
  }

  /// Cek ulang koneksi secara nyata (juga dipakai tombol "Coba lagi").
  static Future<bool> recheck() async {
    final ok =
        await (_probing ??= _probe().whenComplete(() => _probing = null));
    _set(ok);
    return ok;
  }

  static Future<bool> _probe() async {
    try {
      final r = await http.get(_probeUri, headers: const {
        'Cache-Control': 'no-cache'
      }).timeout(const Duration(seconds: 5));
      return r.statusCode < 500;
    } catch (_) {
      return false;
    }
  }

  static void _set(bool value) {
    online.value = value;
    if (value) {
      _poll?.cancel();
      _poll = null;
    } else {
      // Selama offline, cek berkala agar tersambung lagi otomatis.
      _poll ??= Timer.periodic(const Duration(seconds: 4), (_) => recheck());
    }
  }

  static bool _hasNetwork(List<ConnectivityResult> r) =>
      r.any((e) => e != ConnectivityResult.none);
}

/// Tampilan status koneksi di atas seluruh aplikasi:
/// - offline: lapisan layar penuh "Kamu sedang offline" + tombol "Coba lagi",
///   menutupi semua halaman sampai koneksi kembali
/// - online lagi: pil hijau "Kembali online" sebentar di atas layar
class OfflineBanner extends StatefulWidget {
  const OfflineBanner({super.key});

  @override
  State<OfflineBanner> createState() => _OfflineBannerState();
}

class _OfflineBannerState extends State<OfflineBanner> {
  bool _offline = false;
  bool _backOnline = false;
  bool _checking = false;
  Timer? _hide;

  @override
  void initState() {
    super.initState();
    _offline = !NetworkStatus.online.value;
    NetworkStatus.online.addListener(_changed);
  }

  void _changed() {
    final offline = !NetworkStatus.online.value;
    if (offline == _offline) return;
    _hide?.cancel();
    setState(() {
      _offline = offline;
      _backOnline = !offline;
    });
    if (!offline) {
      _hide = Timer(const Duration(seconds: 2), () {
        if (mounted) setState(() => _backOnline = false);
      });
    }
  }

  Future<void> _retry() async {
    setState(() => _checking = true);
    await NetworkStatus.recheck();
    // Jeda singkat agar indikator terlihat.
    await Future<void>.delayed(const Duration(milliseconds: 600));
    if (!mounted) return;
    setState(() => _checking = false);
  }

  @override
  void dispose() {
    _hide?.cancel();
    NetworkStatus.online.removeListener(_changed);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
        children: [
          Positioned.fill(child: _fullScreen()),
          Positioned(top: 0, left: 0, right: 0, child: _onlinePill(context)),
        ],
      );

  /// Lapisan layar penuh saat offline. Menahan semua sentuhan di belakangnya.
  Widget _fullScreen() => IgnorePointer(
        ignoring: !_offline,
        child: AnimatedOpacity(
          opacity: _offline ? 1 : 0,
          duration: const Duration(milliseconds: 300),
          child: Material(
            color: Colors.black.withValues(alpha: 0.82),
            child: Center(
              child: Semantics(
                liveRegion: true,
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 360),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 88,
                          height: 88,
                          decoration: BoxDecoration(
                            color:
                                const Color(0xFFD43A4C).withValues(alpha: 0.18),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.wifi_off_rounded,
                              size: 42, color: Color(0xFFFF6B7D)),
                        ),
                        const SizedBox(height: 20),
                        const Text('Kamu sedang offline',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 20,
                                fontWeight: FontWeight.w700)),
                        const SizedBox(height: 8),
                        const Text(
                            'Periksa Wi-Fi atau data selulermu. '
                            'Luma akan tersambung lagi otomatis begitu koneksi kembali.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                color: Color(0xFFCFCFD6),
                                fontSize: 13.5,
                                height: 1.4)),
                        const SizedBox(height: 22),
                        SizedBox(
                          height: 44,
                          child: FilledButton.icon(
                            onPressed: _checking ? null : _retry,
                            style: FilledButton.styleFrom(
                              backgroundColor: C.accent,
                              disabledBackgroundColor:
                                  C.accent.withValues(alpha: 0.5),
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 22),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12)),
                            ),
                            icon: _checking
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2, color: Colors.white),
                                  )
                                : const Icon(Icons.refresh_rounded,
                                    size: 18, color: Colors.white),
                            label: Text(
                                _checking ? 'Memeriksa...' : 'Coba lagi',
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700)),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

  /// Pil hijau singkat saat koneksi kembali.
  Widget _onlinePill(BuildContext context) => IgnorePointer(
        child: AnimatedSlide(
          offset: _backOnline ? Offset.zero : const Offset(0, -1.6),
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic,
          child: AnimatedOpacity(
            opacity: _backOnline ? 1 : 0,
            duration: const Duration(milliseconds: 300),
            child: Padding(
              padding:
                  EdgeInsets.only(top: MediaQuery.paddingOf(context).top + 8),
              child: Center(
                child: Material(
                  color: const Color(0xFF2E9E5B),
                  elevation: 4,
                  borderRadius: BorderRadius.circular(20),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.wifi_rounded, size: 16, color: Colors.white),
                        SizedBox(width: 8),
                        Text('Kembali online',
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700)),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}

/// Bungkus [phoneFrame] dengan lapisan status koneksi di atasnya.
Widget appFrame(BuildContext context, Widget? child) => Stack(
      children: [
        Positioned.fill(child: phoneFrame(context, child)),
        const Positioned.fill(child: OfflineBanner()),
      ],
    );
