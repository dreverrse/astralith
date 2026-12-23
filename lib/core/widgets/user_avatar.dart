import 'dart:io';
import 'package:flutter/material.dart';
import '../theme/astralith_colors.dart';
import 'astralith_icon.dart';

/// Displays the user's profile avatar from:
/// 1. Local file path (picked from gallery/camera & persisted in app storage)
/// 2. Remote Google/network URL (`http://` or `https://`)
/// 3. Gradient initials fallback (safe for empty/whitespace names)
class UserAvatar extends StatelessWidget {
  const UserAvatar({
    super.key,
    required this.name,
    this.avatarUrl,
    this.size = 42,
    this.showEditBadge = false,
  });

  final String name;
  final String? avatarUrl;
  final double size;
  final bool showEditBadge;

  static String safeInitials(String rawName) {
    final trimmed = rawName.trim();
    if (trimmed.isEmpty) return 'A';
    final parts = trimmed.split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return 'A';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts.first.substring(0, 1) + parts.last.substring(0, 1)).toUpperCase();
  }

  Widget _buildDefaultAvatar() {
    return Container(
      width: size,
      height: size,
      color: Colors.black,
      alignment: Alignment.center,
      child: Image.asset(
        'assets/images/astralith_logo.jpg',
        width: size,
        height: size,
        fit: BoxFit.cover,
        filterQuality: FilterQuality.high,
      ),
    );
  }

  Widget _buildImageContent() {
    final src = avatarUrl?.trim();
    if (src == null || src.isEmpty) return _buildDefaultAvatar();

    if (src.startsWith('http://') || src.startsWith('https://')) {
      return Image.network(
        src,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _buildDefaultAvatar(),
      );
    }

    final file = File(src);
    if (file.existsSync()) {
      return Image.file(
        file,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _buildDefaultAvatar(),
      );
    }

    return _buildDefaultAvatar();
  }

  @override
  Widget build(BuildContext context) {
    final badgeSize = (size * 0.34).clamp(18.0, 26.0);

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: Colors.white.withOpacity(0.22),
                width: 1.5,
              ),
            ),
            child: ClipOval(child: _buildImageContent()),
          ),
          if (showEditBadge)
            Positioned(
              right: -2,
              bottom: -2,
              child: Container(
                width: badgeSize,
                height: badgeSize,
                decoration: BoxDecoration(
                  color: AstralithColors.solarYellow,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: AstralithColors.charcoalBg,
                    width: 2,
                  ),
                ),
                alignment: Alignment.center,
                child: AstralithIcon(
                  AwesomeIcon.edit,
                  size: badgeSize * 0.52,
                  color: AstralithColors.obsidianBg,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
