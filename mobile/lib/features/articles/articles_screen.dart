import 'dart:async';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../core/api_client.dart';
import '../../core/cache_storage.dart';
import '../../core/file_download.dart';
import '../../core/session_storage.dart';
import '../../core/ui_widgets.dart';
import '../../main.dart';
import '../bookmarks/bookmark_button.dart';

const _allowedAttachmentExtensions = ['doc', 'docx', 'pdf'];

bool _hasAllowedExtension(String filename) {
  final lower = filename.toLowerCase();
  return _allowedAttachmentExtensions.any((ext) => lower.endsWith('.$ext'));
}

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
          if (_isOffline) const NovaOfflineBanner(),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
            child: NovaSearchBar(
              controller: _searchController,
              hintText: 'Search articles...',
              onChanged: _onSearchChanged,
              onClear: () {
                _searchController.clear();
                _loadArticles();
              },
            ),
          ),
          SizedBox(
            height: 48,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              itemCount: _categories.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final cat = _categories[index];
                final selected = _selectedCategory == cat;
                return ChoiceChip(
                  label: Text(
                    cat,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: selected ? NovaColors.gold : NovaColors.slate,
                    ),
                  ),
                  selected: selected,
                  showCheckmark: false,
                  selectedColor: NovaColors.slate,
                  backgroundColor: Colors.white,
                  side: BorderSide(
                    color: selected ? NovaColors.slate : NovaColors.border,
                  ),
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
                    ? NovaEmptyState(
                        icon: Icons.cloud_off_rounded,
                        title: 'Unable to load articles',
                        message: _errorMessage!,
                        onRetry: _loadArticles,
                      )
                    : RefreshIndicator(
                        color: NovaColors.gold,
                        backgroundColor: NovaColors.slate,
                        onRefresh: _loadArticles,
                        child: _articles.isEmpty
                            ? ListView(
                                children: const [
                                  SizedBox(height: 80),
                                  NovaEmptyState(
                                    icon: Icons.auto_stories_outlined,
                                    title: 'No articles found',
                                    message:
                                        'Try another category or search term.',
                                  ),
                                ],
                              )
                            : ListView.builder(
                                padding:
                                    const EdgeInsets.fromLTRB(16, 8, 16, 88),
                                itemCount: _articles.length,
                                itemBuilder: (context, index) {
                                  final art = _articles[index];
                                  final author =
                                      art['author_name'] as String? ?? 'NOVA';
                                  final body = art['body'] as String? ?? '';
                                  final attachment =
                                      art['attachment_filename'] as String?;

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
                                                  ArticleDetailScreen(
                                                session: widget.session,
                                                article: art,
                                              ),
                                            ),
                                          );
                                        },
                                        child: Container(
                                          padding: const EdgeInsets.all(16),
                                          decoration: BoxDecoration(
                                            borderRadius:
                                                BorderRadius.circular(14),
                                            border: Border.all(
                                              color: NovaColors.border,
                                            ),
                                          ),
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Row(
                                                children: [
                                                  NovaBadge(
                                                    label: art['category']
                                                            as String? ??
                                                        'General',
                                                    goldTint: true,
                                                  ),
                                                  const Spacer(),
                                                  Text(
                                                    estimateReadTime(body),
                                                    style: TextStyle(
                                                      fontSize: 11.5,
                                                      color: NovaColors.slate
                                                          .withValues(
                                                        alpha: 0.55,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(height: 10),
                                              Text(
                                                art['title'] as String? ?? '',
                                                style: const TextStyle(
                                                  fontSize: 16.5,
                                                  fontWeight: FontWeight.bold,
                                                  color: NovaColors.slate,
                                                  height: 1.25,
                                                ),
                                              ),
                                              const SizedBox(height: 6),
                                              Text(
                                                body,
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize: 13.5,
                                                  color: NovaColors.slate
                                                      .withValues(alpha: 0.72),
                                                  height: 1.45,
                                                ),
                                              ),
                                              const SizedBox(height: 12),
                                              Row(
                                                children: [
                                                  CircleAvatar(
                                                    radius: 12,
                                                    backgroundColor:
                                                        NovaColors.slate,
                                                    child: Text(
                                                      author.isNotEmpty
                                                          ? author[0]
                                                              .toUpperCase()
                                                          : 'N',
                                                      style: const TextStyle(
                                                        color: NovaColors.gold,
                                                        fontSize: 11,
                                                        fontWeight:
                                                            FontWeight.bold,
                                                      ),
                                                    ),
                                                  ),
                                                  const SizedBox(width: 8),
                                                  Expanded(
                                                    child: Text(
                                                      author,
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: const TextStyle(
                                                        fontSize: 12.5,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                        color: NovaColors.slate,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              if (attachment != null) ...[
                                                const SizedBox(height: 10),
                                                NovaBadge(
                                                  label: attachment,
                                                  icon: Icons
                                                      .attach_file_rounded,
                                                ),
                                              ],
                                            ],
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
    final author = article['author_name'] as String? ?? 'NOVA Author';
    final body = article['body'] as String? ?? '';
    final attachment = article['attachment_filename'] as String?;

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
                    NovaBadge(
                      label: article['category'] as String? ?? 'General',
                      goldTint: true,
                    ),
                    NovaBadge(
                      label: estimateReadTime(body),
                      icon: Icons.schedule_rounded,
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  article['title'] as String? ?? '',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: NovaColors.slate,
                        height: 1.25,
                      ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    CircleAvatar(
                      radius: 15,
                      backgroundColor: NovaColors.slate,
                      child: Text(
                        author.isNotEmpty ? author[0].toUpperCase() : 'N',
                        style: const TextStyle(
                          color: NovaColors.gold,
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      author,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        color: NovaColors.slate,
                      ),
                    ),
                  ],
                ),
                if (attachment != null) ...[
                  const SizedBox(height: 14),
                  _AttachmentDownloadCard(
                    session: session,
                    articleId: article['id'] as int,
                    filename: attachment,
                  ),
                ],
                const Divider(height: 28, color: NovaColors.border),
                Text(
                  body,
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
    final formKey = GlobalKey<FormState>();
    final titleCtrl =
        TextEditingController(text: existing?['title'] as String? ?? '');
    final bodyCtrl =
        TextEditingController(text: existing?['body'] as String? ?? '');
    String category = existing?['category'] as String? ?? 'Community';
    String? existingAttachment = existing?['attachment_filename'] as String?;
    PlatformFile? pickedFile;
    bool removeExistingAttachment = false;
    bool saving = false;

    bool isDirty() =>
        titleCtrl.text != (existing?['title'] as String? ?? '') ||
        bodyCtrl.text != (existing?['body'] as String? ?? '') ||
        pickedFile != null ||
        removeExistingAttachment;

    Future<bool> confirmDiscard(BuildContext ctx) async {
      if (!isDirty()) return true;
      final res = await showDialog<bool>(
        context: ctx,
        builder: (c) => AlertDialog(
          title: const Text('Discard changes?'),
          content: const Text('Your unsaved draft changes will be lost.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Keep Editing'),
            ),
            OutlinedButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Discard'),
            ),
          ],
        ),
      );
      return res == true;
    }

    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(existing == null ? 'New Draft Article' : 'Edit Article'),
          content: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextFormField(
                    controller: titleCtrl,
                    decoration: const InputDecoration(labelText: 'Title'),
                    validator: (v) => v == null || v.trim().isEmpty
                        ? 'Title is required'
                        : null,
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue:
                        _categories.contains(category) && category != 'All'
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
                  TextFormField(
                    controller: bodyCtrl,
                    minLines: 4,
                    maxLines: 7,
                    decoration: const InputDecoration(
                      labelText: 'Body',
                      alignLabelWithHint: true,
                    ),
                    validator: (v) => v == null || v.trim().isEmpty
                        ? 'Body is required'
                        : null,
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Attachment (.doc, .docx, or .pdf only)',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 6),
                  if (pickedFile != null)
                    Chip(
                      avatar: const Icon(Icons.attach_file, size: 16),
                      label: Text(
                        pickedFile!.name,
                        overflow: TextOverflow.ellipsis,
                      ),
                      onDeleted: saving
                          ? null
                          : () => setDialogState(() => pickedFile = null),
                    )
                  else if (existingAttachment != null &&
                      !removeExistingAttachment)
                    Chip(
                      avatar: const Icon(Icons.attach_file, size: 16),
                      label: Text(
                        existingAttachment,
                        overflow: TextOverflow.ellipsis,
                      ),
                      onDeleted: saving
                          ? null
                          : () => setDialogState(
                                () => removeExistingAttachment = true,
                              ),
                    ),
                  const SizedBox(height: 4),
                  OutlinedButton.icon(
                    onPressed: saving
                        ? null
                        : () async {
                            final file = await FilePicker.pickFile(
                              type: FileType.custom,
                              allowedExtensions: _allowedAttachmentExtensions,
                            );
                            if (file == null) return;
                            if (!_hasAllowedExtension(file.name)) {
                              if (ctx.mounted) {
                                ScaffoldMessenger.of(ctx).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Only .doc, .docx, and .pdf files are allowed',
                                    ),
                                  ),
                                );
                              }
                              return;
                            }
                            setDialogState(() {
                              pickedFile = file;
                              removeExistingAttachment = false;
                            });
                          },
                    icon: const Icon(Icons.upload_file),
                    label: Text(
                      pickedFile != null ||
                              (existingAttachment != null &&
                                  !removeExistingAttachment)
                          ? 'Change File'
                          : 'Attach File',
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving
                  ? null
                  : () async {
                      if (await confirmDiscard(ctx) && ctx.mounted) {
                        Navigator.pop(ctx, false);
                      }
                    },
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      if (!formKey.currentState!.validate()) return;
                      setDialogState(() => saving = true);
                      try {
                        Map<String, dynamic> articleData;
                        if (existing == null) {
                          articleData = await ApiClient.post(
                            '/articles',
                            token: widget.session.token,
                            body: {
                              'title': titleCtrl.text.trim(),
                              'body': bodyCtrl.text.trim(),
                              'category': category,
                            },
                          ) as Map<String, dynamic>;
                        } else {
                          articleData = await ApiClient.patch(
                            '/articles/${existing['id']}',
                            token: widget.session.token,
                            body: {
                              'title': titleCtrl.text.trim(),
                              'body': bodyCtrl.text.trim(),
                              'category': category,
                            },
                          ) as Map<String, dynamic>;
                        }

                        final articleId = articleData['id'] as int;
                        if (pickedFile != null) {
                          final bytes = await pickedFile!.readAsBytes();
                          await ApiClient.postMultipart(
                            '/articles/$articleId/attachment',
                            fieldName: 'file',
                            filename: pickedFile!.name,
                            bytes: bytes,
                            token: widget.session.token,
                          );
                        } else if (existing != null &&
                            removeExistingAttachment) {
                          await ApiClient.delete(
                            '/articles/$articleId/attachment',
                            token: widget.session.token,
                          );
                        }

                        if (ctx.mounted) Navigator.pop(ctx, true);
                      } on ApiException catch (e) {
                        setDialogState(() => saving = false);
                        if (ctx.mounted) {
                          ScaffoldMessenger.of(ctx).showSnackBar(
                            SnackBar(content: Text(e.message)),
                          );
                        }
                      }
                    },
              child: Text(saving ? 'Saving...' : 'Save Draft'),
            ),
          ],
        ),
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
                                    if (art['attachment_filename'] != null) ...[
                                      const SizedBox(height: 6),
                                      Chip(
                                        avatar: const Icon(
                                          Icons.attach_file,
                                          size: 16,
                                        ),
                                        label: Text(
                                          art['attachment_filename'] as String,
                                        ),
                                        visualDensity: VisualDensity.compact,
                                      ),
                                    ],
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

/// Displays an attached .doc/.docx/.pdf file with a working Download button.
class _AttachmentDownloadCard extends StatefulWidget {
  final UserSession session;
  final int articleId;
  final String filename;

  const _AttachmentDownloadCard({
    required this.session,
    required this.articleId,
    required this.filename,
  });

  @override
  State<_AttachmentDownloadCard> createState() =>
      _AttachmentDownloadCardState();
}

class _AttachmentDownloadCardState extends State<_AttachmentDownloadCard> {
  bool _downloading = false;

  Future<void> _download() async {
    setState(() => _downloading = true);
    try {
      final bytes = await ApiClient.downloadBytes(
        '/articles/${widget.articleId}/attachment',
        token: widget.session.token,
      );
      final status = await saveOrDownloadFile(
        Uint8List.fromList(bytes),
        widget.filename,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(status)),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: NovaColors.paper,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: NovaColors.border),
      ),
      child: Row(
        children: [
          const Icon(Icons.description_outlined, color: NovaColors.slate),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'ATTACHED DOCUMENT',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.0,
                    color: NovaColors.gold,
                  ),
                ),
                Text(
                  widget.filename,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: NovaColors.slate,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            ),
            onPressed: _downloading ? null : _download,
            icon: _downloading
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: NovaColors.gold,
                    ),
                  )
                : const Icon(Icons.download_rounded, size: 16),
            label: Text(_downloading ? 'Saving...' : 'Download'),
          ),
        ],
      ),
    );
  }
}
