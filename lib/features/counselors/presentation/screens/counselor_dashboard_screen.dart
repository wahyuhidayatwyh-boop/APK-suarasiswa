import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:suara_siswa/core/constants/app_colors.dart';
import 'package:suara_siswa/core/network/api_response.dart';
import 'package:suara_siswa/features/auth/presentation/auth_controller.dart';
import 'package:suara_siswa/features/notifications/data/notification_repository.dart';
import 'package:suara_siswa/features/reports/data/report_repository.dart';
import 'package:suara_siswa/shared/models/report_model.dart';
import 'package:suara_siswa/shared/utils/date_formatter.dart';
import 'package:suara_siswa/shared/widgets/app_badge.dart';
import 'package:suara_siswa/shared/widgets/modern_card.dart';
import 'package:suara_siswa/shared/widgets/section_header.dart';

class CounselorDashboardScreen extends ConsumerStatefulWidget {
  const CounselorDashboardScreen({super.key});

  @override
  ConsumerState<CounselorDashboardScreen> createState() =>
      _CounselorDashboardScreenState();
}

class _CounselorDashboardScreenState
    extends ConsumerState<CounselorDashboardScreen> {
  bool _isCodeVisible = false;

  @override
  void initState() {
    super.initState();
    _loadCodeVisibility();
  }

  Future<void> _loadCodeVisibility() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final val = prefs.getBool('show_counselor_code');
      if (val != null && mounted) {
        setState(() => _isCodeVisible = val);
      }
    } catch (_) {}
  }

  Future<void> _toggleCodeVisibility() async {
    setState(() => _isCodeVisible = !_isCodeVisible);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('show_counselor_code', _isCodeVisible);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);
    final school = authState.currentSchool;
    final counselor = authState.counselorProfile;

    final counselorName =
        counselor?.name ?? authState.user?.name ?? 'Guru BK';
    final schoolName = school?.name ?? 'Sekolah';
    final schoolCode = school?.schoolCode ?? '-';

    final reportRepo = ref.watch(reportRepositoryProvider);

    return Scaffold(
      backgroundColor: const Color(0xFFF6F7F6),
      body: SafeArea(
        child: RefreshIndicator(
          color: AppColors.primary,
          onRefresh: () async {
            ref.invalidate(reportRepositoryProvider);
          },
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            child: FutureBuilder<ApiResponse<List<ReportModel>>>(
              future: reportRepo.getReports(),
              builder: (context, snapshot) {
                final reports = snapshot.data?.data ?? [];
                final total = reports.length;
                final underReview = reports
                    .where((r) =>
                        r.status == ReportStatus.submitted ||
                        r.status == ReportStatus.underReview)
                    .length;
                final inProgress = reports
                    .where((r) => r.status == ReportStatus.inProgress)
                    .length;
                final resolved = reports
                    .where((r) =>
                        r.status == ReportStatus.resolved ||
                        r.status == ReportStatus.closed)
                    .length;

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // ─── 1. Top Header ───────────────────────────────────────
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                schoolName,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.slate900,
                                  letterSpacing: -0.3,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                counselorName,
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: AppColors.slate500,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Consumer(
                          builder: (context, ref, _) {
                            final unreadCount =
                                ref.watch(unreadNotificationsCountProvider);
                            return Stack(
                              alignment: Alignment.center,
                              children: [
                                InkWell(
                                  onTap: () => context.push('/notifications'),
                                  borderRadius: BorderRadius.circular(16),
                                  child: Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      shape: BoxShape.circle,
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black.withOpacity(0.04),
                                          blurRadius: 8,
                                          offset: const Offset(0, 2),
                                        ),
                                      ],
                                    ),
                                    child: const Icon(
                                      Icons.notifications_none_rounded,
                                      size: 20,
                                      color: AppColors.slate700,
                                    ),
                                  ),
                                ),
                                if (unreadCount > 0)
                                  Positioned(
                                    top: 4,
                                    right: 4,
                                    child: Container(
                                      width: 8,
                                      height: 8,
                                      decoration: const BoxDecoration(
                                        color: AppColors.primary,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                  ),
                              ],
                            );
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // ─── 2. Kartu Konselor & Sekolah (+ Statistik Laporan) ───
                    _buildCrimsonCounselorCard(
                      counselorName: counselorName,
                      schoolName: schoolName,
                      schoolCode: schoolCode,
                      isCodeVisible: _isCodeVisible,
                      onToggleCodeVisibility: _toggleCodeVisibility,
                      totalCount: total,
                      underReviewCount: underReview,
                      inProgressCount: inProgress,
                      resolvedCount: resolved,
                    ),
                    const SizedBox(height: 18),

                    // ─── 3. Quick Actions Icon Row (Gaya Konsisten Siswa) ───
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: _buildActionIconTile(
                            icon: Icons.meeting_room_outlined,
                            accentColor: const Color(0xFF2563EB),
                            title: 'Kelas &\nSiswa',
                            onTap: () => context.push('/counselor/classes'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _buildActionIconTile(
                            icon: Icons.person_add_alt_1_outlined,
                            accentColor: const Color(0xFF059669),
                            title: 'Undang\nGuru BK',
                            onTap: () => context.push('/counselor/invitations'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _buildActionIconTile(
                            icon: Icons.article_outlined,
                            accentColor: const Color(0xFF7C3AED),
                            title: 'Konten\nEdukasi',
                            onTap: () => context.push('/counselor/content'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _buildActionIconTile(
                            icon: Icons.assignment_outlined,
                            accentColor: AppColors.primary,
                            title: 'Semua\nLaporan',
                            onTap: () =>
                                context.push('/counselor/reports?status=ALL'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),

                    // ─── 4. Laporan Masuk Terbaru (Unified List Card) ────────
                    SectionHeader(
                      title: 'Laporan Masuk Terbaru',
                      subtitle: 'Pengaduan siswa yang membutuhkan perhatian',
                      actionText: 'Lihat Semua',
                      onAction: () =>
                          context.push('/counselor/reports?status=ALL'),
                      padding: EdgeInsets.zero,
                    ),
                    const SizedBox(height: 10),
                    if (reports.isEmpty)
                      ModernCard(
                        borderRadius: 18,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 18, vertical: 22),
                        child: Center(
                          child: Column(
                            children: [
                              Container(
                                width: 42,
                                height: 42,
                                decoration: const BoxDecoration(
                                  color: AppColors.lightRed,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(Icons.inbox_outlined,
                                    color: AppColors.primary, size: 20),
                              ),
                              const SizedBox(height: 10),
                              const Text(
                                'Belum Ada Laporan Masuk',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.slate800,
                                ),
                              ),
                              const SizedBox(height: 3),
                              const Text(
                                'Laporan pengaduan siswa akan muncul di sini secara real-time.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                    fontSize: 11.5, color: AppColors.slate500),
                              ),
                            ],
                          ),
                        ),
                      )
                    else
                      Container(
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
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Column(
                          children:
                              List.generate(reports.take(5).length, (index) {
                            final item = reports[index];
                            final isBullying =
                                item.type == ReportType.bullying ||
                                    item.category
                                        .toLowerCase()
                                        .contains('bully');
                            final accentColor = isBullying
                                ? const Color(0xFFDC2626)
                                : item.type == ReportType.konseling
                                    ? const Color(0xFF059669)
                                    : item.type == ReportType.kritikSaran
                                        ? const Color(0xFF7C3AED)
                                        : const Color(0xFF2563EB);

                            return InkWell(
                              onTap: () =>
                                  context.push('/counselor/reports/${item.id}'),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 14, vertical: 10),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 38,
                                      height: 38,
                                      decoration: BoxDecoration(
                                        color: accentColor.withOpacity(0.12),
                                        shape: BoxShape.circle,
                                      ),
                                      child: Icon(
                                        isBullying
                                            ? Icons.shield_rounded
                                            : item.type == ReportType.konseling
                                                ? Icons
                                                    .volunteer_activism_rounded
                                                : item.type ==
                                                        ReportType.kritikSaran
                                                    ? Icons
                                                        .chat_bubble_outline_rounded
                                                    : Icons.lightbulb_rounded,
                                        color: accentColor,
                                        size: 18,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            item.category.isNotEmpty
                                                ? item.category
                                                : item.type.label,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w700,
                                              color: AppColors.slate900,
                                              height: 1.25,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            '${item.studentName ?? "Siswa"} (${item.className ?? "-"})',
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
                                    const SizedBox(width: 8),
                                    Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.end,
                                      children: [
                                        AppBadge.statusIcon(item.status),
                                        const SizedBox(height: 4),
                                        Text(
                                          AppDateFormatter.formatShort(
                                              item.createdAt),
                                          style: const TextStyle(
                                            fontSize: 10,
                                            color: AppColors.slate400,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }),
                        ),
                      ),
                    const SizedBox(height: 96),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  // ─── Refined Counselor Portal Card (+ Statistik Laporan) ──────────────────
  Widget _buildCrimsonCounselorCard({
    required String counselorName,
    required String schoolName,
    required String schoolCode,
    required bool isCodeVisible,
    required VoidCallback onToggleCodeVisibility,
    required int totalCount,
    required int underReviewCount,
    required int inProgressCount,
    required int resolvedCount,
  }) {
    return ModernCard(
      variant: ModernCardVariant.crimson,
      borderRadius: 18,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'PORTAL GURU BK & KONSELOR',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.18),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Text(
                  'TERDAFTAR',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.4,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // School Join Code
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'KODE BERGABUNG SEKOLAH',
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 9,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.5,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        isCodeVisible
                            ? schoolCode
                            : '•••• •••• ${schoolCode.length >= 3 ? schoolCode.substring(schoolCode.length - 3) : schoolCode}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.1,
                        ),
                      ),
                      const SizedBox(width: 8),
                      InkWell(
                        onTap: onToggleCodeVisibility,
                        borderRadius: BorderRadius.circular(14),
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: Icon(
                            isCodeVisible
                                ? Icons.visibility_off_rounded
                                : Icons.visibility_rounded,
                            size: 16,
                            color: Colors.white70,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              InkWell(
                onTap: () {
                  Clipboard.setData(ClipboardData(text: schoolCode));
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Kode sekolah berhasil disalin!'),
                      duration: Duration(seconds: 1),
                    ),
                  );
                },
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.copy_rounded, size: 12, color: Colors.white),
                      SizedBox(width: 4),
                      Text(
                        'Salin',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Counselor and School Name
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                flex: 3,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'KONSELOR',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 9,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      counselorName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Flexible(
                flex: 2,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    const Text(
                      'SEKOLAH',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 9,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      schoolName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Statistik Laporan di dalam Kartu Portal Guru BK
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 9),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _buildCardStatusItem(
                    label: 'Semua',
                    value: '$totalCount',
                    onTap: () =>
                        context.push('/counselor/reports?status=ALL'),
                  ),
                ),
                Container(
                    width: 1, height: 24, color: Colors.white.withOpacity(0.22)),
                Expanded(
                  child: _buildCardStatusItem(
                    label: 'Ditinjau',
                    value: '$underReviewCount',
                    onTap: () =>
                        context.push('/counselor/reports?status=UNDER_REVIEW'),
                  ),
                ),
                Container(
                    width: 1, height: 24, color: Colors.white.withOpacity(0.22)),
                Expanded(
                  child: _buildCardStatusItem(
                    label: 'Diproses',
                    value: '$inProgressCount',
                    onTap: () =>
                        context.push('/counselor/reports?status=IN_PROGRESS'),
                  ),
                ),
                Container(
                    width: 1, height: 24, color: Colors.white.withOpacity(0.22)),
                Expanded(
                  child: _buildCardStatusItem(
                    label: 'Selesai',
                    value: '$resolvedCount',
                    onTap: () =>
                        context.push('/counselor/reports?status=RESOLVED'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCardStatusItem({
    required String label,
    required String value,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.w800,
              height: 1.1,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: Colors.white.withOpacity(0.85),
              fontSize: 10,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionIconTile({
    required IconData icon,
    required Color accentColor,
    required String title,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 58,
            height: 54,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.04),
                  blurRadius: 10,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Center(
              child: Icon(icon, color: accentColor, size: 22),
            ),
          ),
          const SizedBox(height: 7),
          Text(
            title,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: AppColors.slate800,
              height: 1.2,
            ),
          ),
        ],
      ),
    );
  }
}
