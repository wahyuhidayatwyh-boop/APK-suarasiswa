import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:suara_siswa/core/constants/app_colors.dart';
import 'package:suara_siswa/features/auth/presentation/auth_controller.dart';

class SettingsInfoScreen extends ConsumerStatefulWidget {
  final bool notifications;

  const SettingsInfoScreen({super.key, required this.notifications});

  @override
  ConsumerState<SettingsInfoScreen> createState() => _SettingsInfoScreenState();
}

class _SettingsInfoScreenState extends ConsumerState<SettingsInfoScreen> {
  bool reportUpdates = true;
  bool messages = true;
  bool announcements = true;
  bool _isSavingPrivacy = false;

  @override
  Widget build(BuildContext context) {
    if (widget.notifications) {
      return Scaffold(
        appBar: AppBar(title: const Text('Preferensi Notifikasi')),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Text('Atur pemberitahuan yang ingin Anda terima.',
                style: TextStyle(color: AppColors.textSecondary, height: 1.5)),
            const SizedBox(height: 16),
            SwitchListTile.adaptive(
              value: reportUpdates,
              onChanged: (value) => setState(() => reportUpdates = value),
              title: const Text('Perubahan status laporan'),
              subtitle: const Text('Saat Guru BK meninjau atau menindaklanjuti laporan.'),
            ),
            SwitchListTile.adaptive(
              value: messages,
              onChanged: (value) => setState(() => messages = value),
              title: const Text('Pesan konseling'),
              subtitle: const Text('Pesan baru pada percakapan privat dengan Guru BK.'),
            ),
            SwitchListTile.adaptive(
              value: announcements,
              onChanged: (value) => setState(() => announcements = value),
              title: const Text('Pengumuman sekolah'),
              subtitle: const Text('Konten dan banner baru yang diterbitkan Guru BK.'),
            ),
          ],
        ),
      );
    }

    final authState = ref.watch(authControllerProvider);
    final isStudent = !authState.isCounselor && authState.studentProfile != null;
    final hideIdentity = authState.studentProfile?.hideIdentity ?? false;

    return Scaffold(
      appBar: AppBar(title: const Text('Privasi & Kode Etik BK')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text('Privasi Anda adalah prioritas',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          const SizedBox(height: 12),
          const Text(
            'Laporan dan percakapan hanya dapat diakses oleh Anda serta Guru BK berwenang di sekolah Anda. Identitas pelapor tidak ditampilkan kepada siswa lain.',
            style: TextStyle(color: AppColors.textSecondary, height: 1.55),
          ),
          const SizedBox(height: 20),
          if (isStudent) ...[
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.border),
              ),
              child: SwitchListTile.adaptive(
                activeColor: AppColors.primary,
                secondary: Icon(
                  hideIdentity
                      ? Icons.visibility_off_rounded
                      : Icons.visibility_rounded,
                  color: AppColors.primary,
                ),
                title: const Text(
                  'Mode Anonim (Sembunyikan Nama)',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  hideIdentity
                      ? 'Status saat ini: AKTIF — Nama & kelas Anda disembunyikan sebagai "Siswa Anonim" di Guru BK.'
                      : 'Status saat ini: NONAKTIF — Nama asli & kelas Anda terlihat oleh Guru BK.',
                  style: TextStyle(
                    color: hideIdentity ? AppColors.primary : null,
                    fontWeight: hideIdentity ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
                value: hideIdentity,
                onChanged: _isSavingPrivacy
                    ? null
                    : (value) async {
                        final messenger = ScaffoldMessenger.of(context);
                        setState(() => _isSavingPrivacy = true);
                        final ok = await ref
                            .read(authControllerProvider.notifier)
                            .updateStudentIdentityPrivacy(value);
                        if (!mounted) return;
                        setState(() => _isSavingPrivacy = false);
                        messenger.clearSnackBars();
                        messenger.showSnackBar(
                          SnackBar(
                            content: Text(
                              ok
                                  ? (value
                                      ? 'Mode Anonim AKTIF: identitas Anda kini disembunyikan dari Guru BK.'
                                      : 'Mode Anonim NONAKTIF: nama asli Anda kini ditampilkan ke Guru BK.')
                                  : (ref
                                          .read(authControllerProvider)
                                          .errorMessage ??
                                      'Gagal menyimpan pengaturan privasi.'),
                            ),
                            backgroundColor:
                                ok ? AppColors.success : AppColors.error,
                          ),
                        );
                      },
              ),
            ),
            const SizedBox(height: 16),
          ] else
            const ListTile(
              leading: Icon(Icons.visibility_off_outlined, color: AppColors.primary),
              title: Text('Mode samaran'),
              subtitle: Text('Siswa dapat menyembunyikan nama asli dari tampilan Guru BK.'),
            ),
          const ListTile(
            leading: Icon(Icons.lock_outline, color: AppColors.primary),
            title: Text('Akses terbatas'),
            subtitle: Text('Data sekolah dipisahkan untuk setiap sekolah.'),
          ),
          const ListTile(
            leading: Icon(Icons.gavel_outlined, color: AppColors.primary),
            title: Text('Kode etik layanan'),
            subtitle: Text('Gunakan layanan dengan jujur dan hormati privasi semua pihak.'),
          ),
        ],
      ),
    );
  }
}
