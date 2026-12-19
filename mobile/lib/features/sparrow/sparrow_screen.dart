import 'package:flutter/material.dart';

import '../../core/api_client.dart';
import '../../core/session_storage.dart';
import '../../core/ui_widgets.dart';
import '../../main.dart';
import '../auth/auth_service.dart';

/// Screen 8: Sparrow application screen.
///
/// - Sparrows see their approved status and benefits.
/// - Members who have already applied see their status (pending/approved/rejected).
/// - Members who have not applied see the program overview and application form.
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
      if (data['status'] == 'approved' && widget.session.role != 'sparrow') {
        await AuthService.refreshMe(widget.session);
      }
      if (!mounted) return;
      setState(() {
        _application = data;
        if (data['status'] == 'rejected') {
          _cityController.text = data['city'] as String? ?? '';
          _motivationController.text = data['motivation'] as String? ?? '';
        }
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.statusCode == 404) {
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
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          NovaHeroBanner(
            eyebrow: 'Verified Volunteer',
            title: 'Approved Sparrow',
            subtitle: 'Thank you for leading reading circles in your city.',
            trailing: Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: NovaColors.gold.withValues(alpha: 0.16),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.verified_rounded,
                color: NovaColors.gold,
                size: 28,
              ),
            ),
          ),
          const SizedBox(height: 14),
          const _BenefitsCard(),
        ],
      );
    }

    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_errorText != null && _application == null) {
      return NovaEmptyState(
        icon: Icons.cloud_off_rounded,
        title: 'Unable to load application',
        message: _errorText!,
        onRetry: _loadMyApplication,
      );
    }

    if (_application != null) {
      final status = _application!['status'] as String? ?? 'pending';
      return RefreshIndicator(
        color: NovaColors.gold,
        backgroundColor: NovaColors.slate,
        onRefresh: _loadMyApplication,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            NovaHeroBanner(
              eyebrow: 'Sparrow Program',
              title: 'Application ${status[0].toUpperCase()}${status.substring(1)}',
              subtitle: status == 'approved'
                  ? 'Log out and back in to unlock your Sparrow role.'
                  : status == 'rejected'
                      ? 'Your application was reviewed by an admin.'
                      : 'An admin is reviewing your submission.',
              trailing: NovaBadge(
                label: status.toUpperCase(),
                goldTint: true,
              ),
            ),
            const SizedBox(height: 14),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.location_city_outlined,
                          size: 18,
                          color: NovaColors.slate,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          _application!['city'] as String? ?? '',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: NovaColors.slate,
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 24, color: NovaColors.border),
                    const Text(
                      'MOTIVATION',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.2,
                        color: NovaColors.gold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _application!['motivation'] as String? ?? '',
                      style: const TextStyle(
                        fontSize: 14,
                        color: NovaColors.slate,
                        height: 1.55,
                      ),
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
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const NovaHeroBanner(
            eyebrow: 'Join the Volunteers',
            title: 'Become a Sparrow',
            subtitle: 'Host local reading circles and share articles.',
            trailing: Icon(
              Icons.volunteer_activism_rounded,
              color: NovaColors.gold,
              size: 32,
            ),
          ),
          const SizedBox(height: 14),
          const _BenefitsCard(),
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Application Form',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: NovaColors.slate,
                      ),
                    ),
                    const SizedBox(height: 14),
                    if (_errorText != null) ...[
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.errorContainer,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          _errorText!,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.onErrorContainer,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    TextFormField(
                      controller: _cityController,
                      decoration: const InputDecoration(
                        labelText: 'City',
                        prefixIcon: Icon(Icons.location_city_outlined),
                        border: OutlineInputBorder(),
                      ),
                      validator: (v) => v == null || v.trim().isEmpty
                          ? 'City is required'
                          : null,
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _motivationController,
                      minLines: 4,
                      maxLines: null,
                      decoration: const InputDecoration(
                        labelText: 'Motivation',
                        hintText: 'Why do you want to become a Sparrow?',
                        helperText: '2-3 sentences about your reading circle plans',
                        alignLabelWithHint: true,
                      ),
                      validator: (v) => v == null || v.trim().isEmpty
                          ? 'Motivation is required'
                          : null,
                    ),
                    const SizedBox(height: 18),
                    FilledButton.icon(
                      onPressed: _submitting ? null : _submitApplication,
                      icon: const Icon(Icons.send_rounded, size: 18),
                      label: _submitting
                          ? const SizedBox(
                              height: 18,
                              width: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: NovaColors.gold,
                              ),
                            )
                          : const Text('Submit Application'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BenefitsCard extends StatelessWidget {
  const _BenefitsCard();

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: const [
            Text(
              'SPARROW PERKS',
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.2,
                color: NovaColors.gold,
              ),
            ),
            SizedBox(height: 12),
            _BenefitRow(
              icon: Icons.star_rounded,
              title: 'Sparrow-only announcements',
              subtitle: 'Receive host updates and coordination calls.',
            ),
            SizedBox(height: 10),
            _BenefitRow(
              icon: Icons.edit_note_rounded,
              title: 'Publish community articles',
              subtitle: 'Submit articles with DOC, DOCX, or PDF attachments.',
            ),
            SizedBox(height: 10),
            _BenefitRow(
              icon: Icons.groups_rounded,
              title: 'Lead reading circles',
              subtitle: 'Grow NOVA reading culture in your city.',
            ),
          ],
        ),
      ),
    );
  }
}

class _BenefitRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;

  const _BenefitRow({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: NovaColors.gold.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 18, color: NovaColors.slate),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: NovaColors.slate,
                ),
              ),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 12.5,
                  color: NovaColors.slate.withValues(alpha: 0.65),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
