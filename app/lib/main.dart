import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/categories.dart';
import 'core/config.dart';
import 'repositories/bookmark_repository.dart';
import 'repositories/follow_repository.dart';
import 'repositories/news_repository.dart';
import 'screens/splash_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
  ]);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: AppPalette.onyxBlack,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

  await Supabase.initialize(
    url: AppConfig.supabaseUrl,
    anonKey: AppConfig.supabaseAnonKey,
  );

  final bookmarkRepo = BookmarkRepository();
  await bookmarkRepo.load();
  final followRepo = FollowRepository();
  await followRepo.load();
  final newsRepo = HybridNewsRepository(Supabase.instance.client);

  runApp(
    TheInfluenceFeedApp(
      newsRepository: newsRepo,
      bookmarkRepository: bookmarkRepo,
      followRepository: followRepo,
    ),
  );
}

class TheInfluenceFeedApp extends StatelessWidget {
  final NewsRepository newsRepository;
  final BookmarkRepository bookmarkRepository;
  final FollowRepository followRepository;

  const TheInfluenceFeedApp({
    super.key,
    required this.newsRepository,
    required this.bookmarkRepository,
    required this.followRepository,
  });

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'The Influence Feed',
      debugShowCheckedModeBanner: false,
      scrollBehavior: const _ReelsScrollBehavior(),
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: AppPalette.onyxBlack,
        useMaterial3: true,
      ),
      home: SplashScreen(
        newsRepository: newsRepository,
        bookmarkRepository: bookmarkRepository,
        followRepository: followRepository,
      ),
    );
  }
}

class _ReelsScrollBehavior extends MaterialScrollBehavior {
  const _ReelsScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => const {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
        PointerDeviceKind.stylus,
      };
}
