import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:share_plus/share_plus.dart';

import '../core/categories.dart';
import '../models/news_card.dart';
import '../screens/in_app_browser_screen.dart';

class NewsStoryCard extends StatelessWidget {
  final NewsCardModel card;
  final bool isBookmarked;
  final bool showCategoryBadge;
  final String? primaryCreator;
  final bool isFollowingCreator;
  final VoidCallback onToggleBookmark;
  final VoidCallback? onToggleFollowCreator;
  final VoidCallback? onRefreshTap;
  final VoidCallback? onSearchTap;
  final bool isSpeaking;
  final VoidCallback? onSpeakTap;
  final String? voiceLabel;
  final VoidCallback? onVoiceTap;
  final int cardIndex;
  final int totalCards;

  const NewsStoryCard({
    super.key,
    required this.card,
    required this.isBookmarked,
    this.showCategoryBadge = true,
    this.primaryCreator,
    this.isFollowingCreator = false,
    required this.onToggleBookmark,
    this.onToggleFollowCreator,
    this.onRefreshTap,
    this.onSearchTap,
    this.isSpeaking = false,
    this.onSpeakTap,
    this.voiceLabel,
    this.onVoiceTap,
    required this.cardIndex,
    required this.totalCards,
  });

  String _relativeTime(DateTime dt) {
    final diff = DateTime.now().toUtc().difference(dt.toUtc());
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return '${dt.day}/${dt.month}/${dt.year}';
  }

  Future<void> _openSource(BuildContext context) async {
    await openSourceUrl(
      context,
      url: card.sourceUrl,
      title: card.title,
    );
  }

