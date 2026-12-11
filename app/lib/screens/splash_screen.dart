import 'package:flutter/material.dart';

import '../core/categories.dart';
import '../repositories/bookmark_repository.dart';
import '../repositories/follow_repository.dart';
import '../repositories/news_repository.dart';
import '../widgets/brand_logo.dart';
import 'feed_screen.dart';

class SplashScreen extends StatefulWidget {
  final NewsRepository newsRepository;
  final BookmarkRepository bookmarkRepository;
  final FollowRepository followRepository;

  const SplashScreen({
    super.key,
    required this.newsRepository,
    required this.bookmarkRepository,
    required this.followRepository,
  });

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scale;
  late final Animation<double> _fade;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 550),
    );
    _scale = Tween<double>(begin: 0.86, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOutBack),
    );
    _fade = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOut),
    );
    _controller.forward();

    Future.delayed(const Duration(milliseconds: 1150), () {
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        PageRouteBuilder(
          transitionDuration: const Duration(milliseconds: 350),
          pageBuilder: (_, _, _) => FeedScreen(
            newsRepository: widget.newsRepository,
            bookmarkRepository: widget.bookmarkRepository,
            followRepository: widget.followRepository,
          ),
          transitionsBuilder: (_, anim, _, child) =>
              FadeTransition(opacity: anim, child: child),
        ),
      );
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppPalette.onyxBlack,
      body: Center(
        child: FadeTransition(
          opacity: _fade,
          child: ScaleTransition(
            scale: _scale,
            child: const BrandLogo(
              accent: AppPalette.electricIndigo,
              size: 52,
              showWordmark: true,
            ),
          ),
        ),
      ),
    );
  }
}
