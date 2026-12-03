import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:suara_siswa/core/constants/app_colors.dart';
import 'package:suara_siswa/core/network/api_response.dart';
import 'package:suara_siswa/features/auth/presentation/auth_controller.dart';
import 'package:suara_siswa/features/education/data/content_repository.dart';
import 'package:suara_siswa/features/reports/data/report_repository.dart';
import 'package:suara_siswa/shared/models/content_model.dart';
import 'package:suara_siswa/shared/models/report_model.dart';
import 'package:suara_siswa/shared/utils/date_formatter.dart';
import 'package:suara_siswa/shared/widgets/app_badge.dart';
import 'package:suara_siswa/shared/widgets/modern_card.dart';
import 'package:suara_siswa/shared/widgets/section_header.dart';
import 'package:suara_siswa/shared/widgets/suara_siswa_app_bar.dart';
import 'package:suara_siswa/features/classes/presentation/widgets/select_class_modal.dart';

class StudentHomeScreen extends ConsumerStatefulWidget {
  const StudentHomeScreen({super.key});

  @override
  ConsumerState<StudentHomeScreen> createState() => _StudentHomeScreenState();
}

class _StudentHomeScreenState extends ConsumerState<StudentHomeScreen> {
  late Future<ApiResponse<List<ReportModel>>> _reportsFuture;
  late Future<ApiResponse<List<ContentModel>>> _educationFuture;

  int _educationIndex = 0;
  late final PageController _educationPageController =
      PageController(viewportFraction: 0.92);
  bool _isIdVisible = false;

  @override
  void initState() {
    super.initState();
    _loadIdVisibility();
    _refreshAll();
  }

