import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/categories.dart';
import '../repositories/bookmark_repository.dart';

class BookmarksScreen extends StatelessWidget {
  final BookmarkRepository bookmarks;

  const BookmarksScreen({super.key, required this.bookmarks});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppPalette.onyxBlack,
      appBar: AppBar(
        backgroundColor: AppPalette.onyxBlack,
        elevation: 0,
        title: Text(
          'Saved Stories',
          style: GoogleFonts.spaceGrotesk(
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
      ),
      body: ListenableBuilder(
        listenable: bookmarks,
        builder: (context, _) {
          final items = bookmarks.items;
          if (items.isEmpty) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.bookmark_border_rounded,
                    size: 56,
                    color: Colors.white.withValues(alpha: 0.25),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'No saved stories yet',
                    style: GoogleFonts.spaceGrotesk(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: Colors.white70,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Tap the bookmark icon on any card to read it later.',
                    style: TextStyle(color: Colors.white38, fontSize: 13),
                  ),
                ],
              ),
            );
          }

          return ListView.separated(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.all(16),
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final card = items[index];
              final cat = categoryBySlug(card.category);
              return InkWell(
                onTap: () {
                  final uri = Uri.tryParse(card.sourceUrl);
                  if (uri != null) {
                    launchUrl(uri, mode: LaunchMode.externalApplication);
                  }
                },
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
                          child: card.imageUrl != null &&
                                  card.imageUrl!.isNotEmpty
                              ? CachedNetworkImage(
                                  imageUrl: card.imageUrl!,
                                  fit: BoxFit.cover,
                                  errorWidget: (_, _, _) => Container(
                                    color: cat.accent.withValues(alpha: 0.25),
                                    child: Icon(cat.icon, color: cat.accent),
                                  ),
                                )
                              : Container(
                                  color: cat.accent.withValues(alpha: 0.25),
                                  child: Icon(cat.icon, color: cat.accent),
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
                      IconButton(
                        icon: const Icon(
                          Icons.bookmark_remove_rounded,
                          color: AppPalette.tropicalMint,
                        ),
                        onPressed: () => bookmarks.toggle(card),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
