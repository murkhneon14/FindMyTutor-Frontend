import 'dart:io';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import '../../config/theme.dart';
import '../../models/teacher_verification_model.dart';
import '../../services/teacher_verification_service.dart';

class TeacherVerificationScreen extends StatefulWidget {
  const TeacherVerificationScreen({super.key});

  @override
  State<TeacherVerificationScreen> createState() =>
      _TeacherVerificationScreenState();
}

class _TeacherVerificationScreenState
    extends State<TeacherVerificationScreen> {
  final _service = TeacherVerificationService();
  TeacherVerification? _verification;
  bool _loading = true;
  bool _submitting = false;
  String? _error;

  // Tracks which documentType is currently uploading
  final Map<String, bool> _uploading = {};

  static const Map<String, Map<String, dynamic>> _docMeta = {
    'identity': {
      'label': 'Identity Proof',
      'subtitle': 'Aadhaar, PAN, Passport, or Voter ID',
      'icon': Icons.badge_outlined,
    },
    'qualification': {
      'label': 'Qualification Certificate',
      'subtitle': 'Degree, diploma, or mark sheet',
      'icon': Icons.school_outlined,
    },
    'experience': {
      'label': 'Experience Proof',
      'subtitle': 'Appointment letter, experience certificate',
      'icon': Icons.work_outline,
    },
    'other': {
      'label': 'Other Document',
      'subtitle': 'Any additional supporting document',
      'icon': Icons.description_outlined,
    },
  };

  @override
  void initState() {
    super.initState();
    _fetchStatus();
  }

  Future<void> _fetchStatus() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final result = await _service.getStatus();
    if (!mounted) return;
    if (result['success'] == true) {
      setState(() {
        _verification = result['verification'] as TeacherVerification;
        _loading = false;
      });
    } else {
      setState(() {
        _error = result['error'] as String?;
        _loading = false;
      });
    }
  }

  Future<void> _pickAndUpload(String documentType) async {
    // Show source picker bottom sheet
    final source = await _showSourcePicker(documentType);
    if (source == null) return;

    File? file;
    String? contentType;

    if (source == 'gallery') {
      final picker = ImagePicker();
      final picked = await picker.pickImage(source: ImageSource.gallery, imageQuality: 90);
      if (picked == null) return;
      file = File(picked.path);
      contentType = picked.path.toLowerCase().endsWith('.png')
          ? 'image/png'
          : 'image/jpeg';
    } else if (source == 'camera') {
      final picker = ImagePicker();
      final picked = await picker.pickImage(source: ImageSource.camera, imageQuality: 90);
      if (picked == null) return;
      file = File(picked.path);
      contentType = picked.path.toLowerCase().endsWith('.png')
          ? 'image/png'
          : 'image/jpeg';
    } else {
      // PDF or any file
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png'],
        withData: false,
      );
      if (result == null || result.files.isEmpty) return;
      final picked = result.files.first;
      if (picked.path == null) return;
      file = File(picked.path!);
      final ext = (picked.extension ?? '').toLowerCase();
      contentType = ext == 'pdf'
          ? 'application/pdf'
          : ext == 'png'
              ? 'image/png'
              : 'image/jpeg';
    }

    // Check file size (10 MB)
    final size = await file.length();
    if (size > 10 * 1024 * 1024) {
      if (!mounted) return;
      _showSnack('File must be 10 MB or smaller', isError: true);
      return;
    }

    setState(() => _uploading[documentType] = true);
    final result = await _service.uploadDocument(
      documentType: documentType,
      file: file,
      contentType: contentType,
    );
    if (!mounted) return;
    setState(() => _uploading[documentType] = false);

    if (result['success'] == true) {
      setState(() => _verification = result['verification'] as TeacherVerification);
      _showSnack('Document uploaded successfully');
    } else {
      _showSnack(result['error'] as String? ?? 'Upload failed', isError: true);
    }
  }

  Future<String?> _showSourcePicker(String documentType) {
    final meta = _docMeta[documentType]!;
    return showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 32),
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey[400],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Upload ${meta['label']}',
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            Text(
              'Choose how you want to upload this document',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 24),
            _sourceOption(
              context,
              icon: Icons.photo_library_outlined,
              label: 'Photo Library',
              subtitle: 'Pick an image from gallery',
              value: 'gallery',
            ),
            const SizedBox(height: 12),
            _sourceOption(
              context,
              icon: Icons.camera_alt_outlined,
              label: 'Camera',
              subtitle: 'Take a photo now',
              value: 'camera',
            ),
            const SizedBox(height: 12),
            _sourceOption(
              context,
              icon: Icons.picture_as_pdf_outlined,
              label: 'Files / PDF',
              subtitle: 'Pick a PDF or image from files',
              value: 'file',
            ),
          ],
        ),
      ),
    );
  }

  Widget _sourceOption(
    BuildContext context, {
    required IconData icon,
    required String label,
    required String subtitle,
    required String value,
  }) {
    return InkWell(
      onTap: () => Navigator.pop(context, value),
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: Theme.of(context).dividerColor.withOpacity(0.3),
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppTheme.primaryColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: AppTheme.primaryColor, size: 22),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.w600),
                  ),
                  Text(
                    subtitle,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
            Icon(
              Icons.arrow_forward_ios,
              size: 16,
              color: Theme.of(context).textTheme.bodyMedium?.color,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _submit() async {
    final missingRequired = _verification!.requiredDocumentTypes
        .where((type) =>
            !_verification!.documents.any((d) => d.type == type))
        .toList();

    if (missingRequired.isNotEmpty) {
      final labels = missingRequired
          .map((t) => _docMeta[t]?['label'] ?? t)
          .join(', ');
      _showSnack('Please upload: $labels', isError: true);
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Submit for Review'),
        content: const Text(
          'Once submitted, you cannot change your documents until the review is complete. Are you sure you want to submit?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primaryColor,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text('Submit'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() => _submitting = true);
    final result = await _service.submit();
    if (!mounted) return;
    setState(() => _submitting = false);

    if (result['success'] == true) {
      setState(() => _verification = result['verification'] as TeacherVerification);
      _showSnack(result['message'] as String? ?? 'Submitted for review!');
    } else {
      _showSnack(result['error'] as String? ?? 'Submission failed', isError: true);
    }
  }

  void _showSnack(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? AppTheme.errorColor : AppTheme.successColor,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Teacher Verification'),
        actions: [
          if (!_loading)
            IconButton(
              icon: const Icon(Icons.refresh),
              onPressed: _fetchStatus,
              tooltip: 'Refresh',
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? _buildError()
              : _buildContent(),
    );
  }

  Widget _buildError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline, size: 64, color: AppTheme.errorColor),
            const SizedBox(height: 16),
            Text(
              'Failed to load verification status',
              style: Theme.of(context).textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              _error ?? '',
              style: Theme.of(context).textTheme.bodyMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: _fetchStatus,
              icon: const Icon(Icons.refresh),
              label: const Text('Try Again'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContent() {
    final v = _verification!;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        _buildStatusBanner(v),
        const SizedBox(height: 20),
        if (v.reviewHistory.isNotEmpty) ...[
          _buildReviewHistory(v),
          const SizedBox(height: 20),
        ],
        Text(
          'Required Documents',
          style: Theme.of(context)
              .textTheme
              .titleLarge
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 4),
        Text(
          'Upload all required documents before submitting for review.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 16),
        ...v.requiredDocumentTypes.map((type) => _buildDocumentCard(type, v, required: true)),
        // Optional documents
        const SizedBox(height: 20),
        Text(
          'Optional Documents',
          style: Theme.of(context)
              .textTheme
              .titleLarge
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 4),
        Text(
          'Upload additional documents to strengthen your profile.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 16),
        ...['identity', 'qualification', 'experience', 'other']
            .where((type) => !v.requiredDocumentTypes.contains(type))
            .map((type) => _buildDocumentCard(type, v, required: false)),
        const SizedBox(height: 28),
        if (v.canSubmit) _buildSubmitButton(v),
        const SizedBox(height: 20),
      ],
    );
  }

  Widget _buildStatusBanner(TeacherVerification v) {
    final config = _statusConfig(v.status);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            (config['color'] as Color).withOpacity(0.15),
            (config['color'] as Color).withOpacity(0.05),
          ],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: (config['color'] as Color).withOpacity(0.3),
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: (config['color'] as Color).withOpacity(0.15),
              shape: BoxShape.circle,
            ),
            child: Icon(
              config['icon'] as IconData,
              color: config['color'] as Color,
              size: 28,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  config['title'] as String,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: config['color'] as Color,
                      ),
                ),
                const SizedBox(height: 4),
                Text(
                  config['subtitle'] as String,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                if (v.submittedAt != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Submitted: ${_formatDate(v.submittedAt!)}',
                    style: Theme.of(context)
                        .textTheme
                        .bodyMedium
                        ?.copyWith(fontSize: 12),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReviewHistory(TeacherVerification v) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Review History',
          style: Theme.of(context)
              .textTheme
              .titleLarge
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 12),
        ...v.reviewHistory.reversed.take(3).map((review) {
          final config = _statusConfig(review.status);
          return Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: (config['color'] as Color).withOpacity(0.3),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  config['icon'] as IconData,
                  color: config['color'] as Color,
                  size: 18,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        config['title'] as String,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: config['color'] as Color,
                          fontSize: 13,
                        ),
                      ),
                      if (review.note.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          review.note,
                          style: Theme.of(context)
                              .textTheme
                              .bodyMedium
                              ?.copyWith(fontSize: 13),
                        ),
                      ],
                      const SizedBox(height: 4),
                      Text(
                        _formatDate(review.reviewedAt),
                        style: Theme.of(context)
                            .textTheme
                            .bodyMedium
                            ?.copyWith(fontSize: 11),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }

  Widget _buildDocumentCard(
    String type,
    TeacherVerification v, {
    required bool required,
  }) {
    final meta = _docMeta[type]!;
    final uploaded = v.documents.where((d) => d.type == type).firstOrNull;
    final isUploading = _uploading[type] == true;
    final canEdit = v.isEditable;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: uploaded != null
              ? AppTheme.successColor.withOpacity(0.4)
              : required
                  ? AppTheme.primaryColor.withOpacity(0.2)
                  : Theme.of(context).dividerColor.withOpacity(0.2),
          width: uploaded != null ? 1.5 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: uploaded != null
                      ? AppTheme.successColor.withOpacity(0.1)
                      : AppTheme.primaryColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  meta['icon'] as IconData,
                  color: uploaded != null
                      ? AppTheme.successColor
                      : AppTheme.primaryColor,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            meta['label'] as String,
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(fontWeight: FontWeight.w600),
                          ),
                        ),
                        if (required)
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: AppTheme.primaryColor.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              'Required',
                              style: TextStyle(
                                color: AppTheme.primaryColor,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                      ],
                    ),
                    Text(
                      meta['subtitle'] as String,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (uploaded != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: AppTheme.successColor.withOpacity(0.08),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  const Icon(Icons.check_circle_outline,
                      color: AppTheme.successColor, size: 16),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      uploaded.fileName,
                      style: const TextStyle(
                        color: AppTheme.successColor,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Text(
                    _formatBytes(uploaded.sizeBytes),
                    style: const TextStyle(
                      color: AppTheme.successColor,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (canEdit) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: isUploading
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.symmetric(vertical: 8),
                        child: CircularProgressIndicator(),
                      ),
                    )
                  : OutlinedButton.icon(
                      onPressed: () => _pickAndUpload(type),
                      icon: Icon(
                        uploaded != null ? Icons.swap_horiz : Icons.upload_file,
                        size: 18,
                      ),
                      label: Text(
                        uploaded != null ? 'Replace Document' : 'Upload Document',
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppTheme.primaryColor,
                        side: BorderSide(
                            color: AppTheme.primaryColor.withOpacity(0.5)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                      ),
                    ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSubmitButton(TeacherVerification v) {
    final allRequired = v.requiredDocumentTypes
        .every((type) => v.documents.any((d) => d.type == type));

    return Column(
      children: [
        if (!allRequired)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.orange.withOpacity(0.1),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.orange.withOpacity(0.3)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.warning_amber_outlined,
                      color: Colors.orange, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Upload all required documents before submitting.',
                      style: Theme.of(context)
                          .textTheme
                          .bodyMedium
                          ?.copyWith(color: Colors.orange[800]),
                    ),
                  ),
                ],
              ),
            ),
          ),
        SizedBox(
          width: double.infinity,
          height: 56,
          child: ElevatedButton(
            onPressed: allRequired && !_submitting ? _submit : null,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primaryColor,
              foregroundColor: Colors.white,
              disabledBackgroundColor: Colors.grey[300],
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            child: _submitting
                ? const SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                    ),
                  )
                : const Text(
                    'Submit for Review',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
          ),
        ),
      ],
    );
  }

  Map<String, dynamic> _statusConfig(String status) {
    switch (status) {
      case 'verified':
        return {
          'color': AppTheme.successColor,
          'icon': Icons.verified_outlined,
          'title': 'Verified',
          'subtitle': 'Your account is verified. You appear in search results.',
        };
      case 'pending_review':
        return {
          'color': Colors.orange,
          'icon': Icons.hourglass_top_outlined,
          'title': 'Under Review',
          'subtitle': 'Your documents are being reviewed. This usually takes 1-2 business days.',
        };
      case 'changes_requested':
        return {
          'color': Colors.deepOrange,
          'icon': Icons.edit_note_outlined,
          'title': 'Changes Requested',
          'subtitle': 'Please review the feedback, update your documents, and resubmit.',
        };
      case 'rejected':
        return {
          'color': AppTheme.errorColor,
          'icon': Icons.cancel_outlined,
          'title': 'Rejected',
          'subtitle': 'Your verification was rejected. Please review the reason and resubmit.',
        };
      case 'draft':
        return {
          'color': AppTheme.primaryColor,
          'icon': Icons.edit_document,
          'title': 'Draft',
          'subtitle': 'Upload all required documents and submit for review.',
        };
      default:
        return {
          'color': AppTheme.textSecondary,
          'icon': Icons.upload_file_outlined,
          'title': 'Not Submitted',
          'subtitle': 'Upload your documents to get verified and appear in search results.',
        };
    }
  }

  String _formatDate(DateTime dt) {
    return '${dt.day}/${dt.month}/${dt.year}';
  }

  String _formatBytes(int bytes) {
    if (bytes < 1024) return '${bytes}B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)}KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)}MB';
  }
}
