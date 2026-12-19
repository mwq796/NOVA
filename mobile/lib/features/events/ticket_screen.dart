import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/api_client.dart';
import '../../core/cache_storage.dart';
import '../../core/session_storage.dart';
import '../../core/ui_widgets.dart';
import '../../main.dart';

/// Shows the logged-in user's QR ticket styled like an event pass (Phase 7E).
///
/// Caches the ticket code per `(userId, eventId)` so the QR code still works
/// offline at the venue entrance.
class TicketScreen extends StatefulWidget {
  final UserSession session;
  final Map<String, dynamic> event;

  const TicketScreen({
    super.key,
    required this.session,
    required this.event,
  });

  @override
  State<TicketScreen> createState() => _TicketScreenState();
}

class _TicketScreenState extends State<TicketScreen> {
  String? _ticketCode;
  String? _errorText;
  bool _isOffline = false;
  bool _loading = true;

  int get _eventId => widget.event['id'] as int;

  @override
  void initState() {
    super.initState();
    _loadTicket();
  }

  Future<void> _loadTicket() async {
    setState(() {
      _loading = true;
      _errorText = null;
    });

    final cached =
        await CacheStorage.readTicket(widget.session.userId, _eventId);
    if (cached != null && cached.isNotEmpty && mounted) {
      setState(() {
        _ticketCode = cached;
        _loading = false;
      });
    }

    try {
      final data = await ApiClient.get(
        '/events/$_eventId/my-ticket',
        token: widget.session.token,
      ) as Map<String, dynamic>;
      final code = data['ticket_code']?.toString().trim();
      if (code == null || code.isEmpty) {
        if (!mounted) return;
        setState(() {
          _loading = false;
          if (_ticketCode == null) {
            _errorText = 'Ticket code is not available yet. Please retry.';
          }
        });
        return;
      }

      await CacheStorage.saveTicket(widget.session.userId, _eventId, code);
      if (!mounted) return;
      setState(() {
        _ticketCode = code;
        _isOffline = false;
        _errorText = null;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        if (_ticketCode != null) {
          _isOffline = true;
          _errorText = null;
        } else {
          _errorText = e.message;
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final code = _ticketCode;
    final dateText = formatHumanDate(widget.event['starts_at'] as String?);
    final location = widget.event['location'] as String? ?? '';

    return Scaffold(
      appBar: AppBar(title: const Text('My Ticket')),
      body: Column(
        children: [
          if (_isOffline) const NovaOfflineBanner(),
          Expanded(
            child: _loading && code == null
                ? const Center(child: CircularProgressIndicator())
                : code == null
                    ? NovaEmptyState(
                        icon: Icons.confirmation_number_outlined,
                        title: 'Ticket unavailable',
                        message: _errorText ?? 'Could not load your ticket.',
                        onRetry: _loadTicket,
                      )
                    : Center(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(20),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 380),
                            child: Card(
                              clipBehavior: Clip.antiAlias,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: double.infinity,
                                    color: NovaColors.slate,
                                    padding: const EdgeInsets.all(20),
                                    child: Column(
                                      children: [
                                        const Text(
                                          'NOVA EVENT PASS',
                                          style: TextStyle(
                                            color: NovaColors.gold,
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            letterSpacing: 1.8,
                                          ),
                                        ),
                                        const SizedBox(height: 8),
                                        Text(
                                          widget.event['title'] as String? ??
                                              '',
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 19,
                                            fontWeight: FontWeight.bold,
                                            height: 1.25,
                                          ),
                                          textAlign: TextAlign.center,
                                        ),
                                        if (dateText.isNotEmpty ||
                                            location.isNotEmpty) ...[
                                          const SizedBox(height: 10),
                                          if (dateText.isNotEmpty)
                                            Text(
                                              dateText,
                                              style: TextStyle(
                                                color: Colors.white
                                                    .withValues(alpha: 0.8),
                                                fontSize: 12.5,
                                              ),
                                            ),
                                          if (location.isNotEmpty)
                                            Text(
                                              location,
                                              textAlign: TextAlign.center,
                                              style: TextStyle(
                                                color: Colors.white
                                                    .withValues(alpha: 0.72),
                                                fontSize: 12.5,
                                              ),
                                            ),
                                        ],
                                      ],
                                    ),
                                  ),
                                  const ColoredBox(
                                    color: NovaColors.gold,
                                    child: SizedBox(
                                      height: 2,
                                      width: double.infinity,
                                    ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.all(24),
                                    child: Column(
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.all(14),
                                          decoration: BoxDecoration(
                                            color: Colors.white,
                                            borderRadius:
                                                BorderRadius.circular(14),
                                            border: Border.all(
                                              color: NovaColors.border,
                                            ),
                                          ),
                                          child: QrImageView(
                                            data: code,
                                            version: QrVersions.auto,
                                            size: 210,
                                          ),
                                        ),
                                        const SizedBox(height: 16),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                            vertical: 8,
                                          ),
                                          decoration: BoxDecoration(
                                            color: NovaColors.paper,
                                            borderRadius:
                                                BorderRadius.circular(8),
                                            border: Border.all(
                                              color: NovaColors.border,
                                            ),
                                          ),
                                          child: SelectableText(
                                            code,
                                            style: const TextStyle(
                                              fontFamily: 'monospace',
                                              fontSize: 12,
                                              color: NovaColors.slate,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 12),
                                        Text(
                                          'Show this QR pass to the admin at the entrance.',
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            fontSize: 13,
                                            color: NovaColors.slate
                                                .withValues(alpha: 0.65),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
          ),
        ],
      ),
    );
  }
}
