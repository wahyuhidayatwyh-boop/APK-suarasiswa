import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:suara_siswa/core/constants/api_endpoints.dart';
import 'package:suara_siswa/core/constants/app_colors.dart';
import 'package:suara_siswa/features/auth/presentation/auth_controller.dart';
import 'package:suara_siswa/features/reports/data/report_repository.dart';
import 'package:suara_siswa/shared/models/report_model.dart';
import 'package:suara_siswa/shared/utils/date_formatter.dart';
import 'package:suara_siswa/shared/widgets/app_button.dart';
import 'package:suara_siswa/shared/widgets/app_text_field.dart';

class CreateReportScreen extends ConsumerStatefulWidget {
  final String? initialType;

  const CreateReportScreen({super.key, this.initialType});

  @override
  ConsumerState<CreateReportScreen> createState() => _CreateReportScreenState();
}

class _CreateReportScreenState extends ConsumerState<CreateReportScreen> {
  final _formKey = GlobalKey<FormState>();

  late ReportType _selectedType;
  late String _selectedCategory;
  String _reporterType = 'KORBAN';
  ReportPriority _selectedPriority = ReportPriority.normal;
  DateTime _incidentDate = DateTime.now();

  final TextEditingController _locationController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();
  final List<String> _attachments = [];
  bool _isSubmitting = false;
  bool _isUploading = false;
  bool _isSavingPrivacy = false;
  bool? _hideIdentitySelection;
  Future<bool>? _pendingPrivacySave;

  final Map<ReportType, List<String>> _categoriesByType = {
    ReportType.bullying: [
      'Verbal (Ejekan / Julukan)',
      'Fisik (Pukulan / Dorongan)',
      'Cyberbullying (Media Sosial / Chat)',
      'Pengucilan / Diskriminasi Sosial',
      'Pemalakan / Pemerasan',
      'Ancaman / Intimidasi',
      'Lainnya',
    ],
    ReportType.konseling: [
      'Konseling Pribadi / Emosional',
      'Masalah Belajar & Akademik',
      'Hubungan Pertemanan & Sosial',
      'Kecemasan / Masalah Mental',
      'Bimbingan Minat & Karir',
      'Lainnya',
    ],
    ReportType.kritikSaran: [
      'Fasilitas & Sarana Sekolah',
      'Kebersihan & Lingkungan',
      'Kegiatan & Ekstrakurikuler',
      'Pelayanan Pembelajaran',
      'Kantin & Makanan',
      'Lainnya',
    ],
    ReportType.aspirasi: [
      'Ide Kegiatan & Program Siswa',
      'Inovasi Lingkungan Sekolah',
      'Aspirasi Minat & Bakat',
      'Organisasi Siswa (OSIS/MPK)',
      'Lainnya',
    ],
  };

  @override
  void initState() {
    super.initState();
    _selectedType = ReportType.fromString(widget.initialType);
    _selectedCategory = _categoriesByType[_selectedType]!.first;
  }

