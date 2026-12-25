import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:zim_herbs_repo/core/errors/error_handler.dart';
import 'package:zim_herbs_repo/features/marketplace/store/data/repository/store_repository.dart';
import 'store_event.dart';
import 'store_state.dart';

class StoreBloc extends Bloc<StoreEvent, StoreState> {
  final StoreRepository _repository;
  String? _activeCategory;
  String? _activeQuery;

  StoreBloc(this._repository) : super(StoreInitial()) {
    on<FetchProducts>(_onFetchProducts);
    on<SearchProducts>(_onSearchProducts);
  }

  Future<void> _onFetchProducts(
    FetchProducts event,
    Emitter<StoreState> emit,
  ) async {
    _activeCategory = event.category;
    await _load(emit);
  }

  Future<void> _onSearchProducts(
    SearchProducts event,
    Emitter<StoreState> emit,
  ) async {
    _activeQuery = event.query;
    await _load(emit);
  }

  Future<void> _load(Emitter<StoreState> emit) async {
    emit(StoreLoading());
    try {
      final products = await _repository.getProducts(
        category: _activeCategory,
        searchQuery: _activeQuery,
      );
      emit(StoreLoaded(
        products,
        selectedCategory: _activeCategory,
        searchQuery: _activeQuery ?? '',
      ));
    } catch (e, stackTrace) {
      final failure = ErrorHandler.handle(e, stackTrace);
      emit(StoreError(failure.message, failure: failure));
    }
  }
}
