import 'dart:io';
import 'dart:async';
import 'dart:convert';
import 'dart:ui';
import 'package:http_parser/http_parser.dart';
import 'package:get/get_state_manager/src/rx_flutter/rx_obx_widget.dart';
import 'package:flutter/material.dart';
import 'package:get/get_core/src/get_main.dart';
import 'package:get/get_instance/src/extension_instance.dart';
import 'package:get/get_navigation/src/extension_navigation.dart';
import 'package:get/get_navigation/src/snackbar/snackbar.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:skilltok/screens/mainapp/profile_screen.dart';
import 'package:video_player/video_player.dart';
import 'package:video_thumbnail/video_thumbnail.dart';
import 'package:path_provider/path_provider.dart';
import '../api_Constant/api_Constant.dart';
import '../core/constants/app_colors.dart';
import '../core/controllers/auth_controller.dart';
import '../core/controllers/theme_controller.dart';
import '../core/services/image_export_service.dart';
import '../core/services/location_service.dart';
import '../core/services/explore_repository.dart';
import '../model/explore_models.dart';
import '../screens/widgets/video_editor.dart';
import '../screens/widgets/video_export_dialog.dart';
import '../model/video_editor_models.dart';

class CreatePostScreen extends StatefulWidget {
  const CreatePostScreen({super.key});

  @override
  State<CreatePostScreen> createState() => _CreatePostScreenState();
}

class _CreatePostScreenState extends State<CreatePostScreen> {
  final _captionController = TextEditingController();
  final _locationController = TextEditingController();
  final FocusNode _locationFocusNode = FocusNode();
  Timer? _locationDebounceTimer;
  List<LocationSuggestion> _locationSuggestions = [];
  bool _isSearchingLocation = false;
  bool _showLocationSuggestions = false;
  List<Map<String, String>> _taggedUsers = [];

  File? _selectedMedia;
  File? _originalPhotoFile;
  File? _originalVideoFile;
  File? _thumbnailFile;
  bool _isVideo = false;
  int _selectedTab = 0;
  final ImagePicker _picker = ImagePicker();

  VideoPlayerController? _videoController;
  bool _isVideoInitialized = false;
  bool isUploading = false;
  VideoEditResult? _videoEditResult;

  String? _selectedInterestId;
  String? _selectedInterestName;
  final AuthController _auth = Get.find<AuthController>();

  bool get _isDark {
    return Get.isRegistered<ThemeController>()
        ? ThemeController.to.isDarkMode.value
        : true;
  }

  Color get _surfaceColor => _isDark ? AppColors.surface : Colors.grey.shade100;
  Color get _surfaceHiColor =>
      _isDark ? AppColors.surfaceHi : Colors.grey.shade200;
  Color get _textColor => _isDark ? Colors.white : Colors.black87;
  Color get _textDimColor => _isDark ? AppColors.textDim : Colors.grey.shade600;
  Color get _textMutedColor =>
      _isDark ? AppColors.textMuted : Colors.grey.shade700;
  Color get _borderColor => _isDark ? AppColors.border : Colors.grey.shade300;

  @override
  void initState() {
    super.initState();
    if (_auth.interests.isEmpty) {
      _auth.fetchInterests();
    }
  }

  @override
  void dispose() {
    _captionController.dispose();
    _locationController.dispose();
    _locationFocusNode.dispose();
    _locationDebounceTimer?.cancel();
    _videoController?.dispose();
    super.dispose();
  }

  void _onLocationQueryChanged(String query) {
    _locationDebounceTimer?.cancel();

    if (query.trim().length < 2) {
      setState(() {
        _locationSuggestions = [];
        _isSearchingLocation = false;
        _showLocationSuggestions = false;
      });
      return;
    }

    _locationDebounceTimer = Timer(const Duration(milliseconds: 350), () async {
      setState(() {
        _isSearchingLocation = true;
        _showLocationSuggestions = true;
      });
      final results = await LocationService().fetchSuggestions(query);
      if (!mounted) return;
      setState(() {
        _locationSuggestions = results;
        _isSearchingLocation = false;
      });
    });
  }

