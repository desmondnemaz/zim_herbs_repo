import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:zim_herbs_repo/core/components/app_page_header.dart';
import 'package:zim_herbs_repo/core/components/app_error_view.dart';
import 'package:zim_herbs_repo/core/errors/error_handler.dart';
import 'package:zim_herbs_repo/core/errors/failure.dart';
import 'package:zim_herbs_repo/core/utils/responsive.dart';
import 'package:zim_herbs_repo/core/utils/responsive_sizes.dart';
import 'package:zim_herbs_repo/features/auth/bloc/auth_cubit.dart';
import 'package:zim_herbs_repo/features/auth/bloc/auth_state.dart';
import 'package:zim_herbs_repo/features/auth/domain/user_model.dart';
import 'package:zim_herbs_repo/features/admin/marketplace_management/presentation/marketplace_management_screen.dart';
import 'package:zim_herbs_repo/features/profile/presentation/accreditation_application_page.dart';

/// User Profile screen displaying personal details, contact information,
/// and allowing users to apply or update practitioner and supplier certifications.
class ProfilePage extends StatefulWidget {
  final VoidCallback? onBack;

  const ProfilePage({super.key, this.onBack});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  String? _practitionerStatus;
  String? _supplierStatus;
  Failure? _activeFailure;

  @override
  void initState() {
    super.initState();
    _loadApplicationStatuses();
  }

  Future<void> _loadApplicationStatuses() async {
    final authCubit = context.read<AuthCubit>();
    final state = authCubit.state;
    if (state is Authenticated) {
      final pStatus = await authCubit.getPractitionerApplicationStatus(state.user.id);
      final sStatus = await authCubit.getSupplierApplicationStatus(state.user.id);
      if (mounted) {
        setState(() {
          _practitionerStatus = pStatus;
          _supplierStatus = sStatus;
        });
      }
    }
  }

  String _extractInitials(String name, [String? email]) {
    final trimmed = name.trim();
    if (trimmed.isNotEmpty) {
      final parts = trimmed.split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
      if (parts.length >= 2) {
        return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
      } else if (parts.isNotEmpty && parts.first.isNotEmpty) {
        return parts.first[0].toUpperCase();
      }
    }
    if (email != null && email.trim().isNotEmpty) {
      final emailName = email.trim().split('@').first;
      if (emailName.isNotEmpty) {
        return emailName[0].toUpperCase();
      }
    }
    return 'U';
  }

