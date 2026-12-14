import 'package:flutter/material.dart';
import 'tagged_users_sheet.dart';

class FullScreenImageViewer extends StatelessWidget {
  final String imageUrl;
  final String tag;
  final String? title;
  final String? location;
  final String? taggedUsers;

  const FullScreenImageViewer({
    super.key,
    required this.imageUrl,
    required this.tag,
    this.title,
    this.location,
    this.taggedUsers,
  });

  @override
  Widget build(BuildContext context) {
    final parsedTagged = parseTaggedUsers(taggedUsers);

    return Scaffold(
      backgroundColor: Colors.black,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: title != null
            ? Text(
                title!,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  shadows: [Shadow(color: Colors.black54, blurRadius: 4)],
                ),
              )
            : null,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: Colors.white,
            size: 20,
          ),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: Stack(
        children: [
          GestureDetector(
            onVerticalDragEnd: (details) {
              if (details.primaryVelocity! > 500 ||
                  details.primaryVelocity! < -500) {
                Navigator.pop(context);
              }
            },
            child: Container(
              color: Colors.black,
              width: double.infinity,
              height: double.infinity,
              child: Center(
                child: Hero(
                  tag: tag,
                  // flightShuttleBuilder fixes the stretching/dragging issue during animation
                  flightShuttleBuilder:
                      (
                        flightContext,
                        animation,
                        direction,
                        fromContext,
                        toContext,
                      ) {
                        final Hero toHero = toContext.widget as Hero;
                        return Material(
                          color: Colors.transparent,
                          child: toHero.child,
                        );
                      },
                  child: InteractiveViewer(
                    panEnabled: true,
                    minScale: 1.0,
                    maxScale: 4.0,
                    child: Image.network(
                      imageUrl,
                      fit: BoxFit.contain,
                      loadingBuilder: (context, child, loadingProgress) {
                        if (loadingProgress == null) return child;
                        return const Center(
                          child: CircularProgressIndicator(
                            color: Color(0xff00F5A0),
                          ),
                        );
                      },
                      errorBuilder: (context, error, stackTrace) {
                        return const Icon(
                          Icons.error_outline_rounded,
                          color: Colors.white60,
                          size: 48,
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (location != null && location!.trim().isNotEmpty)
            Positioned(
              left: 20,
              bottom: 40,
              child: SafeArea(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.location_on_rounded,
                      color: Color(0xffFF4C6A),
                      size: 16,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      location!.trim(),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        shadows: [Shadow(color: Colors.black87, blurRadius: 8)],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          if (parsedTagged.isNotEmpty)
            Positioned(
              right: 20,
              bottom: 40,
              child: SafeArea(
                child: GestureDetector(
                  onTap: () => showTaggedUsersSheet(context, parsedTagged),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black54,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.white24),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.person_pin_rounded,
                          color: Color(0xff00F5A0),
                          size: 16,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '${parsedTagged.length} tagged',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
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
  }
}