  @override
  void dispose() {
    _locationController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _incidentDate,
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now(),
    );
    if (picked != null) {
      setState(() => _incidentDate = picked);
    }
  }

  Future<void> _handleSubmit() async {
    if (!_formKey.currentState!.validate()) return;

    final authState = ref.read(authControllerProvider);
    final school = authState.currentSchool;
    if (school == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
              'Kamu belum tergabung dalam sekolah. Silakan gabung sekolah terlebih dahulu.'),
          backgroundColor: AppColors.primary,
        ),
      );
      return;
    }

    final finalLocation = _selectedType == ReportType.aspirasi &&
            _locationController.text.trim().isEmpty
        ? 'Lingkungan Sekolah'
        : _locationController.text.trim();
    final finalReporterType = _selectedType == ReportType.bullying
        ? _reporterType
        : 'PELAPOR';

    setState(() => _isSubmitting = true);
    try {
      if (_pendingPrivacySave != null) {
        try {
          await _pendingPrivacySave;
        } catch (_) {}
      }

      final effectiveHideIdentity = _hideIdentitySelection ??
          ref.read(authControllerProvider).studentProfile?.hideIdentity ??
          false;

      final response = await ref.read(reportRepositoryProvider).createReport(
            type: _selectedType,
            category: _selectedCategory,
            description: _descriptionController.text.trim(),
            incidentDate: _incidentDate,
            incidentLocation: finalLocation,
            priority: _selectedPriority,
            reporterType: finalReporterType,
            hideIdentity: effectiveHideIdentity,
            attachmentUrls: _attachments,
          );

      if (!mounted) return;

      if (response.success && response.data != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
                'Laporan berhasil dikirim dan tersimpan dengan aman di Guru BK.'),
            backgroundColor: Color(0xFF059669),
          ),
        );
        context.pushReplacement('/student/reports/${response.data!.id}');
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
                response.error?.message ?? 'Gagal mengirimkan laporan pengaduan.'),
            backgroundColor: AppColors.primary,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _showAttachmentSourceDialog({int? replaceIndex}) async {
    if (replaceIndex == null && _attachments.length >= 3) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Maksimal 3 foto yang dapat dilampirkan.'),
          backgroundColor: AppColors.primary,
        ),
      );
      return;
    }

    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                replaceIndex != null ? 'Ganti Foto' : 'Pilih Sumber Foto',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppColors.slate900,
                ),
              ),
              const SizedBox(height: 12),
              ListTile(
                leading: const Icon(Icons.photo_library_rounded,
                    color: AppColors.primary),
                title: const Text('Galeri Foto',
                    style: TextStyle(fontWeight: FontWeight.w600)),
                onTap: () => Navigator.pop(ctx, ImageSource.gallery),
              ),
              ListTile(
                leading: const Icon(Icons.camera_alt_rounded,
                    color: Color(0xFF2563EB)),
                title: const Text('Ambil dari Kamera',
                    style: TextStyle(fontWeight: FontWeight.w600)),
                onTap: () => Navigator.pop(ctx, ImageSource.camera),
              ),
            ],
          ),
        ),
      ),
    );

    if (source != null) {
      await _pickAndUploadImage(source, replaceIndex: replaceIndex);
    }
  }

  Future<void> _pickAndUploadImage(ImageSource source,
      {int? replaceIndex}) async {
    final picker = ImagePicker();
    final file = await picker.pickImage(
      source: source,
      imageQuality: 70,
      maxWidth: 1200,
    );
    if (file == null || !mounted) return;

    setState(() => _isUploading = true);
    try {
      final bytes = await file.readAsBytes();
      final response = await ref
          .read(apiClientProvider)
          .uploadBytes(ApiEndpoints.uploads, bytes, fileName: file.name);

      if (!mounted) return;
      setState(() => _isUploading = false);

      final relativeUrl = response.data?['url'] as String?;
      if (response.success && relativeUrl != null) {
        final attachmentUrl = relativeUrl.startsWith('http')
            ? relativeUrl
            : '${ApiEndpoints.baseUrl}$relativeUrl';
        setState(() {
          if (replaceIndex != null && replaceIndex < _attachments.length) {
            _attachments[replaceIndex] = attachmentUrl;
          } else {
            _attachments.add(attachmentUrl);
          }
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Foto bukti berhasil diunggah ke remote server.'),
            backgroundColor: Color(0xFF059669),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
                response.error?.message ?? 'Upload bukti foto gagal.'),
            backgroundColor: AppColors.primary,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _isUploading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Terjadi kesalahan saat memproses gambar: $e'),
          backgroundColor: AppColors.primary,
        ),
      );
    }
  }

  void _showImagePreviewDialog(String url, int index) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Align(
              alignment: Alignment.topRight,
              child: IconButton(
                icon: const Icon(Icons.close_rounded,
                    color: Colors.white, size: 28),
                onPressed: () => Navigator.pop(ctx),
              ),
            ),
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Image.network(
                url,
                fit: BoxFit.contain,
                errorBuilder: (context, error, stackTrace) => const Center(
                  child: Icon(Icons.broken_image_rounded,
                      color: Colors.white, size: 48),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: AppColors.slate900,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  icon: const Icon(Icons.sync_rounded, size: 16),
                  label: const Text('Ganti Foto'),
                  onPressed: () {
                    Navigator.pop(ctx);
                    _showAttachmentSourceDialog(replaceIndex: index);
                  },
                ),
                const SizedBox(width: 12),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFEF4444),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  icon: const Icon(Icons.delete_outline_rounded, size: 16),
                  label: const Text('Hapus'),
                  onPressed: () {
                    Navigator.pop(ctx);
                    setState(() => _attachments.removeAt(index));
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF6F7F6),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF6F7F6),
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        title: const Text(
          'Buat Pengaduan & Konseling',
          style: TextStyle(
            fontSize: 16.5,
            fontWeight: FontWeight.w800,
            color: AppColors.slate900,
            letterSpacing: -0.3,
          ),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ─── 1. Segmented Pill Type Selector (Compact) ───────────────
                Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE8ECE9),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(
                    children: ReportType.values.map((type) {
                      final isSelected = _selectedType == type;
                      return Expanded(
                        child: GestureDetector(
                          onTap: () {
                            setState(() {
                              _selectedType = type;
                              _selectedCategory =
                                  _categoriesByType[type]!.first;
                            });
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            padding: const EdgeInsets.symmetric(vertical: 7.5),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? Colors.white
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(15),
                              boxShadow: isSelected
                                  ? [
                                      BoxShadow(
                                        color:
                                            AppColors.slate900.withOpacity(0.05),
                                        blurRadius: 6,
                                        offset: const Offset(0, 1.5),
                                      ),
                                    ]
                                  : null,
                            ),
                            child: Text(
                              type.label.split(' ').first,
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: isSelected
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: isSelected
                                    ? AppColors.primary
                                    : AppColors.slate600,
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(height: 12),

                // ─── 2. Compact Upload Area Langsung di Background ───────────
                InkWell(
                  onTap: (_isUploading || _attachments.length >= 3)
                      ? null
                      : () => _showAttachmentSourceDialog(),
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.slate900.withOpacity(0.03),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        if (_isUploading)
                          const SizedBox(
                            width: 32,
                            height: 32,
                            child: Padding(
                              padding: EdgeInsets.all(5),
                              child: CircularProgressIndicator(
                                strokeWidth: 2.2,
                                color: AppColors.primary,
                              ),
                            ),
                          )
                        else
                          Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: _attachments.length >= 3
                                  ? AppColors.slate100
                                  : AppColors.lightRed,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              _attachments.length >= 3
                                  ? Icons.check_circle_outline_rounded
                                  : Icons.note_add_outlined,
                              color: _attachments.length >= 3
                                  ? AppColors.slate500
                                  : AppColors.primary,
                              size: 18,
                            ),
                          ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _isUploading
                                    ? 'Mengunggah bukti foto...'
                                    : _attachments.length >= 3
                                        ? 'Maksimal 3 Foto Terlampir'
                                        : 'Unggah Bukti Foto (${_attachments.length}/3)',
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.slate900,
                                ),
                              ),
                              const SizedBox(height: 1),
                              const Text(
                                'Opsional • Pilih dari galeri atau kamera',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  color: AppColors.slate500,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Icon(Icons.chevron_right_rounded,
                            size: 18, color: AppColors.slate400),
                      ],
                    ),
                  ),
                ),
                if (_attachments.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: List.generate(_attachments.length, (idx) {
                      final url = _attachments[idx];
                      return Stack(
                        clipBehavior: Clip.none,
                        children: [
                          GestureDetector(
                            onTap: () => _showImagePreviewDialog(url, idx),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: Container(
                                width: 68,
                                height: 68,
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                      color: const Color(0xFFE2E8F0)),
                                ),
                                child: Image.network(
                                  url,
                                  fit: BoxFit.cover,
                                  errorBuilder: (context, error, stackTrace) =>
                                      const Center(
                                    child: Icon(Icons.broken_image_rounded,
                                        color: AppColors.slate400),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            top: -5,
                            right: -5,
                            child: GestureDetector(
                              onTap: () =>
                                  setState(() => _attachments.removeAt(idx)),
                              child: Container(
                                padding: const EdgeInsets.all(3.5),
                                decoration: const BoxDecoration(
                                  color: AppColors.primary,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(Icons.close_rounded,
                                    size: 12, color: Colors.white),
                              ),
                            ),
                          ),
                          Positioned(
                            bottom: 3,
                            left: 3,
                            right: 3,
                            child: GestureDetector(
                              onTap: () => _showAttachmentSourceDialog(
                                  replaceIndex: idx),
                              child: Container(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 2),
                                decoration: BoxDecoration(
                                  color: Colors.black.withOpacity(0.6),
                                  borderRadius: BorderRadius.circular(5),
                                ),
                                child: const Text(
                                  'Ganti',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 9,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      );
                    }),
                  ),
                ],
                const SizedBox(height: 12),

                // ─── 3. Compact Form Fields Langsung di Background ───────────
                Text(
                  _selectedType == ReportType.bullying
                      ? 'Kategori Bullying *'
                      : _selectedType == ReportType.kritikSaran
                          ? 'Kategori Sarana & Fasilitas *'
                          : _selectedType == ReportType.aspirasi
                              ? 'Kategori Aspirasi Siswa *'
                              : 'Topik Konseling & Curhat *',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.slate800,
                  ),
                ),
                const SizedBox(height: 4),
                _buildCompactDropdownContainer(
                  child: DropdownButton<String>(
                    isExpanded: true,
                    isDense: true,
                    value: _selectedCategory,
                    icon: const Icon(Icons.keyboard_arrow_down_rounded,
                        size: 20, color: AppColors.slate500),
                    items: _categoriesByType[_selectedType]!.map((cat) {
                      return DropdownMenuItem(
                        value: cat,
                        child: Text(
                          cat,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
                            color: AppColors.slate800,
                          ),
                        ),
                      );
                    }).toList(),
                    onChanged: (val) {
                      if (val != null) {
                        setState(() => _selectedCategory = val);
                      }
                    },
                  ),
                ),
                const SizedBox(height: 10),

                // Incident Date
                Text(
                  _selectedType == ReportType.bullying
                      ? 'Tanggal Kejadian *'
                      : _selectedType == ReportType.kritikSaran
                          ? 'Tanggal Masalah Ditemukan *'
                          : _selectedType == ReportType.aspirasi
                              ? 'Tanggal Aspirasi *'
                              : 'Tanggal Pengajuan Konseling *',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.slate800,
                  ),
                ),
                const SizedBox(height: 4),
                InkWell(
                  onTap: _pickDate,
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 11),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                          color: const Color(0xFFEDF2F7), width: 1),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.slate900.withOpacity(0.03),
                          blurRadius: 10,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          AppDateFormatter.format(_incidentDate,
                              pattern: 'dd MMMM yyyy'),
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
                            color: AppColors.slate800,
                          ),
                        ),
                        const Icon(Icons.calendar_today_rounded,
                            size: 15, color: AppColors.primary),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),

                // Location (Kecuali Aspirasi)
                if (_selectedType != ReportType.aspirasi) ...[
                  AppTextField(
                    compact: true,
                    label: _selectedType == ReportType.bullying
                        ? 'Lokasi Kejadian *'
                        : _selectedType == ReportType.kritikSaran
                            ? 'Nama / Lokasi Fasilitas *'
                            : 'Waktu / Tempat Bertemu Nyaman (Opsional)',
                    hint: _selectedType == ReportType.bullying
                        ? 'misal: Kantin, Lapangan, Kelas X RPL 1'
                        : _selectedType == ReportType.kritikSaran
                            ? 'misal: Lab Komputer 2, Toilet Lantai 2'
                            : 'misal: Ruang BK Saat Jam Istirahat',
                    controller: _locationController,
                    validator: (val) {
                      if (_selectedType == ReportType.konseling) {
                        return null;
                      }
                      if (val == null || val.trim().isEmpty) {
                        return 'Lokasi wajib diisi';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 10),
                ],

                // Status Pelapor & Tingkat Urgensi sebagai Dropdown
                Row(
                  children: [
                    if (_selectedType == ReportType.bullying) ...[
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Status Pelapor *',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: AppColors.slate800,
                              ),
                            ),
                            const SizedBox(height: 4),
                            _buildCompactDropdownContainer(
                              child: DropdownButton<String>(
                                isExpanded: true,
                                isDense: true,
                                value: _reporterType,
                                icon: const Icon(
                                    Icons.keyboard_arrow_down_rounded,
                                    size: 18,
                                    color: AppColors.slate500),
                                items: const [
                                  DropdownMenuItem(
                                    value: 'KORBAN',
                                    child: Text(
                                      'Korban Langsung',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w500,
                                        color: AppColors.slate800,
                                      ),
                                    ),
                                  ),
                                  DropdownMenuItem(
                                    value: 'SAKSI',
                                    child: Text(
                                      'Saksi Kejadian',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w500,
                                        color: AppColors.slate800,
                                      ),
                                    ),
                                  ),
                                ],
                                onChanged: (val) {
                                  if (val != null) {
                                    setState(() => _reporterType = val);
                                  }
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                    ],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _selectedType == ReportType.bullying
                                ? 'Tingkat Urgensi'
                                : _selectedType == ReportType.kritikSaran
                                    ? 'Tingkat Kerusakan'
                                    : _selectedType == ReportType.aspirasi
                                        ? 'Prioritas Usulan'
                                        : 'Kebutuhan Pendampingan',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppColors.slate800,
                            ),
                          ),
                          const SizedBox(height: 4),
                          _buildCompactDropdownContainer(
                            child: DropdownButton<ReportPriority>(
                              isExpanded: true,
                              isDense: true,
                              value: _selectedPriority,
                              icon: const Icon(
                                  Icons.keyboard_arrow_down_rounded,
                                  size: 18,
                                  color: AppColors.slate500),
                              items: ReportPriority.values.map((priority) {
                                final color = priority == ReportPriority.urgent
                                    ? AppColors.primary
                                    : priority == ReportPriority.tinggi
                                        ? const Color(0xFFD97706)
                                        : const Color(0xFF059669);
                                return DropdownMenuItem(
                                  value: priority,
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 8,
                                        height: 8,
                                        decoration: BoxDecoration(
                                          color: color,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          priority.label,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.slate800,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              }).toList(),
                              onChanged: (val) {
                                if (val != null) {
                                  setState(() => _selectedPriority = val);
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),

                // Description
                AppTextField(
                  compact: true,
                  label: _selectedType == ReportType.bullying
                      ? 'Kronologi Kejadian Bullying *'
                      : _selectedType == ReportType.kritikSaran
                          ? 'Deskripsi Masalah & Usulan Perbaikan *'
                          : _selectedType == ReportType.aspirasi
                              ? 'Uraian Ide & Manfaat bagi Sekolah *'
                              : 'Hal yang Ingin Diceritakan / Dicurhatkan *',
                  hint: _selectedType == ReportType.bullying
                      ? 'Ceritakan apa yang terjadi secara jelas dan kronologinya...'
                      : _selectedType == ReportType.kritikSaran
                          ? 'Jelaskan fasilitas yang rusak dan usulan solusinya...'
                          : _selectedType == ReportType.aspirasi
                              ? 'Jelaskan ide kamu serta dampak positifnya...'
                              : 'Tuliskan secara terbuka apa yang sedang kamu alami...',
                  controller: _descriptionController,
                  maxLines: 3,
                  validator: (val) {
                    if (val == null || val.trim().isEmpty) {
                      return 'Deskripsi wajib diisi';
                    }
                    if (val.trim().length < 15) {
                      return 'Berikan deskripsi yang lebih jelas (minimal 15 karakter)';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                // ─── 4. Student Identity Visibility Control ───────────────────
                Builder(
                  builder: (context) {
                    final hideIdentity = _hideIdentitySelection ??
                        ref.watch(authControllerProvider).studentProfile?.hideIdentity ??
                        false;
                    return Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: hideIdentity
                              ? AppColors.primary.withOpacity(0.35)
                              : const Color(0xFFEDF2F7),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            hideIdentity
                                ? Icons.visibility_off_rounded
                                : Icons.badge_outlined,
                            size: 20,
                            color: hideIdentity
                                ? AppColors.primary
                                : const Color(0xFF2563EB),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Mode Anonim (Sembunyikan Nama)',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.slate900,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  hideIdentity
                                      ? 'Status saat ini: AKTIF — Guru BK hanya melihat "Siswa Anonim".'
                                      : 'Status saat ini: NONAKTIF — Guru BK melihat nama asli & kelas Anda.',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: hideIdentity
                                        ? FontWeight.w600
                                        : FontWeight.w400,
                                    color: hideIdentity
                                        ? AppColors.primary
                                        : AppColors.slate500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Switch.adaptive(
                            activeColor: AppColors.primary,
                            value: hideIdentity,
                            onChanged: _isSavingPrivacy
                                ? null
                                : (val) async {
                                    final messenger =
                                        ScaffoldMessenger.of(context);
                                    setState(() {
                                      _hideIdentitySelection = val;
                                      _isSavingPrivacy = true;
                                    });
                                    final future = ref
                                        .read(authControllerProvider.notifier)
                                        .updateStudentIdentityPrivacy(val);
                                    _pendingPrivacySave = future;
                                    final ok = await future;
                                    if (identical(_pendingPrivacySave, future)) {
                                      _pendingPrivacySave = null;
                                    }
                                    if (!mounted) return;
                                    setState(() => _isSavingPrivacy = false);
                                    messenger.clearSnackBars();
                                    messenger.showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          ok
                                              ? (val
                                                  ? 'Mode Anonim AKTIF: nama Anda disembunyikan dari Guru BK.'
                                                  : 'Mode Anonim NONAKTIF: nama asli Anda ditampilkan ke Guru BK.')
                                              : 'Mode anonim laporan ini akan dikirim langsung saat tombol Kirim ditekan.',
                                        ),
                                        backgroundColor: ok
                                            ? AppColors.success
                                            : AppColors.slate800,
                                        behavior: SnackBarBehavior.floating,
                                      ),
                                    );
                                  },
                          ),
                        ],
                      ),
                    );
                  },
                ),
                const SizedBox(height: 14),

                // ─── 5. Submit Button ─────────────────────────────────────────
                AppButton(
                  text: 'Kirim Laporan ke Guru BK',
                  icon: const Icon(Icons.send_rounded,
                      size: 16, color: Colors.white),
                  isLoading: _isSubmitting,
                  height: 44,
                  borderRadius: 12,
                  onPressed: _handleSubmit,
                ),

                // Spacing to keep content cleanly above the floating bottom navigation bar
                const SizedBox(height: 92),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCompactDropdownContainer({required Widget child}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFEDF2F7), width: 1),
        boxShadow: [
          BoxShadow(
            color: AppColors.slate900.withOpacity(0.03),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: DropdownButtonHideUnderline(child: child),
    );
  }
}
