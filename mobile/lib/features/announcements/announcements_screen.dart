import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/api_client.dart';
import '../../core/cache_storage.dart';
import '../../core/session_storage.dart';
import '../../core/ui_widgets.dart';
import '../../main.dart';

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
    final firstName = widget.session.fullName.trim().split(' ').first;

    if (_loading && _items.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_items.isEmpty && _errorMessage != null) {
      return NovaEmptyState(
        icon: Icons.cloud_off_rounded,
        title: 'Unable to load announcements',
        message: _errorMessage!,
        onRetry: () {
          setState(() {
            _loading = true;
            _errorMessage = null;
          });
          _loadCacheThenNetwork();
        },
      );
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
          child: NovaSearchBar(
            controller: _searchController,
            hintText: 'Search announcements...',
            onChanged: _onSearchChanged,
            onClear: () {
              _searchController.clear();
              setState(() => _loading = true);
              _loadCacheThenNetwork();
            },
          ),
        ),
        if (_isOffline) const NovaOfflineBanner(),
        Expanded(
          child: RefreshIndicator(
            color: NovaColors.gold,
            backgroundColor: NovaColors.slate,
            onRefresh: _loadCacheThenNetwork,
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
              itemCount: _items.isEmpty ? 2 : _items.length + 1,
              itemBuilder: (context, index) {
                if (index == 0) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: NovaHeroBanner(
                      eyebrow: 'Community Feed',
                      title: 'Welcome, $firstName',
                      subtitle: _items.length == 1
                          ? '1 announcement available for you'
                          : '${_items.length} announcements available for you',
                      trailing: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: NovaColors.gold.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.campaign_rounded,
                          color: NovaColors.gold,
                        ),
                      ),
                    ),
                  );
                }

                if (_items.isEmpty) {
                  final q = _searchController.text.trim();
                  return Padding(
                    padding: const EdgeInsets.only(top: 40),
                    child: NovaEmptyState(
                      icon: Icons.inbox_outlined,
                      title: q.isNotEmpty
                          ? 'No results for "$q"'
                          : 'No announcements yet',
                      message: q.isNotEmpty
                          ? 'Try a different keyword.'
                          : 'Pull down to refresh.',
                      onRetry: q.isNotEmpty
                          ? () {
                              _searchController.clear();
                              setState(() => _loading = true);
                              _loadCacheThenNetwork();
                            }
                          : null,
                    ),
                  );
                }

                final item = _items[index - 1];
                final isPinned = item['is_pinned'] == true;
                final isSparrow = item['audience'] == 'sparrow';

                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Material(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) =>
                                AnnouncementDetailScreen(item: item),
                          ),
                        );
                      },
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: NovaColors.border),
                        ),
                        child: IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (isPinned)
                                Container(width: 4, color: NovaColors.gold),
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Wrap(
                                              spacing: 6,
                                              runSpacing: 6,
                                              children: [
                                                if (isPinned)
                                                  const NovaBadge(
                                                    label: 'PINNED',
                                                    icon: Icons.push_pin_rounded,
                                                    goldTint: true,
                                                  ),
                                                if (isSparrow)
                                                  const NovaBadge(
                                                    label: 'SPARROW',
                                                    icon: Icons.star_rounded,
                                                    dark: true,
                                                  ),
                                                if (!isPinned && !isSparrow)
                                                  const NovaBadge(
                                                    label: 'PUBLIC',
                                                    icon: Icons.public_rounded,
                                                  ),
                                              ],
                                            ),
                                          ),
                                          Text(
                                            _formatShortDate(
                                              item['created_at'] as String?,
                                            ),
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              color: NovaColors.slate
                                                  .withValues(alpha: 0.55),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 10),
                                      Text(
                                        item['title'] as String? ?? '',
                                        style: const TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.bold,
                                          color: NovaColors.slate,
                                          height: 1.25,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        item['body'] as String? ?? '',
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 13.5,
                                          color: NovaColors.slate
                                              .withValues(alpha: 0.72),
                                          height: 1.45,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.only(right: 10),
                                child: Icon(
                                  Icons.chevron_right_rounded,
                                  color: NovaColors.slate.withValues(alpha: 0.35),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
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
    final isSparrow = item['audience'] == 'sparrow';
    final createdAt = _formatDate(item['created_at'] as String?);

    return Scaffold(
      appBar: AppBar(title: const Text('Announcement')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    if (isPinned)
                      const NovaBadge(
                        label: 'PINNED',
                        icon: Icons.push_pin_rounded,
                        goldTint: true,
                      ),
                    NovaBadge(
                      label: isSparrow ? 'SPARROW ONLY' : 'EVERYONE',
                      icon: isSparrow ? Icons.star_rounded : Icons.public_rounded,
                      dark: isSparrow,
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  item['title'] as String? ?? '',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: NovaColors.slate,
                        height: 1.25,
                      ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(
                      Icons.schedule_rounded,
                      size: 14,
                      color: NovaColors.slate.withValues(alpha: 0.55),
                    ),
                    const SizedBox(width: 5),
                Text(
                  createdAt,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: NovaColors.slate.withValues(alpha: 0.6),
                  ),
                ),
              ],
            ),
            const Divider(height: 28, color: NovaColors.border),
            SelectableText(
              item['body'] as String? ?? '',
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    color: NovaColors.slate,
                    height: 1.65,
                  ),
            ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

String _formatDate(String? iso) => formatHumanDate(iso);

String _formatShortDate(String? iso) {
  if (iso == null) return '';
  final dt = DateTime.tryParse(iso)?.toLocal();
  if (dt == null) return '';
  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  return '${months[dt.month - 1]} ${dt.day}';
}
