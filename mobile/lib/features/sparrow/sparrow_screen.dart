import 'package:flutter/material.dart';

import '../../core/api_client.dart';
import '../../core/session_storage.dart';

/// Screen 8: Sparrow application screen.
///
/// - Sparrows see their approved status.
/// - Members who have already applied see their application status (pending/approved/rejected).
/// - Members who have not applied see the application form (city + motivation).
class SparrowScreen extends StatefulWidget {
  final UserSession session;

  const SparrowScreen({super.key, required this.session});

  @override
  State<SparrowScreen> createState() => _SparrowScreenState();
}

class _SparrowScreenState extends State<SparrowScreen> {
  final _formKey = GlobalKey<FormState>();
  final _cityController = TextEditingController();
  final _motivationController = TextEditingController();

  bool _loading = true;
  bool _submitting = false;
  Map<String, dynamic>? _application;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    if (widget.session.role == 'sparrow') {
      _loading = false;
    } else {
      _loadMyApplication();
    }
  }

  @override
  void dispose() {
    _cityController.dispose();
    _motivationController.dispose();
    super.dispose();
  }

  Future<void> _loadMyApplication() async {
    setState(() {
      _loading = true;
      _errorText = null;
    });

    try {
      final data = await ApiClient.get(
        '/sparrows/me',
        token: widget.session.token,
      ) as Map<String, dynamic>;
      if (!mounted) return;
      setState(() {
        _application = data;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.statusCode == 404) {
        // 404 means the member has not applied yet -> show the form.
        setState(() {
          _application = null;
          _loading = false;
        });
      } else {
        setState(() {
          _errorText = e.message;
          _loading = false;
        });
      }
    }
  }

  Future<void> _submitApplication() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _submitting = true;
      _errorText = null;
    });

    try {
      final data = await ApiClient.post(
        '/sparrows/apply',
        token: widget.session.token,
        body: {
          'city': _cityController.text.trim(),
          'motivation': _motivationController.text.trim(),
        },
      ) as Map<String, dynamic>;

      if (!mounted) return;
      setState(() {
        _application = data;
        _submitting = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sparrow application submitted!')),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorText = e.message;
        _submitting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.session.role == 'sparrow') {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.verified,
                    size: 56,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Approved Sparrow',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Your Sparrow application is approved. You can read Sparrow-only announcements in the Announcements tab.',
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_errorText != null && _application == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_errorText!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _loadMyApplication,
                icon: const Icon(Icons.refresh),
                label: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    if (_application != null) {
      final status = _application!['status'] as String? ?? 'pending';
      return RefreshIndicator(
        onRefresh: _loadMyApplication,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Your Sparrow Application',
                          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                        ),
                        Chip(label: Text(status.toUpperCase())),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text('City: ${_application!['city']}'),
                    const SizedBox(height: 8),
                    Text('Motivation: ${_application!['motivation']}'),
                    const SizedBox(height: 12),
                    if (status == 'approved')
                      const Text(
                        'Your application was approved! Please log out and log back in to refresh your Sparrow role.',
                        style: TextStyle(fontWeight: FontWeight.w500),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Apply to Become a Sparrow',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Sparrows help host local reading circles and get access to Sparrow-only announcements.',
            ),
            const SizedBox(height: 20),
            if (_errorText != null) ...[
              Text(
                _errorText!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
              const SizedBox(height: 12),
            ],
            TextFormField(
              controller: _cityController,
              decoration: const InputDecoration(
                labelText: 'City',
                border: OutlineInputBorder(),
              ),
              validator: (v) {
                if (v == null || v.trim().isEmpty) {
                  return 'City is required';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _motivationController,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: 'Motivation',
                hintText: 'Why do you want to become a Sparrow?',
                border: OutlineInputBorder(),
              ),
              validator: (v) {
                if (v == null || v.trim().isEmpty) {
                  return 'Motivation is required';
                }
                return null;
              },
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: _submitting ? null : _submitApplication,
              child: _submitting
                  ? const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Submit Application'),
            ),
          ],
        ),
      ),
    );
  }
}
