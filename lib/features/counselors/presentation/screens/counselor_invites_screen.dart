import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../auth/presentation/auth_controller.dart';

class CounselorInvitesScreen extends ConsumerStatefulWidget {
  const CounselorInvitesScreen({super.key});

  @override
  ConsumerState<CounselorInvitesScreen> createState() =>
      _CounselorInvitesScreenState();
}

class _CounselorInvitesScreenState extends ConsumerState<CounselorInvitesScreen> {
  bool _isLoading = true;
  bool _isGenerating = false;
  List<Map<String, dynamic>> _invites = [];
  List<Map<String, dynamic>> _activeCounselors = [];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    final apiClient = ref.read(apiClientProvider);

    try {
      final counselorsRes = await apiClient.get<dynamic>('/api/counselors');
      final invitesRes = await apiClient.get<dynamic>('/api/counselors/invites');

      if (mounted) {
        setState(() {
          _isLoading = false;
          if (counselorsRes.success && counselorsRes.data is List) {
            _activeCounselors = List<Map<String, dynamic>>.from(counselorsRes.data as List);
          }
          if (invitesRes.success && invitesRes.data is List) {
            _invites = List<Map<String, dynamic>>.from(invitesRes.data as List);
          }
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _generateNewInvite() async {
    if (_isGenerating) return;

    setState(() => _isGenerating = true);
    final apiClient = ref.read(apiClientProvider);

    try {
      final res = await apiClient.post<Map<String, dynamic>>('/api/counselors/invites');
      if (mounted) {
        setState(() => _isGenerating = false);
        if (res.success && res.data != null) {
          final code = res.data!['invite_code'] as String? ?? 'BK-BARU';
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Kode undangan $code berhasil dibuat di server!'),
              backgroundColor: AppColors.success,
              duration: const Duration(seconds: 2),
            ),
          );
          _loadData();
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(res.error?.message ?? 'Gagal membuat kode undangan.'),
              backgroundColor: AppColors.primary,
            ),
          );
        }
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isGenerating = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF6F7F6),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF6F7F6),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: const Text(
          'Undangan Rekan Guru BK',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: AppColors.slate900,
          ),
        ),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          color: AppColors.primary,
          onRefresh: _loadData,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Info inline langsung di background tanpa kotak border
                const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: EdgeInsets.only(top: 1),
                      child: Icon(Icons.shield_outlined, color: AppColors.slate500, size: 17),
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Kode undangan khusus untuk rekan Guru BK sekolah Anda agar dapat mengakses laporan sekolah.',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: AppColors.slate500,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Generate Button
                AppButton(
                  text: _isGenerating ? 'Membuat Kode...' : 'Buat Kode Undangan Baru',
                  icon: const Icon(Icons.add, size: 18),
                  onPressed: _isGenerating ? null : _generateNewInvite,
                ),
                const SizedBox(height: 22),

                // Active Invitations
                const Text(
                  'Kode Undangan Aktif',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AppColors.slate900,
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.04),
                        blurRadius: 14,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: _isLoading
                      ? const Padding(
                          padding: EdgeInsets.all(24),
                          child: Center(
                            child: CircularProgressIndicator(color: AppColors.primary),
                          ),
                        )
                      : _invites.isEmpty
                          ? const Padding(
                              padding: EdgeInsets.symmetric(horizontal: 14, vertical: 18),
                              child: Text(
                                'Belum ada kode undangan aktif. Tekan tombol di atas untuk membuat kode.',
                                style: TextStyle(fontSize: 12, color: AppColors.slate500),
                                textAlign: TextAlign.center,
                              ),
                            )
                          : Column(
                              children: _invites.map((inv) {
                                final code = inv['code'] as String? ?? '-';
                                return Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 36,
                                        height: 36,
                                        decoration: BoxDecoration(
                                          color: AppColors.primary.withOpacity(0.1),
                                          shape: BoxShape.circle,
                                        ),
                                        child: const Icon(
                                          Icons.vpn_key_outlined,
                                          color: AppColors.primary,
                                          size: 17,
                                        ),
                                      ),
                                      const SizedBox(width: 11),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              code,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontSize: 13.5,
                                                fontWeight: FontWeight.w800,
                                                color: AppColors.primary,
                                                letterSpacing: 0.8,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            const Text(
                                              'Status: Aktif • Berlaku 7 hari',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 11,
                                                color: AppColors.slate500,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      IconButton(
                                        onPressed: () {
                                          Clipboard.setData(ClipboardData(text: code));
                                          ScaffoldMessenger.of(context).showSnackBar(
                                            const SnackBar(
                                              content: Text('Kode undangan disalin!'),
                                              duration: Duration(seconds: 1),
                                            ),
                                          );
                                        },
                                        icon: const Icon(
                                          Icons.copy_rounded,
                                          size: 18,
                                          color: AppColors.primary,
                                        ),
                                        tooltip: 'Salin Kode',
                                      ),
                                    ],
                                  ),
                                );
                              }).toList(),
                            ),
                ),
                const SizedBox(height: 22),

                // Active Counselors List
                const Text(
                  'Guru BK Terdaftar di Sekolah Ini',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AppColors.slate900,
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.04),
                        blurRadius: 14,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: !_isLoading && _activeCounselors.isEmpty
                      ? const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 14, vertical: 18),
                          child: Text(
                            'Belum ada data Guru BK lain yang terdaftar.',
                            style: TextStyle(fontSize: 12, color: AppColors.slate500),
                            textAlign: TextAlign.center,
                          ),
                        )
                      : Column(
                          children: _activeCounselors.map((c) {
                            final name = c['name'] as String? ?? 'Guru BK';
                            final nip = c['employee_id'] as String? ?? '-';
                            final isOwner = c['is_owner'] == 1 || c['is_owner'] == true;
                            final role = isOwner ? 'Penanggung Jawab' : 'Guru BK';

                            return Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                              child: Row(
                                children: [
                                  Container(
                                    width: 36,
                                    height: 36,
                                    decoration: BoxDecoration(
                                      color: AppColors.primary.withOpacity(0.1),
                                      shape: BoxShape.circle,
                                    ),
                                    alignment: Alignment.center,
                                    child: Text(
                                      name.isNotEmpty ? name[0].toUpperCase() : 'G',
                                      style: const TextStyle(
                                        fontSize: 13,
                                        color: AppColors.primary,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 11),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.slate900,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          'NIP: $nip • $role',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 11,
                                            color: AppColors.slate500,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }).toList(),
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
