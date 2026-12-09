import 'package:flutter/material.dart';

import '../../core/api_client.dart';
import '../../core/session_storage.dart';

/// Bookmark toggle used on article and event detail screens (Phase 7B).
class BookmarkButton extends StatefulWidget {
  final UserSession session;
  final String itemType;
  final int itemId;

  const BookmarkButton({
    super.key,
    required this.session,
    required this.itemType,
    required this.itemId,
  });

  @override
  State<BookmarkButton> createState() => _BookmarkButtonState();
}

class _BookmarkButtonState extends State<BookmarkButton> {
  int? _bookmarkId;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadBookmark();
  }

  Future<void> _loadBookmark() async {
    try {
      final data = await ApiClient.get(
        '/bookmarks',
        token: widget.session.token,
      ) as List<dynamic>;
      final match = data.cast<Map<String, dynamic>>().where(
            (b) =>
                b['item_type'] == widget.itemType &&
                b['item_id'] == widget.itemId,
          );
      if (!mounted) return;
      setState(() {
        _bookmarkId = match.isEmpty ? null : match.first['id'] as int;
        _loading = false;
      });
    } on ApiException {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  Future<void> _toggle() async {
    setState(() => _loading = true);
    try {
      if (_bookmarkId == null) {
        final data = await ApiClient.post(
          '/bookmarks',
          token: widget.session.token,
          body: {'item_type': widget.itemType, 'item_id': widget.itemId},
        ) as Map<String, dynamic>;
        _bookmarkId = data['id'] as int;
      } else {
        await ApiClient.delete(
          '/bookmarks/$_bookmarkId',
          token: widget.session.token,
        );
        _bookmarkId = null;
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _bookmarkId == null ? 'Bookmark removed' : 'Bookmarked',
          ),
        ),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: _bookmarkId == null ? 'Add bookmark' : 'Remove bookmark',
      onPressed: _loading ? null : _toggle,
      icon: Icon(
        _bookmarkId == null ? Icons.bookmark_border : Icons.bookmark,
      ),
    );
  }
}
