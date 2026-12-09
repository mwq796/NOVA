import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../core/api_client.dart';
import '../../core/session_storage.dart';

/// Admin screen: scan a ticket QR or type the code manually (Phase 7E).
class ScanTicketScreen extends StatefulWidget {
  final UserSession session;

  const ScanTicketScreen({super.key, required this.session});

  @override
  State<ScanTicketScreen> createState() => _ScanTicketScreenState();
}

class _ScanTicketScreenState extends State<ScanTicketScreen> {
  final _codeController = TextEditingController();
  bool _processing = false;
  String? _message;
  bool _isError = false;

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _checkin(String rawCode) async {
    final code = rawCode.trim();
    if (code.isEmpty || _processing) return;

    setState(() {
      _processing = true;
      _message = null;
    });

    try {
      final data = await ApiClient.post(
        '/events/checkin',
        token: widget.session.token,
        body: {'ticket_code': code},
      ) as Map<String, dynamic>;

      if (!mounted) return;
      setState(() {
        _isError = false;
        _message =
            '${data['attendee_name']} checked in for ${data['event_title']}.';
      });
      _codeController.clear();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _isError = true;
        _message = e.message;
      });
    } finally {
      if (mounted) setState(() => _processing = false);
    }
  }

  void _onDetect(BarcodeCapture capture) {
    final value = capture.barcodes.firstOrNull?.rawValue;
    if (value != null) _checkin(value);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SizedBox(
          height: 240,
          width: double.infinity,
          child: MobileScanner(onDetect: _onDetect),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_message != null)
                Container(
                  padding: const EdgeInsets.all(10),
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: _isError
                        ? Theme.of(context).colorScheme.errorContainer
                        : Theme.of(context).colorScheme.secondaryContainer,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(_message!),
                ),
              TextField(
                controller: _codeController,
                decoration: const InputDecoration(
                  labelText: 'Ticket code',
                  border: OutlineInputBorder(),
                ),
                onSubmitted: _checkin,
              ),
              const SizedBox(height: 10),
              FilledButton(
                onPressed:
                    _processing ? null : () => _checkin(_codeController.text),
                child: _processing
                    ? const SizedBox(
                        height: 18,
                        width: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Check In'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
