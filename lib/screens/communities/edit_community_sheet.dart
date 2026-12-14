import 'dart:io';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/controllers/auth_controller.dart';
import '../../core/controllers/community_controller.dart';
import '../../core/controllers/theme_controller.dart';
import '../../model/community_model.dart';

/// WhatsApp-style bottom sheet for editing an existing community.
class EditCommunitySheet extends StatefulWidget {
  final CommunityModel community;

  const EditCommunitySheet({super.key, required this.community});

  @override
  State<EditCommunitySheet> createState() => _EditCommunitySheetState();
}

class _EditCommunitySheetState extends State<EditCommunitySheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _descCtrl;
  late String _selectedCategory;

  File? _pickedImage;
  bool _isUploadingImage = false;
  final _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.community.name);
    _descCtrl = TextEditingController(text: widget.community.description);
    _selectedCategory = widget.community.category.isNotEmpty
        ? widget.community.category
        : 'General';
    final AuthController auth = Get.find<AuthController>();
    if (auth.interests.isEmpty) {
      auth.fetchInterests();
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    try {
      final XFile? image = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 80,
        maxWidth: 720,
        maxHeight: 720,
      );
      if (image == null) return;
      setState(() {
        _pickedImage = File(image.path);
      });
    } catch (e) {
      debugPrint('Image pick error: $e');
      Get.snackbar(
        'Error',
        'Failed to select image.',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: const Color(0xffFF4C6A).withValues(alpha: 0.9),
        colorText: Colors.white,
      );
    }
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final ctrl = Get.find<CommunityController>();

    String? avatarUrl;
    if (_pickedImage != null) {
      setState(() => _isUploadingImage = true);
      avatarUrl = await ctrl.uploadChatMedia(_pickedImage!);
      setState(() => _isUploadingImage = false);
      if (avatarUrl == null) {
        Get.snackbar(
          'Error',
          'Failed to upload community photo.',
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: const Color(0xffFF4C6A).withValues(alpha: 0.9),
          colorText: Colors.white,
        );
        return;
      }
    }

    final ok = await ctrl.updateCommunity(
      id: widget.community.id,
      name: _nameCtrl.text.trim(),
      description: _descCtrl.text.trim(),
      category: _selectedCategory,
      avatar: avatarUrl,
    );

    if (ok && mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    final hasAvatar = widget.community.avatar.isNotEmpty;
    final isDark = Get.isRegistered<ThemeController>()
        ? ThemeController.to.isDarkMode.value
        : true;

    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xff111111) : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + bottom),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Drag handle ──────────────────────────────────────
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white24 : Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // ── Title ────────────────────────────────────────────
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xff00F5A0).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.edit_rounded,
                      color: Color(0xff00F5A0),
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    'Edit Community Details',
                    style: TextStyle(
                      color: isDark ? Colors.white : Colors.black87,
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),

              // ── Image Picker UI ──────────────────────────────────
              Center(
                child: Stack(
                  children: [
                    GestureDetector(
                      onTap: _pickImage,
                      child: Container(
                        width: 108,
                        height: 108,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isDark
                              ? Colors.grey.shade900
                              : Colors.grey.shade200,
                          border: Border.all(
                            color: const Color(0xff00F5A0),
                            width: 3,
                          ),
                        ),
                        child: _pickedImage != null
                            ? ClipOval(
                                child: Image.file(
                                  _pickedImage!,
                                  width: 108,
                                  height: 108,
                                  fit: BoxFit.cover,
                                ),
                              )
                            : (hasAvatar
                                  ? ClipOval(
                                      child: Image.network(
                                        widget.community.avatar,
                                        width: 108,
                                        height: 108,
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, __, ___) => Icon(
                                          Icons.groups_rounded,
                                          color: isDark
                                              ? Colors.white60
                                              : Colors.grey.shade600,
                                          size: 48,
                                        ),
                                        loadingBuilder:
                                            (_, child, loadingProgress) {
                                              if (loadingProgress == null)
                                                return child;
                                              return const Center(
                                                child:
                                                    CircularProgressIndicator(
                                                      strokeWidth: 2,
                                                      color: Color(0xff00F5A0),
                                                    ),
                                              );
                                            },
                                      ),
                                    )
                                  : Icon(
                                      Icons.groups_rounded,
                                      color: isDark
                                          ? Colors.white60
                                          : Colors.grey.shade600,
                                      size: 48,
                                    )),
                      ),
                    ),
                    Positioned(
                      bottom: 0,
                      right: 0,
                      child: GestureDetector(
                        onTap: _pickImage,
                        child: const CircleAvatar(
                          radius: 18,
                          backgroundColor: Color(0xff00F5A0),
                          child: Icon(
                            Icons.camera_alt_rounded,
                            color: Colors.black,
                            size: 18,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // ── Name field ───────────────────────────────────────
              _label('Community Name', isDark),
              const SizedBox(height: 8),
              _inputField(
                controller: _nameCtrl,
                hint: 'e.g. Flutter Devs India',
                maxLength: 50,
                isDark: isDark,
                validator: (v) {
                  if (v == null || v.trim().isEmpty) return 'Name is required';
                  if (v.trim().length < 3)
                    return 'Must be at least 3 characters';
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // ── Description field ────────────────────────────────
              _label('Description', isDark),
              const SizedBox(height: 8),
              _inputField(
                controller: _descCtrl,
                hint: 'Tell people what this community is about...',
                maxLength: 200,
                maxLines: 3,
                isDark: isDark,
                validator: (v) {
                  if (v == null || v.trim().isEmpty)
                    return 'Description is required';
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // ── Category picker ──────────────────────────────────
              _label('Category', isDark),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.05)
                      : Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: isDark ? Colors.white12 : Colors.grey.shade300,
                  ),
                ),
                child: DropdownButtonHideUnderline(
                  child: Obx(() {
                    final auth = Get.find<AuthController>();
                    final listFromAuth = auth.interests
                        .map((i) => (i['name'] ?? i['title'] ?? '').toString())
                        .where((s) => s.isNotEmpty)
                        .toList();
                    final categories = listFromAuth.isNotEmpty
                        ? listFromAuth
                        : [
                            'General',
                            'Technology',
                            'Music',
                            'Art & Design',
                            'Gaming',
                            'Fitness',
                            'Education',
                            'Business',
                            'Food',
                            'Travel',
                            'Sports',
                            'Science',
                            'Entertainment',
                            'Lifestyle',
                            'Other',
                          ];
                    if (!categories.contains(_selectedCategory)) {
                      categories.insert(0, _selectedCategory);
                    }
                    return DropdownButton<String>(
                      value: _selectedCategory,
                      isExpanded: true,
                      dropdownColor: isDark
                          ? const Color(0xff1A1A1A)
                          : Colors.white,
                      style: TextStyle(
                        color: isDark ? Colors.white : Colors.black87,
                        fontSize: 15,
                      ),
                      icon: const Icon(
                        Icons.keyboard_arrow_down_rounded,
                        color: Colors.grey,
                      ),
                      items: categories
                          .map(
                            (c) => DropdownMenuItem(
                              value: c,
                              child: Text(
                                c,
                                style: TextStyle(
                                  color: isDark ? Colors.white : Colors.black87,
                                ),
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (v) => setState(() => _selectedCategory = v!),
                    );
                  }),
                ),
              ),
              const SizedBox(height: 28),

              // ── Save button ────────────────────────────────────
              Obx(() {
                final ctrl = Get.find<CommunityController>();
                final loading = ctrl.isUpdating.value || _isUploadingImage;
                return SizedBox(
                  width: double.infinity,
                  height: 54,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xff00F5A0),
                      foregroundColor: Colors.black,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      elevation: 0,
                    ),
                    onPressed: loading ? null : _submit,
                    child: loading
                        ? const SizedBox(
                            height: 22,
                            width: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              color: Colors.black,
                            ),
                          )
                        : const Text(
                            'Save Changes',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                  ),
                );
              }),
            ],
          ),
        ),
      ),
    );
  }

  Widget _label(String text, bool isDark) => Text(
    text,
    style: TextStyle(
      color: isDark ? Colors.white70 : Colors.black54,
      fontSize: 13,
      fontWeight: FontWeight.w600,
      letterSpacing: 0.3,
    ),
  );

  Widget _inputField({
    required TextEditingController controller,
    required String hint,
    int maxLines = 1,
    int? maxLength,
    String? Function(String?)? validator,
    required bool isDark,
  }) => TextFormField(
    controller: controller,
    maxLines: maxLines,
    maxLength: maxLength,
    style: TextStyle(
      color: isDark ? Colors.white : Colors.black87,
      fontSize: 15,
    ),
    validator: validator,
    decoration: InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(
        color: isDark ? Colors.grey.shade600 : Colors.grey.shade400,
        fontSize: 14,
      ),
      counterStyle: TextStyle(
        color: isDark ? Colors.grey : Colors.grey.shade600,
      ),
      filled: true,
      fillColor: isDark
          ? Colors.white.withValues(alpha: 0.05)
          : Colors.grey.shade100,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(
          color: isDark ? Colors.white12 : Colors.grey.shade300,
        ),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(
          color: isDark ? Colors.white12 : Colors.grey.shade300,
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xff00F5A0), width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xffFF4C6A)),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xffFF4C6A)),
      ),
    ),
  );
}
