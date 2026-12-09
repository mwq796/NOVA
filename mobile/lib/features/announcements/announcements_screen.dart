import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/api_client.dart';
import '../../core/cache_storage.dart';
import '../../core/session_storage.dart';

/// Screen 4: Announcements feed using cache-then-network offline caching.
class AnnouncementsScreen extends StatefulWidget {
  final UserSession session;

  const AnnouncementsScreen({super.key, required this.session});

  @override
  State<AnnouncementsScreen> createState() => _AnnouncementsScreenState();
}

class _AnnouncementsScreenState extends State<AnnouncementsScreen> {
  final _searchController = TextEditingController();
  Timer? _debounce;

  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  bool _isOffline = false;
  String? _errorMessage;

  bool get _hasSearch => _searchController.text.trim().isNotEmpty;

  @override
  void initState() {
    super.initState();
    _loadCacheThenNetwork();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      setState(() => _loading = true);
      _loadCacheThenNetwork();
    });
  }

  /// Cache-then-network for the default feed; search results are never cached.
  Future<void> _loadCacheThenNetwork() async {
    if (!_hasSearch) {
      final cached =
          await CacheStorage.readAnnouncements(widget.session.userId);
      if (cached != null && mounted) {
        setState(() {
          _items = cached;
          _loading = false;
        });
      }
    }

    final q = _searchController.text.trim();
    final query = q.isEmpty ? '' : '?${Uri(queryParameters: {'q': q}).query}';

    try {
      final fresh = await ApiClient.get(
        '/announcements$query',
        token: widget.session.token,
      ) as List<dynamic>;

      final normalized = fresh.cast<Map<String, dynamic>>();
      if (!_hasSearch) {
        await CacheStorage.saveAnnouncements(widget.session.userId, normalized);
      }

      if (!mounted) return;
      setState(() {
        _items = normalized;
        _isOffline = false;
        _errorMessage = null;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        if (!_hasSearch && _items.isNotEmpty) {
          _isOffline = true;
          _errorMessage = null;
        } else {
          _isOffline = e.isNetworkError;
          _errorMessage = e.message;
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading && _items.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    // No cache and network failed: show empty state with Retry button.
    if (_items.isEmpty && _errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off, size: 48),
              const SizedBox(height: 12),
              Text(_errorMessage!, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: () {
                  setState(() {
                    _loading = true;
                    _errorMessage = null;
                  });
                  _loadCacheThenNetwork();
                },
                icon: const Icon(Icons.refresh),
                label: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
          child: TextField(
            controller: _searchController,
            onChanged: _onSearchChanged,
            decoration: InputDecoration(
              hintText: 'Search announcements...',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _searchController.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _loading = true);
                        _loadCacheThenNetwork();
                      },
                    )
                  : null,
              border: const OutlineInputBorder(),
              isDense: true,
            ),
          ),
        ),
        if (_isOffline) const _OfflineBanner(),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _loadCacheThenNetwork,
            child: _items.isEmpty
                ? ListView(
                    children: const [
                      SizedBox(height: 120),
                      Center(child: Text('No announcements yet.')),
                    ],
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(12),
                    itemCount: _items.length,
                    itemBuilder: (context, index) {
                      final item = _items[index];
                      final isPinned = item['is_pinned'] == true;
                      final isSparrow = item['audience'] == 'sparrow';

                      return Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: ListTile(
                          title: Text(
                            item['title'] as String? ?? '',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const SizedBox(height: 4),
                              Text(
                                item['body'] as String? ?? '',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              if (isPinned || isSparrow) ...[
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 6,
                                  children: [
                                    if (isPinned)
                                      const Chip(
                                        label: Text('Pinned'),
                                        visualDensity: VisualDensity.compact,
                                      ),
                                    if (isSparrow)
                                      Chip(
                                        label: const Text('Sparrow'),
                                        backgroundColor: Theme.of(context)
                                            .colorScheme
                                            .tertiaryContainer,
                                        visualDensity: VisualDensity.compact,
                                      ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    AnnouncementDetailScreen(item: item),
                              ),
                            );
                          },
                        ),
                      );
                    },
                  ),
          ),
        ),
      ],
    );
  }
}

/// Screen 5: Full announcement detail view.
class AnnouncementDetailScreen extends StatelessWidget {
  final Map<String, dynamic> item;

  const AnnouncementDetailScreen({super.key, required this.item});

  @override
  Widget build(BuildContext context) {
    final isPinned = item['is_pinned'] == true;
    final audience = item['audience'] as String? ?? 'everyone';
    final createdAt = _formatDate(item['created_at'] as String?);

    return Scaffold(
      appBar: AppBar(title: const Text('Announcement')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              children: [
                if (isPinned) const Chip(label: Text('Pinned')),
                Chip(label: Text('Audience: $audience')),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              item['title'] as String? ?? '',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 6),
            Text(
              createdAt,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const Divider(height: 28),
            Text(
              item['body'] as String? ?? '',
              style: Theme.of(context).textTheme.bodyLarge,
            ),
          ],
        ),
      ),
    );
  }
}

class _OfflineBanner extends StatelessWidget {
  const _OfflineBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: Theme.of(context).colorScheme.secondaryContainer,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          Icon(
            Icons.wifi_off,
            size: 18,
            color: Theme.of(context).colorScheme.onSecondaryContainer,
          ),
          const SizedBox(width: 8),
          Text(
            'Offline - showing saved data',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSecondaryContainer,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

String _formatDate(String? iso) {
  if (iso == null) return '';
  final dt = DateTime.tryParse(iso)?.toLocal();
  if (dt == null) return iso;
  final mm = dt.month.toString().padLeft(2, '0');
  final dd = dt.day.toString().padLeft(2, '0');
  final hh = dt.hour.toString().padLeft(2, '0');
  final min = dt.minute.toString().padLeft(2, '0');
  return '${dt.year}-$mm-$dd $hh:$min';
}
