import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../app_localization.dart';
import '../models.dart';
import '../services/api_service.dart';
import '../session_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/avatar_badge.dart';
import '../widgets/followfun_design.dart';
import 'user_public_screen.dart';

class ActivityDetailScreen extends StatefulWidget {
  const ActivityDetailScreen({
    super.key,
    required this.activity,
    required this.currentUserId,
    required this.action,
    required this.onChat,
    this.sessionController,
    this.localization,
  });

  final ActivityItem activity;
  final int? currentUserId;
  final Widget action;
  final VoidCallback onChat;
  final SessionController? sessionController;
  final AppLocalization? localization;

  @override
  State<ActivityDetailScreen> createState() => _ActivityDetailScreenState();
}

class _ActivityDetailScreenState extends State<ActivityDetailScreen> {
  bool _loadingMembers = true;
  String? _memberError;
  UserProfile? _creatorProfile;
  List<ParticipantItem> _members = <ParticipantItem>[];

  @override
  void initState() {
    super.initState();
    _loadMembers();
  }

  Future<void> _loadMembers() async {
    setState(() {
      _loadingMembers = true;
      _memberError = null;
    });
    try {
      final List<ParticipantItem> members = await ApiService.instance
          .getApprovedParticipants(widget.activity.id);
      UserProfile? creatorProfile;
      final int? creatorId = widget.activity.creatorId;
      if (creatorId != null) {
        creatorProfile = await ApiService.instance.getUserProfile(
          userId: creatorId,
        );
      }
      if (!mounted) return;
      setState(() {
        _members = members;
        _creatorProfile = creatorProfile;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _memberError = error.message);
    } finally {
      if (mounted) setState(() => _loadingMembers = false);
    }
  }

  Future<void> _openUserProfile(_DetailMember member) async {
    final SessionController? sc = widget.sessionController;
    final AppLocalization? loc = widget.localization;
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => UserPublicScreen(
          userId: member.userId,
          userName: member.name,
          sessionController: sc ?? SessionController(),
          localization: loc ?? AppLocalization(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ActivityItem activity = widget.activity;
    final int approvedCount = _loadingMembers
        ? activity.approvedCount
        : _uniqueParticipantMembers.length;
    final int remain = (activity.maxParticipants - approvedCount).clamp(
      0,
      activity.maxParticipants,
    );

    return FollowFunGradientScaffold(
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(16, 8, 16, 14),
        child: Row(
          children: <Widget>[
            Expanded(child: widget.action),
            const SizedBox(width: 10),
            SizedBox(
              height: 50,
              child: OutlinedButton.icon(
                onPressed: widget.onChat,
                icon: const Icon(Icons.chat_bubble_outline_rounded),
                label: const Text('聊天'),
              ),
            ),
          ],
        ),
      ),
      child: CustomScrollView(
        slivers: <Widget>[
          SliverAppBar(
            expandedHeight: 132,
            pinned: true,
            backgroundColor: Colors.white.withValues(alpha: 0.20),
            flexibleSpace: FlexibleSpaceBar(
              titlePadding: const EdgeInsetsDirectional.only(
                start: 56,
                bottom: 14,
                end: 18,
              ),
              title: Text(
                activity.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Color(0xFF111827),
                  fontWeight: FontWeight.w900,
                  fontSize: 20,
                ),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 112),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  _ActivityHeroCard(activity: activity, remain: remain),
                  const SizedBox(height: 26),
                  const _DetailSectionTitle(title: '活动图集'),
                  const SizedBox(height: 12),
                  _PhotoStrip(activity: activity),
                  const SizedBox(height: 30),
                  Row(
                    children: <Widget>[
                      const Expanded(child: _DetailSectionTitle(title: '谁在现场')),
                      IconButton(
                        tooltip: '刷新成员',
                        onPressed: _loadMembers,
                        icon: const Icon(Icons.refresh_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _buildMembers(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMembers() {
    if (_loadingMembers) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_memberError != null) {
      return Text(
        _memberError!,
        style: const TextStyle(color: Color(0xFFEF4444)),
      );
    }

    final _DetailMember? creatorMember = _creatorMember;
    final List<_DetailMember> participantMembers = _uniqueParticipantMembers;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (creatorMember != null) ...<Widget>[
          const Text(
            '发起人',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 12),
          _ParticipantBubble(
            member: creatorMember,
            onTap: () => _openUserProfile(creatorMember),
          ),
          const SizedBox(height: 18),
        ],
        Text(
          '已报名 ${participantMembers.length}',
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 12),
        if (participantMembers.isEmpty)
          const Text(
            '还没有人加入，成为第一个到场的人吧',
            style: TextStyle(color: Color(0xFF6B7280)),
          )
        else
          Wrap(
            spacing: 15,
            runSpacing: 16,
            children: participantMembers
                .map(
                  (_DetailMember member) => _ParticipantBubble(
                    member: member,
                    onTap: () => _openUserProfile(member),
                  ),
                )
                .toList(),
          ),
      ],
    );
  }

  _DetailMember? get _creatorMember {
    final UserProfile? creatorProfile = _creatorProfile;
    if (creatorProfile == null) return null;
    return _DetailMember(
      userId: widget.activity.creatorId ?? 0,
      name: creatorProfile.displayName?.trim().isNotEmpty == true
          ? creatorProfile.displayName!
          : creatorProfile.username,
      avatar: creatorProfile.avatar,
      avatarUrl: creatorProfile.avatarUrl,
      role: '发起人',
    );
  }

  List<_DetailMember> get _uniqueParticipantMembers {
    return _members
        .map((ParticipantItem item) {
          return _DetailMember(
            userId: item.userId,
            name: item.username,
            avatar: item.avatar,
            avatarUrl: item.avatarUrl,
            role: item.quitRequested
                ? '退队审核中'
                : (item.userId == widget.currentUserId ? '我' : '已加入'),
          );
        })
        .fold<List<_DetailMember>>(<_DetailMember>[], (
          List<_DetailMember> result,
          _DetailMember member,
        ) {
          if (result.any(
            (_DetailMember item) => item.userId == member.userId,
          )) {
            return result;
          }
          result.add(member);
          return result;
        });
  }
}

class _ActivityHeroCard extends StatelessWidget {
  const _ActivityHeroCard({required this.activity, required this.remain});

  final ActivityItem activity;
  final int remain;

  @override
  Widget build(BuildContext context) {
    return FollowFunGlassCard(
      padding: const EdgeInsets.all(18),
      radius: 22,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            activity.description?.trim().isNotEmpty == true
                ? activity.description!
                : '这个局正在等你加入',
            style: const TextStyle(
              fontSize: 15,
              height: 1.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              _InfoPill(
                icon: Icons.schedule_rounded,
                label: activity.activityDate,
              ),
              _InfoPill(icon: Icons.people_alt_rounded, label: '还差 $remain 人'),
              _InfoPill(
                icon: Icons.workspace_premium_outlined,
                label: '${activity.contractAmount}积分',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PhotoStrip extends StatelessWidget {
  const _PhotoStrip({required this.activity});

  final ActivityItem activity;

  @override
  Widget build(BuildContext context) {
    final Uint8List? bytes = _decodeImage(activity.imageBase64);
    return SizedBox(
      height: 190,
      child: ListView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        children: <Widget>[
          if (activity.imageUrl?.trim().isNotEmpty == true)
            _PhotoCard(
              rotate: -0.035,
              child: Image.network(
                activity.imageUrl!,
                fit: BoxFit.cover,
                width: double.infinity,
                height: double.infinity,
              ),
            ),
          if (activity.imageUrl?.trim().isNotEmpty != true && bytes != null)
            _PhotoCard(
              rotate: -0.035,
              child: Image.memory(bytes, fit: BoxFit.cover),
            ),
          _PhotoCard(
            color: const Color(0xFF60A5FA),
            rotate: -0.05,
            child: const Icon(
              Icons.camera_alt_rounded,
              size: 42,
              color: Colors.white,
            ),
          ),
          _PhotoCard(
            color: const Color(0xFFFF6B8A),
            rotate: 0.035,
            child: const Icon(
              Icons.local_fire_department_rounded,
              size: 46,
              color: Colors.white,
            ),
          ),
          _PhotoCard(
            color: const Color(0xFF34D399),
            rotate: -0.025,
            child: const Icon(
              Icons.auto_awesome_rounded,
              size: 44,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  Uint8List? _decodeImage(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    final String normalized = value.contains(',')
        ? value.split(',').last
        : value;
    try {
      return base64Decode(normalized);
    } on FormatException {
      return null;
    }
  }
}

class _PhotoCard extends StatelessWidget {
  const _PhotoCard({this.color, this.rotate = 0, required this.child});

  final Color? color;
  final double rotate;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: rotate,
      child: Container(
        width: 148,
        margin: const EdgeInsets.only(right: 16, bottom: 10),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: color ?? Colors.white,
          border: Border.all(color: Colors.white.withValues(alpha: 0.75)),
          borderRadius: BorderRadius.circular(18),
          boxShadow: const <BoxShadow>[
            BoxShadow(
              color: Color(0x226D5EF9),
              blurRadius: 16,
              offset: Offset(0, 8),
            ),
          ],
        ),
        child: Center(child: child),
      ),
    );
  }
}

class _ParticipantBubble extends StatelessWidget {
  const _ParticipantBubble({required this.member, required this.onTap});

  final _DetailMember member;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 76,
      child: InkWell(
        borderRadius: BorderRadius.circular(48),
        onTap: onTap,
        child: Column(
          children: <Widget>[
            Container(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(width: 3, color: Colors.white),
                boxShadow: const <BoxShadow>[
                  BoxShadow(
                    color: Color(0x226D5EF9),
                    blurRadius: 10,
                    offset: Offset(0, 4),
                  ),
                ],
              ),
              child: AvatarBadge(
                name: member.name,
                avatarId: member.avatarUrl ?? member.avatar,
                radius: 32,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              member.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            Text(
              member.role,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Color(0xFF6B7280), fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }
}

class _DetailMember {
  const _DetailMember({
    required this.userId,
    required this.name,
    required this.avatar,
    required this.avatarUrl,
    required this.role,
  });

  final int userId;
  final String name;
  final String? avatar;
  final String? avatarUrl;
  final String role;
}

class _DetailSectionTitle extends StatelessWidget {
  const _DetailSectionTitle({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w900,
        color: AppTheme.textPrimary,
      ),
    );
  }
}

class _InfoPill extends StatelessWidget {
  const _InfoPill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF7ED),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppTheme.glassStroke),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 16, color: AppTheme.primary),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}
