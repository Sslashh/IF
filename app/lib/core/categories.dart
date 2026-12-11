import 'package:flutter/material.dart';

class AppPalette {
  static const Color onyxBlack = Color(0xFF0F0F12);
  static const Color onyxSurface = Color(0xFF17171E);
  static const Color onyxDock = Color(0xFF121218);
  static const Color electricIndigo = Color(0xFF5E43FF);
  static const Color tropicalMint = Color(0xFF00E5A3);
}

class FeedCategory {
  final String slug;
  final String label;
  final Color accent;
  final IconData icon;

  const FeedCategory({
    required this.slug,
    required this.label,
    required this.accent,
    required this.icon,
  });
}

const List<FeedCategory> kFeedCategories = [
  FeedCategory(
    slug: 'trending',
    label: 'Trending',
    accent: AppPalette.electricIndigo,
    icon: Icons.local_fire_department_rounded,
  ),
  FeedCategory(
    slug: 'following',
    label: 'Following',
    accent: AppPalette.electricIndigo,
    icon: Icons.favorite_rounded,
  ),
  FeedCategory(
    slug: 'gaming_esports',
    label: 'Gaming & Esports',
    accent: AppPalette.electricIndigo,
    icon: Icons.sports_esports_rounded,
  ),
  FeedCategory(
    slug: 'entertainment',
    label: 'Entertainment',
    accent: AppPalette.electricIndigo,
    icon: Icons.auto_awesome_rounded,
  ),
  FeedCategory(
    slug: 'comedy',
    label: 'Comedy',
    accent: AppPalette.electricIndigo,
    icon: Icons.sentiment_very_satisfied_rounded,
  ),
  FeedCategory(
    slug: 'podcasts',
    label: 'Podcasts',
    accent: AppPalette.electricIndigo,
    icon: Icons.mic_rounded,
  ),
  FeedCategory(
    slug: 'lifestyle_vlogs_travel',
    label: 'Lifestyle, Vlogs & Travel',
    accent: AppPalette.electricIndigo,
    icon: Icons.flight_takeoff_rounded,
  ),
  FeedCategory(
    slug: 'tech',
    label: 'Tech',
    accent: AppPalette.electricIndigo,
    icon: Icons.memory_rounded,
  ),
  FeedCategory(
    slug: 'fashion',
    label: 'Fashion',
    accent: AppPalette.electricIndigo,
    icon: Icons.checkroom_rounded,
  ),
  FeedCategory(
    slug: 'fitness_sports',
    label: 'Fitness & Sports',
    accent: AppPalette.electricIndigo,
    icon: Icons.fitness_center_rounded,
  ),
  FeedCategory(
    slug: 'food_cooking',
    label: 'Food & Cooking',
    accent: AppPalette.electricIndigo,
    icon: Icons.restaurant_rounded,
  ),
  FeedCategory(
    slug: 'finance_business',
    label: 'Finance & Business',
    accent: AppPalette.electricIndigo,
    icon: Icons.trending_up_rounded,
  ),
  FeedCategory(
    slug: 'music',
    label: 'Music',
    accent: AppPalette.electricIndigo,
    icon: Icons.music_note_rounded,
  ),
  FeedCategory(
    slug: 'science',
    label: 'Science',
    accent: AppPalette.electricIndigo,
    icon: Icons.science_rounded,
  ),
];

FeedCategory categoryBySlug(String slug) {
  return kFeedCategories.firstWhere(
    (c) => c.slug == slug,
    orElse: () => kFeedCategories.first,
  );
}
