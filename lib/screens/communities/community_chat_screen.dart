import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:video_player/video_player.dart';
import '../../core/controllers/community_controller.dart';
import '../../model/community_model.dart';
import '../../model/community_message_model.dart';
import '../../widgets/full_screen_image_viewer.dart';
import 'community_detail_screen.dart';

class CommunityChatScreen extends StatefulWidget {
  final CommunityModel community;

  const CommunityChatScreen({super.key, required this.community});

  @override
  State<CommunityChatScreen> createState() => _CommunityChatScreenState();
}

class _CommunityChatScreenState extends State<CommunityChatScreen> {
  final _messageCtrl = TextEditingController();
  final _scrollController = ScrollController();
  late final CommunityController _ctrl;
  final _picker = ImagePicker();

  late CommunityModel _currentCommunity;
  Timer? _pollingTimer;
  bool _isUploadingFile = false;

  @override
  void initState() {
    super.initState();
    _ctrl = Get.isRegistered<CommunityController>()
        ? Get.find<CommunityController>()
        : Get.put(CommunityController());
    _currentCommunity = widget.community;
    _ctrl.fetchMessages(_currentCommunity.id);
    _ctrl.fetchCommunityDetails(_currentCommunity.id);

    // Start periodic REST polling to simulate real-time chat & settings update (every 5 seconds)
    _pollingTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (mounted) {
        _ctrl.fetchMessages(_currentCommunity.id);
        _ctrl.fetchCommunityDetails(_currentCommunity.id);
      }
    });
  }

  @override
  void dispose() {
    _pollingTimer?.cancel();
    _messageCtrl.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        0.0,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  Future<void> _sendMessage() async {
    final text = _messageCtrl.text.trim();
    if (text.isEmpty) return;

    _messageCtrl.clear();
    final ok = await _ctrl.sendChatMessage(_currentCommunity.id, text, 'text');
    if (ok) {
      _scrollToBottom();
    }
  }

  Future<void> _pickAndUploadMedia(bool isVideo) async {
    try {
      final XFile? media = isVideo
          ? await _picker.pickVideo(source: ImageSource.gallery)
          : await _picker.pickImage(source: ImageSource.gallery, imageQuality: 80);

      if (media == null) return;

      setState(() => _isUploadingFile = true);

      final url = await _ctrl.uploadChatMedia(File(media.path));
      if (url != null && url.isNotEmpty) {
        final ok = await _ctrl.sendChatMessage(
          _currentCommunity.id,
          url,
          isVideo ? 'video' : 'image',
        );
        if (ok) _scrollToBottom();
      } else {
        Get.snackbar(
          'Upload Failed',
          'Media file upload failed. Please try again.',
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: const Color(0xffFF4C6A).withValues(alpha: 0.9),
          colorText: Colors.white,
        );
      }
    } catch (e) {
      debugPrint('Media sharing error: $e');
    } finally {
      if (mounted) setState(() => _isUploadingFile = false);
    }
  }

  void _showAttachmentMenu() {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xff111111),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Share Media',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _attachmentItem(
                    icon: Icons.image_rounded,
                    label: 'Image',
                    color: Colors.blueAccent,
                    onTap: () {
                      Navigator.pop(context);
                      _pickAndUploadMedia(false);
                    },
                  ),
                  _attachmentItem(
                    icon: Icons.video_collection_rounded,
                    label: 'Video',
                    color: Colors.purpleAccent,
                    onTap: () {
                      Navigator.pop(context);
                      _pickAndUploadMedia(true);
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _attachmentItem({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          CircleAvatar(
            radius: 28,
            backgroundColor: color.withOpacity(0.15),
            child: Icon(icon, color: color, size: 28),
          ),
          const SizedBox(height: 8),
          Text(label, style: const TextStyle(color: Colors.white70, fontSize: 13)),
        ],
      ),
    );
  }

  void _showSettingsMenu() {
    final isOwner = _ctrl.isOwner(_currentCommunity);
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xff161616),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final liveCommunity = _ctrl.communities.firstWhere(
              (c) => c.id == _currentCommunity.id,
              orElse: () => _currentCommunity,
            );
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Group Settings',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (isOwner) ...[
                      SwitchListTile(
                        activeColor: const Color(0xff00F5A0),
                        title: const Text(
                          'Restrict Messaging',
                          style: TextStyle(color: Colors.white, fontSize: 15),
                        ),
                        subtitle: const Text(
                          'Only admins can send messages to the group',
                          style: TextStyle(color: Colors.white54, fontSize: 12),
                        ),
                        value: liveCommunity.onlyAdminsCanMessage,
                        onChanged: (val) async {
                          final success = await _ctrl.toggleAdminMessaging(_currentCommunity.id, val);
                          if (success) {
                            setModalState(() {});
                            if (mounted) setState(() {});
                          }
                        },
                      ),
                    ] else ...[
                      const Text(
                        'Only the owner of this community can modify settings.',
                        style: TextStyle(color: Colors.white54, fontSize: 14),
                      ),
                    ],
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showReactionPicker(CommunityMessageModel message) {
    final emojis = ['👍', '❤️', '😂', '😮', '😢', '🙏', '🔥', '👏'];
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xff1A1A1A),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'React to Message',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 16,
                  runSpacing: 16,
                  children: emojis.map((emoji) {
                    final isMyReaction = message.reactions.any((r) => r.emoji == emoji && r.isMyReaction);
                    return GestureDetector(
                      onTap: () {
                        Navigator.pop(context);
                        _ctrl.toggleMessageReaction(_currentCommunity.id, message.id, emoji);
                      },
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: isMyReaction ? const Color(0xff00F5A0).withValues(alpha: 0.25) : Colors.white.withValues(alpha: 0.08),
                          shape: BoxShape.circle,
                          border: isMyReaction ? Border.all(color: const Color(0xff00F5A0)) : null,
                        ),
                        child: Text(
                          emoji,
                          style: const TextStyle(fontSize: 26),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _chatBubble(CommunityMessageModel message, bool isMe) {
    final timeStr = "${message.createdAt.hour.toString().padLeft(2, '0')}:${message.createdAt.minute.toString().padLeft(2, '0')}";
    final showSenderName = !isMe;

    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: GestureDetector(
        onLongPress: () => _showReactionPicker(message),
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 4),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          constraints: BoxConstraints(
            maxWidth: MediaQuery.of(context).size.width * 0.78,
          ),
          decoration: BoxDecoration(
            color: isMe ? const Color(0xff00402b) : const Color(0xff1A1A1A),
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(16),
              topRight: const Radius.circular(16),
              bottomLeft: isMe ? const Radius.circular(16) : Radius.zero,
              bottomRight: isMe ? Radius.zero : const Radius.circular(16),
            ),
            border: Border.all(
              color: isMe
                  ? const Color(0xff00F5A0).withValues(alpha: 0.15)
                  : Colors.white.withValues(alpha: 0.05),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (showSenderName) ...[
                Text(
                  message.senderName,
                  style: const TextStyle(
                    color: Color(0xff00F5A0),
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
              ],
              _bubbleContent(message),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  GestureDetector(
                    onTap: () => _showReactionPicker(message),
                    child: const Icon(
                      Icons.add_reaction_outlined,
                      color: Colors.white38,
                      size: 16,
                    ),
                  ),
                  Text(
                    timeStr,
                    style: const TextStyle(color: Colors.white38, fontSize: 10),
                  ),
                ],
              ),
              if (message.reactions.isNotEmpty) ...[
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: message.reactions.map((r) {
                    return GestureDetector(
                      onTap: () => _ctrl.toggleMessageReaction(_currentCommunity.id, message.id, r.emoji),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: r.isMyReaction
                              ? const Color(0xff00F5A0).withValues(alpha: 0.2)
                              : Colors.white.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: r.isMyReaction
                                ? const Color(0xff00F5A0)
                                : Colors.white24,
                            width: 1,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(r.emoji, style: const TextStyle(fontSize: 13)),
                            const SizedBox(width: 4),
                            Text(
                              '${r.count}',
                              style: TextStyle(
                                color: r.isMyReaction ? const Color(0xff00F5A0) : Colors.white70,
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _bubbleContent(CommunityMessageModel message) {
    if (message.messageType == 'image') {
      return GestureDetector(
        onTap: () => _openFullScreenMedia(message.content, false),
        child: Container(
          margin: const EdgeInsets.only(top: 4),
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
          ),
          constraints: const BoxConstraints(maxHeight: 200),
          child: Image.network(
            message.content,
            fit: BoxFit.cover,
            loadingBuilder: (_, child, loadingProgress) {
              if (loadingProgress == null) return child;
              return const SizedBox(
                height: 150,
                child: Center(
                  child: CircularProgressIndicator(color: Color(0xff00F5A0), strokeWidth: 2),
                ),
              );
            },
          ),
        ),
      );
    } else if (message.messageType == 'video') {
      return CommunityVideoBubbleWidget(
        videoUrl: message.content,
        onTapFullScreen: () => _openFullScreenMedia(message.content, true),
      );
    } else {
      final isUrl = Uri.tryParse(message.content)?.hasAbsolutePath ?? false;
      return Text(
        message.content,
        style: TextStyle(
          color: isUrl ? const Color(0xff00F5A0) : Colors.white,
          fontSize: 14.5,
          decoration: isUrl ? TextDecoration.underline : TextDecoration.none,
        ),
      );
    }
  }

  Widget _inputBar() {
    return Row(
      children: [
        IconButton(
          icon: const Icon(Icons.add_circle_outline_rounded, color: Colors.white70, size: 26),
          onPressed: _showAttachmentMenu,
        ),
        Expanded(
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: Colors.white10),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              controller: _messageCtrl,
              style: const TextStyle(color: Colors.white, fontSize: 14),
              maxLines: null,
              decoration: const InputDecoration(
                hintText: 'Type a message...',
                hintStyle: TextStyle(color: Colors.white30, fontSize: 14),
                border: InputBorder.none,
                contentPadding: EdgeInsets.symmetric(vertical: 10),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        GestureDetector(
          onTap: _sendMessage,
          child: const CircleAvatar(
            radius: 20,
            backgroundColor: Color(0xff00F5A0),
            child: Icon(Icons.send_rounded, color: Colors.black, size: 18),
          ),
        ),
      ],
    );
  }

  Widget _restrictedBanner() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.lock_outline_rounded, color: Colors.grey.shade400, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Only admins can send messages. Tap any post to react.',
              style: TextStyle(
                color: Colors.grey.shade400,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }

  void _openFullScreenMedia(String url, bool isVideo) {
    if (isVideo) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => CommunityFullScreenVideoPlayer(videoUrl: url),
        ),
      );
    } else {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => Scaffold(
            backgroundColor: Colors.black,
            appBar: AppBar(
              backgroundColor: Colors.black,
              leading: IconButton(
                icon: const Icon(Icons.close_rounded, color: Colors.white),
                onPressed: () => Navigator.pop(context),
              ),
            ),
            body: Center(
              child: InteractiveViewer(
                child: Image.network(url),
              ),
            ),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final liveCommunity = _ctrl.communities.firstWhere(
        (c) => c.id == _currentCommunity.id,
        orElse: () => _currentCommunity,
      );
      final allowedToMessage = _ctrl.canMessage(liveCommunity);

      return Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: const Color(0xff111111),
          elevation: 1,
          titleSpacing: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 20),
            onPressed: () => Navigator.pop(context),
          ),
          title: Row(
            children: [
              GestureDetector(
                onTap: () {
                  if (liveCommunity.avatar.isNotEmpty) {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => FullScreenImageViewer(
                          imageUrl: liveCommunity.avatar,
                          tag: 'community-avatar-${liveCommunity.id}',
                          title: liveCommunity.name,
                        ),
                      ),
                    );
                  }
                },
                child: Hero(
                  tag: 'community-avatar-${liveCommunity.id}',
                  child: CircleAvatar(
                    radius: 18,
                    backgroundColor: Colors.grey.shade800,
                    backgroundImage: liveCommunity.avatar.isNotEmpty
                        ? NetworkImage(liveCommunity.avatar)
                        : null,
                    child: liveCommunity.avatar.isEmpty
                        ? Text(
                            liveCommunity.name.isNotEmpty ? liveCommunity.name[0].toUpperCase() : 'C',
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                          )
                        : null,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: GestureDetector(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => CommunityDetailScreen(community: liveCommunity),
                      ),
                    );
                  },
                  behavior: HitTestBehavior.opaque,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        liveCommunity.name,
                        style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        liveCommunity.onlyAdminsCanMessage ? 'Admins Only' : 'Public Community',
                        style: TextStyle(
                          color: liveCommunity.onlyAdminsCanMessage ? const Color(0xffFF4C6A) : const Color(0xff00F5A0),
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.settings_rounded, color: Colors.white70),
              onPressed: _showSettingsMenu,
            ),
          ],
        ),
        body: Column(
          children: [
            // ── Chat Messages List ────────────────────────────────
            Expanded(
              child: Obx(() {
                if (_ctrl.isMessagesLoading.value && _ctrl.chatMessages.isEmpty) {
                  return const Center(
                    child: CircularProgressIndicator(color: Color(0xff00F5A0)),
                  );
                }

                if (_ctrl.chatMessages.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.forum_outlined, color: Colors.white30, size: 60),
                        const SizedBox(height: 12),
                        Text(
                          'No announcements or posts in this community yet',
                          style: TextStyle(color: Colors.grey.shade600, fontSize: 14),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          allowedToMessage ? 'Share something with your community members!' : 'Wait for admins to post updates.',
                          style: TextStyle(color: Colors.grey.shade700, fontSize: 12),
                        ),
                      ],
                    ),
                  );
                }

                // removed: Automatically scroll to bottom when new messages load
                // WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());

                return ListView.builder(
                  controller: _scrollController,
                  reverse: true,
                  padding: const EdgeInsets.all(16),
                  itemCount: _ctrl.chatMessages.length,
                  itemBuilder: (context, index) {
                    final message = _ctrl.chatMessages[index];
                    final isMe = message.senderId == _ctrl.myUserId;
                    return _chatBubble(message, isMe);
                  },
                );
              }),
            ),

            if (_isUploadingFile)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 8),
                color: const Color(0xff111111),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SizedBox(
                      height: 16,
                      width: 16,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xff00F5A0)),
                    ),
                    SizedBox(width: 12),
                    Text('Uploading media file...', style: TextStyle(color: Colors.white70, fontSize: 13)),
                  ],
                ),
              ),

            // ── Bottom Input Field or Restrictions Banner ─────────
            SafeArea(
              top: false,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: const BoxDecoration(
                  color: Color(0xff111111),
                  border: Border(top: BorderSide(color: Colors.white10)),
                ),
                child: allowedToMessage
                    ? _inputBar()
                    : _restrictedBanner(),
              ),
            ),
          ],
        ),
      );
    });
  }
}

