import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:suara_siswa/core/constants/app_colors.dart';
import 'package:suara_siswa/core/constants/api_endpoints.dart';
import 'package:suara_siswa/features/auth/presentation/auth_controller.dart';
import 'package:suara_siswa/features/reports/data/report_repository.dart';
import 'package:suara_siswa/shared/models/report_model.dart';
import 'package:suara_siswa/shared/utils/date_formatter.dart';
import 'package:suara_siswa/shared/widgets/app_badge.dart';
import 'package:suara_siswa/shared/widgets/app_button.dart';
import 'package:suara_siswa/shared/widgets/app_text_field.dart';
import 'package:suara_siswa/shared/widgets/milestone_stepper.dart';

class ReportDetailScreen extends ConsumerStatefulWidget {
  final String reportId;

  const ReportDetailScreen({super.key, required this.reportId});

  @override
  ConsumerState<ReportDetailScreen> createState() => _ReportDetailScreenState();
}

class _ReportDetailScreenState extends ConsumerState<ReportDetailScreen> {
  final TextEditingController _internalNotesController =
      TextEditingController();
  bool _isSavingNotes = false;

  int _calculateMilestoneStep(ReportStatus status) {
    switch (status) {
      case ReportStatus.submitted:
        return 0;
      case ReportStatus.underReview:
        return 1;
      case ReportStatus.inProgress:
      case ReportStatus.waitingForInfo:
      case ReportStatus.transferred:
        return 2;
      case ReportStatus.resolved:
      case ReportStatus.closed:
        return 3;
    }
  }

  @override
  void dispose() {
    _internalNotesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);
    final isCounselor = authState.isCounselor;
    final reportRepo = ref.watch(reportRepositoryProvider);

