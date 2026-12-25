import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthState;

import 'package:zim_herbs_repo/features/repository/herbs/data/datasources/herb_remote_datasource.dart';
import 'package:zim_herbs_repo/features/repository/herbs/data/repositories/herb_repository_impl.dart';
import 'package:zim_herbs_repo/features/repository/herbs/domain/entities/herb.dart';
import 'package:zim_herbs_repo/features/repository/herbs/presentation/cubit/herb_cubit.dart';
import 'package:zim_herbs_repo/features/repository/herbs/presentation/cubit/herb_detail_cubit.dart';
import 'package:zim_herbs_repo/features/repository/herbs/presentation/cubit/herb_state.dart';

import 'package:zim_herbs_repo/features/repository/remedies/data/datasources/remedy_remote_datasource.dart';
import 'package:zim_herbs_repo/features/repository/remedies/data/repositories/remedy_repository_impl.dart';
import 'package:zim_herbs_repo/features/repository/remedies/presentation/pages/remedies_list.dart';

import 'package:zim_herbs_repo/core/components/app_error_view.dart';
import 'package:zim_herbs_repo/core/components/app_page_app_bar.dart';
import 'package:zim_herbs_repo/core/components/validation_status_chip.dart';
import 'package:zim_herbs_repo/core/utils/enums.dart';
import 'package:zim_herbs_repo/core/utils/responsive.dart';
import 'package:zim_herbs_repo/core/utils/responsive_sizes.dart';
import 'package:zim_herbs_repo/features/admin/herb_management/presentation/add_edit_herb_page.dart';
import 'package:zim_herbs_repo/features/auth/bloc/auth_cubit.dart';
import 'package:zim_herbs_repo/features/auth/bloc/auth_state.dart';
import 'package:zim_herbs_repo/features/repository/herbs/data/models/herb_model.dart';
import 'herb_validation_history_page.dart';

class HerbDetailsPage extends StatefulWidget {
  final String herbId;
  final bool isPublicView;

  const HerbDetailsPage({
    super.key,
    required this.herbId,
    this.isPublicView = false,
  });

  @override
  State<HerbDetailsPage> createState() => _HerbDetailsPageState();
}

