import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:zim_herbs_repo/core/components/app_page_header.dart';
import 'package:zim_herbs_repo/core/utils/responsive.dart';
import 'package:zim_herbs_repo/core/utils/responsive_sizes.dart';
import 'package:zim_herbs_repo/features/auth/bloc/auth_cubit.dart';
import 'package:zim_herbs_repo/features/auth/domain/user_model.dart';

/// Supported accreditation registration flows launched from the Profile summary.
enum AccreditationType { practitioner, supplier }

/// Dedicated second-page registration form for Practitioner Certification
/// and Botanical Supplier Accreditation so the Profile summary remains uncluttered.
class AccreditationApplicationPage extends StatefulWidget {
  final AccreditationType type;
  final UserModel user;

  const AccreditationApplicationPage({
    super.key,
    required this.type,
    required this.user,
  });

  @override
  State<AccreditationApplicationPage> createState() =>
      _AccreditationApplicationPageState();
}

class _AccreditationApplicationPageState
    extends State<AccreditationApplicationPage> {
  final _formKey = GlobalKey<FormState>();
  bool _isSubmitting = false;

  // Practitioner fields
  late final TextEditingController _specController;
  late DateTime _practitionerStartDate;
  late final TextEditingController _practitionerDateController;

  // Supplier fields
  late final TextEditingController _businessNameController;
  late final TextEditingController _categoriesController;
  late DateTime _supplierStartDate;
  late final TextEditingController _supplierDateController;
  late final TextEditingController _descriptionController;

  // Shared contact/location fields
  late final TextEditingController _locationController;
  late final TextEditingController _phoneController;

  // Supporting document upload state
  Uint8List? _documentBytes;
  String? _documentName;
  int? _documentSize;

  bool get _isPractitioner => widget.type == AccreditationType.practitioner;

  Color get _moduleColor =>
      _isPractitioner ? const Color(0xFF4F46E5) : const Color(0xFFA85B18);

  Color get _modulePastel =>
      _isPractitioner ? const Color(0xFFEEF2FF) : const Color(0xFFFEF5EB);

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _specController = TextEditingController(text: 'Traditional Herbalist');
    _practitionerStartDate = DateTime(now.year - 3, now.month, now.day);
    _practitionerDateController = TextEditingController(
      text: _formatStartDate(_practitionerStartDate),
    );

    _businessNameController = TextEditingController();
    _categoriesController =
        TextEditingController(text: 'Raw Medicinal Herbs & Powders');
    _supplierStartDate = DateTime(now.year - 2, now.month, now.day);
    _supplierDateController = TextEditingController(
      text: _formatStartDate(_supplierStartDate),
    );
    _descriptionController = TextEditingController();

    _locationController = TextEditingController(text: widget.user.location ?? '');
    _phoneController = TextEditingController(text: widget.user.phoneNumber ?? '');
  }

  @override
  void dispose() {
    _specController.dispose();
    _practitionerDateController.dispose();
    _businessNameController.dispose();
    _categoriesController.dispose();
    _supplierDateController.dispose();
    _descriptionController.dispose();
    _locationController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  int _calculateYears(DateTime startDate) {
    final now = DateTime.now();
    var years = now.year - startDate.year;
    if (now.month < startDate.month ||
        (now.month == startDate.month && now.day < startDate.day)) {
      years--;
    }
    return years.clamp(0, 75);
  }

  String _formatStartDate(DateTime date) {
    final y = date.year.toString();
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    final yrs = _calculateYears(date);
    return '$y-$m-$d ($yrs ${yrs == 1 ? 'yr' : 'yrs'})';
  }

  Future<void> _pickStartDate() async {
    final now = DateTime.now();
    final initial = _isPractitioner ? _practitionerStartDate : _supplierStartDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial.isAfter(now) ? now : initial,
      firstDate: DateTime(1950),
      lastDate: now,
      helpText: _isPractitioner
          ? 'Select Practice Start Date'
          : 'Select Business Start Date',
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: Theme.of(context).colorScheme.copyWith(
                  primary: _moduleColor,
                ),
          ),
          child: child!,
        );
      },
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (_isPractitioner) {
        _practitionerStartDate = picked;
        _practitionerDateController.text = _formatStartDate(picked);
      } else {
        _supplierStartDate = picked;
        _supplierDateController.text = _formatStartDate(picked);
      }
    });
  }

  Future<void> _pickDocument() async {
    final files = await FilePickerPlatform.instance.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['pdf', 'jpg', 'jpeg', 'png', 'webp'],
    );
    if (files.isEmpty || !mounted) return;

    final file = files.first;
    final bytes = await file.readAsBytes();
    if (!mounted) return;
    if (bytes.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Could not read the selected file.'),
          backgroundColor: Colors.red.shade700,
        ),
      );
      return;
    }

    const maxBytes = 10 * 1024 * 1024;
    if (bytes.length > maxBytes) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('File exceeds the 10 MB limit.'),
          backgroundColor: Colors.red.shade700,
        ),
      );
      return;
    }

    setState(() {
      _documentBytes = bytes;
      _documentName = file.name;
      _documentSize = bytes.length;
    });
  }

  String _formatFileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false) || _isSubmitting) return;

    setState(() => _isSubmitting = true);
    final authCubit = context.read<AuthCubit>();
    final messenger = ScaffoldMessenger.of(context);

    try {
      if (_isPractitioner) {
        final years = _calculateYears(_practitionerStartDate);
        await authCubit.applyForPractitioner(
          specialisation: _specController.text.trim(),
          yearsOfExperience: years,
          location: _locationController.text.trim(),
          phoneNumber: _phoneController.text.trim(),
          documentBytes: _documentBytes,
          documentFileName: _documentName,
        );
        if (!mounted) return;
        messenger.showSnackBar(
          const SnackBar(
            content: Text(
              'Practitioner application submitted successfully! Under review.',
            ),
            backgroundColor: Colors.green,
          ),
        );
      } else {
        final bizName = _businessNameController.text.trim();
        final cats = _categoriesController.text.trim();
        final yrs = _calculateYears(_supplierStartDate);
        final loc = _locationController.text.trim();
        final phone = _phoneController.text.trim();
        final desc = _descriptionController.text.trim();
        final fullDesc =
            'Business: $bizName | Categories: $cats | Exp: $yrs yrs${desc.isNotEmpty ? '\n$desc' : ''}';

        await authCubit.applyForSupplier(
          businessName: bizName,
          location: loc,
          categories: cats,
          yearsInOperation: yrs,
          contactPhone: phone,
          description: fullDesc,
          documentBytes: _documentBytes,
          documentFileName: _documentName,
        );
        if (!mounted) return;
        messenger.showSnackBar(
          const SnackBar(
            content: Text(
              'Supplier application submitted! Under review by administrator. Once approved, your products will be published.',
            ),
            backgroundColor: Colors.green,
          ),
        );
      }

      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      messenger.showSnackBar(
        SnackBar(
          content: Text('Could not submit application: $e'),
          backgroundColor: Colors.red.shade700,
        ),
      );
    }
  }

  InputDecoration _fieldDecoration({
    required String label,
    required IconData icon,
    String? hint,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      prefixIcon: Icon(icon, color: _moduleColor),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: _moduleColor, width: 1.6),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final rs = ResponsiveSize(context);
    final isDesktop = Responsive.isDesktop(context);
    final title = _isPractitioner
        ? 'Practitioner Certification'
        : 'Supplier Accreditation';
    final subtitle = _isPractitioner
        ? 'Submit your herbal practice credentials for moderation review'
        : 'Register your botanical business to supply products in the store';
    final icon = _isPractitioner
        ? Icons.medical_services_rounded
        : Icons.storefront_rounded;

    return Scaffold(
      backgroundColor: const Color(0xFFF3F8F2),
      appBar: isDesktop
          ? null
          : AppPageAppBar(
              title: title,
              onBack: () => Navigator.pop(context),
            ),
      body: SafeArea(
        child: Column(
          children: [
            AppPageHeader(
              title: title,
              subtitle: subtitle,
              icon: icon,
              iconColor: _moduleColor,
              onBack: () => Navigator.pop(context),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsets.all(rs.defaultPadding),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 680),
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: _moduleColor.withValues(alpha: 0.25),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: _moduleColor.withValues(alpha: 0.06),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      padding: EdgeInsets.all(
                        rs.pick(mobile: 16.0, tablet: 22.0, desktop: 24.0),
                      ),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: _modulePastel,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: _moduleColor.withValues(alpha: 0.3),
                                ),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(
                                    Icons.info_outline,
                                    color: _moduleColor,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      _isPractitioner
                                          ? 'Your credentials will be submitted to the Moderation Hub. Once validated by staff, your verified practitioner badge will be published.'
                                          : 'Supplier applications are queued for administrator review. Once verified and approved, your products and supplier badge will be published in the Marketplace.',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        height: 1.4,
                                        color: _moduleColor,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 18),
                            if (_isPractitioner) ...[
                              TextFormField(
                                controller: _specController,
                                decoration: _fieldDecoration(
                                  label: 'Herbal Specialisation *',
                                  hint: 'e.g. Traditional Healer, Naturopath',
                                  icon: Icons.school_outlined,
                                ),
                                validator: (v) =>
                                    (v == null || v.trim().isEmpty)
                                        ? 'Specialisation is required'
                                        : null,
                              ),
                              const SizedBox(height: 14),
                              TextFormField(
                                controller: _practitionerDateController,
                                readOnly: true,
                                onTap: _pickStartDate,
                                decoration: _fieldDecoration(
                                  label: 'Practicing Since (Experience) *',
                                  hint: 'Tap to select start date',
                                  icon: Icons.calendar_today_outlined,
                                ).copyWith(
                                  suffixIcon: IconButton(
                                    icon: Icon(Icons.edit_calendar_outlined, color: _moduleColor),
                                    onPressed: _pickStartDate,
                                  ),
                                ),
                                validator: (v) =>
                                    (v == null || v.trim().isEmpty)
                                        ? 'Start date is required'
                                        : null,
                              ),
                              const SizedBox(height: 14),
                              TextFormField(
                                controller: _locationController,
                                decoration: _fieldDecoration(
                                  label: 'Practice Location / Clinic Address *',
                                  icon: Icons.location_on_outlined,
                                ),
                                validator: (v) =>
                                    (v == null || v.trim().isEmpty)
                                        ? 'Location is required'
                                        : null,
                              ),
                              const SizedBox(height: 14),
                              TextFormField(
                                controller: _phoneController,
                                keyboardType: TextInputType.phone,
                                decoration: _fieldDecoration(
                                  label: 'Direct Consultation Phone *',
                                  icon: Icons.phone_outlined,
                                ),
                                validator: (v) =>
                                    (v == null || v.trim().isEmpty)
                                        ? 'Phone number is required'
                                        : null,
                              ),
                            ] else ...[
                              TextFormField(
                                controller: _businessNameController,
                                decoration: _fieldDecoration(
                                  label: 'Business / Enterprise Name *',
                                  hint: 'e.g. Baobab Herbal Collective',
                                  icon: Icons.store_mall_directory_outlined,
                                ),
                                validator: (v) =>
                                    (v == null || v.trim().isEmpty)
                                        ? 'Business name is required'
                                        : null,
                              ),
                              const SizedBox(height: 14),
                              TextFormField(
                                controller: _categoriesController,
                                decoration: _fieldDecoration(
                                  label: 'Products / Categories Supplied *',
                                  hint:
                                      'e.g. Raw Herbs, Herbal Teas, Essential Oils',
                                  icon: Icons.category_outlined,
                                ),
                                validator: (v) =>
                                    (v == null || v.trim().isEmpty)
                                        ? 'Categories are required'
                                        : null,
                              ),
                              const SizedBox(height: 14),
                              TextFormField(
                                controller: _supplierDateController,
                                readOnly: true,
                                onTap: _pickStartDate,
                                decoration: _fieldDecoration(
                                  label: 'Operating Since (Years in Business) *',
                                  hint: 'Tap to select start date',
                                  icon: Icons.calendar_today_outlined,
                                ).copyWith(
                                  suffixIcon: IconButton(
                                    icon: Icon(Icons.edit_calendar_outlined, color: _moduleColor),
                                    onPressed: _pickStartDate,
                                  ),
                                ),
                                validator: (v) =>
                                    (v == null || v.trim().isEmpty)
                                        ? 'Start date is required'
                                        : null,
                              ),
                              const SizedBox(height: 14),
                              TextFormField(
                                controller: _locationController,
                                decoration: _fieldDecoration(
                                  label: 'Operating Facility / City *',
                                  icon: Icons.location_on_outlined,
                                ),
                                validator: (v) =>
                                    (v == null || v.trim().isEmpty)
                                        ? 'Location is required'
                                        : null,
                              ),
                              const SizedBox(height: 14),
                              TextFormField(
                                controller: _phoneController,
                                keyboardType: TextInputType.phone,
                                decoration: _fieldDecoration(
                                  label: 'Business Contact Phone *',
                                  icon: Icons.phone_outlined,
                                ),
                                validator: (v) =>
                                    (v == null || v.trim().isEmpty)
                                        ? 'Phone number is required'
                                        : null,
                              ),
                              const SizedBox(height: 14),
                              TextFormField(
                                controller: _descriptionController,
                                maxLines: 3,
                                decoration: _fieldDecoration(
                                  label: 'Business Description (Optional)',
                                  hint:
                                      'Tell us about your sourcing, harvesting, or traditional processing...',
                                  icon: Icons.description_outlined,
                                ),
                              ),
                            ],
                            const SizedBox(height: 16),
                            _buildDocumentUploadSection(),
                            const SizedBox(height: 20),
                            Center(
                              child: Wrap(
                                alignment: WrapAlignment.center,
                                spacing: 12,
                                runSpacing: 8,
                                children: [
                                OutlinedButton(
                                  onPressed: _isSubmitting
                                      ? null
                                      : () => Navigator.pop(context),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: Colors.grey.shade700,
                                    minimumSize: Size.zero,
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 11,
                                    ),
                                    textStyle: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                  child: const Text('Cancel'),
                                ),
                                FilledButton.icon(
                                  onPressed: _isSubmitting ? null : _submit,
                                  icon: _isSubmitting
                                      ? const SizedBox(
                                          width: 14,
                                          height: 14,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: Colors.white,
                                          ),
                                        )
                                      : const Icon(Icons.send_rounded, size: 15),
                                  label: Text(
                                    _isSubmitting
                                        ? 'Submitting...'
                                        : 'Submit Application',
                                  ),
                                  style: FilledButton.styleFrom(
                                    backgroundColor: _moduleColor,
                                    foregroundColor: Colors.white,
                                    minimumSize: Size.zero,
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 11,
                                    ),
                                    textStyle: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                ),
                              ],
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
          ],
        ),
      ),
    );
  }

  Widget _buildDocumentUploadSection() {
    final hasFile = _documentBytes != null && _documentName != null;
    final docTitle = _isPractitioner
        ? 'Practicing Certificate / Qualification'
        : 'Business Registration / Sourcing Permit';

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _modulePastel.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: _moduleColor.withValues(alpha: hasFile ? 0.5 : 0.25),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.upload_file_rounded, color: _moduleColor, size: 19),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  docTitle,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF1E293B),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Optional supporting file (PDF, JPG, PNG, WEBP — max 10 MB)',
            style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600),
          ),
          const SizedBox(height: 10),
          if (hasFile)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: _moduleColor.withValues(alpha: 0.3)),
              ),
              child: Row(
                children: [
                  Icon(
                    _documentName!.toLowerCase().endsWith('.pdf')
                        ? Icons.picture_as_pdf_rounded
                        : Icons.image_outlined,
                    color: _moduleColor,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _documentName!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF1E293B),
                          ),
                        ),
                        if (_documentSize != null)
                          Text(
                            _formatFileSize(_documentSize!),
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.grey.shade600,
                            ),
                          ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Replace file',
                    icon: Icon(Icons.swap_horiz_rounded, color: _moduleColor, size: 19),
                    onPressed: _isSubmitting ? null : _pickDocument,
                  ),
                  IconButton(
                    tooltip: 'Remove file',
                    icon: Icon(Icons.close_rounded, color: Colors.grey.shade600, size: 19),
                    onPressed: _isSubmitting
                        ? null
                        : () => setState(() {
                              _documentBytes = null;
                              _documentName = null;
                              _documentSize = null;
                            }),
                  ),
                ],
              ),
            )
          else
            OutlinedButton.icon(
              onPressed: _isSubmitting ? null : _pickDocument,
              icon: const Icon(Icons.attach_file_rounded, size: 16),
              label: const Text('Choose Document'),
              style: OutlinedButton.styleFrom(
                foregroundColor: _moduleColor,
                backgroundColor: Colors.white,
                side: BorderSide(color: _moduleColor.withValues(alpha: 0.45)),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 9,
                ),
                textStyle: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
