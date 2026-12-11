import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../../core/config/env.dart';

/// Shows a user's avatar, which the backend stores as a data URI (uploaded
/// photo), an absolute URL, or an app asset path such as `assets/images/mascot.png`
/// (the preset avatars). Falls back to the first letter of [name].
class UserAvatar extends StatelessWidget {
  const UserAvatar({
    super.key,
    required this.avatar,
    required this.name,
    this.size = 45,
    this.borderColor = const Color(0xFF0D6EFD),
    this.borderWidth = 2,
    this.letterColor = const Color(0xFFBE185D),
  });

  final String? avatar;
  final String name;
  final double size;
  final Color borderColor;
  final double borderWidth;
  final Color letterColor;

  @override
  Widget build(BuildContext context) {
    final image = avatarImage(avatar);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: const Color(0xFFF8F9FA),
        border: Border.all(color: borderColor, width: borderWidth),
        boxShadow: const [BoxShadow(color: Color(0x13000000), blurRadius: 4, offset: Offset(0, 2))],
      ),
      clipBehavior: Clip.antiAlias,
      alignment: Alignment.center,
      child: image != null
          ? Image(image: image, fit: BoxFit.contain, width: size, height: size, errorBuilder: (_, _, _) => _letter())
          : _letter(),
    );
  }

  Widget _letter() => Text(
        (name.isNotEmpty ? name.characters.first : 'S').toUpperCase(),
        style: TextStyle(fontSize: size * 0.53, fontWeight: FontWeight.w700, color: letterColor, height: 1.1),
      );
}

const _bundled = {
  'assets/images/mascot.png',
  'assets/images/welcome_hero.png',
  'assets/images/login_hero.png',
  'assets/images/logo.png',
};

ImageProvider? avatarImage(String? avatar) {
  if (avatar == null || avatar.isEmpty) return null;
  if (avatar.startsWith('data:')) {
    final comma = avatar.indexOf(',');
    if (comma < 0) return null;
    try {
      return MemoryImage(base64Decode(avatar.substring(comma + 1)));
    } catch (_) {
      return null;
    }
  }
  final path = avatar.startsWith('/') ? avatar.substring(1) : avatar;
  if (_bundled.contains(path)) return AssetImage(path);
  return NetworkImage(Env.resolveFileUrl(avatar));
}
