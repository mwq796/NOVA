import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/api_client.dart';
import '../../core/cache_storage.dart';
import '../../core/session_storage.dart';
import '../bookmarks/bookmark_button.dart';
import 'ticket_screen.dart';

/// Screen 6: Upcoming events list using cache-then-network offline caching.
class EventsScreen extends StatefulWidget {
  final UserSession session;

  const EventsScreen({super.key, required this.session});

  @override
  State<EventsScreen> createState() => _EventsScreenState();
}

class _EventsScreenState extends State<EventsScreen> {
  final _searchController = TextEditingController();
  Timer? _debounce;

  List<Map<String, dynamic>> _events = [];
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
      final cached = await CacheStorage.readEvents(widget.session.userId);
      if (cached != null && mounted) {
        setState(() {
          _events = cached;
          _loading = false;
        });
      }
    }

    final q = _searchController.text.trim();
    final query = q.isEmpty ? '' : '?${Uri(queryParameters: {'q': q}).query}';

    try {
      final fresh = await ApiClient.get(
        '/events$query',
        token: widget.session.token,
      ) as List<dynamic>;

      final normalized = fresh.cast<Map<String, dynamic>>();
      if (!_hasSearch) {
        await CacheStorage.saveEvents(widget.session.userId, normalized);
      }

      if (!mounted) return;
      setState(() {
        _events = normalized;
        _isOffline = false;
        _errorMessage = null;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        if (!_hasSearch && _events.isNotEmpty) {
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
    if (_loading && _events.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_events.isEmpty && _errorMessage != null) {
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
              hintText: 'Search events...',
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
        if (_isOffline)
          Container(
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
          ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _loadCacheThenNetwork,
            child: _events.isEmpty
                ? ListView(
                    children: const [
                      SizedBox(height: 120),
                      Center(child: Text('No upcoming events.')),
                    ],
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(12),
                    itemCount: _events.length,
                    itemBuilder: (context, index) {
                      final ev = _events[index];
                      final isRegistered = ev['is_registered'] == true;
                      final regCount = ev['registration_count'] ?? 0;

                      return Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: ListTile(
                          title: Text(
                            ev['title'] as String? ?? '',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const SizedBox(height: 4),
                              Text('${ev['location']} • ${_formatDate(ev['starts_at'] as String?)}'),
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 6,
                                children: [
                                  Chip(
                                    label: Text('$regCount registered'),
                                    visualDensity: VisualDensity.compact,
                                  ),
                                  if (isRegistered)
                                    Chip(
                                      label: const Text('Registered'),
                                      backgroundColor: Theme.of(context)
                                          .colorScheme
                                          .primaryContainer,
                                      visualDensity: VisualDensity.compact,
                                    ),
                                ],
                              ),
                            ],
                          ),
                          onTap: () async {
                            await Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => EventDetailScreen(
                                  session: widget.session,
                                  initialEvent: ev,
                                ),
                              ),
                            );
                            // Refresh list when returning in case RSVP state changed.
                            _loadCacheThenNetwork();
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

/// Screen 7: Event detail page with Register / Cancel Registration actions.
class EventDetailScreen extends StatefulWidget {
  final UserSession session;
  final Map<String, dynamic> initialEvent;

  const EventDetailScreen({
    super.key,
    required this.session,
    required this.initialEvent,
  });

  @override
  State<EventDetailScreen> createState() => _EventDetailScreenState();
}

class _EventDetailScreenState extends State<EventDetailScreen> {
  late Map<String, dynamic> _event;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _event = Map<String, dynamic>.from(widget.initialEvent);
    _refreshDetail();
  }

  Future<void> _refreshDetail() async {
    try {
      final fresh = await ApiClient.get(
        '/events/${_event['id']}',
        token: widget.session.token,
      ) as Map<String, dynamic>;
      if (!mounted) return;
      setState(() => _event = fresh);
    } on ApiException {
      // Keep initial cached data if offline.
    }
  }

  /// Writes (register/cancel) require a live connection and show a clear error otherwise.
  Future<void> _toggleRegistration() async {
    final isRegistered = _event['is_registered'] == true;
    setState(() => _submitting = true);

    try {
      if (isRegistered) {
        await ApiClient.delete(
          '/events/${_event['id']}/register',
          token: widget.session.token,
        );
      } else {
        await ApiClient.post(
          '/events/${_event['id']}/register',
          token: widget.session.token,
        );
      }
      await _refreshDetail();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isRegistered ? 'Registration cancelled' : 'Registered for event',
          ),
        ),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isRegistered = _event['is_registered'] == true;
    final regCount = _event['registration_count'] ?? 0;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Event Details'),
        actions: [
          BookmarkButton(
            session: widget.session,
            itemType: 'event',
            itemId: _event['id'] as int,
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _event['title'] as String? ?? '',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                const Icon(Icons.location_on_outlined, size: 18),
                const SizedBox(width: 6),
                Expanded(child: Text(_event['location'] as String? ?? '')),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                const Icon(Icons.schedule, size: 18),
                const SizedBox(width: 6),
                Text(_formatDate(_event['starts_at'] as String?)),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: [
                Chip(label: Text('$regCount registered')),
                Chip(
                  label: Text(isRegistered ? 'You are registered' : 'Not registered'),
                ),
              ],
            ),
            const Divider(height: 28),
            Text(
              _event['description'] as String? ?? '',
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            const SizedBox(height: 28),
            if (isRegistered) ...[
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => TicketScreen(
                          session: widget.session,
                          event: _event,
                        ),
                      ),
                    );
                  },
                  icon: const Icon(Icons.qr_code),
                  label: const Text('My Ticket'),
                ),
              ),
              const SizedBox(height: 10),
            ],
            SizedBox(
              width: double.infinity,
              child: isRegistered
                  ? OutlinedButton(
                      onPressed: _submitting ? null : _toggleRegistration,
                      child: _submitting
                          ? const SizedBox(
                              height: 18,
                              width: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Cancel Registration'),
                    )
                  : FilledButton(
                      onPressed: _submitting ? null : _toggleRegistration,
                      child: _submitting
                          ? const SizedBox(
                              height: 18,
                              width: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Register'),
                    ),
            ),
          ],
        ),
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
