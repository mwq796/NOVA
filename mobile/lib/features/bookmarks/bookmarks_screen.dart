import 'package:flutter/material.dart';

import '../../core/api_client.dart';
import '../../core/cache_storage.dart';
import '../../core/session_storage.dart';
import '../../core/ui_widgets.dart';
import '../../main.dart';
import '../articles/articles_screen.dart';
import '../events/events_screen.dart';

/// Bookmarks screen reachable from Profile (Phase 7B).
///
/// Shows real titles/subtitles, opens the article or event on tap, and supports
/// optimistic delete with an Undo snackbar.
class BookmarksScreen extends StatefulWidget {
  final UserSession session;

  const BookmarksScreen({super.key, required this.session});

  @override
  State<BookmarksScreen> createState() => _BookmarksScreenState();
}

class _BookmarksScreenState extends State<BookmarksScreen> {
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  bool _isOffline = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final cached = await CacheStorage.readBookmarks(widget.session.userId);
    if (cached != null && mounted) {
      setState(() {
        _items = cached;
        _loading = false;
      });
    }

    try {
      final data = await ApiClient.get(
        '/bookmarks',
        token: widget.session.token,
      ) as List<dynamic>;
      final normalized = data.cast<Map<String, dynamic>>();
      await CacheStorage.saveBookmarks(widget.session.userId, normalized);
      if (!mounted) return;
      setState(() {
        _items = normalized;
        _loading = false;
        _isOffline = false;
        _errorText = null;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        if (_items.isNotEmpty) {
          _isOffline = true;
          _errorText = null;
        } else {
          _isOffline = e.isNetworkError;
          _errorText = e.message;
        }
      });
    }
  }

  Future<void> _openItem(Map<String, dynamic> bm) async {
    final type = bm['item_type'] as String? ?? '';
    final itemId = bm['item_id'] as int;

    try {
      if (type == 'article') {
        final article = await ApiClient.get(
          '/articles/$itemId',
          token: widget.session.token,
        ) as Map<String, dynamic>;
        if (!mounted) return;
        await Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => ArticleDetailScreen(
              session: widget.session,
              article: article,
            ),
          ),
        );
      } else if (type == 'event') {
        final event = await ApiClient.get(
          '/events/$itemId',
          token: widget.session.token,
        ) as Map<String, dynamic>;
        if (!mounted) return;
        await Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => EventDetailScreen(
              session: widget.session,
              initialEvent: event,
            ),
          ),
        );
      }
      _load();
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    }
  }

  Future<void> _removeWithUndo(Map<String, dynamic> target) async {
    final index = _items.indexWhere((e) => e['id'] == target['id']);
    if (index == -1) return;

    setState(() => _items.removeAt(index));
    await CacheStorage.saveBookmarks(widget.session.userId, _items);

    bool undone = false;
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    final controller = ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Removed "${target['title'] ?? '${target['item_type']} #${target['item_id']}'}"',
        ),
        action: SnackBarAction(
          label: 'Undo',
          textColor: NovaColors.gold,
          onPressed: () {
            undone = true;
            setState(() {
              _items.insert(index.clamp(0, _items.length), target);
            });
            CacheStorage.saveBookmarks(widget.session.userId, _items);
          },
        ),
      ),
    );

    await controller.closed;
    if (undone) return;

    try {
      await ApiClient.delete(
        '/bookmarks/${target['id']}',
        token: widget.session.token,
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      // Roll back if delete failed on the server.
      setState(() {
        _items.insert(index.clamp(0, _items.length), target);
      });
      await CacheStorage.saveBookmarks(widget.session.userId, _items);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('My Bookmarks')),
      body: Column(
        children: [
          if (_isOffline) const NovaOfflineBanner(),
          Expanded(
            child: _loading && _items.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : _items.isEmpty && _errorText != null
                    ? NovaEmptyState(
                        icon: Icons.cloud_off_rounded,
                        title: 'Unable to load bookmarks',
                        message: _errorText!,
                        onRetry: _load,
                      )
                    : RefreshIndicator(
                        color: NovaColors.gold,
                        backgroundColor: NovaColors.slate,
                        onRefresh: _load,
                        child: _items.isEmpty
                            ? ListView(
                                physics: const AlwaysScrollableScrollPhysics(),
                                children: const [
                                  SizedBox(height: 80),
                                  NovaEmptyState(
                                    icon: Icons.bookmark_border_rounded,
                                    title: 'No bookmarks yet',
                                    message:
                                        'Tap the bookmark icon on any article or event to save it here.',
                                  ),
                                ],
                              )
                            : ListView.builder(
                                padding: const EdgeInsets.all(16),
                                itemCount: _items.length,
                                itemBuilder: (context, index) {
                                  final item = _items[index];
                                  final type =
                                      item['item_type'] as String? ?? '';
                                  final isArticle = type == 'article';
                                  final label = isArticle ? 'Article' : 'Event';
                                  final title = (item['title'] as String?) ??
                                      '$label #${item['item_id']}';
                                  final subtitle =
                                      item['subtitle'] as String? ?? '';

                                  return Card(
                                    margin: const EdgeInsets.only(bottom: 10),
                                    child: ListTile(
                                      onTap: () => _openItem(item),
                                      contentPadding:
                                          const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 6,
                                      ),
                                      leading: Container(
                                        width: 42,
                                        height: 42,
                                        decoration: BoxDecoration(
                                          color: NovaColors.slate,
                                          borderRadius:
                                              BorderRadius.circular(10),
                                        ),
                                        child: Icon(
                                          isArticle
                                              ? Icons.auto_stories_outlined
                                              : Icons.event_outlined,
                                          color: NovaColors.gold,
                                          size: 20,
                                        ),
                                      ),
                                      title: Text(
                                        title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          color: NovaColors.slate,
                                        ),
                                      ),
                                      subtitle: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          if (subtitle.isNotEmpty) ...[
                                            const SizedBox(height: 2),
                                            Text(
                                              subtitle,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 12.5,
                                                color: NovaColors.slate
                                                    .withValues(alpha: 0.65),
                                              ),
                                            ),
                                          ],
                                          const SizedBox(height: 6),
                                          NovaBadge(
                                            label: type.toUpperCase(),
                                            goldTint: isArticle,
                                          ),
                                        ],
                                      ),
                                      trailing: IconButton(
                                        tooltip: 'Remove bookmark',
                                        icon: const Icon(
                                          Icons.delete_outline_rounded,
                                          color: NovaColors.slate,
                                        ),
                                        onPressed: () => _removeWithUndo(item),
                                      ),
                                    ),
                                  );
                                },
                              ),
                      ),
          ),
        ],
      ),
    );
  }
}
