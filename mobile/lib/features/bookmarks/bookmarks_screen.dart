import 'package:flutter/material.dart';

import '../../core/api_client.dart';
import '../../core/cache_storage.dart';
import '../../core/session_storage.dart';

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
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    // Cache-then-network: show saved bookmarks, then refresh if possible.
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
        _errorText = null;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        if (_items.isEmpty) _errorText = e.message;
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
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _errorText != null
              ? Center(child: Text(_errorText!))
              : RefreshIndicator(
                  onRefresh: _load,
                  child: _items.isEmpty
                      ? ListView(
                          children: const [
                            SizedBox(height: 120),
                            Center(
                              child: Text(
                                'No bookmarks yet. Tap the bookmark icon on an article or event.',
                              ),
                            ),
                          ],
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.all(12),
                          itemCount: _items.length,
                          itemBuilder: (context, index) {
                            final item = _items[index];
                            final type = item['item_type'] as String? ?? '';
                            final label = type == 'article' ? 'Article' : 'Event';
                            return Card(
                              margin: const EdgeInsets.only(bottom: 10),
                              child: ListTile(
                                leading: Icon(
                                  type == 'article'
                                      ? Icons.article_outlined
                                      : Icons.event_outlined,
                                ),
                                title: Text('$label #${item['item_id']}'),
                                subtitle: Text(type),
                                trailing: IconButton(
                                  tooltip: 'Remove bookmark',
                                  icon: const Icon(Icons.delete_outline),
                                  onPressed: () =>
                                      _remove(item['id'] as int),
                                ),
                              ),
                            );
                          },
                        ),
                ),
    );
  }
}
