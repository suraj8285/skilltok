import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'dart:ui';
import '../../core/controllers/auth_controller.dart';
import '../../core/controllers/theme_controller.dart';
import 'dart:io';
import 'package:image_picker/image_picker.dart';
import 'package:get/get.dart';

class _EPColors {
  static bool get _isDark {
    return Get.isRegistered<ThemeController>()
        ? ThemeController.to.isDarkMode.value
        : true;
  }

  static Color get bg => _isDark ? const Color(0xFF0A0A0A) : Colors.white;
  static Color get surface => _isDark ? const Color(0xFF141416) : Colors.white;
  static Color get cardBorder =>
      _isDark ? const Color(0x17FFFFFF) : Colors.grey.shade300;

  static const accent = Color(0xff00F5A0);
  static const accent2 = Color(0xff00D9F5);
  static const danger = Color(0xFFFF4C6A);

  static const gradientPrimary = LinearGradient(
    colors: [accent, accent2],
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
  );

  static const gradientAvatar = LinearGradient(
    colors: [accent, accent2],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static Color get textPrimary =>
      _isDark ? CupertinoColors.white : Colors.black;
  static Color get textSecondary =>
      _isDark ? CupertinoColors.systemGrey : Colors.grey.shade800;
  static Color get textTertiary =>
      _isDark ? CupertinoColors.systemGrey2 : Colors.grey.shade600;
}

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen>
    with SingleTickerProviderStateMixin {
  final _nameController = TextEditingController();
  final _linksController = TextEditingController();
  final _usernameController = TextEditingController();
  final _pronounsController = TextEditingController();
  final _bioController = TextEditingController();

  String _gender = 'Other';
  String? _musicTitle;
  bool _isCreatorAccount = false;

  final _authController = Get.find<AuthController>();
  File? _pickedAvatar;
  final _picker = ImagePicker();
  bool _isUploadingAvatar = false;
  bool _isLoadingProfile = true;
  bool _isSaving = false;
  List<int> _selectedInterestIds = [];

  static const int _bioMaxLength = 150;
  static const int _maxInterests = 5;

  // Subtle glow animation behind the avatar — purely decorative, gives
  // the header a bit of life without being distracting.
  late final AnimationController _glowController = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 3),
  )..repeat(reverse: true);

  @override
  void initState() {
    super.initState();
    _populateControllersFromAuth();
    _loadProfile();
    _nameController.addListener(() => setState(() {}));
    _usernameController.addListener(() => setState(() {}));
  }

  void _populateControllersFromAuth() {
    _nameController.text = _authController.name.value;
    _usernameController.text = _authController.username.value;
    _pronounsController.text = _authController.pronouns.value;
    _bioController.text = _authController.bio.value;
    _linksController.text = _authController.links.value;
    final loadedGender = _authController.gender.value;
    if (['Male', 'Female', 'Other'].contains(loadedGender)) {
      _gender = loadedGender;
    } else {
      _gender = 'Other';
    }
  }

  // Fetch saved profile & interests and populate fields and pre-selected interests
  Future<void> _loadProfile() async {
    _populateControllersFromAuth();
    await _authController.fetchMyProfile();
    if (_authController.interests.isEmpty) {
      await _authController.fetchInterests();
    }

    final savedIds = await _authController.getSavedInterestIds();
    final Set<int> initialIds = {...savedIds};

    for (var item in _authController.userInterests) {
      final rawId = item['id'];
      final parsed = int.tryParse(rawId?.toString() ?? '');
      if (parsed != null && parsed != 0) {
        initialIds.add(parsed);
      } else if (item['name'] != null) {
        final itemName = item['name'].toString().toLowerCase();
        final found = _authController.interests.firstWhere(
          (i) =>
              (i['name'] ?? i['title'] ?? '').toString().toLowerCase() ==
              itemName,
          orElse: () => {},
        );
        if (found.isNotEmpty) {
          final foundId = int.tryParse(
            (found['id'] ?? found['_id'])?.toString() ?? '',
          );
          if (foundId != null && foundId != 0) {
            initialIds.add(foundId);
          }
        }
      }
    }

    final isCreator =
        _authController.role.value.toLowerCase().trim() == 'creator';

    if (!mounted) return;
    setState(() {
      _populateControllersFromAuth();
      _selectedInterestIds = initialIds.toList();
      _isCreatorAccount = isCreator;
      _isLoadingProfile = false;
    });
  }

  String _getInterestNameById(int id) {
    final userMatch = _authController.userInterests.firstWhere(
      (e) => e['id']?.toString() == id.toString(),
      orElse: () => {},
    );
    if (userMatch.isNotEmpty &&
        userMatch['name'] != null &&
        userMatch['name'].toString().isNotEmpty) {
      return userMatch['name'].toString();
    }

    final allMatch = _authController.interests.firstWhere(
      (e) => (e['id'] ?? e['_id'])?.toString() == id.toString(),
      orElse: () => {},
    );
    if (allMatch.isNotEmpty) {
      return (allMatch['name'] ?? allMatch['title'] ?? 'Interest $id')
          .toString();
    }

    return 'Interest $id';
  }

  // ---------------------------------------------------------------------
  // Lightweight "profile completeness" score — purely a UI touch so the
  // accent gradient has a real, functional job on this screen instead
  // of only showing up on buttons. Doesn't affect anything saved to the API.
  // ---------------------------------------------------------------------
  double get _profileCompleteness {
    int filled = 0;
    const total = 6;
    if (_nameController.text.trim().isNotEmpty) filled++;
    if (_usernameController.text.trim().isNotEmpty) filled++;
    if (_bioController.text.trim().isNotEmpty) filled++;
    if (_pronounsController.text.trim().isNotEmpty) filled++;
    if (_selectedInterestIds.isNotEmpty) filled++;
    if (_pickedAvatar != null || _authController.avatarUrl.value.isNotEmpty)
      filled++;
    return filled / total;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _usernameController.dispose();
    _pronounsController.dispose();
    _bioController.dispose();
    _linksController.dispose();
    _glowController.dispose();
    super.dispose();
  }

  // Saves updates for both profile and interests
  Future<void> _saveProfile() async {
    if (_isSaving) return;
    setState(() => _isSaving = true);

    final wasCreator =
        _authController.role.value.toLowerCase().trim() == 'creator';
    final targetRole = _isCreatorAccount ? 'creator' : 'user';

    final success = await _authController.updateProfile(
      name: _nameController.text.trim(),
      username: _usernameController.text.trim(),
      pronouns: _pronounsController.text.trim(),
      bio: _bioController.text.trim(),
      gender: _gender,
      links: _linksController.text.trim(),
      role: targetRole,
    );

    if (_isCreatorAccount != wasCreator) {
      await _authController.toggleCreatorStatus(_isCreatorAccount);
    }

    if (_selectedInterestIds.isNotEmpty) {
      await _authController.saveUserInterests(_selectedInterestIds);
    }

    if (!mounted) return;
    setState(() => _isSaving = false);

    if (success) {
      _showSnack('Saved', 'Profile updated successfully', danger: false);
      Navigator.of(context).pop();
    } else {
      _showSnack('Update failed', 'Failed to save profile, please try again');
    }
  }

  void _showSnack(String title, String message, {bool danger = true}) {
    Get.snackbar(
      title,
      message,
      snackPosition: SnackPosition.BOTTOM,
      backgroundColor: (danger ? _EPColors.danger : _EPColors.accent)
          .withValues(alpha: 0.92),
      colorText: danger ? Colors.white : Colors.black,
      borderRadius: 12,
      margin: const EdgeInsets.all(16),
      icon: Icon(
        danger
            ? CupertinoIcons.exclamationmark_circle_fill
            : CupertinoIcons.check_mark_circled_solid,
        color: danger ? Colors.white : Colors.black,
      ),
    );
  }

  Future<void> _pickAvatar() async {
    try {
      final XFile? image = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 80,
        maxWidth: 1080,
        maxHeight: 1080,
      );
      if (image == null) return; // User cancelled

      final file = File(image.path);
      setState(() {
        _pickedAvatar = file;
        _isUploadingAvatar = true;
      });

      await _authController.updateAvatar(file);

      if (mounted) setState(() => _isUploadingAvatar = false);
    } catch (e) {
      debugPrint('Image pick error: $e');
      if (mounted) {
        setState(() => _isUploadingAvatar = false);
        _showSnack('Error', 'Failed to select photo, please try again');
      }
    }
  }

  void _openLinksSheet() {
    showCupertinoModalPopup(
      context: context,
      builder: (ctx) => AnimatedPadding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        duration: const Duration(milliseconds: 150),
        curve: Curves.decelerate,
        child: CupertinoActionSheet(
          title: const Text('Add Link'),
          message: Padding(
            padding: const EdgeInsets.only(top: 8),
            child: CupertinoTextField(
              controller: _linksController,
              placeholder: 'https://yourlink.com',
              autofocus: true,
              style: const TextStyle(color: CupertinoColors.white),
              prefix: const Padding(
                padding: EdgeInsets.only(left: 8),
                child: Icon(
                  CupertinoIcons.link,
                  size: 16,
                  color: CupertinoColors.systemGrey,
                ),
              ),
            ),
          ),
          actions: [
            CupertinoActionSheetAction(
              onPressed: () {
                setState(() {});
                Navigator.of(ctx).pop();
              },
              isDefaultAction: true,
              child: const Text('Add'),
            ),
          ],
          cancelButton: CupertinoActionSheetAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
        ),
      ),
    );
  }

  void _openMusicPicker() {
    showCupertinoModalPopup(
      context: context,
      builder: (ctx) => CupertinoActionSheet(
        title: const Text('Add Music to Profile'),
        message: const Text('Pick a song to show on your profile.'),
        actions: [
          CupertinoActionSheetAction(
            onPressed: () {
              setState(() => _musicTitle = 'Blinding Lights - The Weeknd');
              Navigator.of(ctx).pop();
            },
            child: const Text('Blinding Lights - The Weeknd'),
          ),
          CupertinoActionSheetAction(
            onPressed: () {
              setState(() => _musicTitle = 'Levitating - Dua Lipa');
              Navigator.of(ctx).pop();
            },
            child: const Text('Levitating - Dua Lipa'),
          ),
        ],
        cancelButton: CupertinoActionSheetAction(
          isDestructiveAction: true,
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Cancel'),
        ),
      ),
    );
  }

  void _openGenderPicker() {
    final options = ['Male', 'Female', 'Other'];
    showCupertinoModalPopup(
      context: context,
      builder: (ctx) => Container(
        height: 310,
        decoration: BoxDecoration(
          color: _EPColors.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: Border(top: BorderSide(color: _EPColors.cardBorder)),
          boxShadow: [
            BoxShadow(
              color: _EPColors.accent.withValues(alpha: 0.06),
              blurRadius: 30,
              offset: const Offset(0, -6),
            ),
          ],
        ),
        child: Column(
          children: [
            Container(
              margin: const EdgeInsets.only(top: 10),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                gradient: _EPColors.gradientPrimary,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Text(
                'Select Gender',
                style: TextStyle(
                  color: _EPColors.textPrimary,
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                  decoration: TextDecoration.none,
                ),
              ),
            ),
            Expanded(
              child: CupertinoPicker(
                scrollController: FixedExtentScrollController(
                  initialItem: options.contains(_gender)
                      ? options.indexOf(_gender)
                      : options.length - 1,
                ),
                itemExtent: 40,
                onSelectedItemChanged: (i) =>
                    setState(() => _gender = options[i]),
                children: options
                    .map(
                      (e) => Center(
                        child: Text(
                          e,
                          style: TextStyle(
                            color: _EPColors.textPrimary,
                            fontSize: 17,
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),
            SizedBox(
              width: double.infinity,
              child: CupertinoButton(
                child: const Text(
                  'Done',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: _EPColors.accent,
                  ),
                ),
                onPressed: () => Navigator.of(ctx).pop(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openInterestPicker() {
    final List<int> tempSelectedIds = List.from(_selectedInterestIds);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final allInterests = _authController.interests;

            return Container(
              height: MediaQuery.of(context).size.height * 0.72,
              decoration: BoxDecoration(
                color: _EPColors.surface,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(24),
                ),
                border: Border.all(color: _EPColors.cardBorder),
              ),
              child: Column(
                children: [
                  const SizedBox(height: 12),
                  Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      gradient: _EPColors.gradientPrimary,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Row(
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Edit Interests',
                              style: TextStyle(
                                color: _EPColors.textPrimary,
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                decoration: TextDecoration.none,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Select up to $_maxInterests interests',
                              style: TextStyle(
                                color: _EPColors.textSecondary,
                                fontSize: 12,
                                decoration: TextDecoration.none,
                              ),
                            ),
                          ],
                        ),
                        const Spacer(),
                        AnimatedDefaultTextStyle(
                          duration: const Duration(milliseconds: 200),
                          style: TextStyle(
                            color: tempSelectedIds.length == _maxInterests
                                ? _EPColors.danger
                                : _EPColors.accent,
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            decoration: TextDecoration.none,
                          ),
                          child: Text(
                            '${tempSelectedIds.length}/$_maxInterests',
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Divider(height: 0.5, color: _EPColors.cardBorder),
                  Expanded(
                    child: allInterests.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                CupertinoActivityIndicator(
                                  color: _EPColors.textPrimary,
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  'Loading interests...',
                                  style: TextStyle(
                                    color: _EPColors.textSecondary,
                                    fontSize: 13,
                                    decoration: TextDecoration.none,
                                  ),
                                ),
                              ],
                            ),
                          )
                        : SingleChildScrollView(
                            padding: const EdgeInsets.all(20),
                            child: Wrap(
                              spacing: 10,
                              runSpacing: 10,
                              children: allInterests.map((interestMap) {
                                final rawId =
                                    interestMap['id'] ?? interestMap['_id'];
                                final id = int.tryParse(rawId.toString()) ?? 0;
                                final name =
                                    (interestMap['name'] ??
                                            interestMap['title'] ??
                                            '')
                                        .toString();
                                final isSelected = tempSelectedIds.contains(id);

                                return GestureDetector(
                                  onTap: () {
                                    setModalState(() {
                                      if (isSelected) {
                                        tempSelectedIds.remove(id);
                                      } else {
                                        if (tempSelectedIds.length >=
                                            _maxInterests) {
                                          _showSnack(
                                            'Limit Reached',
                                            'You can select maximum $_maxInterests interests',
                                          );
                                          return;
                                        }
                                        tempSelectedIds.add(id);
                                      }
                                    });
                                  },
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 200),
                                    curve: Curves.easeOut,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 10,
                                    ),
                                    decoration: BoxDecoration(
                                      gradient: isSelected
                                          ? LinearGradient(
                                              colors: [
                                                _EPColors.accent.withValues(
                                                  alpha: 0.22,
                                                ),
                                                _EPColors.accent2.withValues(
                                                  alpha: 0.10,
                                                ),
                                              ],
                                            )
                                          : null,
                                      color: isSelected
                                          ? null
                                          : (_EPColors._isDark
                                                ? CupertinoColors.white
                                                      .withValues(alpha: 0.06)
                                                : Colors.grey.shade200),
                                      borderRadius: BorderRadius.circular(20),
                                      border: Border.all(
                                        color: isSelected
                                            ? _EPColors.accent.withValues(
                                                alpha: 0.55,
                                              )
                                            : _EPColors.cardBorder,
                                        width: isSelected ? 1.4 : 1,
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        if (isSelected) ...[
                                          const Icon(
                                            CupertinoIcons.checkmark_alt,
                                            color: _EPColors.accent,
                                            size: 14,
                                          ),
                                          const SizedBox(width: 6),
                                        ],
                                        Flexible(
                                          child: Text(
                                            name,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: isSelected
                                                  ? _EPColors.textPrimary
                                                  : _EPColors.textSecondary,
                                              fontSize: 14,
                                              fontWeight: isSelected
                                                  ? FontWeight.w600
                                                  : FontWeight.w400,
                                              decoration: TextDecoration.none,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                          ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                    child: _GradientButton(
                      label: 'Done',
                      onPressed: () {
                        setState(() => _selectedInterestIds = tempSelectedIds);
                        Navigator.of(ctx).pop();
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      backgroundColor: _EPColors.bg,
      navigationBar: CupertinoNavigationBar(
        backgroundColor:
            (_EPColors._isDark ? CupertinoColors.black : CupertinoColors.white)
                .withValues(alpha: 0.85),
        border: Border(
          bottom: BorderSide(color: _EPColors.cardBorder, width: 0.5),
        ),
        middle: Text(
          'Edit Profile',
          style: TextStyle(
            color: _EPColors.textPrimary,
            fontWeight: FontWeight.w600,
          ),
        ),
        leading: CupertinoButton(
          padding: EdgeInsets.zero,
          onPressed: _isSaving ? null : () => Navigator.of(context).pop(),
          child: Text(
            'Cancel',
            style: TextStyle(
              color: _EPColors.textSecondary.withValues(
                alpha: _isSaving ? 0.3 : 0.85,
              ),
            ),
          ),
        ),
        trailing: CupertinoButton(
          padding: EdgeInsets.zero,
          onPressed: _isSaving ? null : _saveProfile,
          child: _isSaving
              ? const CupertinoActivityIndicator(color: _EPColors.accent)
              : const Text(
                  'Save',
                  style: TextStyle(
                    color: _EPColors.accent,
                    fontWeight: FontWeight.w800,
                  ),
                ),
        ),
      ),
      child: Stack(
        children: [
          // Same layered backdrop as ProfileScreen: bg image + dark scrim + two soft accent glows in dark mode, clean white in light mode
          if (_EPColors._isDark) ...[
            Positioned.fill(
              child: Image.asset(
                'assets/background_skilltok.png',
                fit: BoxFit.cover,
              ),
            ),
            Positioned.fill(
              child: Container(color: Colors.black.withValues(alpha: 0.82)),
            ),
            Positioned(
              top: -60,
              left: -50,
              child: _glowBlob(_EPColors.accent, 180),
            ),
            Positioned(
              top: 140,
              right: -60,
              child: _glowBlob(_EPColors.accent2, 160),
            ),
          ] else ...[
            Positioned.fill(
              child: Image.asset('assets/light_theme.jpeg', fit: BoxFit.cover),
            ),
          ],
          SafeArea(
            child: _isLoadingProfile ? _buildLoadingState() : _buildContent(),
          ),
        ],
      ),
    );
  }

  Widget _glowBlob(Color color, double size) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [color.withValues(alpha: 0.16), Colors.transparent],
          ),
        ),
      ),
    );
  }

  Widget _buildLoadingState() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CupertinoActivityIndicator(color: _EPColors.textPrimary, radius: 14),
          const SizedBox(height: 14),
          Text(
            'Loading your profile...',
            style: TextStyle(
              color: _EPColors.textSecondary,
              fontSize: 13,
              decoration: TextDecoration.none,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildContent() {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
      child: Column(
        children: [
          const SizedBox(height: 16),
          _buildAvatarSection(),
          const SizedBox(height: 14),
          _buildCompletenessBar(),
          const SizedBox(height: 28),

          _sectionLabel(
            'PERSONAL INFO',
            icon: CupertinoIcons.person_crop_circle,
          ),
          _buildGlassContainer(
            child: Column(
              children: [
                _buildField(
                  label: 'Name',
                  controller: _nameController,
                  placeholder: 'Enter your name',
                ),
                _divider(),
                _buildField(
                  label: 'Username',
                  controller: _usernameController,
                  placeholder: 'Enter username',
                ),
                _divider(),
                _buildField(
                  label: 'Pronouns',
                  controller: _pronounsController,
                  placeholder: 'Add pronouns',
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),
          _sectionLabel('ABOUT', icon: CupertinoIcons.text_quote),
          _buildBioSection(),

          const SizedBox(height: 24),
          _sectionLabel('INTERESTS', icon: Icons.interests_rounded),
          _buildInterestsSection(),

          const SizedBox(height: 24),
          _sectionLabel('PROFILE EXTRAS', icon: CupertinoIcons.square_grid_2x2),
          _buildGlassContainer(
            child: Column(
              children: [
                _buildTapRow(
                  icon: CupertinoIcons.link,
                  label: 'Links',
                  value: _linksController.text.isEmpty
                      ? 'Add links'
                      : _linksController.text,
                  onTap: _openLinksSheet,
                ),
                _divider(),
                _buildTapRow(
                  icon: CupertinoIcons.music_note,
                  label: 'Music',
                  value: _musicTitle ?? 'Add music',
                  onTap: _openMusicPicker,
                ),
                _divider(),
                _buildTapRow(
                  icon: CupertinoIcons.person_2_fill,
                  label: 'Gender',
                  value: _gender,
                  onTap: _openGenderPicker,
                ),
              ],
            ),
          ),

          // const SizedBox(height: 24),
          // _sectionLabel('ACCOUNT', icon: CupertinoIcons.sparkles),
          // _buildCreatorAccountSection(),
          const SizedBox(height: 32),
          // _GradientButton(
          //   label: 'Save Changes',
          //   height: 54,
          //   fontSize: 16,
          //   isLoading: _isSaving,
          //   onPressed: _isSaving ? null : _saveProfile,
          // ),
        ],
      ),
    );
  }

  Widget _buildAvatarSection() {
    return Column(
      children: [
        GestureDetector(
          onTap: _isUploadingAvatar ? null : _pickAvatar,
          child: Stack(
            alignment: Alignment.bottomRight,
            clipBehavior: Clip.none,
            children: [
              AnimatedBuilder(
                animation: _glowController,
                builder: (context, child) {
                  final t = _glowController.value; // 0 -> 1 -> 0
                  return Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: _EPColors.accent.withValues(
                            alpha: 0.35 + 0.15 * t,
                          ),
                          blurRadius: 30 + 10 * t,
                          spreadRadius: 1 + 2 * t,
                        ),
                        BoxShadow(
                          color: _EPColors.accent2.withValues(
                            alpha: 0.14 + 0.10 * t,
                          ),
                          blurRadius: 42,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                    child: child,
                  );
                },
                // Same ring construction as ProfileScreenState._avatarCircle:
                // gradient ring -> black gap -> avatar.
                child: Container(
                  padding: const EdgeInsets.all(3.5),
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: _EPColors.gradientAvatar,
                  ),
                  child: Container(
                    padding: const EdgeInsets.all(2.5),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _EPColors.bg,
                    ),
                    child: Obx(() {
                      final url = _authController.avatarUrl.value;
                      ImageProvider? provider;
                      if (_pickedAvatar != null) {
                        provider = FileImage(_pickedAvatar!);
                      } else if (url.isNotEmpty) {
                        provider = NetworkImage(url);
                      }
                      return Container(
                        width: 112,
                        height: 112,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.black,
                          image: provider != null
                              ? DecorationImage(
                                  image: provider,
                                  fit: BoxFit.cover,
                                )
                              : null,
                        ),
                        child: provider == null
                            ? const Center(
                                child: Icon(
                                  CupertinoIcons.person_fill,
                                  color: CupertinoColors.systemGrey2,
                                  size: 54,
                                ),
                              )
                            : (_isUploadingAvatar
                                  ? Container(
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: Colors.black.withValues(
                                          alpha: 0.45,
                                        ),
                                      ),
                                      child: const Center(
                                        child: CupertinoActivityIndicator(
                                          color: CupertinoColors.white,
                                        ),
                                      ),
                                    )
                                  : null),
                      );
                    }),
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: _EPColors.gradientPrimary,
                  border: Border.fromBorderSide(
                    BorderSide(color: _EPColors.bg, width: 2.5),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: _EPColors.accent.withValues(alpha: 0.5),
                      blurRadius: 10,
                      spreadRadius: 0.5,
                    ),
                  ],
                ),
                child: const Icon(
                  CupertinoIcons.camera_fill,
                  color: Colors.black,
                  size: 15,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        CupertinoButton(
          padding: EdgeInsets.zero,
          onPressed: _isUploadingAvatar ? null : _pickAvatar,
          minimumSize: Size(0, 0),
          child: const Text(
            'Edit picture or avatar',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: _EPColors.accent,
            ),
          ),
        ),
      ],
    );
  }

  // A slim accent-gradient completeness meter, styled like the stat pills
  // on ProfileScreen — gives the header some purpose beyond the avatar
  // and nudges people to finish their profile.
  Widget _buildCompletenessBar() {
    final pct = _profileCompleteness;
    final percentLabel = '${(pct * 100).round()}%';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      margin: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            _EPColors.accent.withValues(alpha: 0.10),
            _EPColors.accent2.withValues(alpha: 0.05),
          ],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _EPColors.accent.withValues(alpha: 0.18)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Icon(
                CupertinoIcons.bolt_fill,
                size: 13,
                color: _EPColors.accent.withValues(alpha: 0.85),
              ),
              const SizedBox(width: 6),
              Text(
                'Profile strength',
                style: TextStyle(
                  color: _EPColors.textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  decoration: TextDecoration.none,
                ),
              ),
              const Spacer(),
              AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 250),
                style: TextStyle(
                  color: pct >= 1 ? _EPColors.accent : _EPColors.textPrimary,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  decoration: TextDecoration.none,
                ),
                child: Text(percentLabel),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: Container(
              height: 6,
              color: CupertinoColors.white.withValues(alpha: 0.08),
              child: Align(
                alignment: Alignment.centerLeft,
                child: AnimatedFractionallySizedBox(
                  duration: const Duration(milliseconds: 350),
                  curve: Curves.easeOut,
                  widthFactor: pct.clamp(0.03, 1.0),
                  child: Container(
                    decoration: const BoxDecoration(
                      gradient: _EPColors.gradientPrimary,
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

  Widget _buildBioSection() {
    final length = _bioController.text.length;
    final nearLimit = length >= _bioMaxLength - 15;
    final progress = (length / _bioMaxLength).clamp(0.0, 1.0);
    return _buildGlassContainer(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  CupertinoIcons.text_quote,
                  color: _EPColors.accent,
                  size: 16,
                ),
                const SizedBox(width: 8),
                Text(
                  'Bio',
                  style: TextStyle(
                    color: _EPColors.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.3,
                    decoration: TextDecoration.none,
                  ),
                ),
                const Spacer(),
                SizedBox(
                  width: 20,
                  height: 20,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          value: progress,
                          strokeWidth: 2,
                          backgroundColor: CupertinoColors.white.withValues(
                            alpha: 0.1,
                          ),
                          valueColor: AlwaysStoppedAnimation<Color>(
                            nearLimit ? _EPColors.danger : _EPColors.accent,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  '$length/$_bioMaxLength',
                  style: TextStyle(
                    color: nearLimit
                        ? _EPColors.danger
                        : _EPColors.textSecondary,
                    fontSize: 11,
                    fontWeight: nearLimit ? FontWeight.w700 : FontWeight.w400,
                    decoration: TextDecoration.none,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            CupertinoTextField(
              controller: _bioController,
              placeholder: 'Tell us about yourself...',
              placeholderStyle: TextStyle(
                color: _EPColors.textSecondary,
                fontSize: 14,
              ),
              style: TextStyle(
                color: _EPColors.textPrimary,
                fontSize: 14,
                height: 1.4,
                decoration: TextDecoration.none,
              ),
              decoration: const BoxDecoration(
                color: CupertinoColors.transparent,
              ),
              maxLines: 3,
              maxLength: _bioMaxLength,
              padding: EdgeInsets.zero,
              onChanged: (_) => setState(() {}),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInterestsSection() {
    return _buildGlassContainer(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: _EPColors.accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Icon(
                    Icons.interests_rounded,
                    color: _EPColors.accent,
                    size: 16,
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  'Your Interests',
                  style: TextStyle(
                    color: _EPColors.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    decoration: TextDecoration.none,
                  ),
                ),
                const Spacer(),
                CupertinoButton(
                  padding: EdgeInsets.zero,
                  onPressed: _openInterestPicker,
                  minimumSize: Size(0, 0),
                  child: const Text(
                    'Edit',
                    style: TextStyle(
                      color: _EPColors.accent,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      decoration: TextDecoration.none,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (_selectedInterestIds.isEmpty)
              GestureDetector(
                onTap: _openInterestPicker,
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    vertical: 14,
                    horizontal: 16,
                  ),
                  decoration: BoxDecoration(
                    color: CupertinoColors.white.withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: _EPColors.cardBorder),
                  ),
                  child: const Row(
                    children: [
                      Icon(
                        CupertinoIcons.add_circled,
                        color: CupertinoColors.systemGrey,
                        size: 18,
                      ),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'No interests selected. Tap to add',
                          style: TextStyle(
                            color: CupertinoColors.systemGrey,
                            fontSize: 13,
                            decoration: TextDecoration.none,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                // Same tag-chip look as ProfileScreen's interests wrap
                children: _selectedInterestIds.map((id) {
                  final name = _getInterestNameById(id);
                  return Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          _EPColors.accent.withValues(alpha: 0.14),
                          _EPColors.accent2.withValues(alpha: 0.06),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(30),
                      border: Border.all(
                        color: _EPColors.accent.withValues(alpha: 0.3),
                        width: 1,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          CupertinoIcons.tag_fill,
                          color: _EPColors.accent,
                          size: 12,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            name,
                            style: TextStyle(
                              color: _EPColors.textPrimary,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              decoration: TextDecoration.none,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildCreatorAccountSection() {
    return _buildGlassContainer(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    gradient: _EPColors.gradientPrimary,
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                        color: _EPColors.accent.withValues(alpha: 0.35),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: const Icon(
                    CupertinoIcons.sparkles,
                    color: Colors.black,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Creator Account',
                        style: TextStyle(
                          color: _EPColors.textPrimary,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          decoration: TextDecoration.none,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _isCreatorAccount
                            ? 'Pro tools active'
                            : 'Unlock pro tools',
                        style: TextStyle(
                          color: _EPColors.textSecondary,
                          fontSize: 12,
                          decoration: TextDecoration.none,
                        ),
                      ),
                    ],
                  ),
                ),
                CupertinoSwitch(
                  value: _isCreatorAccount,
                  activeTrackColor: _EPColors.accent,
                  onChanged: (v) => setState(() => _isCreatorAccount = v),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Text(
              _isCreatorAccount
                  ? 'Access insights, analytics, and creator tools to grow your audience.'
                  : 'Unlock creator features like insights, promotions, and audience analytics.',
              style: TextStyle(
                color: _EPColors.textTertiary,
                fontSize: 12.5,
                height: 1.45,
                decoration: TextDecoration.none,
              ),
            ),
          ),
          if (_isCreatorAccount) ...[
            _divider(),
            _buildTapRow(
              icon: CupertinoIcons.star_fill,
              label: 'Account Type',
              value: 'Creator',
              onTap: () {},
            ),
          ],
        ],
      ),
    );
  }

  Widget _sectionLabel(String text, {IconData? icon}) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 10),
      child: Row(
        children: [
          if (icon != null) ...[
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: _EPColors.accent.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, size: 13, color: _EPColors.accent),
            ),
            const SizedBox(width: 9),
          ],
          Text(
            text,
            style: TextStyle(
              color: _EPColors.textSecondary,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.2,
              decoration: TextDecoration.none,
            ),
          ),
        ],
      ),
    );
  }

  // Same glass-card construction as ProfileScreenState._glass — soft
  // gradient fill, hairline border, top sheen highlight, blurred backdrop.
  Widget _buildGlassContainer({required Widget child}) {
    final br = BorderRadius.circular(20);
    return ClipRRect(
      borderRadius: br,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: _EPColors._isDark
                  ? [
                      Colors.white.withValues(alpha: 0.07),
                      Colors.white.withValues(alpha: 0.03),
                    ]
                  : [
                      Colors.white.withValues(alpha: 0.8),
                      Colors.white.withValues(alpha: 0.5),
                    ],
            ),
            borderRadius: br,
            border: Border.all(
              color: _EPColors._isDark ? _EPColors.cardBorder : Colors.black12,
            ),
            boxShadow: [
              if (_EPColors._isDark)
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.25),
                  blurRadius: 24,
                  offset: const Offset(0, 12),
                ),
            ],
          ),
          child: Stack(
            children: [
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: Container(
                  height: 1,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Colors.transparent,
                        Colors.white.withValues(alpha: 0.35),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
              child,
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildField({
    required String label,
    required TextEditingController controller,
    required String placeholder,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      child: Row(
        children: [
          SizedBox(
            width: 92,
            child: Text(
              label,
              style: TextStyle(
                color: _EPColors.textPrimary,
                fontSize: 14,
                fontWeight: FontWeight.w600,
                decoration: TextDecoration.none,
              ),
            ),
          ),
          Expanded(
            child: CupertinoTextField(
              controller: controller,
              placeholder: placeholder,
              placeholderStyle: TextStyle(
                color: _EPColors.textSecondary,
                fontSize: 14,
              ),
              style: TextStyle(
                color: _EPColors.textPrimary,
                fontSize: 14,
                decoration: TextDecoration.none,
              ),
              decoration: const BoxDecoration(
                color: CupertinoColors.transparent,
              ),
              cursorColor: _EPColors.accent,
              textAlign: TextAlign.right,
              padding: EdgeInsets.zero,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTapRow({
    required IconData icon,
    required String label,
    required String value,
    required VoidCallback onTap,
  }) {
    final isPlaceholder =
        value.startsWith('Add') || value == 'Prefer not to say';
    return CupertinoButton(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      onPressed: onTap,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: _EPColors.accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(icon, color: _EPColors.accent, size: 15),
              ),
              const SizedBox(width: 12),
              Text(
                label,
                style: TextStyle(
                  color: _EPColors.textPrimary,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  decoration: TextDecoration.none,
                ),
              ),
            ],
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  value,
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    color: isPlaceholder
                        ? _EPColors.accent
                        : _EPColors.textSecondary,
                    fontSize: 14,
                    fontWeight: isPlaceholder
                        ? FontWeight.w600
                        : FontWeight.w400,
                    decoration: TextDecoration.none,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 6),
              Icon(
                CupertinoIcons.chevron_right,
                color: _EPColors.textSecondary,
                size: 13,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _divider() => Container(
    margin: const EdgeInsets.symmetric(horizontal: 16),
    height: 0.5,
    color: _EPColors.cardBorder,
  );
}

class _GradientButton extends StatefulWidget {
  const _GradientButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  State<_GradientButton> createState() => _GradientButtonState();
}

class _GradientButtonState extends State<_GradientButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final disabled = widget.onPressed == null;
    return GestureDetector(
      onTapDown: disabled ? null : (_) => setState(() => _pressed = true),
      onTapCancel: () => setState(() => _pressed = false),
      onTapUp: (_) => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed ? 0.98 : 1.0,
        duration: const Duration(milliseconds: 100),
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 150),
          opacity: disabled ? 0.5 : 1,
          child: Container(
            width: double.infinity,
            height: 48,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              gradient: _EPColors.gradientPrimary,
              boxShadow: [
                BoxShadow(
                  color: _EPColors.accent.withValues(alpha: 0.3),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: CupertinoButton(
              padding: EdgeInsets.zero,
              borderRadius: BorderRadius.circular(16),
              onPressed: widget.onPressed,
              child: Text(
                widget.label,
                style: const TextStyle(
                  color: Colors.black,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  decoration: TextDecoration.none,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
