import 'dart:async';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../core/categories.dart';
import '../models/news_card.dart';
import '../repositories/bookmark_repository.dart';
import '../repositories/follow_repository.dart';
import '../repositories/news_repository.dart';
import '../widgets/news_story_card.dart';
import '../widgets/reels_deck_view.dart';

class SearchScreen extends StatefulWidget {
  final NewsRepository newsRepository;
  final BookmarkRepository bookmarkRepository;
  final FollowRepository followRepository;

  const SearchScreen({
    super.key,
    required this.newsRepository,
    required this.bookmarkRepository,
    required this.followRepository,
  });

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final TextEditingController _controller = TextEditingController();
  Timer? _debounce;
  List<NewsCardModel> _results = [];
  bool _isSearching = false;
  bool _hasSearched = false;

  static const List<String> _quickQueries = [
    'Samay Raina',
    'IShowSpeed',
    'Sourav Joshi',
    'Bhuvan Bam',
    'MrBeast',
    'YouTube',
  ];

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 320), () {
      _runSearch(value);
    });
  }

  Future<void> _runSearch(String query) async {
    final q = query.trim();
    if (q.isEmpty) {
      setState(() {
        _results = [];
        _isSearching = false;
        _hasSearched = false;
      });
      return;
    }

    setState(() => _isSearching = true);
    try {
      final items = await widget.newsRepository.searchStories(q);
      if (!mounted) return;
      setState(() {
        _results = items;
        _isSearching = false;
        _hasSearched = true;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isSearching = false;
        _hasSearched = true;
      });
    }
  }

  void _openCardReader(int initialIndex) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _SearchReaderScreen(
          items: _results,
          initialIndex: initialIndex,
          bookmarkRepository: widget.bookmarkRepository,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppPalette.onyxBlack,
      appBar: AppBar(
        backgroundColor: AppPalette.onyxBlack,
        elevation: 0,
        titleSpacing: 0,
        title: Padding(
          padding: const EdgeInsets.only(right: 14),
          child: TextField(
            controller: _controller,
            autofocus: true,
            onChanged: _onChanged,
            onSubmitted: _runSearch,
            style: const TextStyle(color: Colors.white, fontSize: 15),
            cursorColor: AppPalette.tropicalMint,
            decoration: InputDecoration(
              hintText: 'Search creators, topics, or news...',
              hintStyle: const TextStyle(color: Colors.white38, fontSize: 14.5),
              filled: true,
              fillColor: AppPalette.onyxSurface,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 11,
              ),
              prefixIcon: const Icon(
                Icons.search_rounded,
                color: AppPalette.tropicalMint,
                size: 20,
              ),
              suffixIcon: _controller.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(
                        Icons.close_rounded,
                        color: Colors.white54,
                        size: 18,
                      ),
                      onPressed: () {
                        _controller.clear();
                        _runSearch('');
                      },
                    )
                  : null,
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(24),
                borderSide: BorderSide(
                  color: AppPalette.electricIndigo.withValues(alpha: 0.4),
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(24),
                borderSide: const BorderSide(
                  color: AppPalette.tropicalMint,
                  width: 1.4,
                ),
              ),
            ),
          ),
        ),
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_isSearching) {
      return const Center(
        child: CircularProgressIndicator(
          color: AppPalette.tropicalMint,
          strokeWidth: 3,
        ),
      );
    }

    if (!_hasSearched) {
      return Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'POPULAR SEARCHES',
              style: GoogleFonts.spaceGrotesk(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: Colors.white54,
                letterSpacing: 1.0,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _quickQueries.map((q) {
                return ActionChip(
                  backgroundColor: AppPalette.onyxSurface,
                  side: BorderSide(
                    color: AppPalette.electricIndigo.withValues(alpha: 0.5),
                  ),
                  label: Text(
                    q,
                    style: const TextStyle(
                      color: AppPalette.tropicalMint,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                  onPressed: () {
                    _controller.text = q;
                    _runSearch(q);
                  },
                );
              }).toList(),
            ),
          ],
        ),
      );
    }

    if (_results.isEmpty) {
      return Center(
        child: Text(
          'No matching creator stories found.',
          style: GoogleFonts.spaceGrotesk(
            fontSize: 16,
            color: Colors.white60,
          ),
        ),
      );
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: ListenableBuilder(
            listenable: widget.followRepository,
            builder: (context, _) {
              final q = _controller.text.trim();
              final isFollowed = widget.followRepository.isFollowing(q);
              return Row(
                children: [
                  Text(
                    '${_results.length} results',
                    style: const TextStyle(color: Colors.white54, fontSize: 12),
                  ),
                  const Spacer(),
                  if (q.length >= 2)
                    ActionChip(
                      backgroundColor: isFollowed
                          ? AppPalette.electricIndigo
                          : AppPalette.onyxSurface,
                      side: BorderSide(
                        color: isFollowed
                            ? AppPalette.tropicalMint
                            : AppPalette.electricIndigo.withValues(alpha: 0.5),
                      ),
                      avatar: Icon(
                        isFollowed ? Icons.check_rounded : Icons.add_rounded,
                        size: 16,
                        color: AppPalette.tropicalMint,
                      ),
                      label: Text(
                        isFollowed ? 'Following "$q"' : 'Follow "$q"',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      onPressed: () => widget.followRepository.toggle(q),
                    ),
                ],
              );
            },
          ),
        ),
        Expanded(
          child: ListView.separated(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.all(16),
            itemCount: _results.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final card = _results[index];
              final cat = categoryBySlug(card.category);
              return InkWell(
                onTap: () => _openCardReader(index),
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppPalette.onyxSurface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: AppPalette.electricIndigo.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: SizedBox(
                          width: 82,
                          height: 82,
                          child: card.imageUrl != null && card.imageUrl!.isNotEmpty
                              ? CachedNetworkImage(
                                  imageUrl: card.imageUrl!,
                                  fit: BoxFit.cover,
                                  errorWidget: (_, _, _) => Container(
                                    color: AppPalette.electricIndigo.withValues(alpha: 0.25),
                                    child: Icon(cat.icon, color: AppPalette.tropicalMint),
                                  ),
                                )
                              : Container(
                                  color: AppPalette.electricIndigo.withValues(alpha: 0.25),
                                  child: Icon(cat.icon, color: AppPalette.tropicalMint),
                                ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              cat.label.toUpperCase(),
                              style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: AppPalette.tropicalMint,
                                letterSpacing: 0.6,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              card.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.spaceGrotesk(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              card.sourceName,
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: Colors.white54,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _SearchReaderScreen extends StatelessWidget {
  final List<NewsCardModel> items;
  final int initialIndex;
  final BookmarkRepository bookmarkRepository;

  const _SearchReaderScreen({
    required this.items,
    required this.initialIndex,
    required this.bookmarkRepository,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppPalette.onyxBlack,
      appBar: AppBar(
        backgroundColor: AppPalette.onyxBlack,
        elevation: 0,
        title: Text(
          'Search Results',
          style: GoogleFonts.spaceGrotesk(
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
      ),
      body: ReelsDeckView(
        initialIndex: initialIndex,
        itemCount: items.length,
        itemBuilder: (context, index) {
          final card = items[index];
          return ListenableBuilder(
            listenable: bookmarkRepository,
            builder: (context, _) {
              return NewsStoryCard(
                card: card,
                isBookmarked: bookmarkRepository.isBookmarked(card.sourceUrl),
                onToggleBookmark: () => bookmarkRepository.toggle(card),
                cardIndex: index,
                totalCards: items.length,
              );
            },
          );
        },
      ),
    );
  }
}
