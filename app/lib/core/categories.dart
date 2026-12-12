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
    slug: 'recent',
    label: 'Recent',
    accent: AppPalette.electricIndigo,
    icon: Icons.schedule_rounded,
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
  FeedCategory(
    slug: 'education_learning',
    label: 'Education & Learning',
    accent: AppPalette.electricIndigo,
    icon: Icons.school_rounded,
  ),
  FeedCategory(
    slug: 'news_politics',
    label: 'News & Politics',
    accent: AppPalette.electricIndigo,
    icon: Icons.newspaper_rounded,
  ),
  FeedCategory(
    slug: 'kids_family',
    label: 'Kids & Family',
    accent: AppPalette.electricIndigo,
    icon: Icons.family_restroom_rounded,
  ),
  FeedCategory(
    slug: 'beauty_makeup',
    label: 'Beauty & Makeup',
    accent: AppPalette.electricIndigo,
    icon: Icons.face_retouching_natural_rounded,
  ),
  FeedCategory(
    slug: 'auto_bikes',
    label: 'Auto & Bikes',
    accent: AppPalette.electricIndigo,
    icon: Icons.directions_car_rounded,
  ),
  FeedCategory(
    slug: 'spirituality_devotional',
    label: 'Spirituality & Devotional',
    accent: AppPalette.electricIndigo,
    icon: Icons.self_improvement_rounded,
  ),
  FeedCategory(
    slug: 'motivation_self_improvement',
    label: 'Motivation & Self-Improvement',
    accent: AppPalette.electricIndigo,
    icon: Icons.bolt_rounded,
  ),
  FeedCategory(
    slug: 'movies_tv_anime',
    label: 'Movies, TV & Anime',
    accent: AppPalette.electricIndigo,
    icon: Icons.movie_rounded,
  ),
  FeedCategory(
    slug: 'pets_animals',
    label: 'Pets & Animals',
    accent: AppPalette.electricIndigo,
    icon: Icons.pets_rounded,
  ),
  FeedCategory(
    slug: 'diy_crafts_home',
    label: 'DIY, Crafts & Home',
    accent: AppPalette.electricIndigo,
    icon: Icons.handyman_rounded,
  ),
  FeedCategory(
    slug: 'reactions_commentary',
    label: 'Reactions & Commentary',
    accent: AppPalette.electricIndigo,
    icon: Icons.forum_rounded,
  ),
  FeedCategory(
    slug: 'new_budding_creators',
    label: 'New & Budding Creators',
    accent: AppPalette.electricIndigo,
    icon: Icons.rocket_launch_rounded,
  ),
];

FeedCategory categoryBySlug(String slug) {
  return kFeedCategories.firstWhere(
    (c) => c.slug == slug,
    orElse: () => kFeedCategories.first,
  );
}