  Future<void> _loadIdVisibility() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final val = prefs.getBool('show_student_id');
      if (val != null && mounted) {
        setState(() => _isIdVisible = val);
      }
    } catch (_) {}
  }

  Future<void> _toggleIdVisibility() async {
    setState(() => _isIdVisible = !_isIdVisible);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('show_student_id', _isIdVisible);
    } catch (_) {}
  }

  @override
  void dispose() {
    _educationPageController.dispose();
    super.dispose();
  }

  void _refreshAll() {
    _reportsFuture = ref.read(reportRepositoryProvider).getReports();
    _educationFuture = ref.read(contentRepositoryProvider).getContents(
          status: ContentStatus.published,
        );
  }

  Widget _defaultHeroImage() {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.slate900,
      ),
      child: Center(
        child: Icon(
          Icons.shield_outlined,
          size: 48,
          color: Colors.white.withOpacity(0.2),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);
    final user = authState.user;
    final student = authState.studentProfile;
    final school = authState.currentSchool;

    final rawName = student?.name ?? user?.name ?? 'Siswa';
    final studentName = rawName.trim().isNotEmpty ? rawName.trim() : 'Siswa';
    final firstName = studentName.split(' ').first;
    final hasSchool = school != null;
    final schoolName = school?.name ?? 'Belum Terdaftar di Sekolah';
    final hasClass = student?.hasClass ?? false;
    final className = hasClass ? (student?.className ?? 'Kelas') : null;
    final nisn = student?.studentId ??
        (user?.id.isNotEmpty == true && user!.id.length >= 8
            ? user.id.substring(0, 8).toUpperCase()
            : '2026-0001');

    return Scaffold(
      backgroundColor: const Color(0xFFF6F7F6),
      appBar: const SuaraSiswaTopBar(),
      body: SafeArea(
        child: RefreshIndicator(
          color: AppColors.primary,
          onRefresh: () async {
            await ref.read(authControllerProvider.notifier).checkSession();
            setState(() {
              _refreshAll();
            });
            await _reportsFuture;
          },
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ─── 1. Greeting ─────────────────────────────────────────────
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Halo, $firstName',
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: AppColors.slate900,
                        letterSpacing: -0.5,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    InkWell(
                      onTap: !hasSchool
                          ? () => context.push('/student/join-school')
                          : null,
                      child: Row(
                        children: [
                          Icon(
                            hasSchool
                                ? Icons.school_outlined
                                : Icons.add_business_rounded,
                            size: 14,
                            color: hasSchool
                                ? AppColors.slate500
                                : AppColors.primary,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              hasSchool
                                  ? (hasClass
                                      ? '$schoolName • $className'
                                      : '$schoolName • Belum Ada Kelas')
                                  : schoolName,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: hasSchool
                                    ? FontWeight.w500
                                    : FontWeight.w700,
                                color: hasSchool
                                    ? AppColors.slate600
                                    : AppColors.primary,
                              ),
                              overflow: TextOverflow.ellipsis,
                              maxLines: 1,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // ─── 2. Kartu Perlindungan Siswa (+ Status Pengaduan) ────────
                FutureBuilder<ApiResponse<List<ReportModel>>>(
                  future: _reportsFuture,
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

                    return _buildCrimsonStudentCard(
                      studentName: studentName,
                      schoolName: schoolName,
                      className: className,
                      hasClass: hasClass,
                      nisn: nisn,
                      isIdVisible: _isIdVisible,
                      onToggleIdVisibility: _toggleIdVisibility,
                      onSelectClass: () => showSelectClassModal(context, ref),
                      totalCount: total,
                      underReviewCount: underReview,
                      inProgressCount: inProgress,
                      resolvedCount: resolved,
                    );
                  },
                ),
                const SizedBox(height: 18),

                // ─── 3. Quick Action Icon Row (4 Fitur dengan Icon PNG) ──────
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _buildActionIconTile(
                        imageAsset: 'assets/images/icon1.png',
                        label: 'Anti\nBullying',
                        onTap: () =>
                            context.push('/student/create-report?type=BULLYING'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _buildActionIconTile(
                        imageAsset: 'assets/images/icon2.png',
                        label: 'Aspirasi\nSiswa',
                        onTap: () =>
                            context.push('/student/create-report?type=ASPIRASI'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _buildActionIconTile(
                        imageAsset: 'assets/images/icon3.png',
                        label: 'Kritik &\nSaran',
                        onTap: () => context
                            .push('/student/create-report?type=KRITIK_SARAN'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _buildActionIconTile(
                        imageAsset: 'assets/images/icon4.png',
                        label: 'Konseling\nPrivat',
                        onTap: () => context
                            .push('/student/create-report?type=KONSELING'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                // ─── 4. Laporan Terbaru Kamu (Di Atas Materi Edukasi) ────────
                SectionHeader(
                  title: 'Laporan Terbaru Kamu',
                  subtitle: 'Riwayat pengaduan dan status terkini',
                  actionText: 'Riwayat Lengkap',
                  onAction: () => context.push('/student/reports'),
                  padding: EdgeInsets.zero,
                ),
                const SizedBox(height: 10),
                FutureBuilder<ApiResponse<List<ReportModel>>>(
                  future: _reportsFuture,
                  builder: (context, snapshot) {
                    final reports = snapshot.data?.data ?? [];
                    if (reports.isEmpty) {
                      return ModernCard(
                        borderRadius: 18,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 18, vertical: 20),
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
                                'Belum Ada Laporan Dikirim',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.slate800,
                                ),
                              ),
                              const SizedBox(height: 3),
                              const Text(
                                'Setiap suara dan aduanmu dilindungi privasinya.',
                                style: TextStyle(
                                    fontSize: 11.5, color: AppColors.slate500),
                              ),
                            ],
                          ),
                        ),
                      );
                    }

                    final recentReports = reports.take(4).toList();
                    return Container(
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
                        children: List.generate(recentReports.length, (index) {
                          final item = recentReports[index];
                          final isBullying = item.type == ReportType.bullying ||
                              item.category.toLowerCase().contains('bully');
                          final accentColor = isBullying
                              ? const Color(0xFFDC2626)
                              : item.type == ReportType.konseling
                                  ? const Color(0xFF059669)
                                  : item.type == ReportType.kritikSaran
                                      ? const Color(0xFF7C3AED)
                                      : const Color(0xFF2563EB);

                          return InkWell(
                            onTap: () =>
                                context.push('/student/reports/${item.id}'),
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
                                              ? Icons.volunteer_activism_rounded
                                              : item.type ==
                                                      ReportType.kritikSaran
                                                  ? Icons
                                                      .chat_bubble_outline_rounded
                                                  : Icons.lightbulb_rounded,
                                      size: 18,
                                      color: accentColor,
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
                                          style: const TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.slate900,
                                            height: 1.25,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          item.type.label,
                                          style: const TextStyle(
                                            fontSize: 11,
                                            color: AppColors.slate500,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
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
                    );
                  },
                ),
                const SizedBox(height: 22),

                // ─── 5. Ruang Edukasi & Bimbingan BK (Di Bawah Laporan) ──────
                SectionHeader(
                  title: 'Materi Edukasi & Bimbingan BK',
                  subtitle: 'Panduan pencegahan bullying dan kesehatan mental',
                  padding: EdgeInsets.zero,
                ),
                const SizedBox(height: 10),
                FutureBuilder<ApiResponse<List<ContentModel>>>(
                  future: _educationFuture,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return Container(
                        height: 180,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: AppColors.borderStrong),
                        ),
                        child: const Center(
                          child: CircularProgressIndicator(
                              color: AppColors.primary, strokeWidth: 2.2),
                        ),
                      );
                    }

                    final contents = snapshot.data?.data ?? [];
                    if (contents.isEmpty) {
                      return ModernCard(
                        padding: const EdgeInsets.all(16),
                        borderRadius: 18,
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: const Color(0xFFEFF6FF),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(Icons.menu_book_rounded,
                                  color: Color(0xFF2563EB), size: 22),
                            ),
                            const SizedBox(width: 14),
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Belum Ada Materi Edukasi',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13.5,
                                      color: AppColors.slate900,
                                    ),
                                  ),
                                  SizedBox(height: 2),
                                  Text(
                                    'Guru BK akan segera membagikan panduan dan artikel bimbingan.',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: AppColors.slate500,
                                      height: 1.35,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    }

                    return Column(
                      children: [
                        SizedBox(
                          height: 180,
                          child: PageView.builder(
                            controller: _educationPageController,
                            itemCount: contents.length,
                            onPageChanged: (idx) {
                              setState(() {
                                _educationIndex = idx;
                              });
                            },
                            itemBuilder: (context, index) {
                              final item = contents[index];
                              return Padding(
                                padding: const EdgeInsets.only(right: 12),
                                child: GestureDetector(
                                  onTap: () =>
                                      context.push('/education/${item.id}'),
                                  child: Container(
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(18),
                                      border: Border.all(
                                          color: AppColors.borderStrong),
                                    ),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(18),
                                      child: Stack(
                                        fit: StackFit.expand,
                                        children: [
                                          if (item.imageUrl != null &&
                                              item.imageUrl!.isNotEmpty)
                                            Image.network(
                                              item.imageUrl!,
                                              fit: BoxFit.cover,
                                              errorBuilder: (context, error,
                                                      stackTrace) =>
                                                  _defaultHeroImage(),
                                            )
                                          else
                                            _defaultHeroImage(),
                                          Container(
                                            decoration: BoxDecoration(
                                              gradient: LinearGradient(
                                                begin: Alignment.topCenter,
                                                end: Alignment.bottomCenter,
                                                colors: [
                                                  Colors.transparent,
                                                  Colors.black
                                                      .withOpacity(0.55),
                                                  Colors.black
                                                      .withOpacity(0.88),
                                                ],
                                                stops: const [0.0, 0.45, 1.0],
                                              ),
                                            ),
                                          ),
                                          Padding(
                                            padding: const EdgeInsets.all(14),
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              mainAxisAlignment:
                                                  MainAxisAlignment.end,
                                              children: [
                                                Text(
                                                  item.title,
                                                  maxLines: 2,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    fontSize: 14.5,
                                                    fontWeight: FontWeight.w700,
                                                    color: Colors.white,
                                                    height: 1.3,
                                                  ),
                                                ),
                                                const SizedBox(height: 4),
                                                Row(
                                                  children: [
                                                    Expanded(
                                                      child: Text(
                                                        item.shortDescription,
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        style: TextStyle(
                                                          fontSize: 11.5,
                                                          color: Colors.white
                                                              .withOpacity(0.8),
                                                        ),
                                                      ),
                                                    ),
                                                    const SizedBox(width: 8),
                                                    Text(
                                                      AppDateFormatter
                                                          .formatShort(
                                                              item.createdAt),
                                                      style: TextStyle(
                                                        fontSize: 10.5,
                                                        color: Colors.white
                                                            .withOpacity(0.6),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                        if (contents.length > 1) ...[
                          const SizedBox(height: 10),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: List.generate(contents.length, (dotIdx) {
                              final isActive = dotIdx == _educationIndex;
                              return AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                curve: Curves.easeOut,
                                margin:
                                    const EdgeInsets.symmetric(horizontal: 3),
                                width: isActive ? 20 : 6,
                                height: 6,
                                decoration: BoxDecoration(
                                  color: isActive
                                      ? AppColors.primary
                                      : AppColors.slate300,
                                  borderRadius: BorderRadius.circular(3),
                                ),
                              );
                            }),
                          ),
                        ],
                      ],
                    );
                  },
                ),
                const SizedBox(height: 96),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ─── Refined Student Identity Card (with Status Pengaduan) ──────────────────
  Widget _buildCrimsonStudentCard({
    required String studentName,
    required String schoolName,
    required String? className,
    required bool hasClass,
    required String nisn,
    required bool isIdVisible,
    required VoidCallback onToggleIdVisibility,
    required VoidCallback onSelectClass,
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
                'KARTU SISWA SUARASISWA',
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
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Text(
                  'TERVERIFIKASI',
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

          // Student ID / NISN
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                isIdVisible
                    ? 'NIS $nisn'
                    : 'NIS •••• •••• ${nisn.length >= 4 ? nisn.substring(nisn.length - 4) : nisn}',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.1,
                ),
              ),
              const SizedBox(width: 8),
              InkWell(
                onTap: onToggleIdVisibility,
                borderRadius: BorderRadius.circular(14),
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Icon(
                    isIdVisible
                        ? Icons.visibility_off_rounded
                        : Icons.visibility_rounded,
                    size: 16,
                    color: Colors.white70,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Name and Class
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
                      'NAMA SISWA',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 9,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      studentName,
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
                      'KELAS',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 9,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 2),
                    if (hasClass && className != null && className.isNotEmpty)
                      InkWell(
                        onTap: onSelectClass,
                        borderRadius: BorderRadius.circular(6),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                className,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                            const Icon(Icons.edit_outlined,
                                size: 12, color: Colors.white70),
                          ],
                        ),
                      )
                    else
                      InkWell(
                        onTap: onSelectClass,
                        borderRadius: BorderRadius.circular(6),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Text(
                            '+ Pilih Kelas',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Status Pengaduan di dalam Kartu SuaraSiswa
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
                    onTap: () => context.push('/student/reports?status=ALL'),
                  ),
                ),
                Container(
                    width: 1, height: 24, color: Colors.white.withOpacity(0.22)),
                Expanded(
                  child: _buildCardStatusItem(
                    label: 'Ditinjau',
                    value: '$underReviewCount',
                    onTap: () =>
                        context.push('/student/reports?status=UNDER_REVIEW'),
                  ),
                ),
                Container(
                    width: 1, height: 24, color: Colors.white.withOpacity(0.22)),
                Expanded(
                  child: _buildCardStatusItem(
                    label: 'Diproses',
                    value: '$inProgressCount',
                    onTap: () =>
                        context.push('/student/reports?status=IN_PROGRESS'),
                  ),
                ),
                Container(
                    width: 1, height: 24, color: Colors.white.withOpacity(0.22)),
                Expanded(
                  child: _buildCardStatusItem(
                    label: 'Selesai',
                    value: '$resolvedCount',
                    onTap: () =>
                        context.push('/student/reports?status=RESOLVED'),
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

  // ─── Compact Quick Action Icon Tile (Custom Asset Icons) ───────────────────
  Widget _buildActionIconTile({
    required String imageAsset,
    required String label,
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
            padding: const EdgeInsets.all(8),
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
            child: Image.asset(
              imageAsset,
              fit: BoxFit.contain,
            ),
          ),
          const SizedBox(height: 7),
          Text(
            label,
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