  void _shareCard() {
    HapticFeedback.lightImpact();
    SharePlus.instance.share(
      ShareParams(
        text: '${card.title}\n\n${card.summary}\n\nRead more: ${card.sourceUrl}',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cat = categoryBySlug(card.category);

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 14),
      child: Container(
        decoration: BoxDecoration(
          color: AppPalette.onyxSurface,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(
            color: AppPalette.electricIndigo.withValues(alpha: 0.35),
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: AppPalette.electricIndigo.withValues(alpha: 0.16),
              blurRadius: 28,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(27),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // --- TOP HERO IMAGE (42% height, tap to open source) ---
              Expanded(
                flex: 42,
                child: GestureDetector(
                  onTap: () => _openSource(context),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                    if (card.imageUrl != null && card.imageUrl!.isNotEmpty)
                      CachedNetworkImage(
                        imageUrl: card.imageUrl!,
                        fit: BoxFit.cover,
                        filterQuality: FilterQuality.high,
                        fadeInDuration: const Duration(milliseconds: 220),
                        placeholder: (_, _) => _FallbackHero(accent: cat.accent, icon: cat.icon),
                        errorWidget: (_, _, _) =>
                            _FallbackHero(accent: cat.accent, icon: cat.icon),
                      )
                    else
                      _FallbackHero(accent: cat.accent, icon: cat.icon),

                    // Gradient scrim for crisp badge readability
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.black.withValues(alpha: 0.28),
                            Colors.transparent,
                            const Color(0xFF141422).withValues(alpha: 0.92),
                          ],
                          stops: const [0.0, 0.45, 1.0],
                        ),
                      ),
                    ),

                    // Top-left Category & Viral Badges
                    Positioned(
                      top: 12,
                      left: 12,
                      right: 12,
                      child: Row(
                        children: [
                          if (showCategoryBadge)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3.5,
                              ),
                              decoration: BoxDecoration(
                                color: AppPalette.electricIndigo,
                                borderRadius: BorderRadius.circular(14),
                                boxShadow: [
                                  BoxShadow(
                                    color: AppPalette.electricIndigo
                                        .withValues(alpha: 0.4),
                                    blurRadius: 8,
                                  ),
                                ],
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(cat.icon, size: 10.5, color: Colors.white),
                                  const SizedBox(width: 4),
                                  Text(
                                    cat.label.toUpperCase(),
                                    style: const TextStyle(
                                      fontSize: 8.8,
                                      fontWeight: FontWeight.w800,
                                      color: Colors.white,
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          const Spacer(),
                          if (card.viralScore >= 75)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7.5,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.7),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: AppPalette.tropicalMint,
                                  width: 0.9,
                                ),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.bolt_rounded,
                                    size: 10.5,
                                    color: AppPalette.tropicalMint,
                                  ),
                                  SizedBox(width: 2.5),
                                  Text(
                                    'VIRAL',
                                    style: TextStyle(
                                      fontSize: 8.5,
                                      fontWeight: FontWeight.w800,
                                      color: AppPalette.tropicalMint,
                                      letterSpacing: 0.6,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),

                    // Bottom-left Timestamp + Counter, Bottom-right Bookmark
                    Positioned(
                      bottom: 10,
                      left: 16,
                      right: 12,
                      child: Row(
                        children: [
                          Text(
                            _relativeTime(card.publishedAt),
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w500,
                              color: Colors.white.withValues(alpha: 0.78),
                            ),
                          ),
                          if (primaryCreator != null &&
                              onToggleFollowCreator != null) ...[
                            const SizedBox(width: 8),
                            GestureDetector(
                              onTap: () {
                                HapticFeedback.selectionClick();
                                onToggleFollowCreator!();
                              },
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: isFollowingCreator
                                      ? AppPalette.tropicalMint
                                      : Colors.black.withValues(alpha: 0.6),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: isFollowingCreator
                                        ? AppPalette.tropicalMint
                                        : Colors.white.withValues(alpha: 0.35),
                                    width: 0.8,
                                  ),
                                ),
                                child: Text(
                                  isFollowingCreator
                                      ? '✓ Following'
                                      : '+ Follow $primaryCreator',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w700,
                                    color: isFollowingCreator
                                        ? AppPalette.onyxBlack
                                        : Colors.white,
                                  ),
                                ),
                              ),
                            ),
                          ],
                          const Spacer(),
                          _CircleIconButton(
                            icon: isBookmarked
                                ? Icons.bookmark_rounded
                                : Icons.bookmark_border_rounded,
                            color: isBookmarked
                                ? AppPalette.tropicalMint
                                : Colors.white,
                            backgroundColor: Colors.black.withValues(alpha: 0.55),
                            onTap: () {
                              HapticFeedback.lightImpact();
                              onToggleBookmark();
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                ),
              ),

              // --- MIDDLE CONTENT (Headline + Summary) ---
              Expanded(
                flex: 50,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    // Scale down gently on small/short screens so text never clips
                    final h = MediaQuery.sizeOf(context).height;
                    final screenScale = (h / 780.0).clamp(0.84, 1.05);
                    final clampedScaler = MediaQuery.textScalerOf(context).clamp(
                      minScaleFactor: 0.9,
                      maxScaleFactor: 1.12,
                    );
                    return MediaQuery(
                      data: MediaQuery.of(context).copyWith(
                        textScaler: clampedScaler,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(18, 12, 18, 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              card.title,
                              style: GoogleFonts.poppins(
                                fontSize: 20 * screenScale,
                                fontWeight: FontWeight.w700,
                                height: 1.18,
                                color: Colors.white,
                                letterSpacing: -0.3,
                              ),
                            ),
                            SizedBox(height: 8 * screenScale),
                            Expanded(
                              child: Text(
                                card.summary,
                                style: GoogleFonts.nunitoSans(
                                  fontSize: 15.5 * screenScale,
                                  fontWeight: FontWeight.w400,
                                  height: 1.44,
                                  color: const Color(0xFFE0E0EE),
                                ),
                              ),
                            ),
                            if (onSpeakTap != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 6, right: 26),
                                child: Align(
                                  alignment: Alignment.centerRight,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isSpeaking
                                          ? AppPalette.tropicalMint
                                              .withValues(alpha: 0.14)
                                          : AppPalette.onyxDock,
                                      borderRadius: BorderRadius.circular(20),
                                      border: Border.all(
                                        color: isSpeaking
                                            ? AppPalette.tropicalMint
                                                .withValues(alpha: 0.7)
                                            : Colors.white
                                                .withValues(alpha: 0.12),
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        InkWell(
                                          onTap: () {
                                            HapticFeedback.selectionClick();
                                            onSpeakTap!();
                                          },
                                          borderRadius:
                                              BorderRadius.circular(14),
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 6,
                                              vertical: 2,
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(
                                                  isSpeaking
                                                      ? Icons.stop_rounded
                                                      : Icons.volume_up_rounded,
                                                  size: 16,
                                                  color: isSpeaking
                                                      ? AppPalette.tropicalMint
                                                      : Colors.white,
                                                ),
                                                const SizedBox(width: 4),
                                                Text(
                                                  isSpeaking
                                                      ? 'Stop'
                                                      : 'Listen',
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w700,
                                                    color: isSpeaking
                                                        ? AppPalette
                                                            .tropicalMint
                                                        : Colors.white,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                        if (onVoiceTap != null &&
                                            voiceLabel != null) ...[
                                          Container(
                                            width: 1,
                                            height: 14,
                                            margin: const EdgeInsets.symmetric(
                                              horizontal: 4,
                                            ),
                                            color: Colors.white
                                                .withValues(alpha: 0.15),
                                          ),
                                          InkWell(
                                            onTap: () {
                                              HapticFeedback.selectionClick();
                                              onVoiceTap!();
                                            },
                                            borderRadius:
                                                BorderRadius.circular(12),
                                            child: Padding(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 6,
                                                vertical: 2,
                                              ),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Text(
                                                    voiceLabel!,
                                                    style: TextStyle(
                                                      fontSize: 10.5,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      color: isSpeaking
                                                          ? AppPalette
                                                              .tropicalMint
                                                          : Colors.white70,
                                                    ),
                                                  ),
                                                  const SizedBox(width: 1),
                                                  Icon(
                                                    Icons
                                                        .keyboard_arrow_down_rounded,
                                                    size: 13,
                                                    color: isSpeaking
                                                        ? AppPalette
                                                            .tropicalMint
                                                        : Colors.white54,
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),

              // --- BOTTOM ACTION DOCK (Share left, Refresh center, Search right) ---
              Container(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                decoration: BoxDecoration(
                  color: AppPalette.onyxDock,
                  border: Border(
                    top: BorderSide(
                      color: Colors.white.withValues(alpha: 0.06),
                    ),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _CircleIconButton(
                      icon: Icons.ios_share_rounded,
                      color: Colors.white,
                      onTap: _shareCard,
                    ),
                    if (onRefreshTap != null)
                      _CircleIconButton(
                        icon: Icons.refresh_rounded,
                        color: Colors.white70,
                        onTap: () {
                          HapticFeedback.lightImpact();
                          onRefreshTap!();
                        },
                      )
                    else
                      const SizedBox(width: 42),
                    if (onSearchTap != null)
                      _CircleIconButton(
                        icon: Icons.search_rounded,
                        color: AppPalette.tropicalMint,
                        onTap: () {
                          HapticFeedback.selectionClick();
                          onSearchTap!();
                        },
                      )
                    else
                      const SizedBox(width: 42),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FallbackHero extends StatelessWidget {
  final Color accent;
  final IconData icon;

  const _FallbackHero({required this.accent, required this.icon});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppPalette.electricIndigo.withValues(alpha: 0.45),
            AppPalette.tropicalMint.withValues(alpha: 0.16),
            AppPalette.onyxSurface,
          ],
        ),
      ),
      child: Center(
        child: Icon(
          icon,
          size: 54,
          color: Colors.white.withValues(alpha: 0.45),
        ),
      ),
    );
  }
}

class _CircleIconButton extends StatelessWidget {
  final IconData icon;
  final Color color;
  final Color backgroundColor;
  final VoidCallback onTap;

  const _CircleIconButton({
    required this.icon,
    required this.color,
    this.backgroundColor = const Color(0xFF1C1C2E),
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: backgroundColor,
      shape: const CircleBorder(),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Padding(
          padding: const EdgeInsets.all(11),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            transitionBuilder: (child, anim) =>
                ScaleTransition(scale: anim, child: child),
            child: Icon(
              icon,
              key: ValueKey(color.toARGB32() ^ icon.codePoint),
              size: 20,
              color: color,
            ),
          ),
        ),
      ),
    );
  }
}
