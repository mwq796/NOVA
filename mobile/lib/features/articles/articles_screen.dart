import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/api_client.dart';
import '../../core/cache_storage.dart';
import '../../core/session_storage.dart';
import '../bookmarks/bookmark_button.dart';

const _categories = [
  'All',
  'Community',
  'Reading Culture',
  'Book Reviews',
  'Education',
];

/// Articles feed tab with category filter chips, debounced search, and offline cache.
class ArticlesScreen extends StatefulWidget {
  final UserSession session;

  const ArticlesScreen({super.key, required this.session});

  @override
  State<ArticlesScreen> createState() => _ArticlesScreenState();
}

class _ArticlesScreenState extends State<ArticlesScreen> {
  final _searchController = TextEditingController();
  Timer? _debounce;

  List<Map<String, dynamic>> _articles = [];
  String _selectedCategory = 'All';
  bool _loading = true;
  bool _isOffline = false;
  String? _errorMessage;

  bool get _hasActiveFilter =>
      _searchController.text.trim().isNotEmpty || _selectedCategory != 'All';

  @override
  void initState() {
    super.initState();
    _loadArticles();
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
      _loadArticles();
    });
  }

  Future<void> _loadArticles() async {
    // Only use offline cache when showing the unfiltered default feed.
    if (!_hasActiveFilter) {
      final cached = await CacheStorage.readArticles(widget.session.userId);
      if (cached != null && mounted) {
        setState(() {
          _articles = cached;
          _loading = false;
        });
      }
    } else if (mounted) {
      setState(() => _loading = true);
    }

    final params = <String, String>{};
    final q = _searchController.text.trim();
    if (q.isNotEmpty) params['q'] = q;
    if (_selectedCategory != 'All') params['category'] = _selectedCategory;

    final queryString = params.isEmpty
        ? ''
        : '?${Uri(queryParameters: params).query}';

    try {
      final fresh = await ApiClient.get(
        '/articles$queryString',
        token: widget.session.token,
      ) as List<dynamic>;

      final normalized = fresh.cast<Map<String, dynamic>>();
      if (!_hasActiveFilter) {
        await CacheStorage.saveArticles(widget.session.userId, normalized);
      }

      if (!mounted) return;
      setState(() {
        _articles = normalized;
        _isOffline = false;
        _errorMessage = null;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        if (!_hasActiveFilter && _articles.isNotEmpty) {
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
    final canWrite = widget.session.hasPermission('article:write');

    return Scaffold(
      floatingActionButton: canWrite
          ? FloatingActionButton.extended(
              onPressed: () async {
                await Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => MyArticlesScreen(session: widget.session),
                  ),
                );
                _loadArticles();
              },
              icon: const Icon(Icons.edit_note),
              label: const Text('My Articles'),
            )
          : null,
      body: Column(
        children: [
          if (_isOffline)
            Container(
              width: double.infinity,
              color: Theme.of(context).colorScheme.secondaryContainer,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: const Row(
                children: [
                  Icon(Icons.wifi_off, size: 18),
                  SizedBox(width: 8),
                  Text(
                    'Offline - showing saved data',
                    style: TextStyle(fontWeight: FontWeight.w500),
                  ),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
            child: TextField(
              controller: _searchController,
              onChanged: _onSearchChanged,
              decoration: InputDecoration(
                hintText: 'Search articles...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchController.clear();
                          _loadArticles();
                        },
                      )
                    : null,
                border: const OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ),
          SizedBox(
            height: 48,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              itemCount: _categories.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final cat = _categories[index];
                return ChoiceChip(
                  label: Text(cat),
                  selected: _selectedCategory == cat,
                  onSelected: (_) {
                    setState(() => _selectedCategory = cat);
                    _loadArticles();
                  },
                );
              },
            ),
          ),
          Expanded(
            child: _loading && _articles.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : _articles.isEmpty && _errorMessage != null
                    ? Center(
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
                                onPressed: _loadArticles,
                                icon: const Icon(Icons.refresh),
                                label: const Text('Retry'),
                              ),
                            ],
                          ),
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: _loadArticles,
                        child: _articles.isEmpty
                            ? ListView(
                                children: const [
                                  SizedBox(height: 100),
                                  Center(child: Text('No articles found.')),
                                ],
                              )
                            : ListView.builder(
                                padding: const EdgeInsets.all(12),
                                itemCount: _articles.length,
                                itemBuilder: (context, index) {
                                  final art = _articles[index];
                                  return Card(
                                    margin: const EdgeInsets.only(bottom: 10),
                                    child: ListTile(
                                      title: Text(
                                        art['title'] as String? ?? '',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      subtitle: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          const SizedBox(height: 4),
                                          Text(
                                            art['body'] as String? ?? '',
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          const SizedBox(height: 8),
                                          Wrap(
                                            spacing: 6,
                                            children: [
                                              Chip(
                                                label: Text(
                                                  art['category'] as String? ??
                                                      '',
                                                ),
                                                visualDensity:
                                                    VisualDensity.compact,
                                              ),
                                              if (art['author_name'] != null)
                                                Chip(
                                                  label: Text(
                                                    'By ${art['author_name']}',
                                                  ),
                                                  visualDensity:
                                                      VisualDensity.compact,
                                                ),
                                            ],
                                          ),
                                        ],
                                      ),
                                      onTap: () {
                                        Navigator.of(context).push(
                                          MaterialPageRoute(
                                            builder: (_) =>
                                                ArticleDetailScreen(
                                              session: widget.session,
                                              article: art,
                                            ),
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
      ),
    );
  }
}

/// Full article detail view.
class ArticleDetailScreen extends StatelessWidget {
  final UserSession session;
  final Map<String, dynamic> article;

  const ArticleDetailScreen({
    super.key,
    required this.session,
    required this.article,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Article'),
        actions: [
          BookmarkButton(
            session: session,
            itemType: 'article',
            itemId: article['id'] as int,
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Chip(label: Text(article['category'] as String? ?? '')),
            const SizedBox(height: 10),
            Text(
              article['title'] as String? ?? '',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 6),
            Text(
              'By ${article['author_name'] ?? 'NOVA Author'}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const Divider(height: 28),
            Text(
              article['body'] as String? ?? '',
              style: Theme.of(context).textTheme.bodyLarge,
            ),
          ],
        ),
      ),
    );
  }
}

/// My Articles screen for Sparrows & Admins (create draft, edit, submit, view reject reason).
class MyArticlesScreen extends StatefulWidget {
  final UserSession session;

  const MyArticlesScreen({super.key, required this.session});

  @override
  State<MyArticlesScreen> createState() => _MyArticlesScreenState();
}

class _MyArticlesScreenState extends State<MyArticlesScreen> {
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _loadMine();
  }

  Future<void> _loadMine() async {
    setState(() {
      _loading = true;
      _errorText = null;
    });
    try {
      final data = await ApiClient.get(
        '/articles/mine',
        token: widget.session.token,
      ) as List<dynamic>;
      if (!mounted) return;
      setState(() {
        _items = data.cast<Map<String, dynamic>>();
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorText = e.message;
        _loading = false;
      });
    }
  }

  Future<void> _openEditor({Map<String, dynamic>? existing}) async {
    final titleCtrl =
        TextEditingController(text: existing?['title'] as String? ?? '');
    final bodyCtrl =
        TextEditingController(text: existing?['body'] as String? ?? '');
    String category = existing?['category'] as String? ?? 'Community';

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(existing == null ? 'New Draft Article' : 'Edit Article'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleCtrl,
                decoration: const InputDecoration(labelText: 'Title'),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: _categories.contains(category) && category != 'All'
                    ? category
                    : 'Community',
                decoration: const InputDecoration(labelText: 'Category'),
                items: _categories
                    .where((c) => c != 'All')
                    .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                    .toList(),
                onChanged: (v) => category = v ?? 'Community',
              ),
              const SizedBox(height: 10),
              TextField(
                controller: bodyCtrl,
                maxLines: 5,
                decoration: const InputDecoration(labelText: 'Body'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              if (titleCtrl.text.trim().isEmpty ||
                  bodyCtrl.text.trim().isEmpty) {
                return;
              }
              try {
                if (existing == null) {
                  await ApiClient.post(
                    '/articles',
                    token: widget.session.token,
                    body: {
                      'title': titleCtrl.text.trim(),
                      'body': bodyCtrl.text.trim(),
                      'category': category,
                    },
                  );
                } else {
                  await ApiClient.patch(
                    '/articles/${existing['id']}',
                    token: widget.session.token,
                    body: {
                      'title': titleCtrl.text.trim(),
                      'body': bodyCtrl.text.trim(),
                      'category': category,
                    },
                  );
                }
                if (ctx.mounted) Navigator.pop(ctx, true);
              } on ApiException catch (e) {
                if (ctx.mounted) {
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    SnackBar(content: Text(e.message)),
                  );
                }
              }
            },
            child: const Text('Save Draft'),
          ),
        ],
      ),
    );

    if (saved == true) _loadMine();
  }

  Future<void> _submitForReview(int id) async {
    try {
      await ApiClient.post(
        '/articles/$id/submit',
        token: widget.session.token,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Article submitted for review!')),
      );
      _loadMine();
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
      appBar: AppBar(title: const Text('My Articles')),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _openEditor(),
        child: const Icon(Icons.add),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _errorText != null
              ? Center(child: Text(_errorText!))
              : RefreshIndicator(
                  onRefresh: _loadMine,
                  child: _items.isEmpty
                      ? ListView(
                          children: const [
                            SizedBox(height: 120),
                            Center(
                              child: Text('No articles yet. Tap + to write one.'),
                            ),
                          ],
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.all(12),
                          itemCount: _items.length,
                          itemBuilder: (context, index) {
                            final art = _items[index];
                            final status = art['status'] as String? ?? 'draft';
                            final canEdit =
                                status == 'draft' || status == 'rejected';
                            final rejectReason =
                                art['reject_reason'] as String?;

                            return Card(
                              margin: const EdgeInsets.only(bottom: 10),
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Expanded(
                                          child: Text(
                                            art['title'] as String? ?? '',
                                            style: const TextStyle(
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                        Chip(
                                          label: Text(status.toUpperCase()),
                                          visualDensity: VisualDensity.compact,
                                        ),
                                      ],
                                    ),
                                    Text('Category: ${art['category']}'),
                                    if (status == 'rejected' &&
                                        rejectReason != null) ...[
                                      const SizedBox(height: 8),
                                      Text(
                                        'Rejected reason: $rejectReason',
                                        style: TextStyle(
                                          color: Theme.of(context)
                                              .colorScheme
                                              .error,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ],
                                    if (canEdit) ...[
                                      const SizedBox(height: 10),
                                      Row(
                                        children: [
                                          OutlinedButton(
                                            onPressed: () =>
                                                _openEditor(existing: art),
                                            child: const Text('Edit'),
                                          ),
                                          const SizedBox(width: 8),
                                          FilledButton(
                                            onPressed: () => _submitForReview(
                                              art['id'] as int,
                                            ),
                                            child: const Text('Submit'),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                ),
    );
  }
}
