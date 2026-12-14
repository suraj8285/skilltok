import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../core/constants/app_colors.dart';
import '../core/controllers/theme_controller.dart';
import '../screens/mainapp/profile_screen.dart';

List<Map<String, String>> parseTaggedUsers(dynamic raw) {
  if (raw == null) return [];
  final str = raw.toString().trim();
  if (str.isEmpty) return [];

  try {
    final decoded = jsonDecode(str);
    if (decoded is List) {
      return decoded
          .map((e) {
            if (e is Map) {
              var parsedName =
                  (e['name'] ?? e['full_name'] ?? e['channel_name'] ?? '')
                      .toString()
                      .trim();
              if (parsedName.toLowerCase().endsWith(' community')) {
                parsedName = parsedName
                    .substring(0, parsedName.length - 10)
                    .trim();
              }
              return {
                'id': (e['id'] ?? '').toString(),
                'username': (e['username'] ?? '').toString(),
                'name': parsedName,
                'avatar': (e['avatar'] ?? e['avatar_url'] ?? '').toString(),
              };
            }
            final val = e.toString().replaceAll('@', '').trim();
            return {'id': '', 'username': val, 'name': val, 'avatar': ''};
          })
          .where((m) => m['username']!.isNotEmpty)
          .toList();
    }
  } catch (_) {
    final parts = str
        .split(',')
        .map((e) => e.trim().replaceAll('@', ''))
        .where((e) => e.isNotEmpty);
    return parts
        .map((u) => {'id': '', 'username': u, 'name': u, 'avatar': ''})
        .toList();
  }
  return [];
}

void showTaggedUsersSheet(
  BuildContext context,
  List<Map<String, String>> taggedUsers,
) {
  if (taggedUsers.isEmpty) return;

  showModalBottomSheet(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (ctx) {
      return Obx(() {
        final isDark = Get.isRegistered<ThemeController>()
            ? ThemeController.to.isDarkMode.value
            : true;

        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.55,
          ),
          decoration: BoxDecoration(
            color: isDark ? AppColors.surface : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            border: Border(
              top: BorderSide(
                color: isDark ? Colors.white12 : Colors.grey.shade300,
              ),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 12),
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.accent,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 14),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: [
                    const Icon(
                      Icons.person_pin_rounded,
                      color: AppColors.accent,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Tagged People (${taggedUsers.length})',
                      style: TextStyle(
                        color: isDark ? Colors.white : Colors.black87,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      icon: Icon(
                        Icons.close_rounded,
                        color: isDark ? Colors.white54 : Colors.grey.shade600,
                        size: 20,
                      ),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
              ),
              Divider(
                height: 1,
                color: isDark ? Colors.white10 : Colors.grey.shade300,
              ),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  padding: const EdgeInsets.all(12),
                  itemCount: taggedUsers.length,
                  separatorBuilder: (_, __) => Divider(
                    height: 1,
                    color: isDark ? Colors.white10 : Colors.grey.shade300,
                  ),
                  itemBuilder: (context, index) {
                    final user = taggedUsers[index];
                    final username = (user['username'] ?? '').trim();
                    var name = (user['name'] ?? '').trim();
                    if (name.toLowerCase().endsWith(' community')) {
                      name = name.substring(0, name.length - 10).trim();
                    }
                    final avatar = user['avatar'] ?? '';
                    final userId = user['id'] ?? '';
                    final displayName =
                        (name.isNotEmpty &&
                            name.toLowerCase() != username.toLowerCase())
                        ? name
                        : username;

                    return ListTile(
                      leading: CircleAvatar(
                        backgroundColor: isDark
                            ? AppColors.surfaceHi
                            : Colors.grey.shade200,
                        backgroundImage: avatar.isNotEmpty
                            ? NetworkImage(avatar)
                            : null,
                        child: avatar.isEmpty
                            ? Icon(
                                Icons.person,
                                color: isDark
                                    ? Colors.white70
                                    : Colors.grey.shade600,
                              )
                            : null,
                      ),
                      title: Text(
                        displayName.isNotEmpty ? displayName : '@$username',
                        style: TextStyle(
                          color: isDark ? Colors.white : Colors.black87,
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                      subtitle: Text(
                        '@$username',
                        style: TextStyle(
                          color: isDark
                              ? AppColors.textDim
                              : Colors.grey.shade600,
                          fontSize: 12,
                        ),
                      ),
                      trailing: Icon(
                        Icons.chevron_right_rounded,
                        color: isDark ? Colors.white38 : Colors.grey.shade400,
                      ),
                      onTap: () {
                        Navigator.pop(ctx);
                        if (userId.isNotEmpty) {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => ProfileScreen(userId: userId),
                            ),
                          );
                        }
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        );
      });
    },
  );
}
