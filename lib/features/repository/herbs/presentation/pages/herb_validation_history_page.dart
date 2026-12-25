import 'package:flutter/material.dart';
import 'package:zim_herbs_repo/core/components/app_page_header.dart';
import 'package:zim_herbs_repo/core/components/record_audit_timeline.dart';
import 'package:zim_herbs_repo/core/components/validation_status_chip.dart';
import 'package:zim_herbs_repo/core/utils/responsive.dart';
import 'package:zim_herbs_repo/core/utils/responsive_sizes.dart';
import '../../domain/entities/herb.dart';

/// Dedicated page displaying a herb's validation lifecycle, moderation notes,
/// and full CRUD/audit history — separated from the clean monograph view.
class HerbValidationHistoryPage extends StatelessWidget {
  final Herb herb;

  const HerbValidationHistoryPage({
    super.key,
    required this.herb,
  });

  @override
  Widget build(BuildContext context) {
    final isDesktop = Responsive.isDesktop(context);
    final rs = ResponsiveSize(context);
    final hasRejection = herb.rejectionReason != null &&
        herb.rejectionReason!.trim().isNotEmpty;

    return Scaffold(
      backgroundColor: const Color(0xFFF3F8F2),
      appBar: isDesktop
          ? null
          : AppPageAppBar(
              title: 'Validation History',
              onBack: () => Navigator.pop(context),
            ),
      body: SafeArea(
        child: Column(
          children: [
            AppPageHeader(
              icon: Icons.history_rounded,
              title: '${herb.nameEn} · Validation & History',
              subtitle:
                  'Audit trail, verification milestones, and moderation notes for this botanical record',
              onBack: () => Navigator.pop(context),
              trailing: ValidationStatusChip(
                status: herb.validationStatus,
                isOutlined: false,
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsets.all(rs.defaultPadding),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 820),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (hasRejection) ...[
                          ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              padding: const EdgeInsets.all(16),
                              decoration: const BoxDecoration(
                                color: Color(0xFFFEF2F2),
                                border: Border(
                                  left: BorderSide(
                                    color: Color(0xFFDC2626),
                                    width: 4,
                                  ),
                                  top: BorderSide(color: Color(0xFFFECACA)),
                                  right: BorderSide(color: Color(0xFFFECACA)),
                                  bottom: BorderSide(color: Color(0xFFFECACA)),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Row(
                                    children: [
                                      Icon(
                                        Icons.report_problem_rounded,
                                        size: 18,
                                        color: Color(0xFFDC2626),
                                      ),
                                      SizedBox(width: 8),
                                      Text(
                                        'MODERATION / REJECTION FEEDBACK',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: 0.9,
                                          color: Color(0xFF991B1B),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    herb.rejectionReason!.trim(),
                                    style: TextStyle(
                                      fontSize: rs.bodyFont,
                                      height: 1.5,
                                      color: const Color(0xFF7F1D1D),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 20),
                        ],
                        RecordAuditTimeline(
                          history: herb.auditHistory,
                          currentStatus: herb.validationStatus,
                          title: 'Herb Validation & Audit Timeline',
                        ),
                      ],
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
}
