import 'package:flutter/material.dart';

import '../app_localization.dart';
import '../models.dart';
import '../services/api_service.dart';
import '../session_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/avatar_badge.dart';

class UserPublicScreen extends StatefulWidget {
  const UserPublicScreen({
    super.key,
    required this.userId,
    this.userName,
    required this.sessionController,
    required this.localization,
  });

  final int userId;
  final String? userName;
  final SessionController sessionController;
  final AppLocalization localization;

  @override
  State<UserPublicScreen> createState() => _UserPublicScreenState();
}

class _UserPublicScreenState extends State<UserPublicScreen> {
  bool _loading = true;
  UserPublicProfile? _profile;
  List<ActivityFeed> _activitiesWithFeeds = const <ActivityFeed>[];
  RelationInfo? _relationInfo;
  String? _errorMessage;

  int get _myUserId => widget.sessionController.session?.userId ?? 0;
  bool get _isMe => _myUserId == widget.userId;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    try {
      final UserPublicProfile profile = await ApiService.instance
          .getUserPublicProfile(userId: widget.userId, viewerId: _myUserId);
      final List<ActivityFeed> activities = await ApiService.instance
          .getUserActivitiesWithFeeds(userId: widget.userId, viewerId: _myUserId);

      RelationInfo? relation;
      if (!_isMe && _myUserId > 0) {
        try {
          relation = await ApiService.instance.getUserRelation(
            userId: widget.userId,
            otherUserId: _myUserId,
          );
        } catch (_) {}
      }

      if (!mounted) return;
      setState(() {
        _profile = profile;
        _activitiesWithFeeds = activities;
        _relationInfo = relation;
        _loading = false;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _errorMessage = error.message;
        _loading = false;
      });
    }
  }

  Future<void> _toggleFollow() async {
    if (_profile == null) return;
    try {
      final FollowResult result = await ApiService.instance.followUser(
        targetUserId: widget.userId,
        userId: _myUserId,
      );
      if (!mounted) return;
      setState(() {
        _profile = UserPublicProfile(
          userId: _profile!.userId,
          username: _profile!.username,
          displayName: _profile!.displayName,
          avatar: _profile!.avatar,
          avatarUrl: _profile!.avatarUrl,
          bio: _profile!.bio,
          city: _profile!.city,
          gender: _profile!.gender,
          createdActivityCount: _profile!.createdActivityCount,
          joinedActivityCount: _profile!.joinedActivityCount,
          followerCount: result.followerCount,
          followingCount: _profile!.followingCount,
          followed: result.followed,
        );
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.message)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_errorMessage != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Text(_errorMessage!,
                style: TextStyle(color: AppTheme.textSecondary, fontSize: 16)),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () {
                setState(() {
                  _loading = true;
                  _errorMessage = null;
                });
                _loadData();
              },
              child: Text(widget.localization.tr('retry')),
            ),
          ],
        ),
      );
    }
    return CustomScrollView(
      slivers: <Widget>[
        _buildAppBar(),
        _buildStatsBar(),
        if (_relationInfo != null && !_isMe) _buildRelationSection(),
        _buildActivitiesSection(),
      ],
    );
  }

  Widget _buildAppBar() {
    final String name = _profile?.displayName ??
        _profile?.username ??
        widget.userName ??
        '';
    return SliverAppBar(
      expandedHeight: 200,
      pinned: true,
      backgroundColor: AppTheme.primary,
      flexibleSpace: FlexibleSpaceBar(
        background: Container(
          decoration: const BoxDecoration(gradient: AppTheme.heroGradient),
          padding: const EdgeInsets.only(bottom: 16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.end,
            children: <Widget>[
              const SizedBox(height: 48),
              AvatarBadge(
                name: name,
                avatarId: _profile?.avatarUrl ?? _profile?.avatar,
                radius: 36,
              ),
              const SizedBox(height: 8),
              Text(
                name,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              if (_profile?.bio != null && _profile!.bio!.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    _profile!.bio!,
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: <Widget>[
        if (!_isMe && _myUserId > 0)
          Padding(
            padding: const EdgeInsets.only(right: 12, top: 12),
            child: _buildFollowButton(),
          ),
      ],
    );
  }

  Widget _buildFollowButton() {
    final bool followed = _profile?.followed ?? false;
    final String label = followed ? '已关注' : '关注';
    return ElevatedButton(
      style: ElevatedButton.styleFrom(
        backgroundColor: followed ? Colors.white24 : Colors.white,
        foregroundColor: followed ? Colors.white : AppTheme.primary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      ),
      onPressed: _toggleFollow,
      child: Text(label, style: const TextStyle(fontSize: 13)),
    );
  }

  Widget _buildStatsBar() {
    final UserPublicProfile profile = _profile!;
    return SliverToBoxAdapter(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border(bottom: BorderSide(color: Colors.grey.shade200)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: <Widget>[
            _buildStatItem(
              widget.localization.tr('createdActivities'),

              profile.createdActivityCount.toString(),
            ),
            _buildStatItem(
              widget.localization.tr('joinedActivities'),
              profile.joinedActivityCount.toString(),
            ),
            _buildStatItem(
              '关注者',
              profile.followerCount.toString(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatItem(String label, String count) {
    return Column(
      children: <Widget>[
        Text(
          count,
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: Color(0xFF2D3142),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(fontSize: 12, color: AppTheme.textSecondary),
        ),
      ],
    );
  }

  Widget _buildRelationSection() {
    final RelationInfo relation = _relationInfo!;
    final List<RelationActivity> activities = relation.commonActivities;
    return SliverToBoxAdapter(
      child: Container(
        margin: const EdgeInsets.only(top: 8),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: <Color>[Color(0xFFFFF3E0), Colors.white],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          border: Border(
            bottom: BorderSide(color: Colors.grey.shade200),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                const Icon(Icons.people_outline,
                    color: Color(0xFFFF9800), size: 20),
                const SizedBox(width: 8),
                Text(
                  '共同活动 (${relation.commonActivityCount})',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFFE65100),
                  ),
                ),
              ],
            ),
            if (relation.commonActivityCount == 0)
              const Padding(
                padding: EdgeInsets.only(left: 28, top: 4),
                child: Text(
                  '你们还没有共同参加的活动',
                  style: TextStyle(color: Color(0xFF9E9E9E), fontSize: 13),
                ),
              ),
            if (activities.isNotEmpty) ...[
              const SizedBox(height: 12),
              SizedBox(
                height: 100,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: activities.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 10),
                  itemBuilder: (BuildContext context, int index) {
                    final RelationActivity item = activities[index];
                    return _buildRelationActivityCard(item);
                  },
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildRelationActivityCard(RelationActivity item) {
    return Container(
      width: 140,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE0E0E0)),
      ),
      child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            ClipRRect(
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(9)),
              child: item.coverUrl != null && item.coverUrl!.isNotEmpty
                  ? Image.network(
                      item.coverUrl!,
                      height: 60,
                      width: double.infinity,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => Container(
                        height: 60,
                        color: Colors.grey.shade200,
                        child: const Icon(Icons.image, color: Colors.grey),
                      ),
                    )
                  : Container(
                      height: 60,
                      color: Colors.grey.shade200,
                      child: const Icon(Icons.image, color: Colors.grey),
                    ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              child: Text(
                item.activityName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
              ),
            ),
          ],
        ),
      );
    }

  Widget _buildActivitiesSection() {
    if (_activitiesWithFeeds.isEmpty) {
      return SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.all(40),
          child: Center(
            child: Text(
              '暂无发起的活动',
              style: TextStyle(color: AppTheme.textSecondary, fontSize: 15),
            ),
          ),
        ),
      );
    }
    return SliverList(
      delegate: SliverChildBuilderDelegate(
        (BuildContext context, int index) {
          final ActivityFeed item = _activitiesWithFeeds[index];
          return _buildActivityCard(item);
        },
        childCount: _activitiesWithFeeds.length,
      ),
    );
  }

  Widget _buildActivityCard(ActivityFeed item) {
    final ActivityItem? activity = item.activity;
    if (activity == null) return const SizedBox.shrink();

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Colors.grey.shade200,
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          _buildActivityHeader(activity),
          _buildActivityPhotos(activity),
          _buildActivityFeeds(item.feeds),
        ],
      ),
    );
  }

  Widget _buildActivityHeader(ActivityItem activity) {
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    activity.name,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                if (activity.activityType != null &&
                    activity.activityType!.isNotEmpty)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppTheme.primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      activity.activityType!,
                      style: TextStyle(
                        fontSize: 11,
                        color: AppTheme.primary,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            if (activity.description != null &&
                activity.description!.isNotEmpty)
              Text(
                activity.description!,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  color: AppTheme.textSecondary,
                  height: 1.4,
                ),
              ),
            const SizedBox(height: 6),
            Row(
              children: <Widget>[
                if (activity.location != null &&
                    activity.location!.isNotEmpty) ...[
                  Icon(Icons.location_on,
                      size: 14, color: AppTheme.textSecondary),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      activity.location!,
                      style: TextStyle(
                        fontSize: 12,
                        color: AppTheme.textSecondary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
                const Spacer(),
                Icon(Icons.calendar_today,
                    size: 12, color: AppTheme.textSecondary),
                const SizedBox(width: 4),
                Text(
                  activity.activityDate,
                  style: TextStyle(
                    fontSize: 12,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }

  Widget _buildActivityPhotos(ActivityItem activity) {
    final List<String> photos = activity.imageUrls;
    if (photos.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(Icons.photo_library_outlined,
                  size: 14, color: Color(0xFF8A93A8)),
              const SizedBox(width: 4),
              Text(
                '影集 (${photos.length})',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF8A93A8),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 80,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: photos.length,
              separatorBuilder: (_, _) => const SizedBox(width: 6),
              itemBuilder: (BuildContext context, int index) {
                return ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: Image.network(
                    photos[index],
                    width: 80,
                    height: 80,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => Container(
                      width: 80,
                      height: 80,
                      color: Colors.grey.shade200,
                      child: const Icon(Icons.broken_image, color: Colors.grey),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }

  Widget _buildActivityFeeds(List<FeedItem> feeds) {
    if (feeds.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(Icons.chat_bubble_outline,
                  size: 14, color: Color(0xFF8A93A8)),
              const SizedBox(width: 4),
              Text(
                '评论 (${feeds.length})',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF8A93A8),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ...feeds.take(3).map(_buildFeedItem),
          if (feeds.length > 3)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                '查看全部 ${feeds.length} 条评论',
                style: TextStyle(
                  fontSize: 12,
                  color: AppTheme.primary,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildFeedItem(FeedItem feed) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          AvatarBadge(
            name: feed.authorName,
            avatarId: feed.authorAvatar,
            radius: 14,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  feed.authorName,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF2D3142),
                  ),
                ),
                const SizedBox(height: 2),
                if (feed.content != null && feed.content!.isNotEmpty)
                  Text(
                    feed.content!,
                    style: TextStyle(
                      fontSize: 13,
                      color: AppTheme.textSecondary,
                      height: 1.3,
                    ),
                  ),
              ],
            ),
          ),
          if (feed.createdAt != null)
            Text(
              _formatTime(feed.createdAt!),
              style: const TextStyle(
                fontSize: 10,
                color: Color(0xFFB0B0B0),
              ),
            ),
        ],
      ),
    );
  }

  String _formatTime(String isoTime) {
    try {
      final DateTime dt = DateTime.parse(isoTime);
      final DateTime now = DateTime.now();
      final Duration diff = now.difference(dt);
      if (diff.inMinutes < 1) return '刚刚';
      if (diff.inMinutes < 60) return '${diff.inMinutes}分钟前';
      if (diff.inHours < 24) return '${diff.inHours}小时前';
      if (diff.inDays < 7) return '${diff.inDays}天前';
      return '${dt.month}/${dt.day}';
    } catch (_) {
      return '';
    }
  }
}
