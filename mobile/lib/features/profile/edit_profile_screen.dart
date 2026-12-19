import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../core/api_client.dart';
import '../../core/config.dart';
import '../../core/session_storage.dart';
import '../../main.dart';

/// Resolves a backend relative avatar path (e.g. `/api/auth/avatars/x.jpg`)
/// to a full URL using [AppConfig.apiBaseUrl].
String? resolveAvatarUrl(String? avatarUrl) {
  if (avatarUrl == null || avatarUrl.isEmpty) return null;
  if (avatarUrl.startsWith('http://') || avatarUrl.startsWith('https://')) {
    return avatarUrl;
  }
  final base = AppConfig.apiBaseUrl;
  final origin = base.endsWith('/api')
      ? base.substring(0, base.length - 4)
      : base;
  return '$origin$avatarUrl';
}

/// Edit the logged-in user's name, phone number, city, and profile picture.
class EditProfileScreen extends StatefulWidget {
  final UserSession session;
  final String currentName;
  final String currentCity;
  final String currentPhone;
  final String? currentAvatarUrl;

  const EditProfileScreen({
    super.key,
    required this.session,
    required this.currentName,
    required this.currentCity,
    this.currentPhone = '',
    this.currentAvatarUrl,
  });

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  late final TextEditingController _cityController;

  Uint8List? _pickedImageBytes;
  String? _pickedImageName;
  bool _removeAvatar = false;
  bool _saving = false;

  static const _allowedImageExts = ['jpg', 'jpeg', 'png', 'webp'];

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.currentName);
    _phoneController = TextEditingController(text: widget.currentPhone);
    _cityController = TextEditingController(text: widget.currentCity);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _cityController.dispose();
    super.dispose();
  }

  Future<void> _pickAvatar() async {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: _allowedImageExts,
    );
    if (file == null) return;

    final lower = file.name.toLowerCase();
    final valid = _allowedImageExts.any((ext) => lower.endsWith('.$ext'));
    if (!valid) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Only JPG, PNG, and WEBP images are allowed.'),
        ),
      );
      return;
    }

    final bytes = await file.readAsBytes();
    if (!mounted) return;
    setState(() {
      _pickedImageBytes = bytes;
      _pickedImageName = file.name;
      _removeAvatar = false;
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);

    try {
      await ApiClient.patch(
        '/auth/me',
        token: widget.session.token,
        body: {
          'full_name': _nameController.text.trim(),
          'phone': _phoneController.text.trim(),
          'city': _cityController.text.trim(),
        },
      );

      if (_pickedImageBytes != null && _pickedImageName != null) {
        await ApiClient.postMultipart(
          '/auth/me/avatar',
          fieldName: 'file',
          filename: _pickedImageName!,
          bytes: _pickedImageBytes,
          token: widget.session.token,
        );
      } else if (_removeAvatar && widget.currentAvatarUrl != null) {
        await ApiClient.delete(
          '/auth/me/avatar',
          token: widget.session.token,
        );
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile updated')),
      );
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final fullAvatarUrl =
        _removeAvatar ? null : resolveAvatarUrl(widget.currentAvatarUrl);
    final hasAnyAvatar = _pickedImageBytes != null || fullAvatarUrl != null;
    final initial = _nameController.text.trim().isNotEmpty
        ? _nameController.text.trim()[0].toUpperCase()
        : '?';

    return Scaffold(
      appBar: AppBar(title: const Text('Edit Profile')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'ACCOUNT DETAILS',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.2,
                      color: NovaColors.gold,
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Profile picture picker
                  Center(
                    child: Column(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: NovaColors.gold,
                              width: 2,
                            ),
                          ),
                          child: CircleAvatar(
                            radius: 40,
                            backgroundColor: NovaColors.slate,
                            backgroundImage: _pickedImageBytes != null
                                ? MemoryImage(_pickedImageBytes!)
                                : (fullAvatarUrl != null
                                    ? NetworkImage(fullAvatarUrl)
                                        as ImageProvider
                                    : null),
                            child: !hasAnyAvatar
                                ? Text(
                                    initial,
                                    style: const TextStyle(
                                      fontSize: 30,
                                      fontWeight: FontWeight.bold,
                                      color: NovaColors.gold,
                                    ),
                                  )
                                : null,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          alignment: WrapAlignment.center,
                          children: [
                            OutlinedButton.icon(
                              onPressed: _saving ? null : _pickAvatar,
                              icon: const Icon(Icons.photo_camera_outlined,
                                  size: 18),
                              label: Text(
                                hasAnyAvatar ? 'Change Photo' : 'Add Photo',
                              ),
                            ),
                            if (hasAnyAvatar)
                              TextButton(
                                onPressed: _saving
                                    ? null
                                    : () => setState(() {
                                          _pickedImageBytes = null;
                                          _pickedImageName = null;
                                          _removeAvatar = true;
                                        }),
                                child: const Text('Remove'),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),

                  TextFormField(
                    controller: _nameController,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Full name',
                      prefixIcon: Icon(Icons.person_outline_rounded),
                    ),
                    validator: (v) => v == null || v.trim().isEmpty
                        ? 'Name is required'
                        : null,
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _phoneController,
                    keyboardType: TextInputType.phone,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Phone number',
                      hintText: '+92 300 1234567',
                      prefixIcon: Icon(Icons.phone_outlined),
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _cityController,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.done,
                    decoration: const InputDecoration(
                      labelText: 'City',
                      prefixIcon: Icon(Icons.location_city_outlined),
                    ),
                  ),
                  const SizedBox(height: 22),
                  FilledButton(
                    onPressed: _saving ? null : _save,
                    child: _saving
                        ? const SizedBox(
                            height: 18,
                            width: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: NovaColors.gold,
                            ),
                          )
                        : const Text('Save Changes'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