  void _openTagPeopleSheet() {
    final searchCtrl = TextEditingController();
    List<ExploreCreator> searchResults = [];
    bool isSearching = false;
    Timer? searchTimer;
    final isDark = _isDark;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            void performSearch(String q) {
              searchTimer?.cancel();
              if (q.trim().isEmpty) {
                setModalState(() {
                  searchResults = [];
                  isSearching = false;
                });
                return;
              }
              setModalState(() => isSearching = true);
              searchTimer = Timer(const Duration(milliseconds: 300), () async {
                try {
                  final resp = await ExploreRepository().searchExplore(
                    q.trim(),
                  );
                  if (!context.mounted) return;
                  final myId = _auth.userId.value;
                  final myUsername = _auth.username.value
                      .trim()
                      .toLowerCase()
                      .replaceAll('@', '');
                  setModalState(() {
                    searchResults = resp.creators.where((c) {
                      final isSameId = myId.isNotEmpty && c.id == myId;
                      final isSameUsername =
                          myUsername.isNotEmpty &&
                              c.username.trim().toLowerCase().replaceAll('@', '') ==
                                  myUsername;
                      return !isSameId && !isSameUsername;
                    }).toList();
                    isSearching = false;
                  });
                } catch (_) {
                  if (!context.mounted) return;
                  setModalState(() => isSearching = false);
                }
              });
            }

            return Container(
              height: MediaQuery.of(context).size.height * 0.75,
              decoration: BoxDecoration(
                color: isDark ? AppColors.surface : Colors.white,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(24),
                ),
                border: Border.all(
                  color: isDark ? Colors.white10 : Colors.grey.shade300,
                ),
              ),
              child: Column(
                children: [
                  const SizedBox(height: 12),
                  Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.accent,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.person_add_alt_1_rounded,
                          color: AppColors.accent,
                          size: 22,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Tag People',
                          style: TextStyle(
                            color: isDark ? Colors.white : Colors.black87,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const Spacer(),
                        TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: const Text(
                            'Done',
                            style: TextStyle(
                              color: AppColors.accent,
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: TextField(
                      controller: searchCtrl,
                      style: TextStyle(
                        color: isDark ? Colors.white : Colors.black87,
                        fontSize: 14,
                      ),
                      cursorColor: AppColors.accent,
                      onChanged: performSearch,
                      decoration: InputDecoration(
                        hintText: 'Search creators by username...',
                        hintStyle: TextStyle(
                          color: isDark
                              ? AppColors.textDim
                              : Colors.grey.shade600,
                          fontSize: 14,
                        ),
                        prefixIcon: Icon(
                          Icons.search_rounded,
                          color: isDark
                              ? AppColors.textDim
                              : Colors.grey.shade600,
                          size: 20,
                        ),
                        filled: true,
                        fillColor: isDark
                            ? AppColors.surfaceHi
                            : Colors.grey.shade100,
                        contentPadding: const EdgeInsets.symmetric(
                          vertical: 10,
                          horizontal: 14,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                  if (_taggedUsers.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 38,
                      child: ListView.builder(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: _taggedUsers.length,
                        itemBuilder: (context, index) {
                          final user = _taggedUsers[index];
                          return Container(
                            margin: const EdgeInsets.only(right: 8),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.accent.withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: AppColors.accent.withValues(alpha: 0.4),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  '@${user['username']}',
                                  style: TextStyle(
                                    color: isDark
                                        ? Colors.white
                                        : Colors.black87,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                GestureDetector(
                                  onTap: () {
                                    setModalState(() {
                                      _taggedUsers.removeAt(index);
                                    });
                                    setState(() {});
                                  },
                                  child: Icon(
                                    Icons.close_rounded,
                                    color: isDark
                                        ? Colors.white70
                                        : Colors.black54,
                                    size: 14,
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Divider(
                    height: 1,
                    color: isDark ? Colors.white10 : Colors.grey.shade300,
                  ),
                  Expanded(
                    child: isSearching
                        ? const Center(
                      child: CircularProgressIndicator(
                        color: AppColors.accent,
                      ),
                    )
                        : searchResults.isEmpty
                        ? Center(
                      child: Text(
                        searchCtrl.text.isEmpty
                            ? 'Search creators above to tag them'
                            : 'No creators found',
                        style: TextStyle(
                          color: isDark
                              ? AppColors.textDim
                              : Colors.grey.shade600,
                          fontSize: 13,
                        ),
                      ),
                    )
                        : ListView.separated(
                      padding: const EdgeInsets.all(12),
                      itemCount: searchResults.length,
                      separatorBuilder: (_, __) => Divider(
                        height: 1,
                        color: isDark
                            ? Colors.white10
                            : Colors.grey.shade300,
                      ),
                      itemBuilder: (context, index) {
                        final creator = searchResults[index];
                        final isSelected = _taggedUsers.any(
                              (u) =>
                          u['id'] == creator.id ||
                              u['username'] == creator.username,
                        );
                        String displayName =
                        creator.fullName.trim().isNotEmpty
                            ? creator.fullName.trim()
                            : (creator.channelName.isNotEmpty &&
                            !creator.channelName
                                .toLowerCase()
                                .endsWith('community')
                            ? creator.channelName.trim()
                            : creator.username);
                        if (displayName.toLowerCase().endsWith(
                          ' community',
                        )) {
                          displayName = displayName
                              .substring(0, displayName.length - 10)
                              .trim();
                        }

                        return ListTile(
                          leading: CircleAvatar(
                            backgroundImage: creator.avatarUrl.isNotEmpty
                                ? NetworkImage(creator.avatarUrl)
                                : null,
                            child: creator.avatarUrl.isEmpty
                                ? Icon(
                              Icons.person,
                              color: isDark
                                  ? Colors.white
                                  : Colors.black87,
                            )
                                : null,
                          ),
                          title: Text(
                            displayName.isNotEmpty
                                ? displayName
                                : creator.username,
                            style: TextStyle(
                              color: isDark
                                  ? Colors.white
                                  : Colors.black87,
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                            ),
                          ),
                          subtitle: Text(
                            '@${creator.username}',
                            style: TextStyle(
                              color: isDark
                                  ? AppColors.textDim
                                  : Colors.grey.shade600,
                              fontSize: 12,
                            ),
                          ),
                          trailing: Icon(
                            isSelected
                                ? Icons.check_circle_rounded
                                : Icons.add_circle_outline_rounded,
                            color: isSelected
                                ? AppColors.accent
                                : (isDark
                                ? Colors.white38
                                : Colors.grey.shade400),
                          ),
                          onTap: () {
                            setModalState(() {
                              if (isSelected) {
                                _taggedUsers.removeWhere(
                                      (u) =>
                                  u['id'] == creator.id ||
                                      u['username'] == creator.username,
                                );
                              } else {
                                _taggedUsers.add({
                                  'id': creator.id,
                                  'username': creator.username,
                                  'name': displayName.isNotEmpty
                                      ? displayName
                                      : creator.username,
                                  'avatar': creator.avatarUrl,
                                });
                              }
                            });
                            setState(() {});
                          },
                        );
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

  // ───────────────────────────── Media helpers ─────────────────────────────
  Future<File?> _generateThumbnail(String videoPath) async {
    try {
      final tempDir = await getTemporaryDirectory();
      final thumbnailPath = await VideoThumbnail.thumbnailFile(
        video: videoPath,
        thumbnailPath: tempDir.path,
        imageFormat: ImageFormat.JPEG,
        maxWidth: 512,
        quality: 75,
      );
      if (thumbnailPath != null) return File(thumbnailPath);
    } catch (e) {
      debugPrint('Thumbnail generation error: $e');
    }
    return null;
  }

  Future<void> _initVideo(File file) async {
    try {
      await _videoController?.dispose();
      _videoController = VideoPlayerController.file(file);
      await _videoController!.initialize();

      if (_videoController!.value.duration > const Duration(seconds: 120)) {
        await _videoController?.dispose();
        _videoController = null;
        if (mounted) {
          Get.snackbar(
            'Video too long',
            'Please select a video under 120 seconds (2 minutes).',
            backgroundColor: _surfaceColor,
            colorText: Colors.orangeAccent,
            snackPosition: SnackPosition.BOTTOM,
            margin: const EdgeInsets.all(14),
            borderRadius: 14,
          );
          setState(() {
            _selectedMedia = null;
            _originalPhotoFile = null;
            _originalVideoFile = null;
            _thumbnailFile = null;
            _isVideo = false;
            _isVideoInitialized = false;
          });
        }
        return;
      }

      _videoController!.setLooping(true);
      _videoController!.play();
      if (mounted) setState(() => _isVideoInitialized = true);
    } catch (e) {
      debugPrint('Video initialization error: $e');
      await _videoController?.dispose();
      _videoController = null;
      if (mounted) {
        Get.snackbar(
          'Invalid Video',
          'Could not load this video file. Please try another one.',
          backgroundColor: _surfaceColor,
          colorText: Colors.redAccent,
          snackPosition: SnackPosition.BOTTOM,
          margin: const EdgeInsets.all(14),
          borderRadius: 14,
        );
        setState(() {
          _selectedMedia = null;
          _originalPhotoFile = null;
          _originalVideoFile = null;
          _thumbnailFile = null;
          _isVideo = false;
          _isVideoInitialized = false;
        });
      }
    }
  }

  void _togglePlayPause() {
    if (_videoController == null) return;
    setState(() {
      _videoController!.value.isPlaying
          ? _videoController!.pause()
          : _videoController!.play();
    });
  }

  Future<void> _processAndSetImage(File imageFile) async {
    try {
      // If we already have this exact file as original and are just re-editing,
      // we shouldn't reset the state if they cancel. But if it's a NEW file,
      // and they cancel, we probably shouldn't set it at all, or set it as unedited.
      final bool isReEdit = (_originalPhotoFile?.path == imageFile.path);

      final VideoEditResult? editResult = await VideoEditor.open(
        context,
        videoFile: imageFile,
        initialSettings: isReEdit ? _videoEditResult : null,
        isVideo: false,
      );

      if (editResult == null) {
        if (!isReEdit) {
          // If it's a completely new file and they cancelled the editor,
          // just use the unedited file.
          await _videoController?.dispose();
          _videoController = null;
          setState(() {
            _originalPhotoFile = imageFile;
            _selectedMedia = imageFile;
            _thumbnailFile = imageFile;
            _isVideo = false;
            _isVideoInitialized = false;
            _videoEditResult = null;
          });
        }
        // If it was a re-edit and they cancelled, do nothing.
        return;
      }

      if (!mounted) return;

      final File? exportedFile = await ImageExportService.exportPhoto(
        photoPath: imageFile.path,
        editResult: editResult,
      );

      if (exportedFile != null && mounted) {
        await _videoController?.dispose();
        _videoController = null;
        setState(() {
          _originalPhotoFile = imageFile;
          _selectedMedia = exportedFile;
          _thumbnailFile = exportedFile;
          _isVideo = false;
          _isVideoInitialized = false;
          _videoEditResult = editResult;
        });
      }
    } catch (e) {
      debugPrint('Error processing photo edit: $e');
    }
  }

  Future<void> _pickImage() async {
    final XFile? file = await _picker.pickImage(source: ImageSource.gallery);
    if (file != null) {
      await _processAndSetImage(File(file.path));
    }
  }

  Future<void> _processAndSetVideo(File videoFile) async {
    try {
      final bool isReEdit = (_originalVideoFile?.path == videoFile.path);

      final VideoEditResult? editResult = await VideoEditor.open(
        context,
        videoFile: videoFile,
        initialSettings: isReEdit ? _videoEditResult : null,
        isVideo: true,
      );

      if (editResult == null) return;

      if (!mounted) return;

      final File? exportedFile = await VideoExportDialog.show(
        context,
        videoPath: videoFile.path,
        editResult: editResult,
      );

      if (exportedFile != null && mounted) {
        await _videoController?.dispose();
        _videoController = null;
        setState(() {
          _originalVideoFile = videoFile;
          _selectedMedia = exportedFile;
          _isVideo = true;
          _isVideoInitialized = false;
          _thumbnailFile = null;
          _videoEditResult = editResult;
        });
        await _initVideo(exportedFile);
        final thumb = await _generateThumbnail(exportedFile.path);
        if (mounted) setState(() => _thumbnailFile = thumb);
      }
    } catch (e) {
      debugPrint('Error processing video edit: $e');
    }
  }

  void _pickVideo() async {
    final XFile? file = await _picker.pickVideo(source: ImageSource.gallery);
    if (file != null) {
      await _processAndSetVideo(File(file.path));
    }
  }

  void _openMediaEditor() async {
    if (_selectedMedia == null) return;
    if (_isVideo && _originalVideoFile != null) {
      await _processAndSetVideo(_originalVideoFile!);
    } else if (_originalPhotoFile != null) {
      await _processAndSetImage(_originalPhotoFile!);
    }
  }

  void _showMediaPicker() {
    final isDark = _isDark;
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        decoration: BoxDecoration(
          color: isDark ? AppColors.surface : Colors.white,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: Border.all(
            color: isDark ? Colors.white10 : Colors.grey.shade300,
          ),
        ),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 38,
                height: 4,
                margin: const EdgeInsets.only(top: 8, bottom: 18),
                decoration: BoxDecoration(
                  color: isDark ? Colors.white24 : Colors.grey.shade400,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(left: 20, bottom: 12, right: 20),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Add media',
                    style: TextStyle(
                      color: isDark ? Colors.white : Colors.black87,
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.3,
                    ),
                  ),
                ),
              ),
              if (_selectedTab == 0) ...[
                _BottomSheetOption(
                  icon: Icons.image_outlined,
                  label: 'Photo from Gallery',
                  onTap: () {
                    Navigator.pop(context);
                    _pickImage();
                  },
                ),
                _BottomSheetOption(
                  icon: Icons.videocam_outlined,
                  label: 'Video from Gallery',
                  onTap: () {
                    Navigator.pop(context);
                    _pickVideo();
                  },
                ),
                _BottomSheetOption(
                  icon: Icons.camera_alt_outlined,
                  label: 'Take a Photo',
                  onTap: () async {
                    Navigator.pop(context);
                    final XFile? file = await _picker.pickImage(
                      source: ImageSource.camera,
                    );
                    if (file != null) {
                      await _processAndSetImage(File(file.path));
                    }
                  },
                ),
              ] else ...[
                _BottomSheetOption(
                  icon: Icons.videocam_outlined,
                  label: 'Video from Gallery',
                  onTap: () {
                    Navigator.pop(context);
                    _pickVideo();
                  },
                ),
                _BottomSheetOption(
                  icon: Icons.camera_alt_outlined,
                  label: 'Record a Reel',
                  onTap: () async {
                    Navigator.pop(context);
                    final XFile? file = await _picker.pickVideo(
                      source: ImageSource.camera,
                    );
                    if (file != null) {
                      await _processAndSetVideo(File(file.path));
                    }
                  },
                ),
              ],
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }

  // ───────────────────────────── Upload ─────────────────────────────
  Future<void> uploadPost() async {
    final caption = _captionController.text.trim();

    if (_selectedMedia == null) {
      Get.snackbar(
        'Nothing to post',
        'Please select a photo or video first.',
        backgroundColor: _surfaceColor,
        colorText: Colors.orangeAccent,
        snackPosition: SnackPosition.BOTTOM,
        margin: const EdgeInsets.all(14),
        borderRadius: 14,
      );
      return;
    }

    if (_selectedInterestId == null || _selectedInterestId!.isEmpty) {
      Get.snackbar(
        'Select an interest',
        'Please select an interest before posting.',
        backgroundColor: _surfaceColor,
        colorText: Colors.orangeAccent,
        snackPosition: SnackPosition.BOTTOM,
        margin: const EdgeInsets.all(14),
        borderRadius: 14,
      );
      return;
    }

    if (!mounted) return;
    setState(() => isUploading = true);

    try {
      final auth = Get.find<AuthController>();

      final request = http.MultipartRequest(
        'POST',
        Uri.parse(ApiConstants.uploadVideo),
      );

      request.headers.addAll(auth.authHeader);
      request.fields['title'] = caption.isNotEmpty
          ? caption
          : (_selectedInterestName ?? 'General');
      request.fields['description'] = caption;
      request.fields['category'] =
      (_selectedInterestName != null && _selectedInterestName!.isNotEmpty)
          ? _selectedInterestName!
          : 'General';

      if (_selectedInterestId != null && _selectedInterestId!.isNotEmpty) {
        request.fields['interest'] = _selectedInterestId!;
        request.fields['interestId'] = _selectedInterestId!;
        if (_selectedInterestName != null &&
            _selectedInterestName!.isNotEmpty) {
          request.fields['interestName'] = _selectedInterestName!;
        }
      }

      if (_locationController.text.trim().isNotEmpty) {
        request.fields['location'] = _locationController.text.trim();
      }

      if (_taggedUsers.isNotEmpty) {
        request.fields['tagged_users'] = jsonEncode(_taggedUsers);
      }

      if (_videoEditResult != null) {
        request.fields['filter'] = _videoEditResult!.filter.name;
        request.fields['playbackSpeed'] = _videoEditResult!.playbackSpeed
            .toString();
        if (_videoEditResult!.music != null) {
          request.fields['musicTrack'] = _videoEditResult!.music!.title;
        }
      }

      if (_selectedMedia != null && _isVideo) {
        request.files.add(
          await http.MultipartFile.fromPath(
            'video',
            _selectedMedia!.path,
            contentType: MediaType('video', 'mp4'),
          ),
        );
      } else if (_selectedMedia != null && !_isVideo) {
        request.files.add(
          await http.MultipartFile.fromPath(
            'image',
            _selectedMedia!.path,
            contentType: MediaType('image', 'jpeg'),
          ),
        );
      }

      if (_thumbnailFile != null && _isVideo) {
        request.files.add(
          await http.MultipartFile.fromPath(
            'thumbnail',
            _thumbnailFile!.path,
            contentType: MediaType('image', 'jpeg'),
          ),
        );
      }

      final streamedResponse = await request.send();
      final response = await http.Response.fromStream(streamedResponse);

      if (!mounted) return;

      if (response.statusCode == 200 || response.statusCode == 201) {
        await _resetUploadForm();
        if (!mounted) return;
        Get.snackbar(
          _selectedTab == 1 ? 'Reel Shared' : 'Posted',
          _selectedTab == 1
              ? 'Your reel is live!'
              : 'Your post has been shared.',
          backgroundColor: _surfaceColor,
          colorText: AppColors.accent,
          snackPosition: SnackPosition.BOTTOM,
          margin: const EdgeInsets.all(14),
          borderRadius: 14,
        );
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ProfileScreen(userId: _auth.userId.value),
          ),
        );
      } else {
        Get.snackbar(
          'Upload Failed (${response.statusCode})',
          _uploadErrorMessage(response),
          backgroundColor: _surfaceColor,
          colorText: Colors.redAccent,
          duration: const Duration(seconds: 5),
          snackPosition: SnackPosition.BOTTOM,
          margin: const EdgeInsets.all(14),
          borderRadius: 14,
        );
      }
    } catch (e) {
      if (!mounted) return;
      String errorMsg = e.toString();
      final msg = errorMsg.toLowerCase();
      if (msg.contains('socketexception') ||
          msg.contains('network') ||
          msg.contains('connection failed') ||
          msg.contains('unreachable')) {
        errorMsg = "Please check your internet connection";
      }

      Get.snackbar(
        'Upload Failed',
        errorMsg,
        backgroundColor: _surfaceColor,
        colorText: Colors.redAccent,
        duration: const Duration(seconds: 5),
        snackPosition: SnackPosition.BOTTOM,
        margin: const EdgeInsets.all(14),
        borderRadius: 14,
      );
    } finally {
      if (mounted) setState(() => isUploading = false);
    }
  }

  Future<void> _resetUploadForm() async {
    await _videoController?.dispose();
    _videoController = null;
    _captionController.clear();
    _locationController.clear();
    if (!mounted) return;
    setState(() {
      _selectedMedia = null;
      _originalPhotoFile = null;
      _originalVideoFile = null;
      _thumbnailFile = null;
      _isVideo = false;
      _isVideoInitialized = false;
      _selectedInterestId = null;
      _selectedInterestName = null;
      _videoEditResult = null;
      _taggedUsers = [];
    });
  }

  String _uploadErrorMessage(http.Response response) {
    var message = 'Something went wrong. Try again.';
    if (response.body.isNotEmpty) {
      try {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          final raw = decoded['message'] ?? decoded['error'];
          if (raw is String && raw.trim().isNotEmpty) message = raw.trim();
        }
      } catch (_) {
        message = response.body.trim();
      }
    }
    final normalized = message.toLowerCase();
    if (normalized.contains('profile') && normalized.contains('complete')) {
      return 'Unable to upload this reel right now. Please try again.';
    }
    return message;
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final isDark = _isDark;
      final isReel = _selectedTab == 1;
      final canPost = !isUploading && _selectedMedia != null;

      return Scaffold(
        backgroundColor: isDark ? Colors.black : Colors.white,
        body: Stack(
          children: [
            if (isDark)
              Positioned.fill(
                child: Image.asset(
                  'assets/background_skilltok.png',
                  fit: BoxFit.cover,
                ),
              )
            else
              Positioned.fill(
                child: Image.asset(
                  'assets/light_theme.jpeg',
                  fit: BoxFit.cover,
                ),
              ),
            if (isDark)
              Positioned.fill(
                child: Container(color: Colors.black.withValues(alpha: 0.78)),
              ),

            SafeArea(
              child: Column(
                children: [
                  _AppBar(
                    canPost: canPost,
                    isUploading: isUploading,
                    isReel: isReel,
                    onPost: uploadPost,
                    onCancel: () {
                      if (_selectedMedia != null ||
                          _captionController.text.isNotEmpty) {
                        _resetUploadForm();
                      } else {
                        if (Navigator.canPop(context)) Navigator.pop(context);
                      }
                    },
                  ),
                  // Tabs
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 4,
                    ),
                    child: Container(
                      height: 50,
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: _surfaceColor,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: _borderColor),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _TabItem(
                            label: 'Post',
                            icon: Icons.grid_on_rounded,
                            selected: _selectedTab == 0,
                            onTap: isUploading
                                ? () {}
                                : () async {
                              await _videoController?.dispose();
                              _videoController = null;
                              setState(() {
                                _selectedTab = 0;
                                _selectedMedia = null;
                                _originalPhotoFile = null;
                                _originalVideoFile = null;
                                _thumbnailFile = null;
                                _isVideoInitialized = false;
                                _taggedUsers = [];
                              });
                            },
                          ),
                          _TabItem(
                            label: 'Reel',
                            icon: Icons.play_circle_outline_rounded,
                            selected: _selectedTab == 1,
                            onTap: isUploading
                                ? () {}
                                : () async {
                              await _videoController?.dispose();
                              _videoController = null;
                              setState(() {
                                _selectedTab = 1;
                                _selectedMedia = null;
                                _originalPhotoFile = null;
                                _originalVideoFile = null;
                                _thumbnailFile = null;
                                _isVideoInitialized = false;
                                _taggedUsers = [];
                              });
                            },
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 14),

                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(18, 4, 18, 32),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // ── Media area ──
                          GestureDetector(
                            onTap: isUploading
                                ? null
                                : (_isVideo && _isVideoInitialized
                                ? _togglePlayPause
                                : _showMediaPicker),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 300),
                              curve: Curves.easeOutCubic,
                              width: double.infinity,
                              height: isReel ? 480 : 250,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(22),
                                color: _surfaceColor,
                                border: Border.all(
                                  color: _selectedMedia != null
                                      ? AppColors.accent.withValues(alpha: 0.35)
                                      : _borderColor,
                                ),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: _selectedMedia != null
                                  ? (_isVideo
                                  ? _buildVideoPreview()
                                  : _buildImagePreview())
                                  : _buildUploadPlaceholder(isReel),
                            ),
                          ),

                          const SizedBox(height: 16),

                          // ── Caption ──
                          _Panel(
                            padding: const EdgeInsets.all(14),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    gradient: const LinearGradient(
                                      colors: [
                                        AppColors.accent,
                                        AppColors.accentDark,
                                      ],
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: AppColors.accent.withValues(
                                          alpha: 0.35,
                                        ),
                                        blurRadius: 14,
                                        offset: const Offset(0, 4),
                                      ),
                                    ],
                                  ),
                                  child: Icon(
                                    Icons.person,
                                    color: isDark ? Colors.black : Colors.white,
                                    size: 22,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: TextField(
                                    controller: _captionController,
                                    maxLines: null,
                                    minLines: 1,
                                    enabled: !isUploading,
                                    cursorColor: AppColors.accent,
                                    style: TextStyle(
                                      color: _textColor,
                                      fontSize: 15,
                                      height: 1.4,
                                    ),
                                    decoration: InputDecoration(
                                      hintText: isReel
                                          ? 'Describe your reel…'
                                          : "What's on your mind?",
                                      hintStyle: TextStyle(
                                        color: _textDimColor,
                                        fontSize: 15,
                                      ),
                                      border: InputBorder.none,
                                      isDense: true,
                                      contentPadding:
                                      const EdgeInsets.symmetric(
                                        vertical: 8,
                                      ),
                                      counterText: "",
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(height: 14),

                          // ── Interest dropdown ──
                          _Panel(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 4,
                            ),
                            child: Obx(() {
                              if (_auth.isLoadingInterests.value) {
                                return const Padding(
                                  padding: EdgeInsets.symmetric(vertical: 18),
                                  child: Center(
                                    child: SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: AppColors.accent,
                                      ),
                                    ),
                                  ),
                                );
                              }
                              final items = _auth.userInterests.isNotEmpty
                                  ? _auth.userInterests
                                  : _auth.interests;
                              return Row(
                                children: [
                                  Container(
                                    width: 36,
                                    height: 36,
                                    decoration: BoxDecoration(
                                      color: AppColors.accent.withValues(
                                        alpha: 0.12,
                                      ),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: const Icon(
                                      Icons.interests_outlined,
                                      color: AppColors.accent,
                                      size: 20,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: DropdownButtonHideUnderline(
                                      child: DropdownButton<String>(
                                        isExpanded: true,
                                        dropdownColor: _surfaceHiColor,
                                        borderRadius: BorderRadius.circular(12),
                                        value: _selectedInterestId,
                                        hint: Text(
                                          items.isEmpty
                                              ? 'No interests available'
                                              : 'Select Interest',
                                          style: TextStyle(
                                            color: _textDimColor,
                                            fontSize: 15,
                                          ),
                                        ),
                                        icon: Icon(
                                          Icons.keyboard_arrow_down_rounded,
                                          color: _textMutedColor,
                                        ),
                                        style: TextStyle(
                                          color: _textColor,
                                          fontSize: 15,
                                        ),
                                        items: items.map((i) {
                                          final id = (i['_id'] ?? i['id'] ?? '')
                                              .toString();
                                          final name =
                                          (i['name'] ??
                                              i['title'] ??
                                              'Unnamed')
                                              .toString();
                                          return DropdownMenuItem<String>(
                                            value: id,
                                            child: Text(
                                              name,
                                              style: TextStyle(
                                                color: _textColor,
                                              ),
                                            ),
                                          );
                                        }).toList(),
                                        onChanged: isUploading
                                            ? null
                                            : (val) {
                                          final picked = items.firstWhere(
                                                (e) =>
                                            (e['_id'] ?? e['id'])
                                                .toString() ==
                                                val,
                                            orElse: () => {},
                                          );
                                          setState(() {
                                            _selectedInterestId = val;
                                            _selectedInterestName =
                                                (picked['name'] ??
                                                    picked['title'] ??
                                                    '')
                                                    .toString();
                                          });
                                        },
                                      ),
                                    ),
                                  ),
                                ],
                              );
                            }),
                          ),

                          const SizedBox(height: 14),

                          // ── Location Selector ──
                          _Panel(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    const Icon(
                                      Icons.location_on_rounded,
                                      color: AppColors.accent,
                                      size: 20,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: TextField(
                                        controller: _locationController,
                                        focusNode: _locationFocusNode,
                                        enabled: !isUploading,
                                        cursorColor: AppColors.accent,
                                        style: TextStyle(
                                          color: _textColor,
                                          fontSize: 14,
                                        ),
                                        onChanged: (val) =>
                                            _onLocationQueryChanged(val),
                                        decoration: InputDecoration(
                                          hintText:
                                          'Add Location (e.g. Mumbai, India)…',
                                          hintStyle: TextStyle(
                                            color: _textDimColor,
                                            fontSize: 14,
                                          ),
                                          border: InputBorder.none,
                                          isDense: true,
                                          contentPadding:
                                          const EdgeInsets.symmetric(
                                            vertical: 6,
                                          ),
                                        ),
                                      ),
                                    ),
                                    if (_isSearchingLocation)
                                      const Padding(
                                        padding: EdgeInsets.symmetric(
                                          horizontal: 4,
                                        ),
                                        child: SizedBox(
                                          width: 16,
                                          height: 16,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: AppColors.accent,
                                          ),
                                        ),
                                      )
                                    else if (_locationController
                                        .text
                                        .isNotEmpty)
                                      GestureDetector(
                                        onTap: () {
                                          _locationController.clear();
                                          _locationDebounceTimer?.cancel();
                                          setState(() {
                                            _locationSuggestions = [];
                                            _showLocationSuggestions = false;
                                          });
                                        },
                                        child: Icon(
                                          Icons.close_rounded,
                                          color: isDark
                                              ? Colors.white54
                                              : Colors.black54,
                                          size: 18,
                                        ),
                                      ),
                                  ],
                                ),
                                if (_showLocationSuggestions &&
                                    _locationController.text.trim().length >=
                                        2) ...[
                                  const SizedBox(height: 6),
                                  if (_locationSuggestions.isNotEmpty)
                                    Container(
                                      constraints: const BoxConstraints(
                                        maxHeight: 180,
                                      ),
                                      margin: const EdgeInsets.only(
                                        top: 4,
                                        bottom: 6,
                                      ),
                                      decoration: BoxDecoration(
                                        color: _surfaceHiColor,
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(
                                          color: isDark
                                              ? Colors.white12
                                              : Colors.grey.shade300,
                                        ),
                                      ),
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(10),
                                        child: ListView.separated(
                                          shrinkWrap: true,
                                          padding: EdgeInsets.zero,
                                          itemCount:
                                          _locationSuggestions.length,
                                          separatorBuilder: (_, __) => Divider(
                                            height: 1,
                                            color: isDark
                                                ? Colors.white10
                                                : Colors.grey.shade300,
                                          ),
                                          itemBuilder: (context, index) {
                                            final item =
                                            _locationSuggestions[index];
                                            return InkWell(
                                              onTap: () {
                                                _locationController.text =
                                                    item.fullAddress;
                                                _locationDebounceTimer
                                                    ?.cancel();
                                                setState(() {
                                                  _locationSuggestions = [];
                                                  _showLocationSuggestions =
                                                  false;
                                                });
                                                FocusScope.of(
                                                  context,
                                                ).unfocus();
                                              },
                                              child: Padding(
                                                padding:
                                                const EdgeInsets.symmetric(
                                                  horizontal: 12,
                                                  vertical: 8,
                                                ),
                                                child: Row(
                                                  children: [
                                                    const Icon(
                                                      Icons
                                                          .location_on_outlined,
                                                      color: AppColors.accent,
                                                      size: 16,
                                                    ),
                                                    const SizedBox(width: 8),
                                                    Expanded(
                                                      child: Column(
                                                        crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                        children: [
                                                          Text(
                                                            item.title,
                                                            style: TextStyle(
                                                              color: _textColor,
                                                              fontSize: 13,
                                                              fontWeight:
                                                              FontWeight
                                                                  .w600,
                                                            ),
                                                          ),
                                                          if (item
                                                              .subtitle
                                                              .isNotEmpty)
                                                            Text(
                                                              item.subtitle,
                                                              style: TextStyle(
                                                                color:
                                                                _textDimColor,
                                                                fontSize: 11,
                                                              ),
                                                              maxLines: 1,
                                                              overflow:
                                                              TextOverflow
                                                                  .ellipsis,
                                                            ),
                                                        ],
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            );
                                          },
                                        ),
                                      ),
                                    )
                                  else if (!_isSearchingLocation)
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 6,
                                      ),
                                      child: Text(
                                        'No locations found',
                                        style: TextStyle(
                                          color: _textDimColor,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ),
                                ],
                                const SizedBox(height: 8),
                                SingleChildScrollView(
                                  scrollDirection: Axis.horizontal,
                                  child: Row(
                                    children:
                                    [
                                      'Mumbai',
                                      'Delhi',
                                      'Bengaluru',
                                      'Goa',
                                      'Dubai',
                                      'New York',
                                    ].map((city) {
                                      final isSelected = _locationController
                                          .text
                                          .contains(city);
                                      return Padding(
                                        padding: const EdgeInsets.only(
                                          right: 6,
                                        ),
                                        child: ChoiceChip(
                                          label: Text(
                                            city,
                                            style: TextStyle(
                                              fontSize: 11,
                                              color: isSelected
                                                  ? Colors.black
                                                  : (isDark
                                                  ? Colors.white70
                                                  : Colors
                                                  .grey
                                                  .shade800),
                                            ),
                                          ),
                                          selected: isSelected,
                                          selectedColor: AppColors.accent,
                                          backgroundColor: _surfaceHiColor,
                                          onSelected: (selected) {
                                            setState(() {
                                              _locationDebounceTimer
                                                  ?.cancel();
                                              _locationSuggestions = [];
                                              _showLocationSuggestions =
                                              false;
                                              if (selected) {
                                                _locationController.text =
                                                '$city, India';
                                              } else {
                                                _locationController.clear();
                                              }
                                            });
                                          },
                                        ),
                                      );
                                    }).toList(),
                                  ),
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(height: 14),

                          // ── Options ──
                          _Panel(
                            padding: EdgeInsets.zero,
                            child: Column(
                              children: [
                                /*
                                // Tag People option (commented out for now)
                                _OptionTile(
                                  icon: Icons.person_add_alt_1_outlined,
                                  label: _taggedUsers.isNotEmpty
                                      ? 'Tag People (${_taggedUsers.length})'
                                      : 'Tag People',
                                  onTap: _openTagPeopleSheet,
                                ),
                                if (_taggedUsers.isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
                                    child: SingleChildScrollView(
                                      scrollDirection: Axis.horizontal,
                                      child: Row(
                                        children: _taggedUsers.map((user) {
                                          return Container(
                                            margin: const EdgeInsets.only(right: 6),
                                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                            decoration: BoxDecoration(
                                              color: AppColors.accent.withValues(alpha: 0.18),
                                              borderRadius: BorderRadius.circular(16),
                                              border: Border.all(color: AppColors.accent.withValues(alpha: 0.35)),
                                            ),
                                            child: Row(
                                              children: [
                                                Text(
                                                  '@${user['username']}',
                                                  style: TextStyle(color: _textColor, fontSize: 12, fontWeight: FontWeight.w600),
                                                ),
                                                const SizedBox(width: 4),
                                                GestureDetector(
                                                  onTap: () {
                                                    setState(() {
                                                      _taggedUsers.remove(user);
                                                    });
                                                  },
                                                  child: Icon(Icons.close_rounded, color: isDark ? Colors.white70 : Colors.black54, size: 14),
                                                ),
                                              ],
                                            ),
                                          );
                                        }).toList(),
                                      ),
                                    ),
                                  ),
                                const _OptionDivider(),
                                */
                                _OptionTile(
                                  icon: Icons.location_on_outlined,
                                  label: 'Add Location',
                                  onTap: () {
                                    _locationFocusNode.requestFocus();
                                  },
                                ),
                                const _OptionDivider(),
                                if (_isVideo) ...[
                                  _OptionTile(
                                    icon: Icons.music_note_outlined,
                                    label: _videoEditResult?.music != null
                                        ? 'Music: ${_videoEditResult!.music!.title}'
                                        : 'Add Music',
                                    onTap: _openMediaEditor,
                                  ),
                                  const _OptionDivider(),
                                ],
                                _OptionTile(
                                  icon: Icons.closed_caption_outlined,
                                  label:
                                  _videoEditResult
                                      ?.textOverlays
                                      .isNotEmpty ==
                                      true
                                      ? 'Text Overlays (${_videoEditResult!.textOverlays.length})'
                                      : 'Add Text / Overlays',
                                  onTap: _openMediaEditor,
                                ),
                                const _OptionDivider(),
                                _OptionTile(
                                  icon: Icons.auto_awesome_outlined,
                                  label: _videoEditResult != null
                                      ? 'Edit ${_isVideo ? 'Clip' : 'Photo'} (Filter: ${_videoEditResult!.filter.name})'
                                      : 'Edit ${_isVideo ? 'Clip' : 'Photo'} & Filters ✨',
                                  onTap: _openMediaEditor,
                                ),
                                const _OptionDivider(),
                                _OptionTile(
                                  icon: Icons.tune_rounded,
                                  label: 'Advanced Settings',
                                  onTap: () {},
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),

            if (isUploading)
              Positioned.fill(
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
                  child: Container(
                    color: Colors.black.withValues(alpha: 0.55),
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const SizedBox(
                            width: 56,
                            height: 56,
                            child: CircularProgressIndicator(
                              strokeWidth: 3,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                AppColors.accent,
                              ),
                            ),
                          ),
                          const SizedBox(height: 18),
                          Text(
                            isReel ? 'Uploading Reel…' : 'Posting…',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            "Don't close this screen",
                            style: TextStyle(
                              color: AppColors.textDim,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
    });
  }

  // ───────────────────────────── Previews ─────────────────────────────
  Widget _buildVideoPreview() {
    if (!_isVideoInitialized || _videoController == null) {
      return const Center(
        child: CircularProgressIndicator(
          color: AppColors.accent,
          strokeWidth: 2.5,
        ),
      );
    }

    Widget playerWidget = FittedBox(
      fit: BoxFit.cover,
      child: SizedBox(
        width: _videoController!.value.size.width,
        height: _videoController!.value.size.height,
        child: VideoPlayer(_videoController!),
      ),
    );

    if (_videoEditResult != null) {
      final res = _videoEditResult!;
      if (res.isFlipped || res.rotationAngle != 0) {
        playerWidget = Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..rotateZ(res.rotationAngle * 3.1415926535 / 180)
            ..multiply(
              Matrix4.diagonal3Values(res.isFlipped ? -1.0 : 1.0, 1.0, 1.0),
            ),
          child: playerWidget,
        );
      }
      if (res.filter.matrix != null) {
        playerWidget = ColorFiltered(
          colorFilter: ColorFilter.matrix(res.filter.matrix!),
          child: playerWidget,
        );
      }
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        return Stack(
          fit: StackFit.expand,
          children: [
            playerWidget,

            // Render Text Overlays
            if (_videoEditResult != null &&
                _videoEditResult!.textOverlays.isNotEmpty)
              ..._videoEditResult!.textOverlays.map((item) {
                return Positioned(
                  left: item.position.dx * constraints.maxWidth,
                  top: item.position.dy * constraints.maxHeight,
                  child: FractionalTranslation(
                    translation: const Offset(-0.5, -0.5),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: item.bgMode == 1
                            ? item.bgColor
                            : item.bgMode == 2
                            ? item.bgColor.withValues(alpha: 0.4)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(8),
                        border: item.bgMode == 3
                            ? Border.all(color: item.textColor, width: 2)
                            : null,
                      ),
                      child: Text(
                        item.text,
                        textAlign: item.alignment,
                        style: TextStyle(
                          color: item.textColor,
                          fontSize: item.fontSize * 0.65,
                          fontWeight: item.fontStyle == 'Strong'
                              ? FontWeight.w900
                              : FontWeight.bold,
                          shadows: item.bgMode == 0
                              ? const [
                            Shadow(
                              color: Colors.black87,
                              blurRadius: 6,
                              offset: Offset(0, 2),
                            ),
                          ]
                              : null,
                        ),
                      ),
                    ),
                  ),
                );
              }),

            // Render Sticker Overlays
            if (_videoEditResult != null &&
                _videoEditResult!.stickerOverlays.isNotEmpty)
              ..._videoEditResult!.stickerOverlays.map((stk) {
                return Positioned(
                  left: stk.position.dx * constraints.maxWidth,
                  top: stk.position.dy * constraints.maxHeight,
                  child: FractionalTranslation(
                    translation: const Offset(-0.5, -0.5),
                    child: Text(
                      stk.emoji,
                      style: const TextStyle(fontSize: 28),
                    ),
                  ),
                );
              }),

            // top shade & music badge
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: Container(
                height: 70,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withValues(alpha: 0.7),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
            if (_videoEditResult?.music != null)
              Positioned(
                top: 12,
                left: 12,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.65),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.accent, width: 1.0),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.music_note_rounded,
                        color: AppColors.accent,
                        size: 14,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        _videoEditResult!.music!.title,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

            // bottom shade
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: Container(
                height: 90,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    colors: [
                      Colors.black.withValues(alpha: 0.75),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),

            // Floating Edit Button (Centered above progress bar)
            Positioned(
              bottom: 58,
              left: 0,
              right: 0,
              child: Center(
                child: GestureDetector(
                  onTap: _openMediaEditor,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [AppColors.accent, AppColors.accentDark],
                      ),
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.accent.withValues(alpha: 0.4),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.auto_awesome_rounded,
                          color: Colors.black,
                          size: 18,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          _isVideo
                              ? 'Edit Reel & Filters ✨'
                              : 'Edit Photo & Filters ✨',
                          style: const TextStyle(
                            color: Colors.black,
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            // play/pause
            Center(
              child: ValueListenableBuilder(
                valueListenable: _videoController!,
                builder: (_, VideoPlayerValue val, __) {
                  return AnimatedOpacity(
                    opacity: val.isPlaying ? 0.0 : 1.0,
                    duration: const Duration(milliseconds: 200),
                    child: Container(
                      width: 62,
                      height: 62,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.black.withValues(alpha: 0.55),
                        border: Border.all(
                          color: AppColors.accent.withValues(alpha: 0.5),
                          width: 1.5,
                        ),
                      ),
                      child: const Icon(
                        Icons.play_arrow_rounded,
                        color: Colors.white,
                        size: 34,
                      ),
                    ),
                  );
                },
              ),
            ),
            // progress
            Positioned(
              bottom: 12,
              left: 14,
              right: 14,
              child: ValueListenableBuilder(
                valueListenable: _videoController!,
                builder: (_, VideoPlayerValue val, __) {
                  final duration = val.duration.inMilliseconds;
                  final position = val.position.inMilliseconds;
                  final progress = duration > 0 ? position / duration : 0.0;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: progress.clamp(0.0, 1.0),
                          backgroundColor: Colors.white.withValues(alpha: 0.18),
                          valueColor: const AlwaysStoppedAnimation<Color>(
                            AppColors.accent,
                          ),
                          minHeight: 3,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${_formatDuration(val.position)} / ${_formatDuration(val.duration)}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
            _ChangeChip(onTap: _showMediaPicker),
          ],
        );
      },
    );
  }

  Widget _buildImagePreview() {
    return GestureDetector(
      onTap: _openMediaEditor,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.file(_selectedMedia!, fit: BoxFit.cover),
          _ChangeChip(onTap: _showMediaPicker),
        ],
      ),
    );
  }

  Widget _buildUploadPlaceholder(bool isReel) {
    final isDark = _isDark;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 72,
          height: 72,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: AppColors.accent.withValues(alpha: 0.12),
            border: Border.all(color: AppColors.accent.withValues(alpha: 0.35)),
          ),
          child: Icon(
            isReel
                ? Icons.video_camera_back_outlined
                : Icons.add_photo_alternate_outlined,
            color: AppColors.accent,
            size: 34,
          ),
        ),
        const SizedBox(height: 14),
        Text(
          isReel ? 'Upload your reel' : 'Upload a photo or video',
          style: TextStyle(
            color: isDark ? Colors.white : Colors.black87,
            fontSize: 16,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.2,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          isReel
              ? 'Short videos up to 2 minutes'
              : 'Tap to select from gallery or camera',
          style: TextStyle(color: _textDimColor, fontSize: 13),
        ),
        if (isReel) ...[
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: AppColors.accent.withValues(alpha: 0.4),
              ),
            ),
            child: const Text(
              'Max 120 sec · MP4 / MOV',
              style: TextStyle(
                color: AppColors.accent,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ],
    );
  }

  String _formatDuration(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }
}

class _AppBar extends StatelessWidget {
  final bool canPost;
  final bool isUploading;
  final bool isReel;
  final VoidCallback onPost;
  final VoidCallback onCancel;

  const _AppBar({
    required this.canPost,
    required this.isUploading,
    required this.isReel,
    required this.onPost,
    required this.onCancel,
  });

  bool get _isDark {
    return Get.isRegistered<ThemeController>()
        ? ThemeController.to.isDarkMode.value
        : true;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = _isDark;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          IconButton(
            onPressed: isUploading ? null : onCancel,
            icon: Icon(
              Icons.close_rounded,
              color: isDark ? Colors.white : Colors.black87,
              size: 28,
            ),
            splashRadius: 24,
          ),
          Expanded(
            child: Center(
              child: Text(
                isReel ? 'Create Reel' : 'Create Post',
                style: TextStyle(
                  color: isDark ? Colors.white : Colors.black87,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.3,
                ),
              ),
            ),
          ),
          GestureDetector(
            onTap: canPost ? onPost : null,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                gradient: canPost
                    ? const LinearGradient(
                  colors: [AppColors.accent, AppColors.accentDark],
                )
                    : null,
                color: canPost
                    ? null
                    : (isDark ? AppColors.surface : Colors.grey.shade200),
                border: Border.all(
                  color: canPost
                      ? Colors.transparent
                      : (isDark ? AppColors.border : Colors.grey.shade300),
                ),
                boxShadow: canPost
                    ? [
                  BoxShadow(
                    color: AppColors.accent.withValues(alpha: 0.35),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ]
                    : null,
              ),
              child: Text(
                'Post',
                style: TextStyle(
                  color: canPost
                      ? Colors.black
                      : (isDark ? AppColors.textDim : Colors.grey.shade600),
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                  letterSpacing: 0.1,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TabItem extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _TabItem({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  bool get _isDark {
    return Get.isRegistered<ThemeController>()
        ? ThemeController.to.isDarkMode.value
        : true;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = _isDark;
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            gradient: selected
                ? const LinearGradient(
              colors: [AppColors.accent, AppColors.accentDark],
            )
                : null,
            boxShadow: selected
                ? [
              BoxShadow(
                color: AppColors.accent.withValues(alpha: 0.28),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ]
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                color: selected
                    ? Colors.black
                    : (isDark ? AppColors.textMuted : Colors.grey.shade700),
                size: 18,
              ),
              const SizedBox(width: 8),
              Text(
                label,
                style: TextStyle(
                  color: selected
                      ? Colors.black
                      : (isDark ? AppColors.textMuted : Colors.grey.shade700),
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.1,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  const _Panel({required this.child, this.padding = EdgeInsets.zero});

  bool get _isDark {
    return Get.isRegistered<ThemeController>()
        ? ThemeController.to.isDarkMode.value
        : true;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = _isDark;
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        color: isDark ? AppColors.surface : Colors.grey.shade100,
        border: Border.all(
          color: isDark ? AppColors.border : Colors.grey.shade300,
        ),
      ),
      child: child,
    );
  }
}

class _OptionDivider extends StatelessWidget {
  const _OptionDivider();

  bool get _isDark {
    return Get.isRegistered<ThemeController>()
        ? ThemeController.to.isDarkMode.value
        : true;
  }

  @override
  Widget build(BuildContext context) => Container(
    height: 1,
    color: _isDark ? AppColors.border : Colors.grey.shade300,
  );
}

class _OptionTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _OptionTile({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  bool get _isDark {
    return Get.isRegistered<ThemeController>()
        ? ThemeController.to.isDarkMode.value
        : true;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = _isDark;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: AppColors.accent.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: AppColors.accent, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  color: isDark ? Colors.white : Colors.black87,
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              color: isDark ? AppColors.textDim : Colors.grey.shade600,
              size: 22,
            ),
          ],
        ),
      ),
    );
  }
}

class _BottomSheetOption extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _BottomSheetOption({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  bool get _isDark {
    return Get.isRegistered<ThemeController>()
        ? ThemeController.to.isDarkMode.value
        : true;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = _isDark;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: AppColors.accent.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: AppColors.accent, size: 22),
            ),
            const SizedBox(width: 14),
            Text(
              label,
              style: TextStyle(
                color: isDark ? Colors.white : Colors.black87,
                fontSize: 15,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChangeChip extends StatelessWidget {
  final VoidCallback onTap;
  const _ChangeChip({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: 12,
      right: 12,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.55),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.accent.withValues(alpha: 0.4)),
          ),
          child: const Row(
            children: [
              Icon(Icons.swap_horiz_rounded, color: AppColors.accent, size: 15),
              SizedBox(width: 5),
              Text(
                'Change',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
