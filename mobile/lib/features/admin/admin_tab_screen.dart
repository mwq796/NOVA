import 'package:flutter/material.dart';

import '../../core/api_client.dart';
import '../../core/session_storage.dart';
import '../../core/ui_widgets.dart';
import '../../main.dart';
import 'scan_ticket_screen.dart';

/// Screen 10: Admin tab for creating announcements, creating events,
/// reviewing sparrow applications, and scanning event tickets.
///
/// Uses [IndexedStack] so switching sections preserves typed form content.
class AdminTabScreen extends StatefulWidget {
  final UserSession session;

  const AdminTabScreen({super.key, required this.session});

  @override
  State<AdminTabScreen> createState() => _AdminTabScreenState();
}

class _AdminTabScreenState extends State<AdminTabScreen> {
  int _section = 0;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
          child: SegmentedButton<int>(
            showSelectedIcon: false,
            style: SegmentedButton.styleFrom(
              visualDensity: VisualDensity.compact,
              selectedBackgroundColor: NovaColors.slate,
              selectedForegroundColor: NovaColors.gold,
            ),
            segments: const [
              ButtonSegment(value: 0, label: Text('News')),
              ButtonSegment(value: 1, label: Text('Event')),
              ButtonSegment(value: 2, label: Text('Sparrows')),
              ButtonSegment(value: 3, label: Text('Scan')),
            ],
            selected: {_section},
            onSelectionChanged: (sel) => setState(() => _section = sel.first),
          ),
        ),
        Expanded(
          child: IndexedStack(
            index: _section,
            children: [
              _CreateAnnouncementForm(token: widget.session.token),
              _CreateEventForm(token: widget.session.token),
              _ReviewApplicationsList(token: widget.session.token),
              ScanTicketScreen(session: widget.session),
            ],
          ),
        ),
      ],
    );
  }
}

class _CreateAnnouncementForm extends StatefulWidget {
  final String token;
  const _CreateAnnouncementForm({required this.token});

  @override
  State<_CreateAnnouncementForm> createState() =>
      _CreateAnnouncementFormState();
}

