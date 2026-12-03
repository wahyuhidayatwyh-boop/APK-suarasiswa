import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../shared/models/report_model.dart';
import '../../../../shared/utils/date_formatter.dart';
import '../../../../shared/widgets/app_badge.dart';
import '../../../../shared/widgets/empty_state_view.dart';
import '../../../../shared/widgets/suara_siswa_app_bar.dart';
import '../../../reports/data/report_repository.dart';

class ChatListScreen extends ConsumerStatefulWidget {
  final bool isCounselor;

  const ChatListScreen({super.key, required this.isCounselor});

  @override
  ConsumerState<ChatListScreen> createState() => _ChatListScreenState();
}

class _ChatListScreenState extends ConsumerState<ChatListScreen> {
  late Future<dynamic> _reportsFuture;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  void _refresh() {
    setState(() {
      _reportsFuture = ref.read(reportRepositoryProvider).getReports();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF6F7F6),
      appBar: const SuaraSiswaTopBar(),
      body: SafeArea(
        child: RefreshIndicator(
          color: AppColors.primary,
          onRefresh: () async {
            _refresh();
            await _reportsFuture;
          },
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.isCounselor
                                ? 'Pesan & Konseling Siswa'
                                : 'Pesan & Konseling BK',
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              color: AppColors.slate900,
                              letterSpacing: -0.4,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 3),
                          Text(
                            widget.isCounselor
                                ? 'Daftar sesi konsultasi dan percakapan rahasia dengan siswa.'
                                : 'Komunikasi privat dan pendampingan bersama Guru BK sekolah.',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.slate500,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.all(9),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEFF6FF),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const Color(0xFFBFDBFE), width: 1),
                      ),
                      child: const Icon(
                        Icons.mark_chat_unread_outlined,
                        color: Color(0xFF2563EB),
                        size: 20,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Conversations List
                FutureBuilder(
                  future: _reportsFuture,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Padding(
                        padding: EdgeInsets.symmetric(vertical: 40),
                        child: Center(
                          child: CircularProgressIndicator(
                            color: AppColors.primary,
                            strokeWidth: 2.5,
                          ),
                        ),
                      );
                    }

                    final reports = (snapshot.data?.data as List<ReportModel>?) ?? [];

                    if (reports.isEmpty) {
                      return EmptyStateView(
                        icon: Icons.chat_bubble_outline_rounded,
                        title: widget.isCounselor
                            ? 'Belum Ada Percakapan'
                            : 'Belum Ada Pesan Konseling',
                        description: widget.isCounselor
                            ? 'Percakapan akan otomatis muncul di sini ketika siswa menyampaikan pengaduan atau meminta konseling.'
                            : 'Kamu belum memiliki sesi percakapan. Buat laporan atau konsultasi baru untuk memulai chat privat dengan Guru BK.',
                        buttonText: widget.isCounselor ? null : 'Mulai Konseling Baru',
                        onButtonPressed: widget.isCounselor
                            ? null
                            : () => context.push('/student/create-report'),
                      );
                    }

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
                        children: List.generate(reports.length, (index) {
                          final item = reports[index];
                          final isBullying = item.type == ReportType.bullying;
                          final accentColor = isBullying
                              ? const Color(0xFFDC2626)
                              : item.type == ReportType.konseling
                                  ? const Color(0xFF059669)
                                  : item.type == ReportType.kritikSaran
                                      ? const Color(0xFF7C3AED)
                                      : const Color(0xFF2563EB);

                          final partnerName = widget.isCounselor
                              ? (item.studentName != null &&
                                      item.studentName!.isNotEmpty
                                  ? '${item.studentName} (${item.className ?? "Siswa"})'
                                  : 'Siswa')
                              : 'Guru BK Sekolah';

                          return InkWell(
                            onTap: () {
                              final chatRoute = widget.isCounselor
                                  ? '/counselor/reports/${item.id}/chat'
                                  : '/student/reports/${item.id}/chat';
                              context.push(chatRoute).then((_) => _refresh());
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 10),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  Container(
                                    width: 40,
                                    height: 40,
                                    decoration: BoxDecoration(
                                      color: accentColor.withOpacity(0.12),
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(
                                      widget.isCounselor
                                          ? Icons.person_outline_rounded
                                          : Icons.psychology_alt_outlined,
                                      color: accentColor,
                                      size: 20,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          partnerName,
                                          style: const TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.slate900,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          item.category.isNotEmpty
                                              ? item.category
                                              : item.type.label,
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                            color: accentColor,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        const SizedBox(height: 1),
                                        Text(
                                          item.description,
                                          style: const TextStyle(
                                            fontSize: 11,
                                            color: AppColors.slate500,
                                            height: 1.25,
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
                                        AppDateFormatter.formatChatListTime(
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

                // Spacing above bottom bar
                const SizedBox(height: 96),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
