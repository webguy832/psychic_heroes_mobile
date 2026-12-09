import 'package:flutter/material.dart';
import '../models/slider_model.dart';
import '../models/category_model.dart';
import '../models/advisor_model.dart';
import '../services/home_service.dart';
import '../services/advisor_service.dart';

class HomeProvider extends ChangeNotifier {
  final HomeService _homeService = HomeService();
  final AdvisorService _advisorService = AdvisorService();

  List<SliderDto> _sliders = [];
  List<CategoryDto> _categories = [];
  List<AdvisorDto> _advisors = [];
  List<AdvisorDto> _allAdvisors = [];
  List<Map<String, dynamic>> _testimonials = [];
  String? _selectedCategoryId;
  String _searchQuery = '';

  bool _isLoadingBanners = false;
  bool _isLoadingCategories = false;
  bool _isLoadingAdvisors = false;
  String? _errorMessage;

  List<SliderDto> get sliders => _sliders;
  List<CategoryDto> get categories => _categories;
  List<AdvisorDto> get advisors => _advisors;
  List<Map<String, dynamic>> get testimonials => _testimonials;
  String? get selectedCategoryId => _selectedCategoryId;
  String get searchQuery => _searchQuery;
  bool get isLoading => _isLoadingBanners || _isLoadingCategories || _isLoadingAdvisors;
  String? get errorMessage => _errorMessage;

  Future<void> initHomeData() async {
    await Future.wait([
      fetchBanners(),
      fetchCategories(),
      fetchAdvisors(),
    ]);
    await fetchTestimonials();
  }

  Future<void> fetchBanners() async {
    _isLoadingBanners = true;
    notifyListeners();
    try {
      _sliders = await _homeService.getSliders();
    } catch (e) {
      _errorMessage = e.toString();
    } finally {
      _isLoadingBanners = false;
      notifyListeners();
    }
  }

  Future<void> fetchCategories() async {
    _isLoadingCategories = true;
    notifyListeners();
    try {
      _categories = await _homeService.getPsychicCategories();
    } catch (e) {
      _errorMessage = e.toString();
    } finally {
      _isLoadingCategories = false;
      notifyListeners();
    }
  }

  Future<void> fetchAdvisors() async {
    _isLoadingAdvisors = true;
    notifyListeners();
    try {
      final fetched = await _advisorService.getHomeAdvisors(
        categoryId: _selectedCategoryId,
        search: _searchQuery,
      );

      if ((_selectedCategoryId == null || _selectedCategoryId!.isEmpty) && _searchQuery.trim().isEmpty) {
        _allAdvisors = fetched;
        _advisors = fetched;
      } else if (fetched.isNotEmpty) {
        _advisors = fetched;
      } else {
        // Fallback client-side filter against all loaded advisors when backend speciality mapping is sparse
        if (_allAdvisors.isEmpty) {
          _allAdvisors = await _advisorService.getHomeAdvisors();
        }
        _advisors = _filterAdvisorsLocally(_allAdvisors, _selectedCategoryId, _searchQuery);
      }
    } catch (e) {
      _errorMessage = e.toString();
    } finally {
      _isLoadingAdvisors = false;
      notifyListeners();
    }
  }

  List<AdvisorDto> _filterAdvisorsLocally(
    List<AdvisorDto> source,
    String? categoryId,
    String search,
  ) {
    Iterable<AdvisorDto> result = source;

    if (categoryId != null && categoryId.isNotEmpty) {
      CategoryDto? cat;
      for (final c in _categories) {
        if (c.id == categoryId) {
          cat = c;
          break;
        }
      }
      if (cat != null) {
        final stopWords = {'and', 'or', 'the', 'of', 'for', 'with', '&', '-'};
        final tokens = cat.name
            .toLowerCase()
            .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
            .split(RegExp(r'\s+'))
            .where((t) => t.length > 2 && !stopWords.contains(t))
            .toList();

        if (tokens.isNotEmpty) {
          result = result.where((a) {
            final haystack = [
              a.categoryName ?? '',
              a.specialities ?? '',
              a.tagline ?? '',
              a.bio ?? '',
              a.advisorTitle ?? '',
              a.name,
            ].join(' ').toLowerCase();
            return tokens.any((tok) => haystack.contains(tok));
          });
        }
      }
    }

    final q = search.trim().toLowerCase();
    if (q.isNotEmpty) {
      result = result.where((a) {
        final haystack = [
          a.name,
          a.categoryName ?? '',
          a.specialities ?? '',
          a.tagline ?? '',
          a.bio ?? '',
        ].join(' ').toLowerCase();
        return haystack.contains(q);
      });
    }

    return result.toList();
  }

  Future<void> fetchTestimonials() async {
    final source = _allAdvisors.isNotEmpty ? _allAdvisors : _advisors;
    if (source.isEmpty) return;

    final topAdvisors = source.take(5).toList();
    final collected = <Map<String, dynamic>>[];

    try {
      final results = await Future.wait(
        topAdvisors.map((adv) => _advisorService.getAdvisorReviews(adv.id, pageNumber: 1, pageSize: 2)),
      );
      for (int i = 0; i < results.length; i++) {
        final reviews = (results[i]['reviews'] as List?)?.whereType<AdvisorReviewDto>().toList() ?? [];
        final advName = topAdvisors[i].name;
        for (final rev in reviews) {
          final text = (rev.description ?? '').trim();
          if (text.isEmpty) continue;
          collected.add({
            'client': rev.reviewerName.isNotEmpty ? rev.reviewerName : 'Verified Client',
            'rating': rev.rating > 0 ? rev.rating : 5.0,
            'text': text,
            'advisor': advName,
          });
          if (collected.length >= 4) break;
        }
        if (collected.length >= 4) break;
      }
      if (collected.isNotEmpty) {
        _testimonials = collected;
        notifyListeners();
      }
    } catch (_) {}
  }

  void selectCategory(String? categoryId) {
    _selectedCategoryId = categoryId;
    fetchAdvisors();
  }

  void searchAdvisors(String query) {
    _searchQuery = query;
    fetchAdvisors();
  }

  void clearFilters() {
    _selectedCategoryId = null;
    _searchQuery = '';
    fetchAdvisors();
  }
}