class _CreateAnnouncementFormState extends State<_CreateAnnouncementForm> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _bodyController = TextEditingController();
  String _audience = 'everyone';
  bool _isPinned = false;
  bool _submitting = false;

  @override
  void dispose() {
    _titleController.dispose();
    _bodyController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _submitting = true);

    try {
      await ApiClient.post(
        '/announcements',
        token: widget.token,
        body: {
          'title': _titleController.text.trim(),
          'body': _bodyController.text.trim(),
          'audience': _audience,
          'is_pinned': _isPinned,
        },
      );
      if (!mounted) return;
      _titleController.clear();
      _bodyController.clear();
      setState(() {
        _audience = 'everyone';
        _isPinned = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Announcement published!')),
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
    return SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.all(16),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  controller: _titleController,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Announcement Title',
                  ),
                  validator: (v) => v == null || v.trim().isEmpty
                      ? 'Title is required'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _bodyController,
                  minLines: 4,
                  maxLines: null,
                  decoration: const InputDecoration(
                    labelText: 'Body',
                    alignLabelWithHint: true,
                  ),
                  validator: (v) => v == null || v.trim().isEmpty
                      ? 'Body is required'
                      : null,
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _audience,
                  decoration: const InputDecoration(
                    labelText: 'Audience',
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: 'everyone',
                      child: Text('Everyone'),
                    ),
                    DropdownMenuItem(
                      value: 'sparrow',
                      child: Text('Sparrow only'),
                    ),
                  ],
                  onChanged: (v) => setState(() => _audience = v ?? 'everyone'),
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Pin to top'),
                  value: _isPinned,
                  onChanged: (v) => setState(() => _isPinned = v ?? false),
                ),
                const SizedBox(height: 8),
                FilledButton(
                  onPressed: _submitting ? null : _submit,
                  child: _submitting
                      ? const SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: NovaColors.gold,
                          ),
                        )
                      : const Text('Publish Announcement'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CreateEventForm extends StatefulWidget {
  final String token;
  const _CreateEventForm({required this.token});

  @override
  State<_CreateEventForm> createState() => _CreateEventFormState();
}

class _CreateEventFormState extends State<_CreateEventForm> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descController = TextEditingController();
  final _locationController = TextEditingController();
  DateTime _startsAt = DateTime.now().add(const Duration(days: 3));
  String? _dateError;
  bool _submitting = false;

  @override
  void dispose() {
    _titleController.dispose();
    _descController.dispose();
    _locationController.dispose();
    super.dispose();
  }

  Future<void> _pickDateTime() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: _startsAt.isAfter(now) ? _startsAt : now,
      firstDate: now,
      lastDate: now.add(const Duration(days: 365)),
    );
    if (date == null || !mounted) return;

    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_startsAt),
    );
    if (time == null || !mounted) return;

    final picked = DateTime(
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
    );

    setState(() {
      _startsAt = picked;
      _dateError =
          picked.isAfter(DateTime.now()) ? null : 'Choose a future date and time.';
    });
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (!_startsAt.isAfter(DateTime.now())) {
      setState(() => _dateError = 'Event start time must be in the future.');
      return;
    }

    setState(() {
      _dateError = null;
      _submitting = true;
    });

    try {
      await ApiClient.post(
        '/events',
        token: widget.token,
        body: {
          'title': _titleController.text.trim(),
          'description': _descController.text.trim(),
          'location': _locationController.text.trim(),
          'starts_at': _startsAt.toUtc().toIso8601String(),
        },
      );
      if (!mounted) return;
      _titleController.clear();
      _descController.clear();
      _locationController.clear();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Event created!')),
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
    final formatted = formatHumanDate(_startsAt.toIso8601String());

    return SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.all(16),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  controller: _titleController,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Event Title',
                  ),
                  validator: (v) => v == null || v.trim().isEmpty
                      ? 'Title is required'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _descController,
                  minLines: 3,
                  maxLines: null,
                  decoration: const InputDecoration(
                    labelText: 'Description',
                    alignLabelWithHint: true,
                  ),
                  validator: (v) => v == null || v.trim().isEmpty
                      ? 'Description is required'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _locationController,
                  textInputAction: TextInputAction.done,
                  decoration: const InputDecoration(
                    labelText: 'Location',
                  ),
                  validator: (v) => v == null || v.trim().isEmpty
                      ? 'Location is required'
                      : null,
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _pickDateTime,
                  icon: const Icon(Icons.calendar_today_outlined, size: 18),
                  label: Text('Starts: $formatted'),
                ),
                if (_dateError != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    _dateError!,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _submitting ? null : _submit,
                  child: _submitting
                      ? const SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: NovaColors.gold,
                          ),
                        )
                      : const Text('Create Event'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ReviewApplicationsList extends StatefulWidget {
  final String token;
  const _ReviewApplicationsList({required this.token});

  @override
  State<_ReviewApplicationsList> createState() =>
      _ReviewApplicationsListState();
}

class _ReviewApplicationsListState extends State<_ReviewApplicationsList> {
  List<Map<String, dynamic>> _apps = [];
  bool _loading = true;
  String? _errorText;
  final Set<int> _busyIds = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _errorText = null;
    });

    try {
      final data = await ApiClient.get(
        '/sparrows/applications',
        token: widget.token,
      ) as List<dynamic>;
      final list = data.cast<Map<String, dynamic>>();
      // Show pending applications first so admins see work waiting immediately.
      list.sort((a, b) {
        final ap = a['status'] == 'pending' ? 0 : 1;
        final bp = b['status'] == 'pending' ? 0 : 1;
        return ap.compareTo(bp);
      });
      if (!mounted) return;
      setState(() {
        _apps = list;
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

  Future<void> _decide(int id, String action, {String? note}) async {
    if (_busyIds.contains(id)) return;
    setState(() => _busyIds.add(id));

    try {
      final body = note != null && note.trim().isNotEmpty
          ? {'reviewer_note': note.trim()}
          : null;
      await ApiClient.post(
        '/sparrows/applications/$id/$action',
        token: widget.token,
        body: body,
      );
      if (!mounted) return;
      setState(() {
        final idx = _apps.indexWhere((a) => a['id'] == id);
        if (idx != -1) {
          _apps[idx] = {
            ..._apps[idx],
            'status': action == 'approve' ? 'approved' : 'rejected',
          };
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            action == 'approve'
                ? 'Application approved!'
                : 'Application rejected.',
          ),
        ),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } finally {
      if (mounted) setState(() => _busyIds.remove(id));
    }
  }

  Future<void> _confirmReject(int id, String applicant) async {
    final noteCtrl = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reject application?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Reject Sparrow application from $applicant?'),
            const SizedBox(height: 12),
            TextField(
              controller: noteCtrl,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Optional note',
                alignLabelWithHint: true,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              foregroundColor: Theme.of(ctx).colorScheme.error,
              side: BorderSide(color: Theme.of(ctx).colorScheme.error),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Reject'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await _decide(id, 'reject', note: noteCtrl.text);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_errorText != null) {
      return NovaEmptyState(
        icon: Icons.cloud_off_rounded,
        title: 'Unable to load applications',
        message: _errorText!,
        onRetry: _load,
      );
    }
    if (_apps.isEmpty) {
      return RefreshIndicator(
        color: NovaColors.gold,
        backgroundColor: NovaColors.slate,
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: const [
            SizedBox(height: 100),
            NovaEmptyState(
              icon: Icons.inbox_outlined,
              title: 'No sparrow applications yet',
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      color: NovaColors.gold,
      backgroundColor: NovaColors.slate,
      onRefresh: _load,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _apps.length,
        itemBuilder: (context, index) {
          final app = _apps[index];
          final status = app['status'] as String? ?? 'pending';
          final id = app['id'] as int;
          final applicant = app['applicant_name'] as String? ??
              'User #${app['user_id']}';
          final busy = _busyIds.contains(id);

          return Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          applicant,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: NovaColors.slate,
                          ),
                        ),
                      ),
                      NovaBadge(
                        label: status.toUpperCase(),
                        goldTint: status == 'pending',
                        dark: status == 'approved',
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'City: ${app['city']}',
                    style: TextStyle(
                      fontSize: 13,
                      color: NovaColors.slate.withValues(alpha: 0.7),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${app['motivation']}',
                    style: const TextStyle(
                      fontSize: 13.5,
                      color: NovaColors.slate,
                      height: 1.45,
                    ),
                  ),
                  if (status == 'pending') ...[
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        FilledButton(
                          onPressed: busy ? null : () => _decide(id, 'approve'),
                          child: busy
                              ? const SizedBox(
                                  height: 16,
                                  width: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: NovaColors.gold,
                                  ),
                                )
                              : const Text('Approve'),
                        ),
                        const SizedBox(width: 10),
                        OutlinedButton(
                          onPressed:
                              busy ? null : () => _confirmReject(id, applicant),
                          child: const Text('Reject'),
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
    );
  }
}
