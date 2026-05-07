import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter/material.dart';

import '../models.dart';
import '../theme/app_theme.dart';
import 'avatar_badge.dart';

class FollowFunGradientScaffold extends StatelessWidget {
  const FollowFunGradientScaffold({
    super.key,
    required this.child,
    this.appBar,
    this.bottomNavigationBar,
    this.extendBody = false,
    this.safeArea = false,
  });

  final Widget child;
  final PreferredSizeWidget? appBar;
  final Widget? bottomNavigationBar;
  final bool extendBody;
  final bool safeArea;

  @override
  Widget build(BuildContext context) {
    final Widget body = Stack(
      children: <Widget>[
        const Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(gradient: AppTheme.pageGradient),
          ),
        ),
        Positioned(
          top: -70,
          right: -45,
          child: _BlurOrb(
            size: 190,
            colors: <Color>[
              AppTheme.primary.withValues(alpha: 0.18),
              Colors.white.withValues(alpha: 0.04),
            ],
          ),
        ),
        Positioned(
          top: 92,
          left: -58,
          child: _BlurOrb(
            size: 150,
            colors: <Color>[
              AppTheme.accentPink.withValues(alpha: 0.12),
              AppTheme.accentBlue.withValues(alpha: 0.10),
            ],
          ),
        ),
        Positioned.fill(child: safeArea ? SafeArea(child: child) : child),
      ],
    );

    return Scaffold(
      extendBody: extendBody,
      backgroundColor: AppTheme.pageBg,
      appBar: appBar,
      body: body,
      bottomNavigationBar: bottomNavigationBar,
    );
  }
}

class GlassCard extends StatelessWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.radius = 22,
    this.opacity = 0.76,
    this.onTap,
    this.margin,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final double opacity;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry? margin;

  @override
  Widget build(BuildContext context) {
    final BorderRadius borderRadius = BorderRadius.circular(radius);
    final Widget content = Container(
      margin: margin,
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          return ClipRRect(
            borderRadius: borderRadius,
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
              child: Container(
                width: constraints.hasBoundedWidth ? double.infinity : null,
                padding: padding,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: opacity),
                  borderRadius: borderRadius,
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.68),
                  ),
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: AppTheme.primary.withValues(alpha: 0.10),
                      blurRadius: 26,
                      offset: const Offset(0, 14),
                    ),
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.03),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: child,
              ),
            ),
          );
        },
      ),
    );
    if (onTap == null) return content;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: content,
    );
  }
}

class FollowFunGlassCard extends GlassCard {
  const FollowFunGlassCard({
    super.key,
    required super.child,
    super.padding,
    super.radius,
    super.opacity,
    super.onTap,
    super.margin,
  });
}

