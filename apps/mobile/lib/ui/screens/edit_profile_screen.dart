import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../state/auth_controller.dart';
import '../theme.dart';
import '../widgets/glass.dart';

class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  late final TextEditingController _nameController;
  late final TextEditingController _usernameController;
  late final TextEditingController _bioController;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final profile = ref.read(authControllerProvider).profile;
    _nameController = TextEditingController(text: profile?.name ?? '');
    _usernameController = TextEditingController(text: profile?.username ?? '');
    _bioController = TextEditingController(text: profile?.bio ?? '');
  }

  @override
  void dispose() {
    _nameController.dispose();
    _usernameController.dispose();
    _bioController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final success =
        await ref.read(authControllerProvider.notifier).updateProfile(
              name: _nameController.text.trim(),
              username: _usernameController.text.trim(),
              bio: _bioController.text.trim(),
            );
    if (!mounted) return;
    setState(() => _saving = false);
    if (success) {
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile updated successfully.')),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Failed to update profile.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FlickColors.background,
      appBar: AppBar(
        backgroundColor: FlickColors.background,
        elevation: 0,
        title: const Text('Edit Profile',
            style: TextStyle(
                color: FlickColors.text,
                fontWeight: FontWeight.w900,
                fontSize: 16)),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: FlickColors.text),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: AmbientBackground(
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                GlassPanel(
                  padding: const EdgeInsets.all(20),
                  radius: 24,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('PROFILE DETAILS',
                          style: TextStyle(
                              color: FlickColors.lavenderBright,
                              fontSize: 9,
                              letterSpacing: 1.5,
                              fontWeight: FontWeight.w900)),
                      const SizedBox(height: 18),
                      TextField(
                        controller: _nameController,
                        style: const TextStyle(
                            color: FlickColors.text, fontSize: 13),
                        decoration: const InputDecoration(
                          labelText: 'Display Name',
                          labelStyle:
                              TextStyle(color: FlickColors.muted, fontSize: 12),
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: _usernameController,
                        style: const TextStyle(
                            color: FlickColors.text, fontSize: 13),
                        decoration: const InputDecoration(
                          labelText: 'Username',
                          prefixText: '@',
                          labelStyle:
                              TextStyle(color: FlickColors.muted, fontSize: 12),
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: _bioController,
                        maxLines: 3,
                        style: const TextStyle(
                            color: FlickColors.text, fontSize: 13),
                        decoration: const InputDecoration(
                          labelText: 'Bio',
                          hintText:
                              'Tell the community about your cinematic tastes...',
                          labelStyle:
                              TextStyle(color: FlickColors.muted, fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  height: 48,
                  child: ElevatedButton(
                    onPressed: _saving ? null : _save,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: FlickColors.lavender,
                      foregroundColor: FlickColors.background,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16)),
                      elevation: 0,
                    ),
                    child: _saving
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: FlickColors.background),
                          )
                        : const Text('Save Changes',
                            style: TextStyle(
                                fontWeight: FontWeight.w900, fontSize: 13)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
