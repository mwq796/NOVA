import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/api_client.dart';
import '../../core/cache_storage.dart';
import '../../core/session_storage.dart';
import '../../core/ui_widgets.dart';
import '../../main.dart';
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
      return NovaEmptyState(
        icon: Icons.cloud_off_rounded,
        title: 'Unable to load events',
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
            hintText: 'Search events...',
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
              itemCount: _events.isEmpty ? 2 : _events.length + 1,
              itemBuilder: (context, index) {
                if (index == 0) {
                  final rsvpCount =
                      _events.where((e) => e['is_registered'] == true).length;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: NovaHeroBanner(
                      eyebrow: 'Meetups & Circles',
                      title: 'Upcoming Events',
                      subtitle: rsvpCount > 0
                          ? '${_events.length} scheduled • You joined $rsvpCount'
                          : '${_events.length} scheduled gatherings near you',
                      trailing: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: NovaColors.gold.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.event_rounded,
                          color: NovaColors.gold,
                        ),
                      ),
                    ),
                  );
                }

                if (_events.isEmpty) {
                  return const Padding(
                    padding: EdgeInsets.only(top: 40),
                    child: NovaEmptyState(
                      icon: Icons.event_busy_outlined,
                      title: 'No upcoming events',
                      message: 'Check back soon for new reading meetups.',
                    ),
                  );
                }

                final ev = _events[index - 1];
                final isRegistered = ev['is_registered'] == true;
                final regCount = ev['registration_count'] ?? 0;
                final dt = DateTime.tryParse(ev['starts_at'] as String? ?? '')
                    ?.toLocal();

                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Material(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () async {
                        await Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => EventDetailScreen(
                              session: widget.session,
                              initialEvent: ev,
                            ),
                          ),
                        );
                        _loadCacheThenNetwork();
                      },
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: isRegistered
                                ? NovaColors.gold.withValues(alpha: 0.65)
                                : NovaColors.border,
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _DateBlock(date: dt),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    ev['title'] as String? ?? '',
                                    style: const TextStyle(
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.bold,
                                      color: NovaColors.slate,
                                      height: 1.25,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Row(
                                    children: [
                                      Icon(
                                        Icons.location_on_outlined,
                                        size: 14,
                                        color: NovaColors.slate
                                            .withValues(alpha: 0.55),
                                      ),
                                      const SizedBox(width: 4),
                                      Expanded(
                                        child: Text(
                                          ev['location'] as String? ?? '',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            color: NovaColors.slate
                                                .withValues(alpha: 0.72),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Row(
                                    children: [
                                      Icon(
                                        Icons.schedule_rounded,
                                        size: 14,
                                        color: NovaColors.slate
                                            .withValues(alpha: 0.55),
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        _formatTime(dt),
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          color: NovaColors.slate
                                              .withValues(alpha: 0.72),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 6,
                                    children: [
                                      NovaBadge(
                                        label: '$regCount going',
                                        icon: Icons.people_outline_rounded,
                                      ),
                                      if (isRegistered)
                                        const NovaBadge(
                                          label: 'REGISTERED',
                                          icon: Icons.check_circle_rounded,
                                          dark: true,
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.only(top: 18),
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
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

class _DateBlock extends StatelessWidget {
  final DateTime? date;

  const _DateBlock({required this.date});

  @override
  Widget build(BuildContext context) {
    const months = [
      'JAN', 'FEB', 'MAR', 'APR', 'MAY', 'JUN',
      'JUL', 'AUG', 'SEP', 'OCT', 'NOV', 'DEC',
    ];
    final month = date != null ? months[date!.month - 1] : '--';
    final day = date != null ? date!.day.toString().padLeft(2, '0') : '--';

    return Container(
      width: 56,
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        color: NovaColors.slate,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: NovaColors.gold.withValues(alpha: 0.4)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            month,
            style: const TextStyle(
              color: NovaColors.gold,
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.0,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            day,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.bold,
              height: 1.05,
            ),
          ),
        ],
      ),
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
    if (isRegistered) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Cancel registration?'),
          content: Text(
            'Cancel your registration for "${_event['title'] ?? 'this event'}"? Your QR ticket will be removed.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Keep Ticket'),
            ),
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                foregroundColor: Theme.of(ctx).colorScheme.error,
                side: BorderSide(color: Theme.of(ctx).colorScheme.error),
              ),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Cancel Registration'),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
    }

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
    final dt = DateTime.tryParse(_event['starts_at'] as String? ?? '')
        ?.toLocal();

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
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: NovaColors.slate,
                borderRadius: BorderRadius.circular(16),
                border:
                    Border.all(color: NovaColors.gold.withValues(alpha: 0.35)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _DateBlock(date: dt),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _event['title'] as String? ?? '',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            height: 1.25,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            NovaBadge(
                              label: '$regCount registered',
                              icon: Icons.people_outline_rounded,
                              goldTint: false,
                            ),
                            if (isRegistered)
                              const NovaBadge(
                                label: 'YOU ARE GOING',
                                icon: Icons.check_circle_rounded,
                                goldTint: true,
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.location_on_outlined,
                          size: 20,
                          color: NovaColors.slate,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            _event['location'] as String? ?? '',
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w500,
                              color: NovaColors.slate,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 22, color: NovaColors.border),
                    Row(
                      children: [
                        const Icon(
                          Icons.schedule_rounded,
                          size: 20,
                          color: NovaColors.slate,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            _formatDate(_event['starts_at'] as String?),
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w500,
                              color: NovaColors.slate,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'ABOUT THIS EVENT',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.2,
                        color: NovaColors.gold,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      _event['description'] as String? ?? '',
                      style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                            color: NovaColors.slate,
                            height: 1.6,
                          ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            if (isRegistered) ...[
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: NovaColors.slate,
                  side: const BorderSide(color: NovaColors.slate),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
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
                icon: const Icon(Icons.qr_code_rounded),
                label: const Text('View My QR Ticket'),
              ),
              const SizedBox(height: 10),
            ],
            isRegistered
                ? OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    onPressed: _submitting ? null : _toggleRegistration,
                    child: _submitting
                        ? const SizedBox(
                            height: 18,
                            width: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Cancel Registration'),
                  )
                : FilledButton.icon(
                    onPressed: _submitting ? null : _toggleRegistration,
                    icon: const Icon(Icons.how_to_reg_rounded, size: 18),
                    label: _submitting
                        ? const SizedBox(
                            height: 18,
                            width: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: NovaColors.gold,
                            ),
                          )
                        : const Text('Register for Event'),
                  ),
          ],
        ),
      ),
    );
  }
}

String _formatDate(String? iso) => formatHumanDate(iso);

String _formatTime(DateTime? dt) {
  if (dt == null) return '';
  final period = dt.hour >= 12 ? 'PM' : 'AM';
  final hour12 = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
  final min = dt.minute.toString().padLeft(2, '0');
  return '$hour12:$min $period';
}