/// Native inline Video Player widget for Community Chat bubbles
class CommunityVideoBubbleWidget extends StatefulWidget {
  final String videoUrl;
  final VoidCallback onTapFullScreen;

  const CommunityVideoBubbleWidget({
    super.key,
    required this.videoUrl,
    required this.onTapFullScreen,
  });

  @override
  State<CommunityVideoBubbleWidget> createState() => _CommunityVideoBubbleWidgetState();
}

class _CommunityVideoBubbleWidgetState extends State<CommunityVideoBubbleWidget> {
  late VideoPlayerController _controller;
  bool _isInitialized = false;

  @override
  void initState() {
    super.initState();
    _controller = VideoPlayerController.networkUrl(Uri.parse(widget.videoUrl))
      ..initialize().then((_) {
        if (mounted) setState(() => _isInitialized = true);
      });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: widget.onTapFullScreen,
      child: Container(
        margin: const EdgeInsets.only(top: 4),
        constraints: const BoxConstraints(maxHeight: 220, maxWidth: 260),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: Colors.black45,
          borderRadius: BorderRadius.circular(12),
        ),
        child: _isInitialized
            ? Stack(
                alignment: Alignment.center,
                children: [
                  AspectRatio(
                    aspectRatio: _controller.value.aspectRatio > 0 ? _controller.value.aspectRatio : 16 / 9,
                    child: VideoPlayer(_controller),
                  ),
                  GestureDetector(
                    onTap: () {
                      setState(() {
                        _controller.value.isPlaying ? _controller.pause() : _controller.play();
                      });
                    },
                    child: CircleAvatar(
                      radius: 22,
                      backgroundColor: Colors.black.withValues(alpha: 0.6),
                      child: Icon(
                        _controller.value.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                        color: const Color(0xff00F5A0),
                        size: 28,
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: 6,
                    right: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        _formatDuration(_controller.value.duration),
                        style: const TextStyle(color: Colors.white, fontSize: 10),
                      ),
                    ),
                  ),
                ],
              )
            : const SizedBox(
                height: 160,
                child: Center(
                  child: CircularProgressIndicator(color: Color(0xff00F5A0), strokeWidth: 2),
                ),
              ),
      ),
    );
  }

  String _formatDuration(Duration duration) {
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    final minutes = twoDigits(duration.inMinutes.remainder(60));
    final seconds = twoDigits(duration.inSeconds.remainder(60));
    return "$minutes:$seconds";
  }
}

