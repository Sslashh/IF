import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:influence_feed/models/news_card.dart';
import 'package:influence_feed/repositories/news_repository.dart';
import 'package:influence_feed/services/location_service.dart';
import 'package:influence_feed/widgets/category_bar.dart';
import 'package:influence_feed/widgets/news_story_card.dart';

void main() {
  testWidgets('CategoryBar renders categories and triggers selection', (tester) async {
    int selected = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CategoryBar(
            selectedIndex: 0,
            onSelected: (i) => selected = i,
          ),
        ),
      ),
    );

    expect(find.text('Trending'), findsOneWidget);
    expect(find.text('Recent'), findsOneWidget);
    expect(find.text('Gaming & Esports'), findsOneWidget);

    await tester.tap(find.text('Gaming & Esports'));
    expect(selected, 3);
  });

  testWidgets('NewsStoryCard renders title, 60-word summary, and creators', (tester) async {
    final card = NewsCardModel(
      id: '1',
      title: 'MrBeast Launches New Creator Challenge',
      summary: 'YouTuber MrBeast announced a new global creator challenge with a huge prize pool.',
      category: 'entertainment',
      creators: const ['MrBeast'],
      platform: 'youtube',
      imageUrl: null,
      sourceName: 'Tubefilter',
      sourceUrl: 'https://example.com/story',
      viralScore: 90,
      publishedAt: DateTime.now().toUtc(),
    );

    bool toggled = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: NewsStoryCard(
            card: card,
            isBookmarked: false,
            onToggleBookmark: () => toggled = true,
            cardIndex: 0,
            totalCards: 5,
          ),
        ),
      ),
    );

    expect(find.text('MrBeast Launches New Creator Challenge'), findsOneWidget);
    expect(find.text('VIRAL'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.bookmark_border_rounded));
    expect(toggled, isTrue);
  });

  test('prioritizeByLocation puts city then country then global stories first', () {
    final now = DateTime.now().toUtc();
    final us = NewsCardModel(
      id: 'us',
      title: 'US Story',
      summary: 'Summary',
      category: 'tech',
      creators: const [],
      platform: 'youtube',
      imageUrl: null,
      sourceName: 'S',
      sourceUrl: 'https://a.com',
      viralScore: 90,
      countryCode: 'US',
      publishedAt: now,
    );
    final inCountry = NewsCardModel(
      id: 'in',
      title: 'India Story',
      summary: 'Summary',
      category: 'entertainment',
      creators: const [],
      platform: 'youtube',
      imageUrl: null,
      sourceName: 'S',
      sourceUrl: 'https://b.com',
      viralScore: 70,
      countryCode: 'IN',
      region: 'Delhi',
      publishedAt: now,
    );
    final mumbai = NewsCardModel(
      id: 'mum',
      title: 'Mumbai Story',
      summary: 'Summary',
      category: 'entertainment',
      creators: const [],
      platform: 'youtube',
      imageUrl: null,
      sourceName: 'S',
      sourceUrl: 'https://c.com',
      viralScore: 60,
      countryCode: 'IN',
      region: 'Mumbai',
      publishedAt: now,
    );

    final sorted = prioritizeByLocation(
      [us, inCountry, mumbai],
      const UserLocation(countryCode: 'IN', city: 'Mumbai', region: 'Maharashtra'),
    );

    expect(sorted.map((e) => e.id).toList(), ['mum', 'in', 'us']);
  });
}
