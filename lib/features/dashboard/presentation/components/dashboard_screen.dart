import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:zim_herbs_repo/features/dashboard/bloc/recommendations_bloc.dart';
import 'package:zim_herbs_repo/features/dashboard/presentation/components/recommendation_widgets.dart';
import 'package:zim_herbs_repo/core/components/app_error_view.dart';
import 'package:zim_herbs_repo/features/dashboard/presentation/components/menu_section.dart';
import 'package:zim_herbs_repo/features/repository/herbs/presentation/pages/herbs_list.dart';
import 'package:zim_herbs_repo/features/marketplace/store/presentation/store_page.dart';
import 'package:zim_herbs_repo/features/profile/presentation/profile_page.dart';
import 'package:zim_herbs_repo/core/theme/spacing.dart';

class DashboardScreen extends StatelessWidget {
  final VoidCallback toogleDashbordSideBar;
  final ValueChanged<int>? onNavigate;

  const DashboardScreen({
    super.key,
    required this.toogleDashbordSideBar,
    this.onNavigate,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 16),
              
              // 1. Menu Grid (Advanced Layout)
              MenuSection(onNavigate: onNavigate),
              const SizedBox(height: 24),

              Padding(
                padding: const EdgeInsets.symmetric(horizontal: defaultPadding),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // ====== Recommendations Sections ======
                    BlocBuilder<RecommendationsBloc, RecommendationsState>(
                      builder: (context, state) {
                        if (state is RecommendationsLoading) {
                          return const Center(
                            child: Padding(
                              padding: EdgeInsets.all(20.0),
                              child: CircularProgressIndicator(),
                            ),
                          );
                        } else if (state is RecommendationsLoaded) {
                          return Column(
                            children: [
                              // 2. Featured Herbs
                              SectionHeader(
                                title: "Featured Herbs",
                                onSeeAll: () {
                                  if (onNavigate != null) {
                                    onNavigate!(1);
                                  } else {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => const HerbsList(isPublicView: true),
                                      ),
                                    );
                                  }
                                },
                              ),
                              SizedBox(
                                height: 220,
                                child: ListView.builder(
                                  scrollDirection: Axis.horizontal,
                                  itemCount: state.trendingHerbs.length,
                                  itemBuilder: (context, index) {
                                    return HerbHighlightCard(
                                      herb: state.trendingHerbs[index],
                                    );
                                  },
                                ),
                              ),
                              const SizedBox(height: 20),

                              // 3. Featured Store Products
                              SectionHeader(
                                title: "Featured Store Products",
                                onSeeAll: () {
                                  if (onNavigate != null) {
                                    onNavigate!(4);
                                  } else {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => const StorePage(),
                                      ),
                                    );
                                  }
                                },
                              ),
                              if (state.newStoreProducts.isEmpty)
                                _EmptyFeaturedStoreCard(
                                  onApplySupplier: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => const ProfilePage(),
                                      ),
                                    );
                                  },
                                )
                              else
                                SizedBox(
                                  height: 220,
                                  child: ListView.builder(
                                    scrollDirection: Axis.horizontal,
                                    itemCount: state.newStoreProducts.length,
                                    itemBuilder: (context, index) {
                                      return ProductHighlightCard(
                                        product: state.newStoreProducts[index],
                                      );
                                    },
                                  ),
                                ),
                              const SizedBox(height: 40),
                            ],
                          );
                        } else if (state is RecommendationsError) {
                          return Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16.0,
                              vertical: 12.0,
                            ),
                            child: AppErrorView.banner(
                              failure: state.failure,
                              message: state.message,
                              title: 'Highlights Unavailable',
                              actionLabel: 'Retry',
                              onAction: () => context
                                  .read<RecommendationsBloc>()
                                  .add(FetchRecommendations()),
                            ),
                          );
                        }
                        return const SizedBox.shrink();
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
  }
}

class _EmptyFeaturedStoreCard extends StatelessWidget {
  final VoidCallback onApplySupplier;

  const _EmptyFeaturedStoreCard({
    required this.onApplySupplier,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: theme.colorScheme.outline.withValues(alpha: 0.2),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.storefront_outlined,
            size: 36,
            color: theme.colorScheme.onSurface.withValues(alpha: 0.4),
          ),
          const SizedBox(height: 10),
          Text(
            'No products for now',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: theme.colorScheme.onSurface.withValues(alpha: 0.75),
            ),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: onApplySupplier,
            icon: const Icon(Icons.verified_user_outlined, size: 16),
            label: const Text('Become a Supplier'),
          ),
        ],
      ),
    );
  }
}
