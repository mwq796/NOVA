import 'package:flutter/material.dart';

import '../../core/api_client.dart';
import '../../core/cache_storage.dart';
import '../../core/session_storage.dart';
import '../../core/ui_widgets.dart';
import '../../main.dart';

/// Bookmarks screen reachable from Profile (Phase 7B).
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

  Future<void> _remove(int id) async {
    try {
      await ApiClient.delete(
        '/bookmarks/$id',
        token: widget.session.token,
      );
      await _load();
    } on ApiException catch (e) {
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
                                children: const [
                                  SizedBox(height: 80),
                                  NovaEmptyState(
                                    icon: Icons.bookmark_border_rounded,
                                    title: 'No bookmarks yet',
                                    message:
                                        'Tap the bookmark icon on any article or event to save it here for offline viewing.',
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

                                  return Card(
                                    margin: const EdgeInsets.only(bottom: 10),
                                    child: ListTile(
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
                                        '$label #${item['item_id']}',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          color: NovaColors.slate,
                                        ),
                                      ),
                                      subtitle: Padding(
                                        padding: const EdgeInsets.only(top: 4),
                                        child: NovaBadge(
                                          label: type.toUpperCase(),
                                          goldTint: isArticle,
                                        ),
                                      ),
                                      trailing: IconButton(
                                        tooltip: 'Remove bookmark',
                                        icon: const Icon(
                                          Icons.delete_outline_rounded,
                                          color: NovaColors.slate,
                                        ),
                                        onPressed: () =>
                                            _remove(item['id'] as int),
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
