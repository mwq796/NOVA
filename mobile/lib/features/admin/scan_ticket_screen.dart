import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../core/api_client.dart';
import '../../core/session_storage.dart';
import '../../main.dart';

/// Admin screen: scan a ticket QR or type the code manually (Phase 7E).
///
/// Guards against rapid re-detection of the same QR code for 5 seconds so a
/// successful check-in is never immediately overwritten by a duplicate error.
class ScanTicketScreen extends StatefulWidget {
  final UserSession session;

  const ScanTicketScreen({super.key, required this.session});

  @override
  State<ScanTicketScreen> createState() => _ScanTicketScreenState();
}

class _ScanTicketScreenState extends State<ScanTicketScreen> {
  final _codeController = TextEditingController();
  final _scannerController = MobileScannerController();

  bool _processing = false;
  bool _torchOn = false;
  String? _message;
  bool _isError = false;
  String? _lastScannedCode;
  DateTime? _lastScannedAt;
  int _sessionCheckins = 0;

  @override
  void dispose() {
    _codeController.dispose();
    _scannerController.dispose();
    super.dispose();
  }

  Future<void> _checkin(String rawCode, {bool fromScanner = false}) async {
    final code = rawCode.trim();
    if (code.isEmpty || _processing) return;

    // Ignore repeat camera detections of the same QR code within 5 seconds.
    if (fromScanner &&
        _lastScannedCode == code &&
        _lastScannedAt != null &&
        DateTime.now().difference(_lastScannedAt!) <
            const Duration(seconds: 5)) {
      return;
    }

    _lastScannedCode = code;
    _lastScannedAt = DateTime.now();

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

      await HapticFeedback.mediumImpact();
      if (!mounted) return;
      setState(() {
        _isError = false;
        _sessionCheckins += 1;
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
    if (value != null) _checkin(value, fromScanner: true);
  }

  @override
  Widget build(BuildContext context) {
    final keyboardOpen = MediaQuery.of(context).viewInsets.bottom > 0;

    return SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: SizedBox(
              height: keyboardOpen ? 120 : 240,
              width: double.infinity,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  MobileScanner(
                    controller: _scannerController,
                    onDetect: _onDetect,
                    errorBuilder: (context, error) {
                      return Container(
                        color: NovaColors.slate,
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(
                              Icons.videocam_off_outlined,
                              color: NovaColors.gold,
                              size: 32,
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'Camera unavailable. Allow camera permission in settings or enter the ticket code below.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 12.5,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                  Center(
                    child: Container(
                      width: keyboardOpen ? 84 : 150,
                      height: keyboardOpen ? 84 : 150,
                      decoration: BoxDecoration(
                        border: Border.all(color: NovaColors.gold, width: 2.5),
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 8,
                    right: 8,
                    child: IconButton.filled(
                      style: IconButton.styleFrom(
                        backgroundColor: NovaColors.slate.withValues(alpha: 0.75),
                        foregroundColor: NovaColors.gold,
                      ),
                      tooltip: _torchOn ? 'Turn off flash' : 'Turn on flash',
                      icon: Icon(
                        _torchOn
                            ? Icons.flash_on_rounded
                            : Icons.flash_off_rounded,
                        size: 20,
                      ),
                      onPressed: () async {
                        await _scannerController.toggleTorch();
                        if (mounted) {
                          setState(() => _torchOn = !_torchOn);
                        }
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Point camera at ticket QR',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: NovaColors.slate.withValues(alpha: 0.65),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'Checked in: $_sessionCheckins',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: NovaColors.slate,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (_message != null)
            Container(
              padding: const EdgeInsets.all(12),
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: _isError
                    ? Theme.of(context).colorScheme.errorContainer
                    : const Color(0xFFDCFCE7),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: _isError
                      ? Theme.of(context)
                          .colorScheme
                          .error
                          .withValues(alpha: 0.4)
                      : const Color(0xFF15803D).withValues(alpha: 0.4),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    _isError
                        ? Icons.error_outline_rounded
                        : Icons.check_circle_rounded,
                    color: _isError
                        ? Theme.of(context).colorScheme.onErrorContainer
                        : const Color(0xFF166534),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _message!,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: _isError
                            ? Theme.of(context).colorScheme.onErrorContainer
                            : const Color(0xFF166534),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: _codeController,
                    autocorrect: false,
                    enableSuggestions: false,
                    textInputAction: TextInputAction.done,
                    decoration: const InputDecoration(
                      labelText: 'Manual ticket code',
                      prefixIcon: Icon(Icons.confirmation_number_outlined),
                    ),
                    onSubmitted: _checkin,
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: _processing
                        ? null
                        : () => _checkin(_codeController.text),
                    child: _processing
                        ? const SizedBox(
                            height: 18,
                            width: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: NovaColors.gold,
                            ),
                          )
                        : const Text('Check In'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