class _HerbDetailsPageState extends State<HerbDetailsPage>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  final ScrollController _scrollController = ScrollController();
  int _currentImageIndex = 0;
  late String _activeHerbId;

  @override
  void initState() {
    super.initState();
    _activeHerbId = widget.herbId;

    _animationController = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    );

    _fadeAnimation = CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeOut,
    );

    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.08),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _animationController,
        curve: Curves.easeOut,
      ),
    );

    _animationController.forward();
  }

  @override
  void dispose() {
    _animationController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _navigateToHerb(BuildContext context, Herb target) {
    setState(() {
      _activeHerbId = target.id;
      _currentImageIndex = 0;
    });
    context.read<HerbDetailCubit>().loadHerb(target.id);
    if (_scrollController.hasClients) {
      _scrollController.jumpTo(0);
    }
    _animationController.forward(from: 0);
  }

  Future<void> _openEditHerb(BuildContext context, Herb herb) async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => AddEditHerbPage(
          herb: HerbModel.fromEntity(herb),
        ),
      ),
    );

    if (result == true && mounted && context.mounted) {
      context.read<HerbDetailCubit>().loadHerb(_activeHerbId);
    }
  }

  Future<void> _handlePublishHerb(
    BuildContext context,
    Herb herb,
    String? currentUserId,
  ) async {
    final client = Supabase.instance.client;
    final ds = HerbRemoteDataSource(client);
    await ds.updateHerbVerification(
      herb.id,
      true,
      verifiedBy: currentUserId,
      status: RecordValidationStatus.published,
    );
    if (context.mounted) {
      context.read<HerbDetailCubit>().loadHerb(herb.id);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Published "${herb.nameEn}" successfully'),
          backgroundColor: const Color(0xFF15803D),
        ),
      );
    }
  }

  Future<void> _showUnpublishHerbDialog(
    BuildContext context,
    Herb herb,
    String? currentUserId,
  ) async {
    RecordValidationStatus selectedTarget = RecordValidationStatus.validated;
    final reasonController = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              Icon(Icons.unpublished_outlined, color: Colors.orange.shade800),
              const SizedBox(width: 8),
              const Text('Unpublish Herb'),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Unpublishing "${herb.nameEn}" will immediately hide it from public users and catalogs.',
                  style: const TextStyle(fontSize: 13.5),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Reason for Unpublishing:',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: reasonController,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    hintText:
                        'e.g. Updating dosage guidelines or safety contraindications...',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Target Status:',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                ),
                RadioGroup<RecordValidationStatus>(
                  groupValue: selectedTarget,
                  onChanged: (val) {
                    if (val != null) {
                      setDialogState(() => selectedTarget = val);
                    }
                  },
                  child: Column(
                    children: [
                      RadioListTile<RecordValidationStatus>(
                        title: const Text('Validated (Hold)'),
                        subtitle: const Text(
                            'Keeps botanical review intact; hides from public'),
                        value: RecordValidationStatus.validated,
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                      ),
                      RadioListTile<RecordValidationStatus>(
                        title: const Text('Under Review (Re-evaluate)'),
                        subtitle: const Text(
                            'Sends back to the moderation queue for revisions'),
                        value: RecordValidationStatus.underReview,
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                      ),
                      RadioListTile<RecordValidationStatus>(
                        title: const Text('Archived (Decommission)'),
                        subtitle: const Text(
                            'Permanently retired from active repository'),
                        value: RecordValidationStatus.archived,
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                  backgroundColor: Colors.orange.shade800),
              onPressed: () => Navigator.pop(dialogCtx, true),
              child: const Text('Confirm Unpublish'),
            ),
          ],
        ),
      ),
    );

    if (confirmed == true && context.mounted) {
      final client = Supabase.instance.client;
      final ds = HerbRemoteDataSource(client);
      await ds.unpublishHerb(
        herb.id,
        targetStatus: selectedTarget,
        moderatorId: currentUserId,
        reason: reasonController.text,
      );
      if (context.mounted) {
        context.read<HerbDetailCubit>().loadHerb(herb.id);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content:
                Text('Unpublished "${herb.nameEn}" (${selectedTarget.label})'),
            backgroundColor: Colors.orange.shade800,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final rs = ResponsiveSize(context);

    return BlocProvider(
      create: (context) {
        final client = Supabase.instance.client;
        final dataSource = HerbRemoteDataSource(client);
        final herbRepository = HerbRepositoryImpl(dataSource);
        return HerbDetailCubit(
          herbRepository: herbRepository,
          remedyRepository: RemedyRepositoryImpl(
            RemedyRemoteDataSource(client),
          ),
        )..loadHerb(widget.herbId);
      },
      child: BlocBuilder<HerbDetailCubit, HerbDetailState>(
        builder: (context, state) {
          // ============================================================
          // LOADING
          // ============================================================
          if (state is HerbDetailInitial || state is HerbDetailLoading) {
            return Scaffold(
              appBar: AppPageAppBar(
                title: 'Herb Details',
                onBack: Navigator.canPop(context)
                    ? () => Navigator.pop(context)
                    : null,
              ),
              body: const Center(
                child: CircularProgressIndicator(),
              ),
            );
          }

          // ============================================================
          // ERROR
          // ============================================================
          if (state is HerbDetailError) {
            return Scaffold(
              appBar: AppPageAppBar(
                title: 'Herb Details',
                onBack: Navigator.canPop(context)
                    ? () => Navigator.pop(context)
                    : null,
              ),
              body: AppErrorView(
                failure: state.failure,
                message: state.message,
                onRetry: () {
                  context.read<HerbDetailCubit>().loadHerb(widget.herbId);
                },
                onBack: Navigator.canPop(context)
                    ? () => Navigator.pop(context)
                    : null,
              ),
            );
          }

          // ============================================================
          // LOADED
          // ============================================================
          if (state is HerbDetailLoaded) {
            final herb = state.herb;
            final treatments = state.treatments;

            AuthState? authState;
            try {
              authState = context.watch<AuthCubit>().state;
            } catch (_) {}
            final authUser = authState is Authenticated ? authState.user : null;
            final canModerate =
                !widget.isPublicView && authUser != null && authUser.canModerate;
            final canEdit = !widget.isPublicView &&
                authUser != null &&
                (authUser.canModerate ||
                    (herb.createdBy != null &&
                        authUser.id == herb.createdBy));

            final isMobile = Responsive.isMobile(context);

            // Resolve Prev / Next herbs from global HerbCubit catalog
            Herb? prevHerb;
            Herb? nextHerb;
            int? currentPageNum;
            int totalPages = 0;
            try {
              final herbCatalogState = context.watch<HerbCubit>().state;
              if (herbCatalogState is HerbLoaded) {
                final list = widget.isPublicView
                    ? herbCatalogState.herbs
                        .where((h) => h.isPublished)
                        .toList()
                    : herbCatalogState.herbs;
                final idx = list.indexWhere((h) => h.id == _activeHerbId);
                if (idx != -1) {
                  totalPages = list.length;
                  currentPageNum = idx + 1;
                  if (idx > 0) prevHerb = list[idx - 1];
                  if (idx < list.length - 1) nextHerb = list[idx + 1];
                }
              }
            } catch (_) {}

            return Scaffold(
              // PDF / Book viewer desk backdrop so the ivory book page stands out
              backgroundColor: const Color(0xFFDCE2DC),
              appBar: AppPageAppBar(
                title: herb.nameEn,
                onBack: Navigator.canPop(context)
                    ? () => Navigator.pop(context)
                    : null,
                actions: [
                  if (prevHerb != null || nextHerb != null) ...[
                    IconButton(
                      tooltip: prevHerb != null
                          ? 'Previous: ${prevHerb.nameEn}'
                          : 'No previous herb',
                      icon: const Icon(Icons.chevron_left_rounded),
                      onPressed: prevHerb != null
                          ? () => _navigateToHerb(context, prevHerb!)
                          : null,
                    ),
                    IconButton(
                      tooltip: nextHerb != null
                          ? 'Next: ${nextHerb.nameEn}'
                          : 'No next herb',
                      icon: const Icon(Icons.chevron_right_rounded),
                      onPressed: nextHerb != null
                          ? () => _navigateToHerb(context, nextHerb!)
                          : null,
                    ),
                  ],
                  IconButton(
                    tooltip: 'Refresh Herb Data',
                    icon: const Icon(Icons.refresh_rounded),
                    onPressed: () {
                      context.read<HerbDetailCubit>().loadHerb(_activeHerbId);
                    },
                  ),
                  const SizedBox(width: 8),
                ],
              ),
              // Mobile & Tablet: Sticky Bottom Action Bar (Admin / Contributor only)
              bottomNavigationBar: (canEdit && !Responsive.isDesktop(context))
                  ? _buildMobileStickyActionBar(context, herb, canEdit)
                  : null,
              body: Stack(
                children: [
                  // Scrollable PDF / Document Sheet Canvas
                  Positioned.fill(
                    child: SingleChildScrollView(
                      controller: _scrollController,
                      padding: EdgeInsets.symmetric(
                        horizontal: isMobile ? 10 : 32,
                        vertical: isMobile ? 14 : 32,
                      ),
                      child: FadeTransition(
                        opacity: _fadeAnimation,
                        child: SlideTransition(
                          position: _slideAnimation,
                          child: Center(
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                maxWidth: isMobile
                                    ? double.infinity
                                    : Responsive.isTablet(context)
                                        ? 820
                                        : 980,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  if (!widget.isPublicView) ...[
                                    _buildStaffActionToolbar(
                                      context: context,
                                      herb: herb,
                                      canModerate: canModerate,
                                      canEdit: canEdit,
                                      currentUserId: authUser?.id,
                                    ),
                                    const SizedBox(height: 14),
                                  ],
                                  Container(
                                decoration: BoxDecoration(
                                  // Warm ivory book-page paper tint
                                  color: const Color(0xFFFCFDFB),
                                  borderRadius: BorderRadius.circular(
                                    isMobile ? 4 : 2,
                                  ),
                                  border: Border.all(
                                    color: const Color(0xFFCBD5CC),
                                    width: 1,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(alpha: 0.12),
                                      blurRadius: 28,
                                      offset: const Offset(0, 10),
                                    ),
                                    BoxShadow(
                                      color: Colors.black.withValues(alpha: 0.05),
                                      blurRadius: 4,
                                      offset: const Offset(0, 1),
                                    ),
                                  ],
                                ),
                                clipBehavior: Clip.antiAlias,
                                child: Stack(
                                  children: [
                                    // Subtle Botanical Watermark on the Document Sheet
                                    Positioned(
                                      top: -24,
                                      right: -24,
                                      child: IgnorePointer(
                                        child: Icon(
                                          Icons.local_florist_rounded,
                                          size: isMobile ? 180 : 260,
                                          color: const Color(0xFF1B5E20)
                                              .withValues(alpha: 0.035),
                                        ),
                                      ),
                                    ),
                                    Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        // Top Document Accent Rule
                                        Container(
                                          height: 5,
                                          decoration: const BoxDecoration(
                                            gradient: LinearGradient(
                                              colors: [
                                                Color(0xFF1B5E20),
                                                Color(0xFF2E7D32),
                                                Color(0xFF0F766E),
                                              ],
                                            ),
                                          ),
                                        ),

                                        // Inner A4 Page Margins
                                        Padding(
                                          padding: EdgeInsets.symmetric(
                                            horizontal: isMobile ? 16 : 44,
                                            vertical: isMobile ? 18 : 34,
                                          ),
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              // Running PDF Monograph Header
                                              _buildDocumentRunningHeader(
                                                herb,
                                                isMobile,
                                              ),
                                              const SizedBox(height: 20),

                                              // Rejection / Moderation Notice Card (if applicable & not in public view)
                                              if (!widget.isPublicView &&
                                                  herb.rejectionReason != null &&
                                                  herb.rejectionReason!
                                                      .trim()
                                                      .isNotEmpty) ...[
                                                _buildModerationNoticeCard(
                                                  herb.rejectionReason!,
                                                  rs,
                                                ),
                                                const SizedBox(height: 20),
                                              ],

                                              // ── MAGAZINE HERO SPREAD (2-Col on Desktop/Tablet, Stacked on Mobile) ──
                                              LayoutBuilder(
                                                builder: (context, constraints) {
                                                  final isWideHero =
                                                      constraints.maxWidth >= 680;
                                                  final figCaption =
                                                      (herb.scientificName !=
                                                                  null &&
                                                              herb.scientificName!
                                                                  .trim()
                                                                  .isNotEmpty)
                                                          ? 'Fig. 1 — ${herb.nameEn} (${herb.scientificName!.trim()})'
                                                          : 'Fig. 1 — ${herb.nameEn} botanical specimen';

                                                  final imageColumn = Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment.start,
                                                    children: [
                                                      _buildImageShowcase(
                                                        context,
                                                        herb,
                                                        rs,
                                                      ),
                                                      const SizedBox(height: 8),
                                                      Text(
                                                        figCaption,
                                                        style: GoogleFonts.merriweather(
                                                          fontSize: 11,
                                                          fontStyle:
                                                              FontStyle.italic,
                                                          color: const Color(
                                                            0xFF64748B,
                                                          ),
                                                        ),
                                                      ),
                                                    ],
                                                  );

                                                  final titleColumn =
                                                      _buildNamesSection(
                                                    herb,
                                                    rs,
                                                  );

                                                  if (isWideHero) {
                                                    return Row(
                                                      crossAxisAlignment:
                                                          CrossAxisAlignment
                                                              .start,
                                                      children: [
                                                        Expanded(
                                                          flex: 5,
                                                          child: imageColumn,
                                                        ),
                                                        const SizedBox(width: 28),
                                                        Expanded(
                                                          flex: 6,
                                                          child: titleColumn,
                                                        ),
                                                      ],
                                                    );
                                                  }

                                                  return Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment.start,
                                                    children: [
                                                      titleColumn,
                                                      const SizedBox(height: 18),
                                                      imageColumn,
                                                    ],
                                                  );
                                                },
                                              ),

                                              const SizedBox(height: 26),

                                              // Classic Double Magazine Editorial Rule
                                              Column(
                                                children: [
                                                  Container(
                                                    height: 2,
                                                    color: const Color(0xFF1B5E20),
                                                  ),
                                                  const SizedBox(height: 3),
                                                  Container(
                                                    height: 1,
                                                    color: const Color(0xFF1B5E20)
                                                        .withValues(alpha: 0.3),
                                                  ),
                                                ],
                                              ),

                                              const SizedBox(height: 26),

                                              // ── 2-COLUMN EDITORIAL MAGAZINE BODY ──
                                              LayoutBuilder(
                                                builder: (context, constraints) {
                                                  final isWideBody =
                                                      constraints.maxWidth >= 720;

                                                  final aboutSection =
                                                      _buildSectionCard(
                                                    icon: Icons
                                                        .auto_stories_rounded,
                                                    title: 'About this Herb',
                                                    accentColor:
                                                        const Color(0xFF15803D),
                                                    content: (herb.description !=
                                                                null &&
                                                            herb.description!
                                                                .trim()
                                                                .isNotEmpty)
                                                        ? _buildDropCapParagraph(
                                                            herb.description!
                                                                .trim(),
                                                            rs,
                                                          )
                                                        : Text(
                                                            'No botanical or medicinal description has been recorded for this herb yet.',
                                                            style: TextStyle(
                                                              fontSize:
                                                                  rs.bodyFont,
                                                              fontStyle:
                                                                  FontStyle
                                                                      .italic,
                                                              height: 1.55,
                                                              color: const Color(
                                                                0xFF64748B,
                                                              ),
                                                            ),
                                                          ),
                                                    rs: rs,
                                                  );

                                                  final linkedAilments = treatments
                                                      .where((treatment) =>
                                                          treatment
                                                                  .conditionName !=
                                                              null &&
                                                          treatment
                                                              .conditionName!
                                                              .trim()
                                                              .isNotEmpty &&
                                                          (treatment
                                                                  .isApproved ||
                                                              treatment
                                                                  .validationStatus
                                                                  .isApproved))
                                                      .map((treatment) => (
                                                            id: treatment
                                                                .conditionId,
                                                            name: treatment
                                                                .conditionName!
                                                                .trim(),
                                                          ))
                                                      .toSet()
                                                      .toList();

                                                  final ailmentsSection =
                                                      _buildSectionCard(
                                                    icon: Icons
                                                        .medical_services_rounded,
                                                    title: 'Treatable Ailments',
                                                    accentColor:
                                                        const Color(0xFF0D9488),
                                                    content: linkedAilments
                                                            .isNotEmpty
                                                        ? Wrap(
                                                            spacing: 8,
                                                            runSpacing: 8,
                                                            children:
                                                                linkedAilments
                                                                    .map(
                                                                      (cond) =>
                                                                          _ConditionBadge(
                                                                        name: cond
                                                                            .name,
                                                                        onTap:
                                                                            () {
                                                                          Navigator.push(
                                                                            context,
                                                                            MaterialPageRoute(
                                                                              builder: (context) => RemediesList(
                                                                                initialConditionId: cond.id,
                                                                                isPublicView: widget.isPublicView,
                                                                              ),
                                                                            ),
                                                                          );
                                                                        },
                                                                      ),
                                                                    )
                                                                    .toList(),
                                                          )
                                                        : Container(
                                                            width:
                                                                double.infinity,
                                                            padding:
                                                                const EdgeInsets
                                                                    .all(12),
                                                            decoration:
                                                                BoxDecoration(
                                                              color: const Color(
                                                                0xFFF0FDFA,
                                                              ),
                                                              borderRadius:
                                                                  BorderRadius
                                                                      .circular(
                                                                8,
                                                              ),
                                                              border:
                                                                  Border.all(
                                                                color: const Color(
                                                                  0xFF99F6E4,
                                                                ),
                                                              ),
                                                            ),
                                                            child: Row(
                                                              crossAxisAlignment:
                                                                  CrossAxisAlignment
                                                                      .start,
                                                              children: [
                                                                const Icon(
                                                                  Icons
                                                                      .healing_outlined,
                                                                  size: 18,
                                                                  color: Color(
                                                                    0xFF0F766E,
                                                                  ),
                                                                ),
                                                                const SizedBox(
                                                                  width: 10,
                                                                ),
                                                                Expanded(
                                                                  child: Text(
                                                                    'No verified treatable ailments or remedies have been linked to this herb yet.',
                                                                    style:
                                                                        TextStyle(
                                                                      fontSize:
                                                                          rs.bodyFont *
                                                                              0.95,
                                                                      fontStyle:
                                                                          FontStyle
                                                                              .italic,
                                                                      height:
                                                                          1.5,
                                                                      color: const Color(
                                                                        0xFF115E59,
                                                                      ),
                                                                    ),
                                                                  ),
                                                                ),
                                                              ],
                                                            ),
                                                          ),
                                                    rs: rs,
                                                  );

                                                  final botanicalSection =
                                                      _buildBotanicalProfileCard(
                                                    herb,
                                                    rs,
                                                  );

                                                  final otherUsesSection =
                                                      _buildOtherUsesSection(
                                                    herb,
                                                    rs,
                                                  );

                                                  final cautionSection =
                                                      _buildSectionCard(
                                                    icon: Icons
                                                        .warning_amber_rounded,
                                                    title: 'Caution & Warnings',
                                                    content: (herb.caution !=
                                                                null &&
                                                            herb.caution!
                                                                .trim()
                                                                .isNotEmpty)
                                                        ? Text(
                                                            herb.caution!.trim(),
                                                            style: TextStyle(
                                                              fontSize:
                                                                  rs.bodyFont,
                                                              height: 1.6,
                                                              color: const Color(
                                                                0xFF9A3412,
                                                              ),
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w600,
                                                            ),
                                                          )
                                                        : Text(
                                                            'No specific toxicity or contraindication warnings have been recorded for this herb yet. Exercise standard herbal care, avoid excessive dosage, and consult a qualified healthcare professional before use.',
                                                            style: TextStyle(
                                                              fontSize:
                                                                  rs.bodyFont *
                                                                      0.95,
                                                              fontStyle:
                                                                  FontStyle
                                                                      .italic,
                                                              height: 1.55,
                                                              color: const Color(
                                                                0xFF9A3412,
                                                              ).withValues(
                                                                alpha: 0.85,
                                                              ),
                                                            ),
                                                          ),
                                                    rs: rs,
                                                    accentColor:
                                                        const Color(0xFFDC2626),
                                                  );

                                                  final sourcesSection =
                                                      _buildSectionCard(
                                                    icon:
                                                        Icons.menu_book_rounded,
                                                    title:
                                                        'Sources & References',
                                                    content: (herb.source !=
                                                                null &&
                                                            herb.source!
                                                                .trim()
                                                                .isNotEmpty)
                                                        ? Text(
                                                            herb.source!.trim(),
                                                            style: TextStyle(
                                                              fontSize:
                                                                  rs.bodyFont,
                                                              height: 1.6,
                                                              color: const Color(
                                                                0xFF334155,
                                                              ),
                                                            ),
                                                          )
                                                        : Text(
                                                            'No formal literature source or citation has been recorded for this herb yet.',
                                                            style: TextStyle(
                                                              fontSize:
                                                                  rs.bodyFont *
                                                                      0.95,
                                                              fontStyle:
                                                                  FontStyle
                                                                      .italic,
                                                              height: 1.55,
                                                              color: const Color(
                                                                0xFF64748B,
                                                              ),
                                                            ),
                                                          ),
                                                    rs: rs,
                                                    accentColor:
                                                        const Color(0xFF4F46E5),
                                                  );

                                                  final partsUsedSection =
                                                      _buildSectionCard(
                                                    icon: Icons.grass_rounded,
                                                    title: 'Parts Used',
                                                    accentColor:
                                                        const Color(0xFF059669),
                                                    content: herb
                                                            .partsUsed.isNotEmpty
                                                        ? Wrap(
                                                            spacing: 8,
                                                            runSpacing: 8,
                                                            children: herb
                                                                .partsUsed
                                                                .map((part) {
                                                              return Container(
                                                                padding:
                                                                    const EdgeInsets
                                                                        .symmetric(
                                                                  horizontal: 12,
                                                                  vertical: 6,
                                                                ),
                                                                decoration:
                                                                    BoxDecoration(
                                                                  color: const Color(
                                                                    0xFFECFDF5,
                                                                  ),
                                                                  borderRadius:
                                                                      BorderRadius
                                                                          .circular(
                                                                    16,
                                                                  ),
                                                                  border:
                                                                      Border.all(
                                                                    color: const Color(
                                                                      0xFF34D399,
                                                                    ),
                                                                  ),
                                                                ),
                                                                child: Row(
                                                                  mainAxisSize:
                                                                      MainAxisSize
                                                                          .min,
                                                                  children: [
                                                                    const Icon(
                                                                      Icons
                                                                          .eco_rounded,
                                                                      size: 14,
                                                                      color: Color(
                                                                        0xFF047857,
                                                                      ),
                                                                    ),
                                                                    const SizedBox(
                                                                      width: 6,
                                                                    ),
                                                                    Text(
                                                                      part,
                                                                      style:
                                                                          const TextStyle(
                                                                        fontSize:
                                                                            13,
                                                                        fontWeight:
                                                                            FontWeight
                                                                                .w600,
                                                                        color: Color(
                                                                          0xFF065F46,
                                                                        ),
                                                                      ),
                                                                    ),
                                                                  ],
                                                                ),
                                                              );
                                                            }).toList(),
                                                          )
                                                        : Text(
                                                            'Plant parts used have not been specified for this herb yet.',
                                                            style: TextStyle(
                                                              fontSize:
                                                                  rs.bodyFont *
                                                                      0.95,
                                                              fontStyle:
                                                                  FontStyle
                                                                      .italic,
                                                              height: 1.55,
                                                              color: const Color(
                                                                0xFF64748B,
                                                              ),
                                                            ),
                                                          ),
                                                    rs: rs,
                                                  );

                                                  if (isWideBody) {
                                                    return Column(
                                                      crossAxisAlignment:
                                                          CrossAxisAlignment
                                                              .start,
                                                      children: [
                                                        IntrinsicHeight(
                                                          child: Row(
                                                            crossAxisAlignment:
                                                                CrossAxisAlignment
                                                                    .start,
                                                            children: [
                                                              // Main Editorial Feature Column
                                                              Expanded(
                                                                flex: 6,
                                                                child: Column(
                                                                  crossAxisAlignment:
                                                                      CrossAxisAlignment
                                                                          .start,
                                                                  children: [
                                                                    aboutSection,
                                                                    const SizedBox(
                                                                      height: 26,
                                                                    ),
                                                                    ailmentsSection,
                                                                    const SizedBox(
                                                                      height: 26,
                                                                    ),
                                                                    partsUsedSection,
                                                                    const SizedBox(
                                                                      height: 26,
                                                                    ),
                                                                    sourcesSection,
                                                                  ],
                                                                ),
                                                              ),
                                                              const VerticalDivider(
                                                                width: 36,
                                                                thickness: 1,
                                                                color: Color(
                                                                  0xFFDDE5DD,
                                                                ),
                                                              ),
                                                              // Magazine Fact-Box Sidebar Column
                                                              Expanded(
                                                                flex: 4,
                                                                child: Column(
                                                                  crossAxisAlignment:
                                                                      CrossAxisAlignment
                                                                          .start,
                                                                  children: [
                                                                    botanicalSection,
                                                                    const SizedBox(
                                                                      height: 26,
                                                                    ),
                                                                    cautionSection,
                                                                  ],
                                                                ),
                                                              ),
                                                            ],
                                                          ),
                                                        ),
                                                        const SizedBox(
                                                          height: 28,
                                                        ),
                                                        otherUsesSection,
                                                      ],
                                                    );
                                                  }

                                                  return Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment.start,
                                                    children: [
                                                      aboutSection,
                                                      const SizedBox(height: 24),
                                                      ailmentsSection,
                                                      const SizedBox(height: 24),
                                                      partsUsedSection,
                                                      const SizedBox(height: 24),
                                                      botanicalSection,
                                                      const SizedBox(height: 24),
                                                      cautionSection,
                                                      const SizedBox(height: 24),
                                                      sourcesSection,
                                                      const SizedBox(height: 24),
                                                      otherUsesSection,
                                                    ],
                                                  );
                                                },
                                              ),

                                              if (prevHerb != null ||
                                                  nextHerb != null) ...[
                                                const SizedBox(height: 30),
                                                _buildHerbPaginationBar(
                                                  context: context,
                                                  prevHerb: prevHerb,
                                                  nextHerb: nextHerb,
                                                  currentPage: currentPageNum,
                                                  totalPages: totalPages,
                                                  isMobile: isMobile,
                                                ),
                                              ],

                                              const SizedBox(height: 24),
                                              _buildDocumentFooter(
                                                herb,
                                                isMobile,
                                              ),
                                            ],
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
                      ),
                    ),
                  ),
                ],
              ),
            );
          }

          // Fallback
          return const Scaffold(
            body: SizedBox.shrink(),
          );
        },
      ),
    );
  }

  // ========================================================================
  // STAFF ACTION TOOLBAR (Above Magazine Sheet — Keeps AppBar Clean)
  // ========================================================================

  Widget _buildStaffActionToolbar({
    required BuildContext context,
    required Herb herb,
    required bool canModerate,
    required bool canEdit,
    required String? currentUserId,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFCBD5CC)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 10,
        runSpacing: 8,
        children: [
          const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.admin_panel_settings_outlined,
                size: 16,
                color: Color(0xFF475569),
              ),
              SizedBox(width: 6),
              Text(
                'RECORD CONTROLS',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.9,
                  color: Color(0xFF475569),
                ),
              ),
            ],
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => HerbValidationHistoryPage(herb: herb),
                    ),
                  );
                },
                icon: const Icon(Icons.history_rounded, size: 16),
                label: const Text('Validation History'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF4F46E5),
                  side: BorderSide(
                    color: const Color(0xFF4F46E5).withValues(alpha: 0.35),
                  ),
                  backgroundColor: const Color(0xFFEEF2FF),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
              if (canModerate)
                herb.isPublished
                    ? OutlinedButton.icon(
                        onPressed: () => _showUnpublishHerbDialog(
                          context,
                          herb,
                          currentUserId,
                        ),
                        icon: const Icon(
                          Icons.unpublished_outlined,
                          size: 16,
                        ),
                        label: const Text('Unpublish'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFFC2410C),
                          side: BorderSide(
                            color:
                                const Color(0xFFEA580C).withValues(alpha: 0.4),
                          ),
                          backgroundColor: const Color(0xFFFFF7ED),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                      )
                    : FilledButton.icon(
                        onPressed: () => _handlePublishHerb(
                          context,
                          herb,
                          currentUserId,
                        ),
                        icon: const Icon(Icons.publish_rounded, size: 16),
                        label: const Text('Publish'),
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF059669),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                      ),
              if (canEdit && Responsive.isDesktop(context))
                FilledButton.icon(
                  onPressed: () => _openEditHerb(context, herb),
                  icon: const Icon(Icons.edit_note_rounded, size: 17),
                  label: const Text('Edit Herb'),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF1B5E20),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  // ========================================================================
  // PDF MONOGRAPH RUNNING HEADER & FOOTER
  // ========================================================================

  Widget _buildDocumentRunningHeader(Herb herb, bool isMobile) {
    final shortId =
        herb.id.length >= 8 ? herb.id.substring(0, 8).toUpperCase() : herb.id;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 6,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.eco_rounded,
                  size: 17,
                  color: Color(0xFF1B5E20),
                ),
                const SizedBox(width: 6),
                Text(
                  isMobile ? 'ZIM HERBS JOURNAL' : 'ZIM HERBS BOTANICAL JOURNAL',
                  style: GoogleFonts.playfairDisplay(
                    fontSize: isMobile ? 12 : 14,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.4,
                    color: const Color(0xFF1B5E20),
                  ),
                ),
              ],
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'MONOGRAPH #$shortId',
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.9,
                    color: Color(0xFF64748B),
                  ),
                ),
                if (herb.isPublished) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2.5,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF059669),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: const Text(
                      'VERIFIED',
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
        const SizedBox(height: 10),
        const Divider(height: 1, color: Color(0xFFD5DDD5)),
      ],
    );
  }

  /// Magazine-style opening paragraph with a decorative Playfair Display Drop Cap.
  Widget _buildDropCapParagraph(String text, ResponsiveSize rs) {
    if (text.length < 2) {
      return Text(
        text,
        style: TextStyle(
          fontSize: rs.bodyFont,
          height: 1.65,
          color: const Color(0xFF1E293B),
        ),
      );
    }

    final firstChar = text[0].toUpperCase();
    final rest = text.substring(1);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          margin: const EdgeInsets.only(right: 10, top: 2),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
          decoration: BoxDecoration(
            color: const Color(0xFFEAF5EB),
            borderRadius: BorderRadius.circular(4),
            border: Border.all(
              color: const Color(0xFF15803D).withValues(alpha: 0.3),
            ),
          ),
          child: Text(
            firstChar,
            style: GoogleFonts.playfairDisplay(
              fontSize: 34,
              fontWeight: FontWeight.w800,
              height: 1.1,
              color: const Color(0xFF1B5E20),
            ),
          ),
        ),
        Expanded(
          child: Text(
            rest,
            style: TextStyle(
              fontSize: rs.bodyFont,
              height: 1.68,
              color: const Color(0xFF1E293B),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHerbPaginationBar({
    required BuildContext context,
    required Herb? prevHerb,
    required Herb? nextHerb,
    required int? currentPage,
    required int totalPages,
    required bool isMobile,
  }) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: isMobile ? 10 : 16,
        vertical: 12,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFFF4F8F4),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFD5E2D6)),
      ),
      child: Row(
        children: [
          // Previous Herb Button
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: prevHerb != null
                    ? () => _navigateToHerb(context, prevHerb)
                    : null,
                icon: const Icon(Icons.arrow_back_rounded, size: 17),
                label: const Text(
                  'Previous',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF1B5E20),
                  side: BorderSide(
                    color: prevHerb != null
                        ? const Color(0xFF1B5E20).withValues(alpha: 0.35)
                        : const Color(0xFFCBD5E1),
                  ),
                  backgroundColor: Colors.white,
                  padding: EdgeInsets.symmetric(
                    horizontal: isMobile ? 12 : 18,
                    vertical: 11,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
            ),
          ),

          // Center Page Counter
          if (currentPage != null && totalPages > 0)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Text(
                isMobile
                    ? '$currentPage / $totalPages'
                    : 'Page $currentPage of $totalPages',
                style: GoogleFonts.playfairDisplay(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF475569),
                ),
              ),
            ),

          // Next Herb Button
          Expanded(
            child: Align(
              alignment: Alignment.centerRight,
              child: FilledButton(
                onPressed: nextHerb != null
                    ? () => _navigateToHerb(context, nextHerb)
                    : null,
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF1B5E20),
                  disabledBackgroundColor: const Color(0xFFE2E8F0),
                  foregroundColor: Colors.white,
                  padding: EdgeInsets.symmetric(
                    horizontal: isMobile ? 12 : 18,
                    vertical: 11,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Next',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    SizedBox(width: 6),
                    Icon(Icons.arrow_forward_rounded, size: 17),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDocumentFooter(Herb herb, bool isMobile) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Divider(height: 1, color: Color(0xFFE2E8F0)),
        const SizedBox(height: 12),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 12,
          runSpacing: 4,
          children: [
            const Text(
              'Zim Herbs Repository',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: Color(0xFF64748B),
              ),
            ),
            Text(
              'Educational reference',
              style: TextStyle(
                fontSize: 11,
                fontStyle: FontStyle.italic,
                color: const Color(0xFF64748B).withValues(alpha: 0.85),
              ),
            ),
          ],
        ),
      ],
    );
  }

  // ========================================================================
  // REJECTION / MODERATION NOTICE CARD
  // ========================================================================

  Widget _buildModerationNoticeCard(String notes, ResponsiveSize rs) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.red.shade50,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.red.shade200),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.report_problem_rounded, color: Colors.red.shade700, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Moderation Notice / Rejection Reason',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.red.shade900,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  notes,
                  style: TextStyle(
                    color: Colors.red.shade800,
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ========================================================================
  // IMAGE SHOWCASE (Clean without text overlay + Meaningful fallback)
  // ========================================================================

  Widget _buildImageShowcase(
    BuildContext context,
    Herb herb,
    ResponsiveSize rs,
  ) {
    final theme = Theme.of(context);
    final isMobile = Responsive.isMobile(context);
    final imageHeight = isMobile ? 260.0 : 360.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Hero(
          tag: 'herb-image-${herb.nameEn}',
          child: Container(
            height: imageHeight,
            width: double.infinity,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              color: theme.colorScheme.surfaceContainerHighest
                  .withValues(alpha: 0.3),
              boxShadow: [
                BoxShadow(
                  blurRadius: 16,
                  color: Colors.black.withValues(alpha: 0.08),
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (herb.images.isNotEmpty)
                    Image.network(
                      herb.images[_currentImageIndex.clamp(
                              0, herb.images.length - 1)]
                          .imageUrl,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) => Container(
                        color: theme.colorScheme.surfaceContainerHighest,
                        child: Center(
                          child: Icon(
                            Icons.spa_rounded,
                            color: theme.colorScheme.primary
                                .withValues(alpha: 0.5),
                            size: 64,
                          ),
                        ),
                      ),
                    )
                  else
                    Container(
                      color: theme.colorScheme.surfaceContainerHighest
                          .withValues(alpha: 0.5),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.spa_rounded,
                            size: 56,
                            color: theme.colorScheme.primary
                                .withValues(alpha: 0.5),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'No Herb Image Uploaded',
                            style: TextStyle(
                              color: theme.colorScheme.onSurface
                                  .withValues(alpha: 0.8),
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                          if (!widget.isPublicView) ...[
                            const SizedBox(height: 4),
                            Text(
                              'Tap "Edit Herb" to contribute photographs',
                              style: TextStyle(
                                color: theme.colorScheme.onSurface
                                    .withValues(alpha: 0.5),
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),

                  // Subtle gradient shadow at bottom for depth
                  if (herb.images.isNotEmpty)
                    Positioned.fill(
                      child: IgnorePointer(
                        child: Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Colors.transparent,
                                Colors.black.withValues(alpha: 0.25),
                              ],
                              stops: const [0.75, 1.0],
                            ),
                          ),
                        ),
                      ),
                    ),

                  // Image counter badge when multiple images exist
                  if (herb.images.length > 1)
                    Positioned(
                      bottom: 12,
                      right: 12,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.black54,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: Colors.white24,
                            width: 0.8,
                          ),
                        ),
                        child: Text(
                          '${_currentImageIndex + 1} / ${herb.images.length}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),

        // Thumbnails Row
        if (herb.images.length > 1) ...[
          const SizedBox(height: 12),
          SizedBox(
            height: 64,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: herb.images.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final isSelected = _currentImageIndex == index;
                return GestureDetector(
                  onTap: () {
                    setState(() {
                      _currentImageIndex = index;
                    });
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: isSelected
                            ? theme.colorScheme.primary
                            : theme.colorScheme.outline.withValues(alpha: 0.2),
                        width: isSelected ? 2.5 : 1,
                      ),
                      boxShadow: isSelected
                          ? [
                              BoxShadow(
                                color: theme.colorScheme.primary
                                    .withValues(alpha: 0.25),
                                blurRadius: 6,
                                offset: const Offset(0, 2),
                              ),
                            ]
                          : null,
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Opacity(
                        opacity: isSelected ? 1.0 : 0.65,
                        child: Image.network(
                          herb.images[index].imageUrl,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => Container(
                            color: Colors.grey.shade300,
                            child: const Icon(Icons.broken_image, size: 24),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ],
    );
  }

  // ========================================================================
  // HERB NAMES & NOMENCLATURE BLOCK (Printed Book / Monograph Style)
  // ========================================================================

  Widget _buildNamesSection(
    Herb herb,
    ResponsiveSize rs,
  ) {
    final theme = Theme.of(context);
    final shonaVal = (herb.nameSn != null && herb.nameSn!.trim().isNotEmpty)
        ? herb.nameSn!.trim()
        : 'Not recorded';
    final ndebeleVal = (herb.nameNd != null && herb.nameNd!.trim().isNotEmpty)
        ? herb.nameNd!.trim()
        : 'Not recorded';

    final kicker = [
      (herb.exoticStatus != null && herb.exoticStatus!.trim().isNotEmpty)
          ? '${herb.exoticStatus!.trim().toUpperCase()} FLORA'
          : 'BOTANICAL SPECIMEN',
      if (herb.family != null && herb.family!.trim().isNotEmpty)
        herb.family!.trim().toUpperCase(),
    ].join('  ·  ');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Editorial Category Kicker
        Text(
          kicker,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.4,
            color: Color(0xFF0D9488),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    herb.nameEn,
                    style: GoogleFonts.playfairDisplay(
                      fontSize: Responsive.isMobile(context)
                          ? rs.titleFont * 1.55
                          : rs.titleFont * 1.85,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.4,
                      height: 1.1,
                      color: const Color(0xFF0F172A),
                    ),
                  ),
                  if (herb.scientificName != null &&
                      herb.scientificName!.trim().isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      herb.scientificName!,
                      style: GoogleFonts.playfairDisplay(
                        fontSize: rs.titleFont * 1.05,
                        fontStyle: FontStyle.italic,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.2,
                        color: const Color(0xFF059669),
                      ),
                    ),
                  ] else ...[
                    const SizedBox(height: 6),
                    Text(
                      'Scientific classification pending',
                      style: GoogleFonts.playfairDisplay(
                        fontSize: rs.titleFont * 0.9,
                        fontStyle: FontStyle.italic,
                        color: const Color(0xFF94A3B8),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 12),
            ValidationStatusChip(
              status: herb.validationStatus,
              isOutlined: false,
            ),
          ],
        ),
        const SizedBox(height: 16),

        // Editorial 3-Column Vernacular Nomenclature Strip (Book Table Style)
        Container(
          width: double.infinity,
          decoration: const BoxDecoration(
            color: Color(0xFFF6F8F5),
            border: Border(
              top: BorderSide(color: Color(0xFF1B5E20), width: 1.5),
              bottom: BorderSide(color: Color(0xFFD5DDD5), width: 1),
            ),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final isNarrow = constraints.maxWidth < 460;
              final enCol = _buildNomenclatureCell(
                label: 'ENGLISH',
                value: herb.nameEn,
                accentColor: theme.colorScheme.primary,
                rs: rs,
              );
              final snCol = _buildNomenclatureCell(
                label: 'SHONA',
                value: shonaVal,
                isFallback: herb.nameSn == null || herb.nameSn!.trim().isEmpty,
                accentColor: const Color(0xFF0F766E),
                rs: rs,
              );
              final ndCol = _buildNomenclatureCell(
                label: 'NDEBELE',
                value: ndebeleVal,
                isFallback: herb.nameNd == null || herb.nameNd!.trim().isEmpty,
                accentColor: const Color(0xFF3730A3),
                rs: rs,
              );

              if (isNarrow) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    enCol,
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Divider(height: 1, color: Color(0xFFE2E8F0)),
                    ),
                    snCol,
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Divider(height: 1, color: Color(0xFFE2E8F0)),
                    ),
                    ndCol,
                  ],
                );
              }

              return IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: enCol),
                    const VerticalDivider(
                      width: 24,
                      thickness: 1,
                      color: Color(0xFFDDE5DD),
                    ),
                    Expanded(child: snCol),
                    const VerticalDivider(
                      width: 24,
                      thickness: 1,
                      color: Color(0xFFDDE5DD),
                    ),
                    Expanded(child: ndCol),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildNomenclatureCell({
    required String label,
    required String value,
    required Color accentColor,
    required ResponsiveSize rs,
    bool isFallback = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.1,
            color: isFallback ? const Color(0xFF94A3B8) : accentColor,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            fontSize: rs.bodyFont * 0.95,
            fontWeight: isFallback ? FontWeight.normal : FontWeight.w600,
            fontStyle: isFallback ? FontStyle.italic : FontStyle.normal,
            color: isFallback
                ? const Color(0xFF94A3B8)
                : const Color(0xFF1E293B),
          ),
        ),
      ],
    );
  }

  // ========================================================================
  // MOBILE / TABLET STICKY BOTTOM ACTION BAR
  // ========================================================================

  Widget _buildMobileStickyActionBar(
    BuildContext context,
    Herb herb,
    bool canEdit,
  ) {
    final theme = Theme.of(context);

    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(
          top: BorderSide(
            color: theme.colorScheme.outline.withValues(alpha: 0.15),
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 10,
            offset: const Offset(0, -3),
          ),
        ],
      ),
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 10,
        bottom: MediaQuery.of(context).padding.bottom + 10,
      ),
      child: SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          icon: const Icon(Icons.edit_note_rounded, size: 20),
          label: Text(
            canEdit ? 'Edit Herb Details' : 'View Only',
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 15,
            ),
          ),
          style: FilledButton.styleFrom(
            backgroundColor: canEdit
                ? theme.colorScheme.primary
                : theme.colorScheme.onSurface.withValues(alpha: 0.12),
            foregroundColor: canEdit
                ? theme.colorScheme.onPrimary
                : theme.colorScheme.onSurface.withValues(alpha: 0.38),
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          onPressed: canEdit ? () => _openEditHerb(context, herb) : null,
        ),
      ),
    );
  }

  // ========================================================================
  // EDITORIAL MONOGRAPH SECTION (Colorful Book Chapter Style)
  // ========================================================================

  Widget _buildSectionCard({
    required IconData icon,
    required String title,
    required Widget content,
    required ResponsiveSize rs,
    Color? accentColor,
  }) {
    final color = accentColor ?? const Color(0xFF15803D);
    final isWarning =
        color == const Color(0xFFDC2626) || color == const Color(0xFFEA580C);

    if (isWarning) {
      // Vibrant printed textbook caution callout block
      return ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFFFFF7ED), Color(0xFFFEF2F2)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            border: Border(
              left: BorderSide(color: Color(0xFFDC2626), width: 4),
              top: BorderSide(color: Color(0xFFFECACA), width: 1),
              right: BorderSide(color: Color(0xFFFECACA), width: 1),
              bottom: BorderSide(color: Color(0xFFFECACA), width: 1),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: const Color(0xFFDC2626).withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Icon(icon, size: 17, color: const Color(0xFFDC2626)),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    title.toUpperCase(),
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.05,
                      color: Color(0xFFB91C1C),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Container(
                height: 2,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      const Color(0xFFDC2626),
                      const Color(0xFFEA580C).withValues(alpha: 0.35),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              content,
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(7),
              ),
              child: Icon(icon, size: 17, color: color),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                title.toUpperCase(),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.05,
                  color: color,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        // Colorful tapered monograph underline
        Row(
          children: [
            Container(
              width: 56,
              height: 2.5,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Expanded(
              child: Container(
                height: 1.2,
                color: color.withValues(alpha: 0.22),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        content,
      ],
    );
  }

// ==========================================================================
// BOTANICAL PROFILE TABLE & OTHER USES (Colorful Printed Flora Reference)
// ==========================================================================

  Widget _buildBotanicalProfileCard(Herb herb, ResponsiveSize rs) {
    final familyVal =
        (herb.family != null && herb.family!.trim().isNotEmpty)
            ? herb.family!.trim()
            : 'Unclassified — pending botanical review';
    final isFamilyFallback =
        herb.family == null || herb.family!.trim().isEmpty;

    final habitVal =
        (herb.growthHabit != null && herb.growthHabit!.trim().isNotEmpty)
            ? herb.growthHabit!.trim()
            : 'Not yet specified';
    final isHabitFallback =
        herb.growthHabit == null || herb.growthHabit!.trim().isEmpty;

    final isOriginFallback =
        herb.exoticStatus == null || herb.exoticStatus!.trim().isEmpty;
    final originVal =
        !isOriginFallback ? herb.exoticStatus!.trim() : 'Not yet specified';

    final placesVal =
        (herb.placesFound != null && herb.placesFound!.trim().isNotEmpty)
            ? herb.placesFound!.trim()
            : 'Geographic distribution not yet recorded';
    final isPlacesFallback =
        herb.placesFound == null || herb.placesFound!.trim().isEmpty;

    Color originColor(String status) {
      switch (status.toLowerCase()) {
        case 'indigenous':
          return const Color(0xFF059669);
        case 'naturalized':
          return const Color(0xFFD97706);
        case 'exotic':
          return const Color(0xFF2563EB);
        case 'invasive':
          return const Color(0xFFDC2626);
        default:
          return const Color(0xFF0F766E);
      }
    }

    final originAccent = originColor(originVal);

    Widget buildRow({
      required String label,
      required Widget valueWidget,
      required bool shaded,
      bool showBottomBorder = true,
    }) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: shaded ? const Color(0xFFF4F9F5) : Colors.transparent,
          border: showBottomBorder
              ? const Border(
                  bottom: BorderSide(color: Color(0xFFE2EDE4), width: 1),
                )
              : null,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: Responsive.isMobile(context) ? 118 : 180,
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF0F766E),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(child: valueWidget),
          ],
        ),
      );
    }

    return _buildSectionCard(
      icon: Icons.biotech_rounded,
      title: 'Botanical Profile & Habitat',
      accentColor: const Color(0xFF059669),
      rs: rs,
      content: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: const Color(0xFF059669).withValues(alpha: 0.22),
            width: 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            buildRow(
              label: 'Plant Family',
              shaded: true,
              valueWidget: Text(
                familyVal,
                style: TextStyle(
                  fontSize: rs.bodyFont * 0.95,
                  fontWeight:
                      isFamilyFallback ? FontWeight.normal : FontWeight.w600,
                  fontStyle:
                      isFamilyFallback ? FontStyle.italic : FontStyle.normal,
                  color: isFamilyFallback
                      ? const Color(0xFF94A3B8)
                      : const Color(0xFF1E293B),
                ),
              ),
            ),
            buildRow(
              label: 'Growth Habit',
              shaded: false,
              valueWidget: Text(
                habitVal,
                style: TextStyle(
                  fontSize: rs.bodyFont * 0.95,
                  fontWeight:
                      isHabitFallback ? FontWeight.normal : FontWeight.w600,
                  fontStyle:
                      isHabitFallback ? FontStyle.italic : FontStyle.normal,
                  color: isHabitFallback
                      ? const Color(0xFF94A3B8)
                      : const Color(0xFF1E293B),
                ),
              ),
            ),
            buildRow(
              label: 'Origin Status',
              shaded: true,
              valueWidget: isOriginFallback
                  ? const Text(
                      'Not yet specified',
                      style: TextStyle(
                        fontSize: 13,
                        fontStyle: FontStyle.italic,
                        color: Color(0xFF94A3B8),
                      ),
                    )
                  : Align(
                      alignment: Alignment.centerLeft,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: originAccent.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: originAccent.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Text(
                          originVal,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: originAccent,
                          ),
                        ),
                      ),
                    ),
            ),
            buildRow(
              label: 'Habitat / Found',
              shaded: false,
              showBottomBorder: false,
              valueWidget: Text(
                placesVal,
                style: TextStyle(
                  fontSize: rs.bodyFont * 0.95,
                  fontStyle:
                      isPlacesFallback ? FontStyle.italic : FontStyle.normal,
                  color: isPlacesFallback
                      ? const Color(0xFF94A3B8)
                      : const Color(0xFF1E293B),
                  height: 1.45,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOtherUsesSection(Herb herb, ResponsiveSize rs) {
    final theme = Theme.of(context);
    final uses = herb.otherUses;
    final hasNotes = herb.otherUsesNotes != null &&
        herb.otherUsesNotes!.trim().isNotEmpty;
    final hasUses = uses.isNotEmpty || hasNotes;

    return _buildSectionCard(
      icon: Icons.volunteer_activism_rounded,
      title: 'Traditional & Practical Uses (Non-Medicinal)',
      content: hasUses
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (hasNotes)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Container(
                      padding: const EdgeInsets.only(left: 12, top: 2, bottom: 2),
                      decoration: const BoxDecoration(
                        border: Border(
                          left: BorderSide(color: Color(0xFF1B5E20), width: 2.5),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'GENERAL USES & NOTES',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.8,
                              color: Color(0xFF1B5E20),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            herb.otherUsesNotes!.trim(),
                            style: TextStyle(
                              fontSize: rs.bodyFont * 0.95,
                              color: const Color(0xFF334155),
                              height: 1.55,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ...uses.asMap().entries.map((entry) {
                  final idx = entry.key;
                  final use = entry.value;
                  return Container(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      border: idx > 0
                          ? const Border(
                              top: BorderSide(
                                color: Color(0xFFEAEFEA),
                                width: 1,
                              ),
                            )
                          : null,
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Icon(
                            use.categoryIcon,
                            size: 16,
                            color: const Color(0xFF1B5E20),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                (use.title != null &&
                                        use.title != use.categoryLabel)
                                    ? '${use.categoryLabel} — ${use.title!}'
                                    : use.categoryLabel,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF1E293B),
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                use.description,
                                style: TextStyle(
                                  fontSize: rs.bodyFont * 0.95,
                                  color: const Color(0xFF334155),
                                  height: 1.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.spa_outlined,
                  size: 20,
                  color: theme.colorScheme.secondary.withValues(alpha: 0.5),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'No non-medicinal cultural, culinary, or practical uses have been recorded for this herb yet.',
                    style: TextStyle(
                      fontSize: rs.bodyFont,
                      fontStyle: FontStyle.italic,
                      height: 1.5,
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
                    ),
                  ),
                ),
              ],
            ),
      rs: rs,
      accentColor: const Color(0xFFD97706),
    );
  }
}

// ==========================================================================
// CONDITION BADGE (Vibrant Clinical Chip)
// ==========================================================================

class _ConditionBadge extends StatelessWidget {
  final String name;
  final VoidCallback onTap;

  const _ConditionBadge({
    required this.name,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: 13,
            vertical: 8,
          ),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFFE0F2FE), Color(0xFFCCFBF1)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: const Color(0xFF0D9488).withValues(alpha: 0.45),
              width: 1.2,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.healing_rounded,
                size: 16,
                color: Color(0xFF0F766E),
              ),
              const SizedBox(width: 7),
              Text(
                name,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13.5,
                  color: Color(0xFF0F5156),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}