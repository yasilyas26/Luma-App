import 'package:flutter/material.dart';

import '../services.dart'; //AuthService (signOut, name, email)
import '../theme.dart'; //C (card, muted, accent, border, text)
import 'auth_screen.dart';
import 'profile_screen.dart';
import 'settings_screen.dart';
import 'user_avatar.dart';

/// Foto profil di pojok kanan atas, pembuka menu akun.
class ProfileMenuButton extends StatelessWidget {
  const ProfileMenuButton({super.key, required this.onChanged, this.onHistory});

  /// Callback menu Riwayat ruangan.
  final VoidCallback? onHistory;

  /// Callback refresh nama setelah dari Profil/Pengaturan.
  final VoidCallback onChanged;

  // ── Tombol avatar ──────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    // Avatar + tooltip.
    return Tooltip(
      message: 'Menu akun',
      child: GestureDetector(
        onTap: () => _openSidebar(context),
        child: const UserAvatar(size: 44),
      ),
    );
  }

  // ── Menu akun ─────────────────────────────────────────────────────────

  // Membuka menu akun.
  Future<void> _openSidebar(BuildContext context) async {
    final choice = await showGeneralDialog<String>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Tutup',
      barrierColor: Colors.black.withValues(alpha: 0.5),
      transitionDuration: const Duration(milliseconds: 280),
      pageBuilder: (_, anim, __) => _AccountSidebar(
        showHistory: onHistory != null,
        animation: CurvedAnimation(
            parent: anim,
            curve: Curves.easeOutCubic,
            reverseCurve: Curves.easeInCubic),
      ),
      // Animasi ada di _AccountSidebar.
      transitionBuilder: (_, __, ___, child) => child,
    );
    // Tidak ada pilihan.
    if (choice == null || !context.mounted) return;
    await _handleChoice(context, choice);
  }

  // Router menu: Profil, Riwayat, Pengaturan, Log out.
  Future<void> _handleChoice(BuildContext context, String choice) async {
    switch (choice) {
      case 'profile':
        await Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => const ProfileScreen()));
        onChanged();
      case 'history':
        onHistory?.call();
      case 'settings':
        await Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => const SettingsScreen()));
        onChanged();
      case 'logout':
        await _logout(context);
    }
  }

  // ── Log out ────────────────────────────────────────────────────────────

  // Alur logout.
  Future<void> _logout(BuildContext context) async {
    if (!await _confirmLogout(context)) return;
    // Hapus cache foto profil.
    ProfilePhoto.clear();
    await AuthService.signOut();
    if (!context.mounted) return;
    // Reset navigasi ke AuthScreen.
    Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const AuthScreen()), (_) => false);
  }

  // Dialog konfirmasi logout (true = lanjut).
  Future<bool> _confirmLogout(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      // Warna latar dialog.
      barrierColor: Colors.black.withValues(alpha: 0.75),
      builder: (ctx) => AlertDialog(
        backgroundColor: C.card,
        title: const Text('Keluar dari akun?'),
        content: const Text(
            'Kamu perlu login lagi untuk membuat atau bergabung ke room.'),
        actions: [
          // Batal.
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text('Batal', style: TextStyle(color: C.muted))),
          // Log out.
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Log out', style: TextStyle(color: C.accent))),
        ],
      ),
    );
    return ok == true;
  }
}

// Tampilan panel menu akun.
class _AccountSidebar extends StatelessWidget {
  const _AccountSidebar({required this.showHistory, required this.animation});

  /// Status menu Riwayat ruangan (tampil/tidak).
  final bool showHistory;

  /// Animasi geser panel.
  final Animation<double> animation;

  // ── Layout panel ───────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    // Lebar layar, maks 640px.
    final width = size.width < 640 ? size.width : 640.0;
    // Skala ukuran teks dan ikon.
    final s = (width / 390).clamp(0.85, 1.2).toDouble();
    final panelW = (340 * s) < width * 0.85 ? 340 * s : width * 0.85;
    // ClipRect: batas area animasi.
    return ClipRect(
      child: Align(
        alignment: Alignment.centerRight,
        child: SlideTransition(
          position: Tween<Offset>(begin: const Offset(1, 0), end: Offset.zero)
              .animate(animation),
          child: Material(
            color: C.card,
            child: Container(
              width: panelW,
              height: double.infinity,
              decoration: BoxDecoration(
                  border: Border(left: BorderSide(color: C.border))),
              child: SafeArea(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(20 * s, 12 * s, 20 * s, 20 * s),
                  child: Column(
                    children: [
                      // Area scroll; Log out di luarnya.
                      Expanded(
                        child: SingleChildScrollView(
                          child: Column(
                            children: [
                              _closeButton(context, s),
                              _userInfo(s),
                              _menuList(context, s),
                            ],
                          ),
                        ),
                      ),
                      _logoutButton(context, s),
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

  // ── Komponen panel ──────────────────────────────────────────────────────────

  // Tombol X.
  Widget _closeButton(BuildContext context, double s) {
    return Align(
      alignment: Alignment.centerRight,
      child: IconButton(
        onPressed: () => Navigator.pop(context),
        icon: Icon(Icons.close, color: C.muted, size: 24 * s),
        tooltip: 'Tutup',
      ),
    );
  }

  // Data akun user.
  Widget _userInfo(double s) {
    return Column(
      children: [
        UserAvatar(size: 84 * s),
        SizedBox(height: 14 * s),
        Text(AuthService.name,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 19 * s, fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        Text(AuthService.email,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 13.5 * s, color: C.muted)),
        SizedBox(height: 20 * s),
      ],
    );
  }

  // Item menu utama.
  Widget _menuList(BuildContext context, double s) {
    return Column(
      children: [
        Divider(height: 1, color: C.border),
        const SizedBox(height: 10),
        _row(context, s, 'profile', Icons.person_outline, 'Profil'),
        if (showHistory)
          _row(context, s, 'history', Icons.history, 'Riwayat ruangan'),
        _row(context, s, 'settings', Icons.settings_outlined, 'Pengaturan'),
      ],
    );
  }

  // Item Log out.
  Widget _logoutButton(BuildContext context, double s) {
    return Column(
      children: [
        Divider(height: 1, color: C.border),
        const SizedBox(height: 10),
        _row(context, s, 'logout', Icons.logout, 'Log out', color: C.accent),
      ],
    );
  }

  // Item menu. [value] kode pilihan, [s] skala, [color] warna khusus.
  Widget _row(
      BuildContext context, double s, String value, IconData icon, String label,
      {Color? color}) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => Navigator.pop(context, value),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 12 * s, vertical: 15 * s),
        child: Row(
          children: [
            Icon(icon, size: 24 * s, color: color ?? C.muted),
            SizedBox(width: 16 * s),
            Text(label,
                style: TextStyle(
                    fontSize: 16 * s,
                    fontWeight: FontWeight.w600,
                    color: color ?? C.text)),
            const Spacer(),
            // Ikon panah.
            if (color == null)
              Icon(Icons.chevron_right, size: 22 * s, color: C.muted),
          ],
        ),
      ),
    );
  }
}