  void _showEditProfileDialog(BuildContext context, UserModel user) {
    final nameController = TextEditingController(text: user.name);
    final usernameController = TextEditingController(text: user.username ?? '');
    final phoneController = TextEditingController(text: user.phoneNumber ?? '');
    final locationController = TextEditingController(text: user.location ?? '');
    final bioController = TextEditingController(text: user.bio ?? '');
    final selectedInterests = Set<String>.from(user.healthInterests);
    final formKey = GlobalKey<FormState>();

    const availableInterests = [
      'Immune Support',
      'Digestive & Gut Health',
      'Respiratory & Lungs',
      'Skin Care & Wounds',
      'Women\'s Wellness',
      'Chronic Care',
      'Stress & Sleep',
      'Pain & Inflammation',
      'Cardiovascular',
      'Detox & Cleanse',
    ];

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (dialogCtx, setDialogState) {
            final theme = Theme.of(dialogCtx);

            return AlertDialog(
              title: const Text('Edit Profile Details', style: TextStyle(fontWeight: FontWeight.bold)),
              content: SizedBox(
                width: 500,
                child: Form(
                  key: formKey,
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TextFormField(
                          controller: nameController,
                          decoration: InputDecoration(
                            labelText: 'Full Name *',
                            prefixIcon: const Icon(Icons.person_outline),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          validator: (v) => (v == null || v.trim().isEmpty) ? 'Name is required' : null,
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: usernameController,
                          decoration: InputDecoration(
                            labelText: 'Username Handle',
                            prefixIcon: const Icon(Icons.alternate_email),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: phoneController,
                          keyboardType: TextInputType.phone,
                          decoration: InputDecoration(
                            labelText: 'Phone Number',
                            prefixIcon: const Icon(Icons.phone_outlined),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: locationController,
                          decoration: InputDecoration(
                            labelText: 'Location / City',
                            prefixIcon: const Icon(Icons.location_on_outlined),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: bioController,
                          maxLines: 2,
                          decoration: InputDecoration(
                            labelText: 'Bio / Notes',
                            prefixIcon: const Icon(Icons.description_outlined),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'Health Interests',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: availableInterests.map((interest) {
                            final isSel = selectedInterests.contains(interest);
                            return FilterChip(
                              label: Text(interest, style: const TextStyle(fontSize: 11)),
                              selected: isSel,
                              selectedColor: theme.colorScheme.primary.withValues(alpha: 0.15),
                              checkmarkColor: theme.colorScheme.primary,
                              onSelected: (val) {
                                setDialogState(() {
                                  if (val) {
                                    selectedInterests.add(interest);
                                  } else {
                                    selectedInterests.remove(interest);
                                  }
                                });
                              },
                            );
                          }).toList(),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: theme.colorScheme.primary,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () async {
                    if (formKey.currentState?.validate() ?? false) {
                      Navigator.pop(ctx);
                      final updated = user.copyWith(
                        name: nameController.text.trim(),
                        username: usernameController.text.trim().toLowerCase(),
                        phoneNumber: phoneController.text.trim(),
                        location: locationController.text.trim(),
                        bio: bioController.text.trim(),
                        healthInterests: selectedInterests.toList(),
                      );
                      await context.read<AuthCubit>().updateProfile(updated);
                    }
                  },
                  child: const Text('Save Changes'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _openAccreditationForm(
    AccreditationType type,
    UserModel user,
  ) async {
    final submitted = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => AccreditationApplicationPage(type: type, user: user),
      ),
    );
    if (submitted == true && mounted) {
      if (type == AccreditationType.supplier) {
        setState(() => _supplierStatus = 'pending');
      }
      await _loadApplicationStatuses();
    }
  }

  @override
  Widget build(BuildContext context) {
    final rs = ResponsiveSize(context);
    final theme = Theme.of(context);
    final isDesktop = Responsive.isDesktop(context);

    return Scaffold(
      backgroundColor: const Color(0xFFF3F8F2),
      appBar: isDesktop
          ? null
          : AppPageAppBar(
              title: 'My Profile',
              onBack: widget.onBack ?? () => Navigator.pop(context),
            ),
      body: SafeArea(
        child: Column(
          children: [
            if (isDesktop)
              AppPageHeader(
                title: 'My Profile',
                subtitle: 'Manage your account, roles, and herbal accreditations',
                icon: Icons.person_rounded,
                onBack: widget.onBack ?? () => Navigator.pop(context),
              ),
            Expanded(
              child: BlocConsumer<AuthCubit, AuthState>(
                listener: (context, state) {
                  if (state is AuthError) {
                    setState(() {
                      _activeFailure = state.failure ?? ErrorHandler.handle(state.message);
                    });
                  }
                },
                builder: (context, state) {
                  if (state is! Authenticated) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  final user = state.user;
                  final initials = _extractInitials(user.name, user.email);

                  return SingleChildScrollView(
                    padding: EdgeInsets.all(rs.defaultPadding),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 860),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (_activeFailure != null) ...[
                            AppErrorView.banner(
                              failure: _activeFailure,
                              onDismiss: () => setState(() => _activeFailure = null),
                            ),
                            const SizedBox(height: 16),
                          ],

                          // 1. Centered Profile Header + Pill Info Tiles
                          _buildProfileCard(theme, rs, user, initials),
                          const SizedBox(height: 18),

                          // 2. Side-by-Side Practitioner & Supplier Pill Buttons
                          _buildAccreditationActionsRow(user),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ================= 1. PROFILE OVERVIEW =================
  Widget _buildProfileCard(
    ThemeData theme,
    ResponsiveSize rs,
    UserModel user,
    String initials,
  ) {
    final phoneText =
        (user.phoneNumber != null && user.phoneNumber!.isNotEmpty)
            ? user.phoneNumber!
            : 'Not provided';
    final locationText =
        (user.location != null && user.location!.isNotEmpty)
            ? user.location!
            : 'Not specified';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Centered Avatar, Name, Username, Role Badges & Edit Pill
        Center(
          child: Column(
            children: [
              CircleAvatar(
                radius: rs.pick(mobile: 42.0, tablet: 46.0, desktop: 50.0),
                backgroundColor: theme.colorScheme.primary,
                child: Text(
                  initials,
                  style: TextStyle(
                    fontSize: rs.pick(mobile: 26.0, tablet: 28.0, desktop: 32.0),
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                user.name,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1E293B),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '@${user.displayUsername}',
                style: TextStyle(
                  fontSize: 13,
                  color: theme.colorScheme.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 6,
                runSpacing: 4,
                children: [
                  _buildBadge(
                    label: user.role.displayName,
                    color: theme.colorScheme.primary,
                    icon: Icons.shield_outlined,
                  ),
                  if (user.isPractitioner)
                    _buildBadge(
                      label: 'Verified Practitioner',
                      color: const Color(0xFF4F46E5),
                      icon: Icons.verified_rounded,
                    ),
                  if (user.isSupplier)
                    _buildBadge(
                      label: 'Verified Supplier',
                      color: const Color(0xFFA85B18),
                      icon: Icons.storefront_rounded,
                    ),
                ],
              ),
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: () => _showEditProfileDialog(context, user),
                icon: const Icon(Icons.person_outline_rounded, size: 16),
                label: const Text('Edit Profile'),
                style: FilledButton.styleFrom(
                  backgroundColor: theme.colorScheme.primary,
                  foregroundColor: Colors.white,
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 10,
                  ),
                  textStyle: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                  shape: const StadiumBorder(),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        // Soft Rounded Info Tiles
        _buildInfoTile(label: 'Name:', value: user.name),
        const SizedBox(height: 10),
        _buildInfoTile(label: 'Email address:', value: user.email),
        const SizedBox(height: 10),
        _buildSplitInfoTile(
          leftLabel: 'Phone number:',
          leftValue: phoneText,
          rightLabel: 'Location:',
          rightValue: locationText,
        ),
        if (user.bio != null && user.bio!.trim().isNotEmpty) ...[
          const SizedBox(height: 10),
          _buildInfoTile(label: 'Bio / Profile:', value: user.bio!.trim()),
        ],
        if (user.healthInterests.isNotEmpty) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFE5EDE3)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.03),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Health Interests:',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey.shade600,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: user.healthInterests.map((interest) {
                    return Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primary.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        interest,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildInfoTile({required String label, required String value}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE5EDE3)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Colors.grey.shade700,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w500,
                color: Color(0xFF1E293B),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSplitInfoTile({
    required String leftLabel,
    required String leftValue,
    required String rightLabel,
    required String rightValue,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE5EDE3)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  leftLabel,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey.shade700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  leftValue,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                    color: Color(0xFF1E293B),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  rightLabel,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey.shade700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  rightValue,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                    color: Color(0xFF1E293B),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBadge({
    required String label,
    required Color color,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: color),
          ),
        ],
      ),
    );
  }

  // ================= 2. ACCREDITATION ACTIONS ROW =================
  Widget _buildAccreditationActionsRow(UserModel user) {
    const practitionerColor = Color(0xFF4F46E5); // Practitioners Indigo
    const supplierColor = Color(0xFFA85B18); // Marketplace Copper

    final pVerified = user.isPractitioner;
    final pPending = !pVerified &&
        (_practitionerStatus == 'pending' || user.primaryRole == 'practitioner');

    final sVerified = user.isSupplier || _supplierStatus == 'verified';
    final sPending = !sVerified &&
        (_supplierStatus == 'pending' || user.primaryRole == 'supplier');
    final sRejected = !sVerified && !sPending && _supplierStatus == 'rejected';

    return Row(
      children: [
        Expanded(
          child: _buildSideBySideActionButton(
            onPressed: () =>
                _openAccreditationForm(AccreditationType.practitioner, user),
            icon: pPending
                ? Icons.hourglass_top_rounded
                : (pVerified
                    ? Icons.medical_services_rounded
                    : Icons.verified_user_outlined),
            label: pVerified
                ? 'Update Practitioner'
                : (pPending ? 'Practitioner Pending' : 'Apply as Practitioner'),
            color: pPending ? Colors.amber.shade900 : practitionerColor,
            outlined: pVerified || pPending,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _buildSideBySideActionButton(
            onPressed: sVerified
                ? () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => MarketplaceManagementScreen(user: user),
                      ),
                    );
                  }
                : () =>
                    _openAccreditationForm(AccreditationType.supplier, user),
            icon: sVerified
                ? Icons.storefront_rounded
                : (sPending
                    ? Icons.hourglass_top_rounded
                    : (sRejected
                        ? Icons.restart_alt_rounded
                        : Icons.add_business_rounded)),
            label: sVerified
                ? 'Manage Products'
                : (sPending
                    ? 'Supplier Pending'
                    : (sRejected ? 'Re-apply Supplier' : 'Apply as Supplier')),
            color: sPending ? Colors.amber.shade900 : supplierColor,
            outlined: sPending,
          ),
        ),
      ],
    );
  }

  Widget _buildSideBySideActionButton({
    required VoidCallback onPressed,
    required IconData icon,
    required String label,
    required Color color,
    bool outlined = false,
  }) {
    final shape = const StadiumBorder();
    const padding = EdgeInsets.symmetric(horizontal: 10, vertical: 10);
    const textStyle = TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600);
    final labelWidget = FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(label, maxLines: 1),
    );

    if (outlined) {
      return OutlinedButton.icon(
        onPressed: onPressed,
        icon: Icon(icon, size: 16),
        label: labelWidget,
        style: OutlinedButton.styleFrom(
          foregroundColor: color,
          backgroundColor: Colors.white,
          side: BorderSide(color: color.withValues(alpha: 0.45)),
          minimumSize: const Size(0, 42),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          padding: padding,
          textStyle: textStyle,
          shape: shape,
        ),
      );
    }

    return FilledButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 16),
      label: labelWidget,
      style: FilledButton.styleFrom(
        backgroundColor: color,
        foregroundColor: Colors.white,
        minimumSize: const Size(0, 42),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        padding: padding,
        textStyle: textStyle,
        shape: shape,
      ),
    );
  }
}
