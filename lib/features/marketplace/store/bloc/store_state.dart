import 'package:zim_herbs_repo/core/errors/failure.dart';
import 'package:zim_herbs_repo/features/marketplace/store/data/models/product_model.dart';

abstract class StoreState {}

class StoreInitial extends StoreState {}

class StoreLoading extends StoreState {}

class StoreLoaded extends StoreState {
  final List<ProductModel> products;
  final String? selectedCategory;
  final String searchQuery;

  StoreLoaded(
    this.products, {
    this.selectedCategory,
    this.searchQuery = '',
  });
}

class StoreError extends StoreState {
  final String message;
  final Failure? failure;

  StoreError(this.message, {this.failure});
}