    return Scaffold(
      backgroundColor: const Color(0xFFF6F7F6),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF6F7F6),
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        title: const Text(
          'Detail Laporan',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: AppColors.slate900,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded, color: AppColors.slate700),
            onPressed: () => setState(() {}),
          ),
        ],
      ),
      body: FutureBuilder(
        future: reportRepo.getReportDetail(widget.reportId),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(
                  color: AppColors.primary, strokeWidth: 2.5),
            );
          }

          final report = snapshot.data?.data;
          if (report == null) {
            return const Center(
              child: Text(
                'Laporan tidak ditemukan.',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.slate500,
                ),
              ),
            );
          }

          if (_internalNotesController.text.isEmpty &&
              report.internalCounselorNotes != null) {
            _internalNotesController.text = report.internalCounselorNotes!;
          }

          final currentStep = _calculateMilestoneStep(report.status);
          final isBullying = report.type == ReportType.bullying ||
              report.category.toLowerCase().contains('bully');
          final accentColor = isBullying
              ? const Color(0xFFDC2626)
              : report.type == ReportType.konseling
                  ? const Color(0xFF059669)
                  : report.type == ReportType.kritikSaran
                      ? const Color(0xFF7C3AED)
                      : const Color(0xFF2563EB);

          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ─── Unified Detail Card (Gaya Card List Laporan) ──────────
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
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // 1. Header Row (Circle Icon + Category/Type + Status & Priority)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Container(
                              width: 42,
                              height: 42,
                              decoration: BoxDecoration(
                                color: accentColor.withOpacity(0.12),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                isBullying
                                    ? Icons.shield_rounded
                                    : report.type == ReportType.konseling
                                        ? Icons.volunteer_activism_rounded
                                        : report.type == ReportType.kritikSaran
                                            ? Icons.chat_bubble_outline_rounded
                                            : Icons.lightbulb_rounded,
                                size: 20,
                                color: accentColor,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    report.category.isNotEmpty
                                        ? report.category
                                        : report.type.label,
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.slate900,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${report.type.label} • ${AppDateFormatter.formatShort(report.createdAt)}',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: AppColors.slate500,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            if (isCounselor)
                              PopupMenuButton<ReportStatus>(
                                initialValue: report.status,
                                onSelected: (status) async {
                                  await ref
                                      .read(reportRepositoryProvider)
                                      .updateReportStatus(
                                        reportId: report.id,
                                        status: status,
                                      );
                                  if (mounted) setState(() {});
                                },
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                itemBuilder: (ctx) => ReportStatus.values
                                    .map(
                                      (s) => PopupMenuItem<ReportStatus>(
                                        value: s,
                                        child: Row(
                                          children: [
                                            AppBadge.statusIcon(s),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: Text(
                                                s.label,
                                                style: const TextStyle(
                                                  fontSize: 12.5,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ),
                                            if (report.status == s)
                                              const Icon(
                                                Icons.check_rounded,
                                                size: 16,
                                                color: AppColors.primary,
                                              ),
                                          ],
                                        ),
                                      ),
                                    )
                                    .toList(),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    AppBadge.status(report.status),
                                    const SizedBox(width: 2),
                                    const Icon(
                                      Icons.arrow_drop_down_rounded,
                                      size: 18,
                                      color: AppColors.slate600,
                                    ),
                                  ],
                                ),
                              )
                            else
                              AppBadge.status(report.status),
                            if (isCounselor)
                              PopupMenuButton<ReportPriority>(
                                initialValue: report.priority,
                                onSelected: (priority) async {
                                  await ref
                                      .read(reportRepositoryProvider)
                                      .updateReportPriority(
                                        reportId: report.id,
                                        priority: priority,
                                      );
                                  if (mounted) setState(() {});
                                },
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                itemBuilder: (ctx) => ReportPriority.values
                                    .map(
                                      (p) => PopupMenuItem<ReportPriority>(
                                        value: p,
                                        child: Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                p.label,
                                                style: const TextStyle(
                                                  fontSize: 12.5,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ),
                                            if (report.priority == p)
                                              const Icon(
                                                Icons.check_rounded,
                                                size: 16,
                                                color: AppColors.primary,
                                              ),
                                          ],
                                        ),
                                      ),
                                    )
                                    .toList(),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    AppBadge.priority(report.priority),
                                    const SizedBox(width: 2),
                                    const Icon(
                                      Icons.arrow_drop_down_rounded,
                                      size: 18,
                                      color: AppColors.slate600,
                                    ),
                                  ],
                                ),
                              )
                            else
                              AppBadge.priority(report.priority),
                          ],
                        ),

                        const Divider(
                            height: 24, thickness: 1, color: Color(0xFFF1F5F9)),

                        // 2. Milestone Stepper (Embedded)
                        MilestoneStepper(
                          embedded: true,
                          currentStepIndex: currentStep,
                          steps: const [
                            MilestoneStep(title: 'Terkirim'),
                            MilestoneStep(title: 'Ditinjau'),
                            MilestoneStep(title: 'Penanganan'),
                            MilestoneStep(title: 'Selesai'),
                          ],
                        ),

                        // 3. Reporter & Student Info (for Counselor)
                        if (isCounselor) ...[
                          const Divider(
                              height: 24,
                              thickness: 1,
                              color: Color(0xFFF1F5F9)),
                          const Row(
                            children: [
                              Icon(Icons.badge_outlined,
                                  size: 15, color: Color(0xFF2563EB)),
                              SizedBox(width: 6),
                              Text(
                                'Identitas Pelapor (Rahasia BK)',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.slate900,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          _buildDetailRow(
                              'Nama Siswa',
                              report.isIdentityHidden
                                  ? 'Siswa Anonim (Disembunyikan Siswa)'
                                  : (report.studentName ?? '-')),
                          _buildDetailRow('Kelas', report.className ?? '-'),
                          _buildDetailRow('Peran', report.reporterType),
                        ],

                        const Divider(
                            height: 24, thickness: 1, color: Color(0xFFF1F5F9)),

                        // 4. Incident Details & Kronologi
                        const Row(
                          children: [
                            Icon(Icons.event_note_rounded,
                                size: 15, color: AppColors.primary),
                            SizedBox(width: 6),
                            Text(
                              'Rincian Kejadian',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.slate900,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        _buildDetailRow('Kategori', report.category),
                        _buildDetailRow(
                          'Dilaporkan',
                          AppDateFormatter.formatDateTimeWibSingleLine(
                              report.createdAt),
                        ),
                        _buildDetailRow(
                          'Kejadian',
                          AppDateFormatter.formatDateTimeWibSingleLine(
                              report.incidentDate),
                        ),
                        _buildDetailRow('Lokasi', report.incidentLocation),
                        const SizedBox(height: 10),
                        const Text(
                          'Kronologi / Deskripsi:',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.slate800,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 10),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            report.description,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.slate800,
                              height: 1.45,
                            ),
                          ),
                        ),

                        // 5. Attachments
                        if (report.attachmentUrls.isNotEmpty) ...[
                          const Divider(
                              height: 24,
                              thickness: 1,
                              color: Color(0xFFF1F5F9)),
                          const Row(
                            children: [
                              Icon(Icons.attach_file_rounded,
                                  size: 15, color: AppColors.primary),
                              SizedBox(width: 6),
                              Text(
                                'Bukti Terlampir',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.slate900,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            children: report.attachmentUrls.map((rawUrl) {
                              final fullUrl = rawUrl.startsWith('http')
                                  ? rawUrl
                                  : '${ApiEndpoints.baseUrl}$rawUrl';

                              return GestureDetector(
                                onTap: () {
                                  showDialog(
                                    context: context,
                                    builder: (ctx) => Dialog(
                                      backgroundColor: Colors.transparent,
                                      insetPadding: const EdgeInsets.all(16),
                                      child: Stack(
                                        alignment: Alignment.topRight,
                                        children: [
                                          ClipRRect(
                                            borderRadius:
                                                BorderRadius.circular(12),
                                            child: Image.network(
                                              fullUrl,
                                              fit: BoxFit.contain,
                                            ),
                                          ),
                                          IconButton(
                                            icon: const Icon(
                                                Icons.close_rounded,
                                                color: Colors.white,
                                                size: 28),
                                            onPressed: () => Navigator.pop(ctx),
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: Container(
                                    width: 76,
                                    height: 76,
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFF1F5F9),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Stack(
                                      fit: StackFit.expand,
                                      children: [
                                        Image.network(
                                          fullUrl,
                                          fit: BoxFit.cover,
                                          errorBuilder: (context, error,
                                                  stackTrace) =>
                                              const Center(
                                            child: Icon(
                                                Icons.broken_image_rounded,
                                                color: AppColors.slate400),
                                          ),
                                        ),
                                        Positioned(
                                          bottom: 4,
                                          right: 4,
                                          child: Container(
                                            padding: const EdgeInsets.all(3),
                                            decoration: BoxDecoration(
                                              color: Colors.black54,
                                              borderRadius:
                                                  BorderRadius.circular(5),
                                            ),
                                            child: const Icon(
                                                Icons.fullscreen_rounded,
                                                color: Colors.white,
                                                size: 12),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ],

                        // 6. Internal Counselor Notes
                        if (isCounselor) ...[
                          const Divider(
                              height: 24,
                              thickness: 1,
                              color: Color(0xFFF1F5F9)),
                          const Row(
                            children: [
                              Icon(Icons.lock_person_outlined,
                                  size: 15, color: Color(0xFFD97706)),
                              SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'Catatan Internal Guru BK (Rahasia)',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.slate900,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 3),
                          const Text(
                            'Catatan ini tidak dapat dilihat oleh siswa pelapor.',
                            style: TextStyle(
                              fontSize: 11,
                              color: AppColors.slate500,
                            ),
                          ),
                          const SizedBox(height: 8),
                          AppTextField(
                            label: 'Tulis Catatan / Tindak Lanjut',
                            hint:
                                'Koordinasi dengan wali kelas, orang tua, dll.',
                            controller: _internalNotesController,
                            maxLines: 3,
                          ),
                          const SizedBox(height: 10),
                          Align(
                            alignment: Alignment.centerRight,
                            child: AppButton(
                              text: 'Simpan Catatan',
                              isLoading: _isSavingNotes,
                              width: 140,
                              height: 36,
                              borderRadius: 8,
                              onPressed: () async {
                                final messenger = ScaffoldMessenger.of(context);
                                setState(() => _isSavingNotes = true);
                                try {
                                  await ref
                                      .read(reportRepositoryProvider)
                                      .updateInternalNotes(
                                        reportId: report.id,
                                        internalNotes:
                                            _internalNotesController.text,
                                      );
                                  if (!mounted) return;
                                  messenger.showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                          'Catatan internal berhasil disimpan.'),
                                      backgroundColor: Color(0xFF059669),
                                    ),
                                  );
                                } finally {
                                  if (mounted) {
                                    setState(() => _isSavingNotes = false);
                                  }
                                }
                              },
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // ─── 7. Chat Action Button ──────────────────────────────────
                  AppButton(
                    text: 'Buka Percakapan / Konseling',
                    icon: const Icon(Icons.chat_bubble_outline_rounded,
                        size: 17, color: Colors.white),
                    height: 46,
                    borderRadius: 10,
                    onPressed: () {
                      final chatRoute = isCounselor
                          ? '/counselor/reports/${report.id}/chat'
                          : '/student/reports/${report.id}/chat';
                      context.push(chatRoute);
                    },
                  ),

                  const SizedBox(height: 20),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.slate500,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: AppColors.slate800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