class GradientButton extends StatelessWidget {
  const GradientButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.height = 52,
    this.radius = 18,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 160),
      opacity: onPressed == null ? 0.62 : 1,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(radius),
          gradient: AppTheme.brandGradient,
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: AppTheme.primary.withValues(alpha: 0.26),
              blurRadius: 18,
              offset: const Offset(0, 9),
            ),
          ],
        ),
        child: SizedBox(
          width: double.infinity,
          height: height,
          child: ElevatedButton.icon(
            onPressed: onPressed,
            icon: icon == null ? const SizedBox.shrink() : Icon(icon, size: 19),
            label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.transparent,
              foregroundColor: Colors.white,
              disabledBackgroundColor: Colors.transparent,
              disabledForegroundColor: Colors.white,
              shadowColor: Colors.transparent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(radius),
              ),
              textStyle: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class FollowFunGradientButton extends GradientButton {
  const FollowFunGradientButton({
    super.key,
    required super.label,
    required super.onPressed,
    super.icon,
    super.height,
  });
}

class ActivityCard extends StatelessWidget {
  const ActivityCard({
    super.key,
    required this.activity,
    this.onTap,
    this.onChat,
    this.action,
  });

  final ActivityItem activity;
  final VoidCallback? onTap;
  final VoidCallback? onChat;
  final Widget? action;

  String get _dateText {
    final DateTime? date = DateTime.tryParse(activity.activityDate);
    if (date == null) return activity.activityDate;
    return '${date.month.toString().padLeft(2, '0')}/${date.day.toString().padLeft(2, '0')} ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
  }

  Uint8List? get _imageBytes {
    final String? raw = activity.imageBase64;
    if (raw == null || raw.isEmpty) return null;
    try {
      return base64Decode(raw);
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final int joined = activity.approvedCount;
    final int remain = (activity.maxParticipants - joined).clamp(
      0,
      activity.maxParticipants,
    );
    final String? imageUrl = activity.imageUrls
        .where((String url) => url.trim().isNotEmpty)
        .cast<String?>()
        .firstWhere(
          (String? url) => url != null,
          orElse: () => activity.imageUrl,
        );
    final Uint8List? bytes = _imageBytes;

    return GlassCard(
      radius: 24,
      opacity: 0.64,
      padding: const EdgeInsets.all(12),
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: SizedBox(
              width: 92,
              height: 92,
              child: _ActivityImage(imageUrl: imageUrl, bytes: bytes),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        activity.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppTheme.textPrimary,
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _SmallPill(label: '${activity.contractAmount}积分'),
                  ],
                ),
                const SizedBox(height: 7),
                Text(
                  activity.description ?? '一起出发，遇见有趣的人',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 12.5,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 9),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: <Widget>[
                    _MetaChip(icon: Icons.event_rounded, label: _dateText),
                    _MetaChip(
                      icon: Icons.people_alt_rounded,
                      label: '还差 $remain 人',
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: <Widget>[
                    _UserAvatarStack(activity: activity),
                    const Spacer(),
                    if (onChat != null)
                      IconButton(
                        tooltip: '聊天',
                        onPressed: onChat,
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(
                          Icons.chat_bubble_outline_rounded,
                          color: AppTheme.primary,
                          size: 20,
                        ),
                      ),
                    if (action != null)
                      Flexible(child: action ?? const SizedBox.shrink()),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class AppBottomNavBar extends StatelessWidget {
  const AppBottomNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
    this.unreadCount = 0,
  });

  final int currentIndex;
  final ValueChanged<int> onTap;
  final int unreadCount;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      minimum: const EdgeInsets.fromLTRB(14, 0, 14, 12),
      child: GlassCard(
        radius: 24,
        opacity: 0.82,
        padding: EdgeInsets.zero,
        child: SizedBox(
          height: 70,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: <Widget>[
              _BottomItem(
                icon: Icons.home_filled,
                label: '首页',
                index: 0,
                currentIndex: currentIndex,
                onTap: onTap,
              ),
              _BottomItem(
                icon: Icons.explore_outlined,
                label: '广场',
                index: 1,
                currentIndex: currentIndex,
                onTap: onTap,
              ),
              _PublishButton(onTap: () => onTap(2)),
              _BottomItem(
                icon: Icons.chat_bubble_outline_rounded,
                label: '消息',
                index: 3,
                currentIndex: currentIndex,
                onTap: onTap,
                badge: unreadCount,
              ),
              _BottomItem(
                icon: Icons.person_outline_rounded,
                label: '我的',
                index: 4,
                currentIndex: currentIndex,
                onTap: onTap,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class FollowFunIconTile extends StatelessWidget {
  const FollowFunIconTile({
    super.key,
    required this.icon,
    required this.label,
    this.color = AppTheme.primary,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: FollowFunGlassCard(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
        radius: 16,
        opacity: 0.72,
        onTap: onTap,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: color, size: 19),
            ),
            const SizedBox(height: 7),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }
}

class _ActivityImage extends StatelessWidget {
  const _ActivityImage({required this.imageUrl, required this.bytes});

  final String? imageUrl;
  final Uint8List? bytes;

  @override
  Widget build(BuildContext context) {
    final Uint8List? imageBytes = bytes;
    if (imageBytes != null) {
      return Image.memory(
        imageBytes,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => const _ActivityImagePlaceholder(),
      );
    }
    final String? url = imageUrl;
    if (url != null && url.isNotEmpty) {
      return Image.network(
        url,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => const _ActivityImagePlaceholder(),
      );
    }
    return const _ActivityImagePlaceholder();
  }
}

class _ActivityImagePlaceholder extends StatelessWidget {
  const _ActivityImagePlaceholder();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(gradient: AppTheme.heroGradient),
      child: Center(
        child: Icon(
          Icons.landscape_rounded,
          color: Colors.white.withValues(alpha: 0.92),
          size: 34,
        ),
      ),
    );
  }
}

class _UserAvatarStack extends StatelessWidget {
  const _UserAvatarStack({required this.activity});

  final ActivityItem activity;

  @override
  Widget build(BuildContext context) {
    final List<String> names = activity.approvedParticipantNames.isEmpty
        ? <String>[activity.creatorName]
        : activity.approvedParticipantNames.take(3).toList();
    return SizedBox(
      width: 22.0 + (names.length * 18),
      height: 28,
      child: Stack(
        children: List<Widget>.generate(names.length, (int index) {
          return Positioned(
            left: index * 18.0,
            child: Container(
              padding: const EdgeInsets.all(1.5),
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white,
              ),
              child: AvatarBadge(
                name: names[index],
                radius: 12,
                avatarId: index < activity.approvedParticipantAvatars.length
                    ? activity.approvedParticipantAvatars[index]
                    : null,
              ),
            ),
          );
        }),
      ),
    );
  }
}

class _SmallPill extends StatelessWidget {
  const _SmallPill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: AppTheme.primary.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          color: AppTheme.primary,
          fontSize: 11,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _MetaChip extends StatelessWidget {
  const _MetaChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.56),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 13, color: AppTheme.primary),
          const SizedBox(width: 4),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _BottomItem extends StatelessWidget {
  const _BottomItem({
    required this.icon,
    required this.label,
    required this.index,
    required this.currentIndex,
    required this.onTap,
    this.badge = 0,
  });

  final IconData icon;
  final String label;
  final int index;
  final int currentIndex;
  final ValueChanged<int> onTap;
  final int badge;

  @override
  Widget build(BuildContext context) {
    final bool selected = currentIndex == index;
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onTap(index),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Stack(
              clipBehavior: Clip.none,
              children: <Widget>[
                Icon(
                  icon,
                  size: 22,
                  color: selected ? AppTheme.primary : const Color(0xFF8A93A8),
                ),
                if (badge > 0)
                  Positioned(
                    top: -4,
                    right: -8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 1,
                      ),
                      constraints: const BoxConstraints(minWidth: 15),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFF4D67),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        badge > 99 ? '99+' : '$badge',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 8,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 3),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                color: selected ? AppTheme.primary : const Color(0xFF8A93A8),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PublishButton extends StatelessWidget {
  const _PublishButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Center(
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: AppTheme.brandGradient,
              border: Border.all(color: Colors.white, width: 3),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: AppTheme.primary.withValues(alpha: 0.34),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: const Icon(Icons.add_rounded, color: Colors.white, size: 31),
          ),
        ),
      ),
    );
  }
}

class FollowFunSectionTitle extends StatelessWidget {
  const FollowFunSectionTitle({super.key, required this.title, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Text(
          title,
          style: const TextStyle(
            color: AppTheme.textPrimary,
            fontSize: 18,
            fontWeight: FontWeight.w900,
          ),
        ),
        const Spacer(),
        ?trailing,
      ],
    );
  }
}

class _BlurOrb extends StatelessWidget {
  const _BlurOrb({required this.size, required this.colors});

  final double size;
  final List<Color> colors;

  @override
  Widget build(BuildContext context) {
    return ImageFiltered(
      imageFilter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(colors: colors),
        ),
      ),
    );
  }
}
