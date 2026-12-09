import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/api_client.dart';
import '../../core/session_storage.dart';

/// Shows the logged-in user's QR ticket for an event (Phase 7E).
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
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadTicket();
  }

  Future<void> _loadTicket() async {
    try {
      final data = await ApiClient.get(
        '/events/${widget.event['id']}/my-ticket',
        token: widget.session.token,
      ) as Map<String, dynamic>;
      if (!mounted) return;
      setState(() {
        _ticketCode = data['ticket_code'] as String?;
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('My Ticket')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _errorText != null
              ? Center(child: Text(_errorText!))
              : Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          widget.event['title'] as String? ?? '',
                          style: Theme.of(context)
                              .textTheme
                              .titleLarge
                              ?.copyWith(fontWeight: FontWeight.bold),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 20),
                        QrImageView(
                          data: _ticketCode!,
                          version: QrVersions.auto,
                          size: 240,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          _ticketCode!,
                          style: const TextStyle(fontFamily: 'monospace'),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Show this code to the admin at the entrance.',
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                ),
    );
  }
}