/// Native Full Screen Video Player
class CommunityFullScreenVideoPlayer extends StatefulWidget {
  final String videoUrl;

  const CommunityFullScreenVideoPlayer({super.key, required this.videoUrl});

  @override
  State<CommunityFullScreenVideoPlayer> createState() => _CommunityFullScreenVideoPlayerState();
}

class _CommunityFullScreenVideoPlayerState extends State<CommunityFullScreenVideoPlayer> {
  late VideoPlayerController _controller;
  bool _isInitialized = false;

  @override
  void initState() {
    super.initState();
    _controller = VideoPlayerController.networkUrl(Uri.parse(widget.videoUrl))
      ..initialize().then((_) {
        if (mounted) {
          setState(() => _isInitialized = true);
          _controller.play();
        }
      });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        leading: IconButton(
          icon: const Icon(Icons.close_rounded, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: Center(
        child: _isInitialized
            ? AspectRatio(
                aspectRatio: _controller.value.aspectRatio > 0 ? _controller.value.aspectRatio : 16 / 9,
                child: Stack(
                  alignment: Alignment.bottomCenter,
                  children: [
                    VideoPlayer(_controller),
                    VideoProgressIndicator(
                      _controller,
                      allowScrubbing: true,
                      colors: const VideoProgressColors(
                        playedColor: Color(0xff00F5A0),
                        bufferedColor: Colors.white24,
                        backgroundColor: Colors.grey,
                      ),
                    ),
                    Center(
                      child: GestureDetector(
                        onTap: () {
                          setState(() {
                            _controller.value.isPlaying ? _controller.pause() : _controller.play();
                          });
                        },
                        child: CircleAvatar(
                          radius: 30,
                          backgroundColor: Colors.black.withValues(alpha: 0.5),
                          child: Icon(
                            _controller.value.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                            color: Colors.white,
                            size: 36,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              )
            : const CircularProgressIndicator(color: Color(0xff00F5A0)),
      ),
    );
  }
}
