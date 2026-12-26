import 'package:flutter_bloc/flutter_bloc.dart';
import '../models/models.dart';
import '../core/ipc_service.dart';

enum SearchType { song, album, artist, playlist }

class SearchState {
  final String query;
  final SearchType type;
  final SearchResult result;
  final bool isLoading;
  final String? error;
  final MusicProvider? filterProvider;

  const SearchState({
    this.query = '',
    this.type = SearchType.song,
    this.result = const SearchResult(),
    this.isLoading = false,
    this.error,
    this.filterProvider,
  });

  SearchState copyWith({
    String? query,
    SearchType? type,
    SearchResult? result,
    bool? isLoading,
    String? error,
    MusicProvider? filterProvider,
    bool clearFilter = false,
  }) {
    return SearchState(
      query: query ?? this.query,
      type: type ?? this.type,
      result: result ?? this.result,
      isLoading: isLoading ?? this.isLoading,
      error: error,
      filterProvider: clearFilter ? null : (filterProvider ?? this.filterProvider),
    );
  }

  List<Song> get filteredSongs {
    if (filterProvider == null) return result.songs;
    return result.songs.where((s) => s.provider == filterProvider).toList();
  }
}

class SearchCubit extends Cubit<SearchState> {
  final IpcService _ipc = IpcService.instance;

  SearchCubit() : super(const SearchState());

  Future<void> search(String query) async {
    if (query.trim().isEmpty) return;

    emit(state.copyWith(query: query, isLoading: true, error: null, clearFilter: true));

    try {
      final typeStr = state.type.name;
      final result = await _ipc.search(query, type: typeStr);
      emit(state.copyWith(result: result, isLoading: false));
    } catch (e) {
      emit(state.copyWith(isLoading: false, error: '搜索失败: $e'));
    }
  }

  void setType(SearchType type) {
    emit(state.copyWith(type: type));
    if (state.query.isNotEmpty) {
      search(state.query);
    }
  }

  void filterByProvider(MusicProvider? provider) {
    if (provider == state.filterProvider) {
      emit(state.copyWith(clearFilter: true));
    } else {
      emit(state.copyWith(filterProvider: provider));
    }
  }

  void clear() {
    emit(const SearchState());
  }
}
