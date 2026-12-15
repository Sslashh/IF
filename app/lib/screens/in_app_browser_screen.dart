import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../core/categories.dart';

/// Opens [url] inside the branded in-app browser on mobile, or in a new tab on web.
Future<void> openSourceUrl(
  BuildContext context, {
  required String url,
  String? title,
}) async {
  final uri = Uri.tryParse(url);
  if (uri == null) return;

  if (kIsWeb) {
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open source link')),
      );
    }
    return;
  }

  await Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => InAppBrowserScreen(
        url: url,
        initialTitle: title,
      ),
    ),
  );
}

class InAppBrowserScreen extends StatefulWidget {
  final String url;
  final String? initialTitle;

  const InAppBrowserScreen({
    super.key,
    required this.url,
    this.initialTitle,
  });

  @override
  State<InAppBrowserScreen> createState() => _InAppBrowserScreenState();
}

class _InAppBrowserScreenState extends State<InAppBrowserScreen> {
  late final WebViewController _controller;
  int _progress = 0;
  String _pageTitle = '';

  @override
  void initState() {
    super.initState();
    _pageTitle = widget.initialTitle ?? '';
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(AppPalette.onyxBlack)
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (p) {
            if (mounted) setState(() => _progress = p);
          },
          onPageFinished: (_) async {
            final t = await _controller.getTitle();
            if (mounted && t != null && t.trim().isNotEmpty) {
              setState(() => _pageTitle = t.trim());
            }
          },
        ),
      )
      ..loadRequest(Uri.parse(widget.url));
  }

  String get _hostLabel {
    final host = Uri.tryParse(widget.url)?.host ?? '';
    return host.replaceFirst(RegExp(r'^www\.'), '');
  }

  Future<void> _openExternal() async {
    final uri = Uri.tryParse(widget.url);
    if (uri != null) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await _controller.canGoBack()) {
          await _controller.goBack();
        } else if (context.mounted) {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        backgroundColor: AppPalette.onyxBlack,
        appBar: AppBar(
          backgroundColor: AppPalette.onyxSurface,
          foregroundColor: Colors.white,
          elevation: 0,
          leading: IconButton(
            tooltip: 'Close',
            icon: const Icon(Icons.close_rounded),
            onPressed: () => Navigator.of(context).pop(),
          ),
          titleSpacing: 0,
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _pageTitle.isNotEmpty ? _pageTitle : _hostLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.poppins(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
              if (_hostLabel.isNotEmpty)
                Text(
                  _hostLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppPalette.tropicalMint,
                  ),
                ),
            ],
          ),
          actions: [
            IconButton(
              tooltip: 'Reload',
              icon: const Icon(Icons.refresh_rounded, size: 20),
              onPressed: () => _controller.reload(),
            ),
            IconButton(
              tooltip: 'Open in external browser',
              icon: const Icon(Icons.open_in_new_rounded, size: 20),
              onPressed: _openExternal,
            ),
          ],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(2.5),
            child: _progress < 100
                ? LinearProgressIndicator(
                    value: _progress / 100.0,
                    minHeight: 2.5,
                    backgroundColor: Colors.transparent,
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      AppPalette.tropicalMint,
                    ),
                  )
                : const SizedBox(height: 2.5),
          ),
        ),
        body: WebViewWidget(controller: _controller),
      ),
    );
  }
}
