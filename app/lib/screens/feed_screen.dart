import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/categories.dart';
import '../models/news_card.dart';
import '../repositories/bookmark_repository.dart';
import '../repositories/follow_repository.dart';
import '../repositories/news_repository.dart';
import '../services/location_service.dart';
import '../services/translation_service.dart';
import '../services/tts_service.dart';
import '../widgets/brand_logo.dart';
import '../widgets/category_bar.dart';
import '../widgets/news_story_card.dart';
import '../widgets/reels_deck_view.dart';
import 'bookmarks_screen.dart';
import 'search_screen.dart';

class FeedScreen extends StatefulWidget {
  final NewsRepository newsRepository;
  final BookmarkRepository bookmarkRepository;
  final FollowRepository followRepository;

  const FeedScreen({
    super.key,
    required this.newsRepository,
    required this.bookmarkRepository,
    required this.followRepository,
  });

  @override
  State<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends State<FeedScreen> {
  final GlobalKey<ReelsDeckViewState> _deckKey = GlobalKey<ReelsDeckViewState>();
  final LocationService _locationService = LocationService();
  final TranslationService _translationService = TranslationService();
  final TtsService _ttsService = TtsService();
  int _selectedCategoryIndex = 0;
  int _currentCardIndex = 0;
  List<NewsCardModel> _items = [];
  final Map<String, int> _savedCardIndices = {};
  final Map<String, List<NewsCardModel>> _memoryFeed = {};
  final Map<String, int> _memoryPage = {};
  final Map<String, bool> _memoryHasMore = {};
  UserLocation? _userLocation;
  String _langCode = 'en';
  bool _isLocating = false;
  bool _isLoading = true;
  bool _isLoadingMore = false;
  bool _hasMore = true;
  int _currentPage = 1;
  String? _errorMessage;

  static const int _pageSize = 25;

  FeedCategory get _activeCategory => kFeedCategories[_selectedCategoryIndex];

  @override
  void initState() {
    super.initState();
    _initLocationAndLoad();
  }

  @override
  void dispose() {
    _ttsService.dispose();
    super.dispose();
  }

  Future<void> _initLocationAndLoad() async {
    await _ttsService.init();
    _userLocation = await _locationService.loadSaved();
    _langCode = await _translationService.loadSavedLanguage();
    await _loadCategory(0);
  }

  void _openVoicePicker(NewsCardModel activeCard) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppPalette.onyxSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return ListenableBuilder(
          listenable: _ttsService,
          builder: (context, _) {
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Choose Voice',
                      style: GoogleFonts.poppins(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 12),
                    ...TtsVoiceStyle.values.map((style) {
                      final active = _ttsService.voiceStyle == style;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                            side: BorderSide(
                              color: active
                                  ? AppPalette.tropicalMint
                                  : Colors.white.withValues(alpha: 0.12),
                            ),
                          ),
                          tileColor: active
                              ? AppPalette.electricIndigo.withValues(alpha: 0.25)
                              : AppPalette.onyxBlack,
                          leading: Icon(
                            style == TtsVoiceStyle.female
                                ? Icons.record_voice_over_rounded
                                : style == TtsVoiceStyle.male
                                    ? Icons.graphic_eq_rounded
                                    : Icons.mic_rounded,
                            color: active
                                ? AppPalette.tropicalMint
                                : Colors.white70,
                          ),
                          title: Text(
                            style.label,
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          subtitle: Text(
                            style.subtitle,
                            style: const TextStyle(
                              color: Colors.white54,
                              fontSize: 12,
                            ),
                          ),
                          trailing: active
                              ? const Icon(
                                  Icons.check_circle_rounded,
                                  color: AppPalette.tropicalMint,
                                )
                              : null,
                          onTap: () async {
                            final wasSpeaking = _ttsService.speakingCardId != null;
                            await _ttsService.setVoiceStyle(style);
                            if (ctx.mounted) Navigator.of(ctx).pop();
                            if (wasSpeaking) {
                              await _ttsService.stop();
                              await _ttsService.toggleSpeak(
                                cardId: activeCard.id,
                                title: activeCard.title,
                                summary: activeCard.summary,
                                langCode: _langCode,
                              );
                            }
                          },
                        ),
                      );
                    }),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _translateVisible(int centerIndex) async {
    if (_langCode == 'en' || _items.isEmpty) return;
    final end = (centerIndex + 3).clamp(0, _items.length);
    for (var i = centerIndex; i < end; i++) {
      final card = _items[i];
      if (_translationService.getCached(card.id, _langCode) != null) continue;
      final res = await _translationService.translateCard(
        cardId: card.id,
        title: card.title,
        summary: card.summary,
        targetLang: _langCode,
      );
      if (res != null && mounted) {
        setState(() {});
      }
    }
  }

  void _openManageCreatorsSheet() {
    const suggested = [
      'Samay Raina',
      'Sourav Joshi',
      'Bhuvan Bam',
      'Purav Jha',
      'CarryMinati',
      'BeastBoyShub',
      'MrBeast',
      'IShowSpeed',
      'Mark Rober',
      'Linus Tech Tips',
      'Sam Sulek',
      'Trevor Noah',
      'Joe Rogan',
      'BLACKPINK',
      'Nick DiGiovanni',
      'Sanjeev Kapoor',
    ];
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppPalette.onyxSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final allNames = <String>{
              ...widget.followRepository.creators,
              ...suggested,
            }.toList();
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          'Manage Followed Creators',
                          style: GoogleFonts.poppins(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                        const Spacer(),
                        TextButton(
                          onPressed: () => Navigator.of(ctx).pop(),
                          child: const Text(
                            'Done',
                            style: TextStyle(
                              color: AppPalette.tropicalMint,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: allNames.map((name) {
                        final active = widget.followRepository.isFollowing(name);
                        return FilterChip(
                          selected: active,
                          backgroundColor: AppPalette.onyxBlack,
                          selectedColor: AppPalette.electricIndigo,
                          checkmarkColor: AppPalette.tropicalMint,
                          side: BorderSide(
                            color: active
                                ? AppPalette.tropicalMint
                                : Colors.white.withValues(alpha: 0.14),
                          ),
                          label: Text(
                            name,
                            style: TextStyle(
                              color: active ? Colors.white : Colors.white70,
                              fontWeight: FontWeight.w600,
                              fontSize: 12.5,
                            ),
                          ),
                          onSelected: (_) async {
                            await widget.followRepository.toggle(name);
                            setSheetState(() {});
                            if (_activeCategory.slug == 'following') {
                              _loadCategory(
                                _selectedCategoryIndex,
                                forceRefresh: true,
                              );
                            }
                          },
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _openLanguagePicker() {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppPalette.onyxSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Translate News',
                  style: GoogleFonts.poppins(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 12),
                Flexible(
                  child: SingleChildScrollView(
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: kSupportedLanguages.map((lang) {
                        final active = lang.code == _langCode;
                        return ChoiceChip(
                          selected: active,
                          backgroundColor: AppPalette.onyxBlack,
                          selectedColor: AppPalette.electricIndigo,
                          side: BorderSide(
                            color: active
                                ? AppPalette.tropicalMint
                                : Colors.white.withValues(alpha: 0.14),
                          ),
                          label: Text(
                            '${lang.nativeName} (${lang.name})',
                            style: TextStyle(
                              color: active ? Colors.white : Colors.white70,
                              fontWeight: FontWeight.w600,
                              fontSize: 12.5,
                            ),
                          ),
                          onSelected: (_) async {
                            Navigator.of(ctx).pop();
                            await _translationService.saveLanguage(lang.code);
                            setState(() => _langCode = lang.code);
                            _translateVisible(0);
                          },
                        );
                      }).toList(),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _openAboutSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppPalette.onyxSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    BrandLogo(
                      accent: _activeCategory.accent,
                      size: 34,
                      showWordmark: true,
                    ),
                    const Spacer(),
                    IconButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      icon: const Icon(Icons.close_rounded, color: Colors.white54),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                const Text(
                  'Crisp 60-word news cards about top YouTubers, streamers, podcasters, and digital creators across 25+ categories.',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 13.5,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 14),
                InkWell(
                  onTap: () => launchUrl(
                    Uri.parse('mailto:influencefeed@outlook.com'),
                    mode: LaunchMode.externalApplication,
                  ),
                  child: const Row(
                    children: [
                      Icon(
                        Icons.mail_outline_rounded,
                        size: 16,
                        color: AppPalette.tropicalMint,
                      ),
                      SizedBox(width: 8),
                      Text(
                        'influencefeed@outlook.com',
                        style: TextStyle(
                          color: AppPalette.tropicalMint,
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 10,
                  children: [
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: BorderSide(
                          color: Colors.white.withValues(alpha: 0.18),
                        ),
                      ),
                      onPressed: () => launchUrl(
                        Uri.parse('https://theinfluencefeed.com/about.html'),
                        mode: LaunchMode.externalApplication,
                      ),
                      child: const Text('About Page'),
                    ),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: BorderSide(
                          color: Colors.white.withValues(alpha: 0.18),
                        ),
                      ),
                      onPressed: () => launchUrl(
                        Uri.parse('https://theinfluencefeed.com/privacy.html'),
                        mode: LaunchMode.externalApplication,
                      ),
                      child: const Text('Privacy Policy'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _toggleLocation() async {
    if (_userLocation != null) {
      await _locationService.clearSaved();
      _memoryFeed.clear();
      _savedCardIndices.clear();
      setState(() => _userLocation = null);
      await _loadCategory(_selectedCategoryIndex, forceRefresh: true);
      return;
    }

    setState(() => _isLocating = true);
    final detected = await _locationService.detectAndSave();
    if (!mounted) return;
    setState(() {
      _isLocating = false;
      _userLocation = detected;
    });

    if (detected == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Location permission denied or unavailable — showing global feed.'),
        ),
      );
    } else {
      _memoryFeed.clear();
      _savedCardIndices.clear();
      setState(() {
        _items = prioritizeByLocation(_items, detected);
        _currentCardIndex = 0;
      });
      _deckKey.currentState?.jumpToStart();
    }
  }

  Future<void> _loadCategory(int index, {bool forceRefresh = false}) async {
    final prevSlug = _activeCategory.slug;
    if (_items.isNotEmpty) {
      _savedCardIndices[prevSlug] = _currentCardIndex;
      _memoryFeed[prevSlug] = _items;
      _memoryPage[prevSlug] = _currentPage;
      _memoryHasMore[prevSlug] = _hasMore;
    }

    final category = kFeedCategories[index];
    if (!forceRefresh && (_memoryFeed[category.slug]?.isNotEmpty ?? false)) {
      final restoredItems = _memoryFeed[category.slug]!;
      final savedIdx = (_savedCardIndices[category.slug] ?? 0).clamp(
        0,
        restoredItems.length - 1,
      );
      setState(() {
        _selectedCategoryIndex = index;
        _items = restoredItems;
        _currentPage = _memoryPage[category.slug] ?? 1;
        _hasMore = _memoryHasMore[category.slug] ?? true;
        _currentCardIndex = savedIdx;
        _errorMessage = null;
        _isLoading = false;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _deckKey.currentState?.jumpToIndex(savedIdx);
      });
      _precacheUpcoming(savedIdx);
      _translateVisible(savedIdx);
      if (savedIdx >= restoredItems.length - 10) {
        _loadMore();
      }
      _prefetchNeighbors(index);
      return;
    }

    if (forceRefresh) {
      _savedCardIndices[category.slug] = 0;
      _memoryFeed.remove(category.slug);
    }

    setState(() {
      _selectedCategoryIndex = index;
      _items = const [];
      _currentPage = 1;
      _currentCardIndex = 0;
      _hasMore = true;
      _errorMessage = null;
      _isLoading = true;
    });

    _deckKey.currentState?.jumpToStart();

    // 1. Instant offline-first cache render
    final cached = await widget.newsRepository.getCachedFeed(category.slug);
    if (!mounted || _selectedCategoryIndex != index) return;
    if (cached.isNotEmpty) {
      setState(() {
        _items = category.slug == 'recent'
            ? cached
            : prioritizeByLocation(cached, _userLocation);
        _isLoading = false;
      });
      _precacheUpcoming(0);
    }

    // 2. Live refresh from CDN / Supabase
    try {
      final fresh = category.slug == 'following'
          ? await widget.newsRepository.fetchFollowingFeed(
              creators: widget.followRepository.creators,
              page: 1,
              pageSize: _pageSize,
              userLocation: _userLocation,
            )
          : await widget.newsRepository.fetchFeed(
              categorySlug: category.slug,
              page: 1,
              pageSize: _pageSize,
              userLocation: _userLocation,
            );
      if (!mounted || _selectedCategoryIndex != index) return;
      setState(() {
        _items = fresh;
        _isLoading = false;
        _hasMore = fresh.length >= _pageSize;
        _memoryFeed[category.slug] = fresh;
        _memoryPage[category.slug] = 1;
        _memoryHasMore[category.slug] = _hasMore;
      });
      _precacheUpcoming(0);
      _translateVisible(0);
      _prefetchNeighbors(index);
    } catch (e) {
      if (!mounted || _selectedCategoryIndex != index) return;
      setState(() {
        _isLoading = false;
        if (_items.isEmpty) {
          _errorMessage = 'Could not load feed. Pull or tap refresh.';
        }
      });
    }
  }

  Future<void> _loadMore() async {
    if (_isLoadingMore || !_hasMore) return;
    _isLoadingMore = true;
    final requestedCategory = _activeCategory.slug;
    try {
      final nextPage = _currentPage + 1;
      final more = requestedCategory == 'following'
          ? await widget.newsRepository.fetchFollowingFeed(
              creators: widget.followRepository.creators,
              page: nextPage,
              pageSize: _pageSize,
              userLocation: _userLocation,
            )
          : await widget.newsRepository.fetchFeed(
              categorySlug: requestedCategory,
              page: nextPage,
              pageSize: _pageSize,
              userLocation: _userLocation,
            );
      if (!mounted || _activeCategory.slug != requestedCategory) return;
      final existingIds = _items.map((e) => e.id).toSet();
      final uniqueMore = more.where((e) => !existingIds.contains(e.id)).toList();
      setState(() {
        _currentPage = nextPage;
        _items = [..._items, ...uniqueMore];
        _hasMore = more.length >= _pageSize;
        _memoryFeed[requestedCategory] = _items;
        _memoryPage[requestedCategory] = _currentPage;
        _memoryHasMore[requestedCategory] = _hasMore;
      });
    } catch (_) {
      // Keep current items silently on pagination error
    } finally {
      _isLoadingMore = false;
    }
  }

  void _prefetchNeighbors(int centerIndex) {
    final targets = [centerIndex + 1, centerIndex - 1, centerIndex + 2];
    for (final idx in targets) {
      if (idx < 0 || idx >= kFeedCategories.length) continue;
      final cat = kFeedCategories[idx];
      if (cat.slug == 'following' || (_memoryFeed[cat.slug]?.isNotEmpty ?? false)) {
        continue;
      }
      widget.newsRepository
          .fetchFeed(
            categorySlug: cat.slug,
            page: 1,
            pageSize: _pageSize,
            userLocation: _userLocation,
          )
          .then((items) {
        if (!mounted || items.isEmpty) return;
        _memoryFeed.putIfAbsent(cat.slug, () => items);
        _memoryPage.putIfAbsent(cat.slug, () => 1);
        _memoryHasMore.putIfAbsent(cat.slug, () => items.length >= _pageSize);
      }).catchError((_) {});
    }
  }

  void _precacheUpcoming(int currentIndex) {
    for (var offset = 1; offset <= 2; offset++) {
      final target = currentIndex + offset;
      if (target < _items.length) {
        final url = _items[target].imageUrl;
        if (url != null && url.isNotEmpty) {
          precacheImage(CachedNetworkImageProvider(url), context);
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = _activeCategory.accent;
    final isDesktop = MediaQuery.of(context).size.width >= 760;

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
            _deckKey.currentState?.nextCard(),
        const SingleActivator(LogicalKeyboardKey.arrowUp): () =>
            _deckKey.currentState?.prevCard(),
        const SingleActivator(LogicalKeyboardKey.arrowRight): () {
          if (_selectedCategoryIndex < kFeedCategories.length - 1) {
            _loadCategory(_selectedCategoryIndex + 1);
          }
        },
        const SingleActivator(LogicalKeyboardKey.arrowLeft): () {
          if (_selectedCategoryIndex > 0) {
            _loadCategory(_selectedCategoryIndex - 1);
          }
        },
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          backgroundColor: AppPalette.onyxBlack,
          body: SafeArea(
            child: Column(
              children: [
                // --- TOP HEADER ---
                Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: isDesktop ? 980 : double.infinity,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(18, 10, 14, 10),
                      child: Row(
                        children: [
                          InkWell(
                            onTap: () {
                              _savedCardIndices['trending'] = 0;
                              if (_selectedCategoryIndex == 0) {
                                setState(() => _currentCardIndex = 0);
                                _deckKey.currentState?.jumpToStart();
                              } else {
                                _loadCategory(0);
                              }
                            },
                            borderRadius: BorderRadius.circular(24),
                            child: BrandLogo(
                              accent: accent,
                              size: 40,
                              showWordmark: isDesktop,
                            ),
                          ),
                          const Spacer(),
                          if (isDesktop) ...[
                            TextButton(
                              onPressed: _openAboutSheet,
                              child: const Text(
                                'About',
                                style: TextStyle(
                                  color: Colors.white70,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                          ] else
                            IconButton(
                              tooltip: 'About & Contact',
                              onPressed: _openAboutSheet,
                              icon: const Icon(
                                Icons.info_outline_rounded,
                                color: Colors.white70,
                                size: 19,
                              ),
                              visualDensity: VisualDensity.compact,
                            ),
                  InkWell(
                    onTap: _isLocating ? null : _toggleLocation,
                    borderRadius: BorderRadius.circular(10),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2.5,
                      ),
                      decoration: BoxDecoration(
                        color: _userLocation != null
                            ? AppPalette.tropicalMint.withValues(alpha: 0.12)
                            : AppPalette.onyxSurface,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: _userLocation != null
                              ? AppPalette.tropicalMint.withValues(alpha: 0.7)
                              : Colors.white.withValues(alpha: 0.12),
                          width: 0.8,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            _userLocation != null
                                ? Icons.location_on_rounded
                                : Icons.near_me_outlined,
                            size: 10,
                            color: _userLocation != null
                                ? AppPalette.tropicalMint
                                : Colors.white70,
                          ),
                          const SizedBox(width: 2.5),
                          Text(
                            _isLocating
                                ? 'Locating...'
                                : (_userLocation?.displayLabel ?? 'Local'),
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                              color: _userLocation != null
                                  ? AppPalette.tropicalMint
                                  : Colors.white70,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  InkWell(
                    onTap: _openLanguagePicker,
                    borderRadius: BorderRadius.circular(14),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: _langCode != 'en'
                            ? AppPalette.electricIndigo.withValues(alpha: 0.25)
                            : AppPalette.onyxSurface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: _langCode != 'en'
                              ? AppPalette.tropicalMint
                              : Colors.white.withValues(alpha: 0.14),
                          width: 1.0,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.translate_rounded,
                            size: 16,
                            color: _langCode != 'en'
                                ? AppPalette.tropicalMint
                                : Colors.white,
                          ),
                          if (_langCode != 'en') ...[
                            const SizedBox(width: 4),
                            Text(
                              _langCode.toUpperCase(),
                              style: const TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                color: AppPalette.tropicalMint,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 2),
                  ListenableBuilder(
                    listenable: widget.bookmarkRepository,
                    builder: (context, _) {
                      final count = widget.bookmarkRepository.count;
                      return Stack(
                        clipBehavior: Clip.none,
                        children: [
                          IconButton(
                            tooltip: 'Saved Stories',
                            onPressed: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => BookmarksScreen(
                                    bookmarks: widget.bookmarkRepository,
                                  ),
                                ),
                              );
                            },
                            icon: const Icon(
                              Icons.bookmarks_rounded,
                              color: Colors.white,
                              size: 21,
                            ),
                          ),
                          if (count > 0)
                            Positioned(
                              right: 6,
                              top: 6,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 5,
                                  vertical: 1.5,
                                ),
                                decoration: BoxDecoration(
                                  color: AppPalette.tropicalMint,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  '$count',
                                  style: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    color: AppPalette.onyxBlack,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                ],
              ),
                    ),
                  ),
                ),

            // --- HORIZONTAL SCROLLABLE CATEGORY TABS ---
            Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: isDesktop ? 980 : double.infinity,
                ),
                child: CategoryBar(
                  selectedIndex: _selectedCategoryIndex,
                  onSelected: _loadCategory,
                ),
              ),
            ),
            if (_activeCategory.slug == 'following')
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                child: Row(
                  children: [
                    ListenableBuilder(
                      listenable: widget.followRepository,
                      builder: (_, _) => Text(
                        '${widget.followRepository.count} followed',
                        style: const TextStyle(
                          color: Colors.white54,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const Spacer(),
                    InkWell(
                      onTap: _openManageCreatorsSheet,
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppPalette.onyxSurface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: AppPalette.tropicalMint.withValues(alpha: 0.6),
                          ),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.tune_rounded,
                              size: 12,
                              color: AppPalette.tropicalMint,
                            ),
                            SizedBox(width: 4),
                            Text(
                              'Manage Creators',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: AppPalette.tropicalMint,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 6),

            // --- VERTICAL SWIPEABLE NEWS CARDS (Horizontal swipe changes category) ---
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onHorizontalDragEnd: (details) {
                  final v = details.primaryVelocity ?? 0;
                  if (v < -250 &&
                      _selectedCategoryIndex < kFeedCategories.length - 1) {
                    _loadCategory(_selectedCategoryIndex + 1);
                  } else if (v > 250 && _selectedCategoryIndex > 0) {
                    _loadCategory(_selectedCategoryIndex - 1);
                  }
                },
                child: isDesktop
                    ? Center(
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 460),
                              child: _buildFeedBody(accent),
                            ),
                            const SizedBox(width: 14),
                            Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton.filledTonal(
                                  tooltip: 'Previous story (Up Arrow)',
                                  style: IconButton.styleFrom(
                                    backgroundColor: AppPalette.onyxSurface,
                                    foregroundColor: Colors.white,
                                  ),
                                  onPressed: () =>
                                      _deckKey.currentState?.prevCard(),
                                  icon: const Icon(Icons.keyboard_arrow_up_rounded),
                                ),
                                const SizedBox(height: 10),
                                IconButton.filledTonal(
                                  tooltip: 'Next story (Down Arrow)',
                                  style: IconButton.styleFrom(
                                    backgroundColor: AppPalette.onyxSurface,
                                    foregroundColor: AppPalette.tropicalMint,
                                  ),
                                  onPressed: () =>
                                      _deckKey.currentState?.nextCard(),
                                  icon: const Icon(
                                    Icons.keyboard_arrow_down_rounded,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      )
                    : _buildFeedBody(accent),
              ),
            ),
          ],
        ),
      ),
        ),
      ),
    );
  }

  Widget _buildFollowingPicker() {
    const suggested = [
      'Samay Raina',
      'Sourav Joshi',
      'Bhuvan Bam',
      'Purav Jha',
      'MrBeast',
      'IShowSpeed',
      'Mark Rober',
      'Linus Tech Tips',
      'Sam Sulek',
      'Trevor Noah',
      'CarryMinati',
      'LouisAyy',
    ];
    return ListenableBuilder(
      listenable: widget.followRepository,
      builder: (context, _) {
        final followed = widget.followRepository.creators;
        return Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.favorite_rounded,
                size: 46,
                color: AppPalette.tropicalMint,
              ),
              const SizedBox(height: 12),
              Text(
                followed.isEmpty
                    ? 'Follow Your Favorite Creators'
                    : 'No stories yet for your followed creators',
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Tap creators below to build your personal feed.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white54, fontSize: 13),
              ),
              const SizedBox(height: 18),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: suggested.map((name) {
                  final active = widget.followRepository.isFollowing(name);
                  return FilterChip(
                    selected: active,
                    backgroundColor: AppPalette.onyxSurface,
                    selectedColor: AppPalette.electricIndigo,
                    checkmarkColor: AppPalette.tropicalMint,
                    side: BorderSide(
                      color: active
                          ? AppPalette.tropicalMint
                          : Colors.white.withValues(alpha: 0.14),
                    ),
                    label: Text(
                      name,
                      style: TextStyle(
                        color: active ? Colors.white : Colors.white70,
                        fontWeight: FontWeight.w600,
                        fontSize: 12.5,
                      ),
                    ),
                    onSelected: (_) async {
                      await widget.followRepository.toggle(name);
                      _loadCategory(
                        _selectedCategoryIndex,
                        forceRefresh: true,
                      );
                    },
                  );
                }).toList(),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildFeedBody(Color accent) {
    if (_isLoading && _items.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: accent, strokeWidth: 3),
            const SizedBox(height: 14),
            Text(
              'Loading ${_activeCategory.label}...',
              style: const TextStyle(color: Colors.white60, fontSize: 13.5),
            ),
          ],
        ),
      );
    }

    if (_errorMessage != null && _items.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.wifi_off_rounded, size: 48, color: accent),
            const SizedBox(height: 12),
            Text(
              _errorMessage!,
              style: const TextStyle(color: Colors.white70),
            ),
            const SizedBox(height: 14),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: accent),
              onPressed: () =>
                  _loadCategory(_selectedCategoryIndex, forceRefresh: true),
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    if (_items.isEmpty) {
      if (_activeCategory.slug == 'following') {
        return _buildFollowingPicker();
      }
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(_activeCategory.icon, size: 48, color: accent),
            const SizedBox(height: 12),
            Text(
              'No stories in ${_activeCategory.label} yet',
              style: GoogleFonts.poppins(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Check back soon — the AI agent updates feeds regularly.',
              style: TextStyle(color: Colors.white54, fontSize: 13),
            ),
          ],
        ),
      );
    }

    return ReelsDeckView(
      key: _deckKey,
      itemCount: _items.length,
      onPullToRefresh: () =>
          _loadCategory(_selectedCategoryIndex, forceRefresh: true),
      onPageChanged: (index) {
        _ttsService.stop();
        _currentCardIndex = index;
        _savedCardIndices[_activeCategory.slug] = index;
        _precacheUpcoming(index);
        _translateVisible(index);
        if (index >= _items.length - 10) {
          _loadMore();
        }
      },
      itemBuilder: (context, index) {
        final rawCard = _items[index];
        final translated = _translationService.getCached(rawCard.id, _langCode);
        final card = translated == null
            ? rawCard
            : NewsCardModel(
                id: rawCard.id,
                title: translated.title,
                summary: translated.summary,
                category: rawCard.category,
                creators: rawCard.creators,
                platform: rawCard.platform,
                imageUrl: rawCard.imageUrl,
                sourceName: rawCard.sourceName,
                sourceUrl: rawCard.sourceUrl,
                viralScore: rawCard.viralScore,
                countryCode: rawCard.countryCode,
                region: rawCard.region,
                publishedAt: rawCard.publishedAt,
              );
        return ListenableBuilder(
          listenable: Listenable.merge([
            widget.bookmarkRepository,
            widget.followRepository,
            _ttsService,
          ]),
          builder: (context, _) {
            final primary = card.creators.isNotEmpty ? card.creators.first : null;
            return NewsStoryCard(
              card: card,
              showCategoryBadge: _activeCategory.slug == 'trending' ||
                  _activeCategory.slug == 'recent',
              primaryCreator: primary,
              isFollowingCreator:
                  primary != null && widget.followRepository.isFollowing(primary),
              onToggleFollowCreator: primary == null
                  ? null
                  : () => widget.followRepository.toggle(primary),
              isBookmarked: widget.bookmarkRepository.isBookmarked(
                card.sourceUrl,
              ),
              onToggleBookmark: () =>
                  widget.bookmarkRepository.toggle(card),
              isSpeaking: _ttsService.isSpeakingCard(card.id),
              onSpeakTap: () => _ttsService.toggleSpeak(
                cardId: card.id,
                title: card.title,
                summary: card.summary,
                langCode: _langCode,
              ),
              voiceLabel: _ttsService.voiceStyle.label,
              onVoiceTap: () => _openVoicePicker(card),
              onRefreshTap: () =>
                  _loadCategory(_selectedCategoryIndex, forceRefresh: true),
              onSearchTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => SearchScreen(
                      newsRepository: widget.newsRepository,
                      bookmarkRepository: widget.bookmarkRepository,
                      followRepository: widget.followRepository,
                    ),
                  ),
                );
              },
              cardIndex: index,
              totalCards: _items.length,
            );
          },
        );
      },
    );
  }
}
