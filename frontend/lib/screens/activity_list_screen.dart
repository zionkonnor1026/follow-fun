import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app_localization.dart';
import '../models.dart';
import '../services/api_service.dart';
import '../session_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/avatar_badge.dart';
import '../widgets/followfun_design.dart' hide ActivityCard;
import 'activity_chat_screen.dart';
import 'activity_detail_screen.dart';
import 'message_center_screen.dart';
import 'payment_mock_screen.dart';
import 'plaza_screen.dart';
import 'profile_screen.dart';
import 'user_public_screen.dart';

class ActivityListScreen extends StatefulWidget {
  const ActivityListScreen({
    super.key,
    required this.sessionController,
    required this.localization,
  });

  final SessionController sessionController;
  final AppLocalization localization;

  @override
  State<ActivityListScreen> createState() => _ActivityListScreenState();
}

class _ActivityListScreenState extends State<ActivityListScreen> {
  static const List<String> _typeOptions = <String>[
    '全部',
    '桌游',
    '运动',
    '小酌',
    '旅行',
    '电影',
  ];
  static const List<String> _priceOptions = <String>[
    '全部',
    '免费',
    '0-50',
    '50-100',
    '100+',
  ];
  static const List<String> _timeOptions = <String>['全部', '今天', '本周', '周末'];
  static const List<String> _distanceOptions = <String>[
    '不限',
    '3km内',
    '5km内',
    '10km内',
  ];
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  List<ActivityItem> _allActivities = <ActivityItem>[];
  List<ActivityItem> _activities = <ActivityItem>[];
  bool _loading = true;
  String? _loadError;
  String _sortBy = '';
  String _sortOrder = '';
  int _bottomTab = 0;
  Timer? _autoRefreshTimer;
  int _unreadCount = 0;
  bool _refreshingUnread = false;
  String _selectedType = '全部';
  String _selectedPrice = '全部';
  String _selectedTime = '全部';
  String _selectedDistance = '不限';

  @override
  void initState() {
    super.initState();
    _loadActivities();
    _refreshUnreadCount();
    _autoRefreshTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted && _bottomTab == 0 && !_searchFocusNode.hasFocus) {
        _silentRefreshActivities();
        _refreshUnreadCount();
      }
    });
  }

  @override
  void dispose() {
    _autoRefreshTimer?.cancel();
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  int get _manageTodoCount {
    final int? userId = widget.sessionController.session?.userId;
    if (userId == null) return 0;
    return _allActivities
        .where((ActivityItem item) => item.creatorId == userId)
        .fold<int>(
          0,
          (int sum, ActivityItem item) =>
              sum + item.pendingCount + item.quitRequestedCount,
        );
  }

  Future<void> _loadActivities() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final int? userId = widget.sessionController.session?.userId;
      final bool useRecommend =
          _searchController.text.trim().isEmpty &&
          _sortBy.isEmpty &&
          _sortOrder.isEmpty;
      final List<ActivityItem> list = useRecommend
          ? await ApiService.instance.getRecommendActivities(userId: userId)
          : await ApiService.instance.getActivities(
              userId: userId,
              keyword: _searchController.text.trim().isEmpty
                  ? null
                  : _searchController.text.trim(),
              sortBy: _sortBy.isEmpty ? null : _sortBy,
              sortOrder: _sortOrder.isEmpty ? null : _sortOrder,
            );
      if (!mounted) return;
      setState(() {
        _allActivities = list;
        _activities = _applyFilters(list);
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _loadError = error.message;
        _allActivities = <ActivityItem>[];
        _activities = <ActivityItem>[];
      });
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _silentRefreshActivities() async {
    try {
      final int? userId = widget.sessionController.session?.userId;
      final bool useRecommend =
          _searchController.text.trim().isEmpty &&
          _sortBy.isEmpty &&
          _sortOrder.isEmpty;
      final List<ActivityItem> list = useRecommend
          ? await ApiService.instance.getRecommendActivities(userId: userId)
          : await ApiService.instance.getActivities(
              userId: userId,
              keyword: _searchController.text.trim().isEmpty
                  ? null
                  : _searchController.text.trim(),
              sortBy: _sortBy.isEmpty ? null : _sortBy,
              sortOrder: _sortOrder.isEmpty ? null : _sortOrder,
            );
      if (!mounted) return;
      setState(() {
        _allActivities = list;
        _activities = _applyFilters(list);
      });
    } catch (_) {}
  }

  List<ActivityItem> _applyFilters(List<ActivityItem> source) {
    return source.where((ActivityItem item) {
      final String merged = '${item.name} ${(item.description ?? '')}'
          .toLowerCase();
      final String keyword = _searchController.text.trim().toLowerCase();
      if (keyword.isNotEmpty && !merged.contains(keyword)) {
        return false;
      }
      if (_selectedType != '全部' &&
          !merged.contains(_selectedType.toLowerCase())) {
        return false;
      }
      final num price = item.contractAmount;
      if (_selectedPrice == '免费' && price > 0) {
        return false;
      }
      if (_selectedPrice == '0-50' && (price < 0 || price > 50)) {
        return false;
      }
      if (_selectedPrice == '50-100' && (price <= 50 || price > 100)) {
        return false;
      }
      if (_selectedPrice == '100+' && price <= 100) {
        return false;
      }
      if (_selectedDistance != _distanceOptions[0]) {
        final double? distance = item.distanceMeters;
        final double maxDistance = switch (_distanceOptions.indexOf(
          _selectedDistance,
        )) {
          1 => 3000,
          2 => 5000,
          3 => 10000,
          _ => double.infinity,
        };
        if (distance != null && distance > maxDistance) {
          return false;
        }
      }
      final DateTime? time = DateTime.tryParse(item.activityDate);
      if (_selectedTime != '全部' && time != null) {
        final DateTime now = DateTime.now();
        final DateTime today = DateTime(now.year, now.month, now.day);
        final DateTime date = DateTime(time.year, time.month, time.day);
        if (_selectedTime == '今天' && date != today) {
          return false;
        }
        if (_selectedTime == '本周') {
          final int diff = date.difference(today).inDays;
          if (diff < 0 || diff > 6) {
            return false;
          }
        }
        if (_selectedTime == '周末' &&
            date.weekday != DateTime.saturday &&
            date.weekday != DateTime.sunday) {
          return false;
        }
      }
      return true;
    }).toList();
  }

  void _applyHomeShortcut({
    String? type,
    String? keyword,
    String? distance,
  }) {
    setState(() {
      if (type != null) _selectedType = type;
      if (distance != null) _selectedDistance = distance;
      if (keyword != null) _searchController.text = keyword;
      _activities = _applyFilters(_allActivities);
    });
  }

  Future<void> _openFilterSheet() async {
    final _HomeFilterSelection? result =
        await showModalBottomSheet<_HomeFilterSelection>(
          context: context,
          isScrollControlled: true,
          backgroundColor: Colors.transparent,
          barrierColor: const Color(0x66000000),
          builder: (BuildContext context) {
            return Padding(
              padding: EdgeInsets.only(
                left: 12,
                right: 12,
                bottom: MediaQuery.of(context).viewInsets.bottom + 12,
              ),
              child: _HomeFilterBottomSheet(
                typeOptions: _typeOptions,
                priceOptions: _priceOptions,
                timeOptions: _timeOptions,
                distanceOptions: _distanceOptions,
                initialSelection: _HomeFilterSelection(
                  type: _selectedType,
                  price: _selectedPrice,
                  time: _selectedTime,
                  distance: _selectedDistance,
                ),
              ),
            );
          },
        );
    if (result == null) return;
    setState(() {
      _selectedType = result.type;
      _selectedPrice = result.price;
      _selectedTime = result.time;
      _selectedDistance = result.distance;
      _activities = _applyFilters(_allActivities);
    });
  }

  Future<void> _refreshUnreadCount() async {
    if (_refreshingUnread) return;
    final int? userId = widget.sessionController.session?.userId;
    if (userId == null) {
      if (!mounted) return;
      setState(() => _unreadCount = 0);
      return;
    }
    _refreshingUnread = true;
    try {
      final List<ChatConversationSummary> conversations = await ApiService
          .instance
          .getChats(userId: userId);
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final int unread = conversations.fold<int>(0, (
        int sum,
        ChatConversationSummary item,
      ) {
        final int? lastId = item.lastMessageId;
        if (lastId == null || lastId <= 0) {
          return sum;
        }
        final int lastRead =
            prefs.getInt('chat_last_read_${userId}_${item.activityId}') ?? 0;
        final bool isUnread =
            item.lastSenderId != null &&
            item.lastSenderId != userId &&
            lastId > lastRead;
        return isUnread ? sum + 1 : sum;
      });
      if (!mounted) return;
      setState(() => _unreadCount = unread);
    } catch (_) {
      // 静默处理，避免轮询影响主流程。
    } finally {
      _refreshingUnread = false;
    }
  }

  Future<void> _joinActivity(ActivityItem activity) async {
    final int? userId = widget.sessionController.session?.userId;
    if (userId == null) {
      _showMessage('请先登录');
      return;
    }
    if (activity.joinStatus == 'approved') {
      _showMessage('你已加入该活动，不可重复操作');
      return;
    }
    if (activity.joinStatus == 'pending') {
      _showMessage('你的报名正在审核中，请勿重复提交');
      return;
    }
    final bool isSelfCreated =
        activity.creatorId == userId ||
        activity.creatorName == widget.sessionController.session?.username;
    if (isSelfCreated) {
      _showBlockingAlert(
        title: '操作受限',
        content: widget.localization.tr('selfJoinBlocked'),
      );
      return;
    }
    final bool confirmed = await _confirmJoinFlow(activity);
    if (!confirmed) {
      _showMessage(widget.localization.tr('payCancelled'));
      return;
    }
    try {
      await ApiService.instance.joinActivity(
        activityId: activity.id,
        userId: userId,
      );
      _showMessage(widget.localization.tr('paySuccess'));
      await _loadActivities();
    } on ApiException catch (error) {
      _showBlockingAlert(title: '提示', content: error.message);
    }
  }

  Future<void> _requestQuit(ActivityItem activity) async {
    final int? userId = widget.sessionController.session?.userId;
    if (userId == null) {
      _showMessage('请先登录');
      return;
    }
    try {
      final QuitPolicyPreview preview = await ApiService.instance
          .getQuitPreview(activityId: activity.id, userId: userId);
      if (!mounted) return;
      final bool? confirmed = await showDialog<bool>(
        context: context,
        builder: (BuildContext context) {
          return AlertDialog(
            title: const Text('退出规则确认'),
            content: Text(
              '${preview.message}\n\n'
              '预计返还: ${preview.refundAmount} 积分\n'
              '扣除积分: ${preview.penaltyAmount}\n\n'
              '确认后将进入支付确认页。',
            ),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('取消'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('确认并继续'),
              ),
            ],
          );
        },
      );
      if (confirmed != true) {
        return;
      }
      if (!mounted) return;
      final bool? paid = await Navigator.push<bool>(
        context,
        MaterialPageRoute<bool>(
          builder: (_) => PaymentMockScreen(
            activity: activity,
            localization: widget.localization,
            sessionController: widget.sessionController,
          ),
        ),
      );
      if (paid != true) {
        _showMessage('已取消退出申请支付确认');
        return;
      }
      await ApiService.instance.requestQuitWithConfirm(
        activityId: activity.id,
        userId: userId,
        confirmed: true,
      );
      _showMessage('已提交退出申请，等待团长审核');
      await _loadActivities();
    } on ApiException catch (error) {
      _showMessage(error.message);
    }
  }

  Future<void> _cancelApplication(ActivityItem activity) async {
    final int? userId = widget.sessionController.session?.userId;
    if (userId == null) {
      _showMessage('请先登录');
      return;
    }
    try {
      await ApiService.instance.quitActivity(
        activityId: activity.id,
        userId: userId,
      );
      _showMessage('已取消报名申请');
      await _loadActivities();
    } on ApiException catch (error) {
      _showMessage(error.message);
    }
  }

  Future<bool> _confirmJoinFlow(ActivityItem activity) async {
    final AppLocalization i18n = widget.localization;
    final String ruleText = _buildContractRuleSummary(activity);
    final bool? agreed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text(i18n.tr('confirmJoinTitle')),
          content: Text(
            '${i18n.tr('confirmJoinContent')}\n\n'
            '$ruleText',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(i18n.tr('cancel')),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(i18n.tr('goToPay')),
            ),
          ],
        );
      },
    );
    if (agreed != true) {
      return false;
    }
    if (!mounted) return false;
    final bool? paid = await Navigator.push<bool>(
      context,
      MaterialPageRoute<bool>(
        builder: (_) => PaymentMockScreen(
          activity: activity,
          localization: i18n,
          sessionController: widget.sessionController,
        ),
      ),
    );
    return paid == true;
  }

  bool _canOpenChat(ActivityItem activity) {
    final int? userId = widget.sessionController.session?.userId;
    if (userId == null) {
      return false;
    }
    return activity.creatorId == userId ||
        activity.joinStatus == 'approved' ||
        activity.joinStatus == 'applying_exit';
  }

  void _openChat(ActivityItem activity) {
    if (!_canOpenChat(activity)) {
      _showMessage('加入并通过审核后，才能进入活动群聊');
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => ActivityChatScreen(
          activity: activity,
          sessionController: widget.sessionController,
        ),
      ),
    ).then((_) => _refreshUnreadCount());
  }

  void _openActivityDetail(ActivityItem activity) {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => ActivityDetailScreen(
          activity: activity,
          currentUserId: widget.sessionController.session?.userId,
          action: _buildAction(activity),
          onChat: () => _openChat(activity),
          sessionController: widget.sessionController,
          localization: widget.localization,
        ),
      ),
    ).then((_) => _loadActivities());
  }

  void _navigateToUserPublic(int? userId, String userName) {
    if (userId == null || userId == 0) return;
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => UserPublicScreen(
          userId: userId,
          userName: userName,
          sessionController: widget.sessionController,
          localization: widget.localization,
        ),
      ),
    );
  }

  String _buildContractRuleSummary(ActivityItem activity) {
    final String minuteRule =
        '1. 活动开始前 ${activity.refundBeforeMinutes} 分钟内退出，返还 ${(activity.refundBeforeMinutesRate * 100).toStringAsFixed(0)}%';
    final String hourRule =
        '2. 活动前 ${activity.refundBeforeMinutes} 分钟到 ${activity.refundBeforeHours} 小时之间退出，返还 ${(activity.refundBeforeHoursRate * 100).toStringAsFixed(0)}%';
    final String earlyRule =
        '3. 活动前超过 ${activity.refundBeforeHours} 小时退出，返还 ${(activity.refundBeforeEarlyRate * 100).toStringAsFixed(0)}%';
    return '积分退还规则：\n$minuteRule\n$hourRule\n$earlyRule';
  }

  // ignore: unused_element
  String _buildContractRuleText(ActivityItem activity) {
    return _buildContractRuleSummary(activity);
  }

  // ignore: unused_element
  void _showSortSheet() {
    showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: '排序',
      barrierColor: const Color(0x22000000),
      transitionDuration: const Duration(milliseconds: 160),
      pageBuilder: (BuildContext context, _, _) {
        return SafeArea(
          child: Align(
            alignment: Alignment.topRight,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 10, 0),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 260),
                child: Material(
                  color: Colors.transparent,
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      boxShadow: const <BoxShadow>[
                        BoxShadow(
                          color: Color(0x26000000),
                          blurRadius: 18,
                          offset: Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        ListTile(
                          dense: true,
                          leading: Icon(
                            Icons.restart_alt_rounded,
                            color: _sortBy.isEmpty
                                ? const Color(0xFF6D5EF9)
                                : const Color(0xFF6B7280),
                          ),
                          title: const Text('默认排序'),
                          onTap: () {
                            setState(() {
                              _sortBy = '';
                              _sortOrder = '';
                            });
                            Navigator.pop(context);
                            _loadActivities();
                          },
                        ),
                        ListTile(
                          dense: true,
                          leading: Icon(
                            Icons.workspace_premium_outlined,
                            color: _sortBy == 'contractAmount'
                                ? const Color(0xFF6D5EF9)
                                : const Color(0xFF6B7280),
                          ),
                          title: const Text('积分从高到低'),
                          onTap: () {
                            setState(() {
                              _sortBy = 'contractAmount';
                              _sortOrder = 'desc';
                            });
                            Navigator.pop(context);
                            _loadActivities();
                          },
                        ),
                        ListTile(
                          dense: true,
                          leading: Icon(
                            Icons.event_available_outlined,
                            color: _sortBy == 'activityDate'
                                ? const Color(0xFF6D5EF9)
                                : const Color(0xFF6B7280),
                          ),
                          title: const Text('活动时间从早到晚'),
                          onTap: () {
                            setState(() {
                              _sortBy = 'activityDate';
                              _sortOrder = 'asc';
                            });
                            Navigator.pop(context);
                            _loadActivities();
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
      transitionBuilder:
          (BuildContext context, Animation<double> animation, _, Widget child) {
            final Animation<double> curved = CurvedAnimation(
              parent: animation,
              curve: Curves.easeOutCubic,
              reverseCurve: Curves.easeInCubic,
            );
            return FadeTransition(
              opacity: curved,
              child: ScaleTransition(
                scale: Tween<double>(begin: 0.96, end: 1).animate(curved),
                alignment: Alignment.topRight,
                child: child,
              ),
            );
          },
    );
  }

  void _openPublishPanel() {
    showDialog<void>(
      context: context,
      builder: (BuildContext context) {
        return GestureDetector(
          onVerticalDragUpdate: (DragUpdateDetails details) {
            if (details.delta.dy > 8) {
              Navigator.pop(context);
            }
          },
          child: Material(
            color: Colors.black38,
            child: Column(
              children: <Widget>[
                const Spacer(),
                Container(
                  margin: const EdgeInsets.fromLTRB(14, 0, 14, 76),
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Container(
                        width: 36,
                        height: 4,
                        decoration: BoxDecoration(
                          color: const Color(0xFFE5E7EB),
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        '请选择发布类型',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      _PublishTile(
                        icon: Icons.event_note_outlined,
                        title: '活动',
                        subtitle: '发起拼团、约活动',
                        onTap: () {
                          Navigator.pop(context);
                          Navigator.pushNamed(
                            this.context,
                            '/create',
                          ).then((_) => _loadActivities());
                        },
                      ),
                      _PublishTile(
                        icon: Icons.workspace_premium_outlined,
                        title: '悬赏',
                        subtitle: '任务悬赏、跑腿求助',
                        onTap: () {
                          Navigator.pop(context);
                          _showMessage('悬赏发布功能开发中');
                        },
                      ),
                      _PublishTile(
                        icon: Icons.group_add_outlined,
                        title: '找搭子',
                        subtitle: '找人组队、找同伴',
                        onTap: () {
                          Navigator.pop(context);
                          _showMessage('找搭子功能开发中');
                        },
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppTheme.textSecondary,
                            backgroundColor: const Color(0xFFF9FAFB),
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(
                              vertical: 14,
                              horizontal: 16,
                            ),
                            side: BorderSide(
                              color: AppTheme.glassStroke.withValues(alpha: 0.9),
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onPressed: () => Navigator.pop(context),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Icon(
                                Icons.close_rounded,
                                size: 20,
                                color: AppTheme.primary.withValues(alpha: 0.55),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                '取消',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.3,
                                  color: AppTheme.textPrimary.withValues(
                                    alpha: 0.78,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _onBottomTap(int index) {
    if (index == 2) {
      _openPublishPanel();
      return;
    }
    if (_bottomTab == index) return;
    setState(() => _bottomTab = index);
    if (index == 3 || index == 0 || index == 1) {
      _refreshUnreadCount();
    }
  }

  // ignore: unused_element
  Widget _buildNavItem({
    required IconData icon,
    required String label,
    required int index,
    int? badgeCount,
  }) {
    final bool selected = _bottomTab == index;
    final int badge = badgeCount ?? 0;
    return Expanded(
      child: InkWell(
        onTap: () => _onBottomTap(index),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            SizedBox(
              width: 24,
              height: 24,
              child: Stack(
                clipBehavior: Clip.none,
                children: <Widget>[
                  Align(
                    alignment: Alignment.center,
                    child: Icon(
                      icon,
                      size: 20,
                      color: selected
                          ? const Color(0xFF6D5EF9)
                          : const Color(0xFF6B7280),
                    ),
                  ),
                  if (badge > 0)
                    Positioned(
                      right: -8,
                      top: -4,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 1,
                        ),
                        constraints: const BoxConstraints(minWidth: 14),
                        decoration: BoxDecoration(
                          color: Colors.red,
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: Text(
                          badge > 99 ? '99+' : badge.toString(),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 8.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                color: selected
                    ? const Color(0xFF6D5EF9)
                    : const Color(0xFF6B7280),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAction(ActivityItem activity) {
    final String? status = activity.joinStatus;
    final bool full =
        status == 'full' ||
        (activity.maxParticipants > 0 &&
            activity.approvedCount >= activity.maxParticipants);
    if (status == 'applying_exit') {
      return _HomeActionButton(
        label: '取消申请',
        onPressed: () => _showMessage('退出申请已提交，请等待发起人审核'),
        outlined: true,
      );
    }
    if (status == 'approved') {
      return _HomeActionButton(
        label: widget.localization.tr('applyQuit'),
        onPressed: () => _requestQuit(activity),
        backgroundColor: const Color(0xFFF2EDEF),
      );
    }
    if (status == 'pending') {
      return _HomeActionButton(
        label: widget.localization.tr('cancelApplication'),
        onPressed: () => _cancelApplication(activity),
        outlined: true,
      );
    }
    if (status == 'rejected') {
      return _HomeActionButton(
        label: widget.localization.tr('deleteRecord'),
        onPressed: () => _cancelApplication(activity),
        outlined: true,
      );
    }
    if (full) {
      return _HomeActionButton(
        label: '已满员',
        onPressed: () => _showMessage('活动名额已满'),
        backgroundColor: const Color(0xFFB8B8C7),
      );
    }
    return _HomeActionButton(
      label: widget.localization.tr('joinNow'),
      onPressed: () => _joinActivity(activity),
      gradient: const LinearGradient(
        colors: <Color>[Color(0xFF6A5AE0), Color(0xFF9D50BB)],
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
      ),
    );
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.all(12),
        ),
      );
  }

  void _showBlockingAlert({required String title, required String content}) {
    showDialog<void>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text(title),
          content: Text(content),
          actions: <Widget>[
            ElevatedButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('我知道了'),
            ),
          ],
        );
      },
    );
  }

  /*
  Widget _buildHomeBody() {
    final ActivityItem? featured = _activities.isNotEmpty ? _activities.first : null;
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: <Color>[Color(0xFFF7F8FF), Color(0xFFF4F7FF), Color(0xFFFDFDFF)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
      child: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: <Widget>[
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: _HomeInspirationBanner(
                featured: featured,
                onJoin: featured == null ? null : () => _joinActivity(featured),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      decoration: InputDecoration(
                        hintText: '搜点什么？比如：夜爬 / 羽毛球 / 看电影',
                        prefixIcon: const Icon(Icons.search_rounded),
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide.none,
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                      ),
                      onSubmitted: (_) => _loadActivities(),
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: 46,
                    height: 46,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        gradient: const LinearGradient(
                          colors: <Color>[
                            Color(0xFF7160EF),
                            Color(0xFF9E66F2),
                          ],
                        ),
                        boxShadow: const <BoxShadow>[
                          BoxShadow(
                            color: Color(0x337160EF),
                            blurRadius: 10,
                            offset: Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: _openFilterSheet,
                          child: const Icon(Icons.tune_rounded, color: Colors.white),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 46,
                    height: 46,
                    child: OutlinedButton(
                      onPressed: _loadActivities,
                      style: OutlinedButton.styleFrom(
                        padding: EdgeInsets.zero,
                        side: const BorderSide(color: Color(0xFFC8CCDF)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        backgroundColor: Colors.white,
                      ),
                      child: const Icon(
                        Icons.search,
                        size: 20,
                        color: Color(0xFF636985),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(16, 10, 16, 8),
              child: Text(
                '活动动态',
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF303040),
                ),
              ),
            ),
          ),
          if (_loading)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_loadError != null)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      const Icon(
                        Icons.cloud_off_rounded,
                        size: 44,
                        color: Color(0xFF8E8FA7),
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        '活动加载失败',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _loadError!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Color(0xFF6B7280)),
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: _loadActivities,
                        icon: const Icon(Icons.refresh_rounded),
                        label: const Text('重新加载'),
                      ),
                    ],
                  ),
                ),
              ),
            )
          else if (_activities.isEmpty)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: Text(
                  '暂时没有匹配到活动，换个关键词试试',
                  style: TextStyle(color: Color(0xFF6B7280)),
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate((
                  BuildContext context,
                  int index,
                ) {
                  final ActivityItem item = _activities[index];
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _HomeActivityCard(
                      activity: item,
                      action: _buildAction(item),
                      onChat: () => _openChat(item),
                    ),
                  );
                }, childCount: _activities.length),
              ),
            ),
        ],
      ),
    );
  }
  */

  Widget _buildHomeBody() {
    return FollowFunGradientScaffold(
      child: RefreshIndicator(
        onRefresh: _loadActivities,
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: <Widget>[
            SliverToBoxAdapter(
              child: HomeHeader(
                onRefresh: _loadActivities,
                onManage: () => Navigator.pushNamed(
                  context,
                  '/manage',
                ).then((_) => _loadActivities()),
                manageTodoCount: _manageTodoCount,
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
                child: RecommendBanner(
                  activities: _allActivities.take(5).toList(),
                  onJoin: _joinActivity,
                  onOpen: _openActivityDetail,
                  onCreatorTap: (ActivityItem activity) => _navigateToUserPublic(
                    activity.creatorId,
                    activity.creatorName,
                  ),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
                child: SearchFilterBar(
                  controller: _searchController,
                  focusNode: _searchFocusNode,
                  onSubmitted: (_) => _loadActivities(),
                  onFilterTap: _openFilterSheet,
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: CategoryGrid(
                  onNearby: () =>
                      _applyHomeShortcut(
                        type: _typeOptions[0],
                        distance: _distanceOptions[1],
                      ),
                  onNewbie: () =>
                      _applyHomeShortcut(type: _typeOptions[0], keyword: '新人'),
                  onOutdoor: () => _applyHomeShortcut(type: _typeOptions[2]),
                  onBoardGame: () => _applyHomeShortcut(type: _typeOptions[1]),
                  onParty: () => _applyHomeShortcut(type: _typeOptions[3]),
                  onMore: _openFilterSheet,
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: const Padding(
                padding: EdgeInsets.fromLTRB(20, 12, 16, 10),
                child: FollowFunSectionTitle(title: '热门活动'),
              ),
            ),
            _buildSliverList(),
          ],
        ),
      ),
    );
  }

  Widget _buildSliverList() {
    if (_loading) {
      return const SliverFillRemaining(
        hasScrollBody: false,
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_loadError != null) {
      return SliverFillRemaining(
        hasScrollBody: false,
        child: Center(child: Text(_loadError!)),
      );
    }
    if (_activities.isEmpty) {
      return const SliverFillRemaining(
        hasScrollBody: false,
        child: Center(child: Text('没有找到相关活动哦~')),
      );
    }
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
      sliver: SliverList(
        delegate: SliverChildBuilderDelegate((BuildContext context, int index) {
          final ActivityItem item = _activities[index];
          return Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: ActivityCard(
              activity: item,
              action: _buildAction(item),
              onChat: () => _openChat(item),
              onTap: () => _openActivityDetail(item),
            ),
          );
        }, childCount: _activities.length),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true,
      appBar: AppBar(
        toolbarHeight: _bottomTab == 0 ? 0 : kToolbarHeight,
        title: _bottomTab == 0
            ? null
            : Text(
                switch (_bottomTab) {
                  1 => '广场',
                  3 => '消息',
                  4 => '我的',
                  _ => 'FollowFun',
                },
                style: const TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 23,
                ),
              ),
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        backgroundColor: Colors.white.withValues(alpha: 0.18),
        actions: _bottomTab == 0
            ? null
            : <Widget>[
                _buildAppBarBadge(
                  icon: Icons.manage_accounts_outlined,
                  count: _manageTodoCount,
                  onTap: () => Navigator.pushNamed(
                    context,
                    '/manage',
                  ).then((_) => _loadActivities()),
                ),
                const SizedBox(width: 8),
              ],
      ),
      body: IndexedStack(
        index: _bottomTab == 2
            ? 0
            : (_bottomTab > 2 ? _bottomTab - 1 : _bottomTab),
        children: <Widget>[
          _buildHomeBody(),
          PlazaScreen(sessionController: widget.sessionController),
          MessageCenterScreen(
            sessionController: widget.sessionController,
            localization: widget.localization,
            onUnreadChanged: (int value) {
              if (!mounted) return;
              setState(() => _unreadCount = value);
            },
          ),
          ProfileScreen(
            sessionController: widget.sessionController,
            localization: widget.localization,
            embedded: true,
          ),
        ],
      ),
      bottomNavigationBar: HomeBottomNav(
        currentIndex: _bottomTab,
        unreadCount: _unreadCount,
        onTap: _onBottomTap,
      ),
    );
  }

  Widget _buildAppBarBadge({
    required IconData icon,
    required int count,
    required VoidCallback onTap,
  }) {
    return Stack(
      alignment: Alignment.center,
      children: <Widget>[
        IconButton(
          icon: Icon(icon, color: Colors.black87),
          onPressed: onTap,
        ),
        if (count > 0)
          Positioned(
            right: 8,
            top: 8,
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: const BoxDecoration(
                color: Colors.red,
                shape: BoxShape.circle,
              ),
              child: Text(
                '$count',
                style: const TextStyle(color: Colors.white, fontSize: 10),
              ),
            ),
          ),
      ],
    );
  }
}

// ignore: unused_element
class _CustomBottomNavBar extends StatelessWidget {
  const _CustomBottomNavBar({
    required this.currentIndex,
    required this.unreadCount,
    required this.onTap,
  });

  final int currentIndex;
  final int unreadCount;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      minimum: const EdgeInsets.fromLTRB(14, 0, 14, 12),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: Container(
            height: 70,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.82),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: Colors.white.withValues(alpha: 0.75)),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: AppTheme.primary.withValues(alpha: 0.14),
                  blurRadius: 22,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: <Widget>[
                _navItem(Icons.home_filled, '首页', 0),
                _navItem(Icons.explore_outlined, '广场', 1),
                _publishButton(),
                _navItem(
                  Icons.chat_bubble_outline,
                  '消息',
                  3,
                  badge: unreadCount,
                ),
                _navItem(Icons.person_outline, '我的', 4),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _navItem(IconData icon, String label, int index, {int badge = 0}) {
    final bool isSelected = currentIndex == index;
    return GestureDetector(
      onTap: () => onTap(index),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Stack(
            clipBehavior: Clip.none,
            children: <Widget>[
              Icon(
                icon,
                color: isSelected ? AppTheme.primary : const Color(0xFF8A93A8),
              ),
              if (badge > 0)
                Positioned(
                  top: -2,
                  right: -5,
                  child: Container(
                    padding: const EdgeInsets.all(2),
                    decoration: const BoxDecoration(
                      color: Colors.red,
                      shape: BoxShape.circle,
                    ),
                    constraints: const BoxConstraints(
                      minWidth: 14,
                      minHeight: 14,
                    ),
                    child: Text(
                      '$badge',
                      style: const TextStyle(color: Colors.white, fontSize: 8),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
            ],
          ),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: isSelected ? AppTheme.primary : const Color(0xFF8A93A8),
              fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ],
      ),
    );
  }

  Widget _publishButton() {
    return GestureDetector(
      onTap: () => onTap(2),
      child: Container(
        width: 52,
        height: 52,
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          gradient: AppTheme.brandGradient,
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: Color(0x556D5EF9),
              blurRadius: 14,
              offset: Offset(0, 7),
            ),
          ],
        ),
        child: const Icon(Icons.add_rounded, color: Colors.white, size: 30),
      ),
    );
  }
}

String _formatActivityDate(String raw) {
  final DateTime? date = DateTime.tryParse(raw);
  if (date == null) return '时间待定';
  final String month = date.month.toString().padLeft(2, '0');
  final String day = date.day.toString().padLeft(2, '0');
  final String hour = date.hour.toString().padLeft(2, '0');
  final String minute = date.minute.toString().padLeft(2, '0');
  return '$month/$day $hour:$minute';
}

String _formatDistance(double? distanceMeters) {
  if (distanceMeters == null || distanceMeters <= 0) return '距离待定';
  if (distanceMeters < 1000) {
    return '${distanceMeters.round()}m';
  }
  return '${(distanceMeters / 1000).toStringAsFixed(1)}km';
}

String? _normalizeAvatarId(String? raw) {
  final String? value = raw?.trim();
  if (value == null || value.isEmpty) return null;
  if (value.toLowerCase() == 'null') return null;
  return value;
}

class HomeHeader extends StatelessWidget {
  const HomeHeader({
    super.key,
    required this.onRefresh,
    required this.onManage,
    this.manageTodoCount = 0,
  });

  final VoidCallback onRefresh;
  final VoidCallback onManage;
  final int manageTodoCount;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        MediaQuery.of(context).padding.top + 10,
        20,
        4,
      ),
      child: SizedBox(
        height: 62,
        child: Row(
          children: <Widget>[
            const Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'FollowFun',
                    style: TextStyle(
                      color: AppTheme.textPrimary,
                      fontSize: 28,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  SizedBox(height: 3),
                  Text(
                    '一起出发，遇见有趣的人',
                    style: TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            _HeaderIconButton(icon: Icons.refresh_rounded, onTap: onRefresh),
            const SizedBox(width: 8),
            _HeaderIconButton(
              icon: Icons.manage_accounts_outlined,
              onTap: onManage,
              badgeCount: manageTodoCount,
            ),
          ],
        ),
      ),
    );
  }
}

class _HeaderIconButton extends StatelessWidget {
  const _HeaderIconButton({
    required this.icon,
    required this.onTap,
    this.badgeCount = 0,
  });

  final IconData icon;
  final VoidCallback onTap;
  final int badgeCount;

  @override
  Widget build(BuildContext context) {
    return _TapScaleTransition(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
          child: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.62),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Colors.white.withValues(alpha: 0.78)),
              boxShadow: const <BoxShadow>[
                BoxShadow(
                  color: Color(0x146A5AE0),
                  blurRadius: 16,
                  offset: Offset(0, 8),
                ),
              ],
            ),
            child: Stack(
              clipBehavior: Clip.none,
              children: <Widget>[
                Center(child: Icon(icon, color: AppTheme.primary, size: 22)),
                if (badgeCount > 0)
                  Positioned(
                    right: 7,
                    top: 7,
                    child: Container(
                      constraints: const BoxConstraints(minWidth: 14),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 3,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEF4444),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        badgeCount > 99 ? '99+' : '$badgeCount',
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
          ),
        ),
      ),
    );
  }
}

class RecommendBanner extends StatefulWidget {
  const RecommendBanner({
    super.key,
    required this.activities,
    required this.onJoin,
    required this.onOpen,
    this.onCreatorTap,
  });

  final List<ActivityItem> activities;
  final ValueChanged<ActivityItem> onJoin;
  final ValueChanged<ActivityItem> onOpen;
  final void Function(ActivityItem)? onCreatorTap;

  @override
  State<RecommendBanner> createState() => _RecommendBannerState();
}

class _RecommendBannerState extends State<RecommendBanner> {
  final PageController _controller = PageController();
  int _index = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!mounted || widget.activities.isEmpty || !_controller.hasClients) {
        return;
      }
      final int count = widget.activities.length.clamp(1, 5).toInt();
      final int next = (_index + 1) % count;
      _controller.animateToPage(
        next,
        duration: const Duration(milliseconds: 360),
        curve: Curves.easeOutCubic,
      );
    });
  }

  @override
  void didUpdateWidget(covariant RecommendBanner oldWidget) {
    super.didUpdateWidget(oldWidget);
    final int count = widget.activities.length.clamp(0, 5).toInt();
    if (count == 0) {
      _index = 0;
    } else if (_index >= count) {
      _index = 0;
      if (_controller.hasClients) {
        _controller.jumpToPage(0);
      }
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.activities.isEmpty) {
      return const SizedBox.shrink();
    }
    final int count = widget.activities.length.clamp(0, 5).toInt();
    return Column(
      children: <Widget>[
        SizedBox(
          height: 158,
          child: PageView.builder(
            controller: _controller,
            itemCount: count,
            onPageChanged: (int value) => setState(() => _index = value),
            itemBuilder: (BuildContext context, int index) {
              final ActivityItem activity = widget.activities[index];
              return _RecommendBannerCard(
                activity: activity,
                onJoin: () => widget.onJoin(activity),
                onOpen: () => widget.onOpen(activity),
                onCreatorTap: widget.onCreatorTap != null
                    ? () => widget.onCreatorTap!(activity)
                    : null,
              );
            },
          ),
        ),
        const SizedBox(height: 7),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List<Widget>.generate(
            count,
            (int index) => AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              margin: const EdgeInsets.symmetric(horizontal: 2.5),
              width: _index == index ? 14 : 5,
              height: 5,
              decoration: BoxDecoration(
                color: _index == index
                    ? AppTheme.primary
                    : const Color(0xFFDAD5EA),
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _RecommendBannerCard extends StatelessWidget {
  const _RecommendBannerCard({
    required this.activity,
    required this.onJoin,
    required this.onOpen,
    this.onCreatorTap,
  });

  final ActivityItem activity;
  final VoidCallback onJoin;
  final VoidCallback onOpen;
  final VoidCallback? onCreatorTap;

  @override
  Widget build(BuildContext context) {
    final int remain = (activity.maxParticipants - activity.approvedCount)
        .clamp(0, activity.maxParticipants)
        .toInt();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: _TapScaleTransition(
        onTap: onOpen,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: const LinearGradient(
              colors: <Color>[Color(0xFF7C3AED), Color(0xFFE879F9)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            boxShadow: const <BoxShadow>[
              BoxShadow(
                color: Color(0x307C3AED),
                blurRadius: 22,
                offset: Offset(0, 12),
              ),
            ],
          ),
          child: Stack(
            children: <Widget>[
              Positioned(
                right: -28,
                top: -34,
                child: Container(
                  width: 126,
                  height: 126,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withValues(alpha: 0.14),
                  ),
                ),
              ),
              Positioned(
                right: 18,
                bottom: -22,
                child: Icon(
                  Icons.auto_awesome_rounded,
                  color: Colors.white.withValues(alpha: 0.15),
                  size: 92,
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 16, 16, 16),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          const Text(
                            '今日推荐',
                            style: TextStyle(
                              color: Color(0xFFF4EFFF),
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 7),
                          Text(
                            activity.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 22,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '还差 $remain 人成行',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Color(0xFFF9EFFF),
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 12),
                          _CompactAvatarStack(activity: activity, onTap: onCreatorTap),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    _BannerJoinButton(onTap: onJoin),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BannerJoinButton extends StatelessWidget {
  const _BannerJoinButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return _TapScaleTransition(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        height: 38,
        padding: const EdgeInsets.symmetric(horizontal: 15),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.92),
          borderRadius: BorderRadius.circular(999),
          boxShadow: const <BoxShadow>[
            BoxShadow(
              color: Color(0x22000000),
              blurRadius: 14,
              offset: Offset(0, 7),
            ),
          ],
        ),
        child: const Text(
          '立即抢位',
          style: TextStyle(
            color: Color(0xFF5B21B6),
            fontSize: 13,
            fontWeight: FontWeight.w900,
          ),
        ),
      ),
    );
  }
}

class SearchFilterBar extends StatefulWidget {
  const SearchFilterBar({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.onSubmitted,
    required this.onFilterTap,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final ValueChanged<String> onSubmitted;
  final VoidCallback onFilterTap;

  @override
  State<SearchFilterBar> createState() => _SearchFilterBarState();
}

class _SearchFilterBarState extends State<SearchFilterBar> {
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    _focused = widget.focusNode.hasFocus;
    widget.focusNode.addListener(_handleFocus);
  }

  @override
  void dispose() {
    widget.focusNode.removeListener(_handleFocus);
    super.dispose();
  }

  void _handleFocus() {
    if (!mounted) return;
    setState(() => _focused = widget.focusNode.hasFocus);
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Expanded(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            height: 52,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: _focused ? 0.86 : 0.70),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: _focused
                    ? AppTheme.primary.withValues(alpha: 0.36)
                    : Colors.white.withValues(alpha: 0.88),
              ),
              boxShadow: const <BoxShadow>[
                BoxShadow(
                  color: Color(0x10000000),
                  blurRadius: 16,
                  offset: Offset(0, 8),
                ),
              ],
            ),
            child: TextField(
              controller: widget.controller,
              focusNode: widget.focusNode,
              onSubmitted: widget.onSubmitted,
              textAlignVertical: TextAlignVertical.center,
              decoration: const InputDecoration(
                hintText: '搜索感兴趣的活动、地点、伙伴...',
                hintStyle: TextStyle(color: Color(0xFF9AA0B5), fontSize: 13),
                prefixIcon: Icon(Icons.search_rounded, color: Color(0xFF8A93A8)),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: EdgeInsets.symmetric(vertical: 14),
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        SizedBox(
          width: 52,
          height: 52,
          child: _GradientIconButton(
            icon: Icons.tune_rounded,
            onTap: widget.onFilterTap,
          ),
        ),
      ],
    );
  }
}

class CategoryGrid extends StatelessWidget {
  const CategoryGrid({
    super.key,
    required this.onNearby,
    required this.onNewbie,
    required this.onOutdoor,
    required this.onBoardGame,
    required this.onParty,
    required this.onMore,
  });

  final VoidCallback onNearby;
  final VoidCallback onNewbie;
  final VoidCallback onOutdoor;
  final VoidCallback onBoardGame;
  final VoidCallback onParty;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        _CategoryEntry(
          icon: Icons.location_on_rounded,
          label: '附近',
          color: const Color(0xFF6A5AE0),
          onTap: onNearby,
        ),
        _CategoryEntry(
          icon: Icons.group_rounded,
          label: '新人局',
          color: const Color(0xFFFF6B6B),
          onTap: onNewbie,
        ),
        _CategoryEntry(
          icon: Icons.directions_run_rounded,
          label: '活动户外',
          color: const Color(0xFF22C55E),
          onTap: onOutdoor,
        ),
        _CategoryEntry(
          icon: Icons.grid_view_rounded,
          label: '桌游',
          color: const Color(0xFF6B6BFF),
          onTap: onBoardGame,
        ),
        _CategoryEntry(
          icon: Icons.star_rounded,
          label: '聚会轰趴',
          color: const Color(0xFFFFB022),
          onTap: onParty,
        ),
      ],
    );
  }
}

class _CategoryEntry extends StatelessWidget {
  const _CategoryEntry({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        child: _TapScaleTransition(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
              child: Container(
                height: 72,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.66),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.86)),
                  boxShadow: const <BoxShadow>[
                    BoxShadow(
                      color: Color(0x10000000),
                      blurRadius: 12,
                      offset: Offset(0, 7),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    Icon(icon, color: color, size: 26),
                    const SizedBox(height: 7),
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppTheme.textPrimary,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class ActivityCard extends StatelessWidget {
  const ActivityCard({
    super.key,
    required this.activity,
    required this.action,
    required this.onChat,
    required this.onTap,
  });

  final ActivityItem activity;
  final Widget action;
  final VoidCallback onChat;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final int remain =
        activity.remainCount ??
        (activity.maxParticipants - activity.approvedCount)
            .clamp(0, activity.maxParticipants)
            .toInt();
    final List<String> tags = _activityTags(activity);
    final bool showHot = activity.hot || activity.approvedCount >= 3;
    final String title = activity.title?.trim().isNotEmpty == true
        ? activity.title!.trim()
        : activity.name;

    return _TapScaleTransition(
      onTap: onTap,
      borderRadius: BorderRadius.circular(22),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: Container(
            height: 140,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFFDFBFF).withValues(alpha: 0.90),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: Colors.white.withValues(alpha: 0.88)),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: const Color(0xFF8B5CF6).withValues(alpha: 0.20),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
                BoxShadow(
                  color: const Color(0xFF6D5EF9).withValues(alpha: 0.08),
                  blurRadius: 10,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              children: <Widget>[
                ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: SizedBox(
                    width: 92,
                    height: 92,
                    child: _ActivityCover(activity: activity),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppTheme.textPrimary,
                                fontSize: 15,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          if (showHot)
                            const _SocialTag(
                              label: '热门',
                              prefix: '🔥',
                              color: Color(0xFFFF5B6E),
                              background: Color(0xFFFFEEF2),
                            )
                          else if (activity.recommend)
                            const _SocialTag(
                              label: '推荐',
                              color: Color(0xFF7C3AED),
                              background: Color(0xFFF1EDFF),
                            ),
                        ],
                      ),
                      Text(
                        _activitySubText(activity),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFF97A0B6),
                          fontSize: 12.2,
                          height: 1.1,
                        ),
                      ),
                      SizedBox(
                        height: 20,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          physics: const NeverScrollableScrollPhysics(),
                          itemBuilder: (BuildContext context, int index) {
                            return _SocialTag(label: '#${tags[index]}');
                          },
                          separatorBuilder: (_, _) => const SizedBox(width: 4),
                          itemCount: tags.length.clamp(0, 3).toInt(),
                        ),
                      ),
                      Row(
                        children: <Widget>[
                          Flexible(
                            child: _MetaMiniChip(
                              icon: Icons.event_rounded,
                              label: _formatActivityDate(activity.activityDate),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: _MetaMiniChip(
                              icon: Icons.people_alt_rounded,
                              label: '还差 $remain 人成行',
                            ),
                          ),
                        ],
                      ),
                      SizedBox(
                        height: 32,
                        child: Row(
                          children: <Widget>[
                            _CompactAvatarStack(activity: activity, size: 26),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Row(
                                children: <Widget>[
                                  Flexible(
                                    child: _SocialMetric(
                                      icon: Icons.location_on_outlined,
                                      label:
                                          activity
                                                  .distanceText
                                                  ?.trim()
                                                  .isNotEmpty ==
                                              true
                                          ? activity.distanceText!.trim()
                                          : _formatDistance(
                                              activity.distanceMeters,
                                            ),
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Flexible(
                                    child: GestureDetector(
                                      behavior: HitTestBehavior.opaque,
                                      onTap: onChat,
                                      child: _SocialMetric(
                                        icon:
                                            Icons.chat_bubble_outline_rounded,
                                        label: '${activity.commentCount}',
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Flexible(
                                    child: _SocialMetric(
                                      icon: Icons.favorite_border_rounded,
                                      label: '${activity.favoriteCount}',
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 4),
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 76),
                              child: action,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static String _activitySubText(ActivityItem activity) {
    final String? subtitle = activity.subtitle?.trim();
    if (subtitle != null && subtitle.isNotEmpty) return subtitle;
    final String place = <String?>[
      activity.locationName,
      activity.location,
      activity.district,
      activity.city,
    ]
        .where((String? value) => value?.trim().isNotEmpty == true)
        .map((String? value) => value!.trim())
        .join(' · ');
    if (place.isNotEmpty) return place;
    final String? description = activity.description?.trim();
    if (description != null && description.isNotEmpty) return description;
    return '一起出发，遇见有趣的人';
  }

  static List<String> _activityTags(ActivityItem activity) {
    final List<String> tags = activity.tags
        .map((String value) => value.trim().replaceFirst(RegExp('^#'), ''))
        .where((String value) => value.isNotEmpty)
        .toList();
    if (tags.isNotEmpty) return tags;
    final String? type = activity.activityType?.trim();
    return <String>[
      if (type != null && type.isNotEmpty) type,
      '新手友好',
      '轻松局',
      if (activity.contractAmount <= 0) '免费局' else 'AA制',
    ];
  }
}

// ignore: unused_element
class _LegacyActivityCard extends StatelessWidget {
  const _LegacyActivityCard({
    required this.activity,
    required this.action,
    required this.onChat,
    required this.onTap,
  });

  final ActivityItem activity;
  final Widget action;
  final VoidCallback onChat;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final int remain = (activity.maxParticipants - activity.approvedCount)
        .clamp(0, activity.maxParticipants)
        .toInt();

    return _TapScaleTransition(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: Container(
            height: 132,
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.72),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.white.withValues(alpha: 0.82)),
              boxShadow: const <BoxShadow>[
                BoxShadow(
                  color: Color(0x11000000),
                  blurRadius: 16,
                  offset: Offset(0, 8),
                ),
              ],
            ),
            child: Row(
              children: <Widget>[
                ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: SizedBox(
                    width: 88,
                    height: 88,
                    child: _ActivityCover(activity: activity),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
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
                                fontSize: 15.5,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          _TinyPill(
                            text: '${activity.contractAmount}积分',
                            foreground: AppTheme.primary,
                            background: const Color(0xFFF1EDFF),
                          ),
                        ],
                      ),
                      Text(
                        _activitySubText(activity),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppTheme.textSecondary,
                          fontSize: 12,
                          height: 1.1,
                        ),
                      ),
                      Wrap(
                        spacing: 6,
                        runSpacing: 2,
                        children: <Widget>[
                          _MetaMiniChip(
                            icon: Icons.event_rounded,
                            label: _formatActivityDate(activity.activityDate),
                          ),
                          _MetaMiniChip(
                            icon: Icons.people_alt_rounded,
                            label: '还差 $remain 人',
                          ),
                        ],
                      ),
                      SizedBox(
                        height: 30,
                        child: Row(
                          children: <Widget>[
                            _CompactAvatarStack(activity: activity, size: 20),
                            const SizedBox(width: 7),
                            Expanded(
                              child: Text(
                                _formatDistance(activity.distanceMeters),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Color(0xFF8B8EA3),
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            SizedBox(
                              width: 26,
                              height: 26,
                              child: IconButton(
                                onPressed: onChat,
                                padding: EdgeInsets.zero,
                                iconSize: 17,
                                color: AppTheme.primary,
                                icon: const Icon(
                                  Icons.chat_bubble_outline_rounded,
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                            action,
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static String _activitySubText(ActivityItem activity) {
    final String place = <String?>[
      activity.location,
      activity.district,
      activity.city,
    ]
        .where((String? value) => value?.trim().isNotEmpty == true)
        .map((String? value) => value!.trim())
        .join(' · ');
    if (place.isNotEmpty) return place;
    final String? description = activity.description?.trim();
    if (description != null && description.isNotEmpty) return description;
    return '一起出发，遇见有趣的人';
  }
}

class _ActivityCover extends StatelessWidget {
  const _ActivityCover({required this.activity});

  final ActivityItem activity;

  @override
  Widget build(BuildContext context) {
    final Uint8List? bytes = _decodeImage(activity.imageBase64);
    final String? imageUrl = <String?>[
      activity.coverUrl,
      ...activity.imageUrls,
      activity.imageUrl,
    ]
        .whereType<String>()
        .where((String url) => url.trim().isNotEmpty)
        .cast<String?>()
        .firstWhere(
          (String? url) => url != null,
          orElse: () => null,
        );

    if (imageUrl?.trim().isNotEmpty == true) {
      return Image.network(
        imageUrl!,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => const _ActivityCoverPlaceholder(),
      );
    }
    if (bytes != null) {
      return Image.memory(
        bytes,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => const _ActivityCoverPlaceholder(),
      );
    }
    return const _ActivityCoverPlaceholder();
  }

  Uint8List? _decodeImage(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    try {
      final String normalized = raw.contains(',') ? raw.split(',').last : raw;
      return base64Decode(normalized);
    } catch (_) {
      return null;
    }
  }
}

class _ActivityCoverPlaceholder extends StatelessWidget {
  const _ActivityCoverPlaceholder();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: <Color>[
            const Color(0xFF8F6CF6).withValues(alpha: 0.92),
            const Color(0xFFCC9AFA).withValues(alpha: 0.88),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Stack(
        children: <Widget>[
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: <Color>[
                    Colors.white.withValues(alpha: 0.14),
                    Colors.transparent,
                    Colors.white.withValues(alpha: 0.08),
                  ],
                  stops: const <double>[0.0, 0.55, 1.0],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
            ),
          ),
          Positioned(
            right: -16,
            top: -14,
            child: Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.20),
              ),
            ),
          ),
          Positioned(
            left: -22,
            bottom: -10,
            child: Transform.rotate(
              angle: -0.42,
              child: Container(
                width: 86,
                height: 18,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
          ),
          Center(
            child: Icon(
              Icons.photo_camera_back_rounded,
              color: Colors.white.withValues(alpha: 0.92),
              size: 30,
            ),
          ),
        ],
      ),
    );
  }
}

class _SocialTag extends StatelessWidget {
  const _SocialTag({
    required this.label,
    this.prefix,
    this.color = const Color(0xFF7C3AED),
    this.background = const Color(0xFFF3EEFF),
  });

  final String label;
  final String? prefix;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) {
    final String text = prefix == null ? label : '$prefix$label';
    return Container(
      height: 20,
      constraints: const BoxConstraints(maxWidth: 72),
      padding: const EdgeInsets.symmetric(horizontal: 7),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: const Color(0xFFF2EDFF),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          color: Color(0xFF5E35B1),
          fontSize: 10.5,
          fontWeight: FontWeight.w900,
          height: 1,
        ),
      ),
    );
  }
}

class _SocialMetric extends StatelessWidget {
  const _SocialMetric({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 54),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 12, color: const Color(0xFF8B8EA3)),
          const SizedBox(width: 2),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Color(0xFF8B8EA3),
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TinyPill extends StatelessWidget {
  const _TinyPill({
    required this.text,
    required this.foreground,
    required this.background,
  });

  final String text;
  final Color foreground;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 82),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: foreground,
          fontSize: 11,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }
}

class _MetaMiniChip extends StatelessWidget {
  const _MetaMiniChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.78),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 12, color: const Color(0xFFA6AEC3)),
          const SizedBox(width: 3),
          Text(
            label,
            style: const TextStyle(
              color: Color(0xFFA6AEC3),
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _CompactAvatarStack extends StatelessWidget {
  const _CompactAvatarStack({required this.activity, this.size = 24, this.onTap});

  final ActivityItem activity;
  final double size;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final List<String> names = activity.approvedParticipantNames.isEmpty
        ? <String>[activity.creatorName]
        : activity.approvedParticipantNames;
    final List<String> avatars = (activity.participantAvatars.isNotEmpty
        ? activity.participantAvatars
        : activity.approvedParticipantAvatars)
        .map(_normalizeAvatarId)
        .whereType<String>()
        .toList();
    final String? creatorAvatar = _normalizeAvatarId(activity.creatorAvatar);
    final List<String> resolvedAvatars = avatars.isEmpty && creatorAvatar != null
        ? <String>[creatorAvatar]
        : avatars;
    final int visible = names.length.clamp(0, 4).toInt();
    if (visible == 0) {
      return const SizedBox(width: 56, height: 26);
    }
    final double overlapStep = size - 10;
    final Widget stack = SizedBox(
      width: (visible * overlapStep) + (names.length > visible ? 25 : 14),
      height: size + 4,
      child: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          for (int index = 0; index < visible; index++)
            Positioned(
              left: index * overlapStep,
              child: Container(
                padding: const EdgeInsets.all(1.5),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
                child: AvatarBadge(
                  name: names[index],
                  avatarId: index < resolvedAvatars.length
                      ? resolvedAvatars[index]
                      : null,
                  radius: size / 2,
                ),
              ),
            ),
          if (names.length > visible)
            Positioned(
              left: visible * overlapStep,
              top: 1.5,
              child: Container(
                width: size,
                height: size,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  color: Color(0xFFEEE9FF),
                  shape: BoxShape.circle,
                ),
                child: Text(
                  '+${names.length - visible}',
                  style: const TextStyle(
                    color: AppTheme.primary,
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
    if (onTap == null) return stack;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: stack,
    );
  }
}

class HomeBottomNav extends StatelessWidget {
  const HomeBottomNav({
    super.key,
    required this.currentIndex,
    required this.onTap,
    required this.unreadCount,
  });

  final int currentIndex;
  final ValueChanged<int> onTap;
  final int unreadCount;

  @override
  Widget build(BuildContext context) {
    return AppBottomNavBar(
      currentIndex: currentIndex,
      unreadCount: unreadCount,
      onTap: onTap,
    );
  }
}

// ignore: unused_element
class _HomeCategoryStrip extends StatelessWidget {
  const _HomeCategoryStrip({
    required this.onNearby,
    required this.onNewbie,
    required this.onOutdoor,
    required this.onBoardGame,
    required this.onParty,
    required this.onMore,
  });

  final VoidCallback onNearby;
  final VoidCallback onNewbie;
  final VoidCallback onOutdoor;
  final VoidCallback onBoardGame;
  final VoidCallback onParty;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        _HomeCategoryItem(
          icon: Icons.location_on_rounded,
          label: '\u9644\u8fd1',
          color: const Color(0xFF6A5AE0),
          onTap: onNearby,
        ),
        _HomeCategoryItem(
          icon: Icons.group_rounded,
          label: '\u65b0\u4eba\u5c40',
          color: const Color(0xFFFF6B6B),
          onTap: onNewbie,
        ),
        _HomeCategoryItem(
          icon: Icons.directions_run_rounded,
          label: '\u6d3b\u52a8\u6237\u5916',
          color: const Color(0xFF22C55E),
          onTap: onOutdoor,
        ),
        _HomeCategoryItem(
          icon: Icons.grid_view_rounded,
          label: '\u684c\u6e38',
          color: const Color(0xFF6B6BFF),
          onTap: onBoardGame,
        ),
        _HomeCategoryItem(
          icon: Icons.star_rounded,
          label: '\u805a\u4f1a\u8f70\u8db4',
          color: const Color(0xFFFFB022),
          onTap: onParty,
        ),
        _HomeCategoryItem(
          icon: Icons.apps_rounded,
          label: '\u66f4\u591a',
          color: const Color(0xFF7C3AED),
          onTap: onMore,
        ),
      ],
    );
  }
}

class _HomeCategoryItem extends StatelessWidget {
  const _HomeCategoryItem({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        child: _TapScaleTransition(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.78),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.white),
                  boxShadow: const <BoxShadow>[
                    BoxShadow(
                      color: Color(0x11000000),
                      blurRadius: 14,
                      offset: Offset(0, 7),
                    ),
                  ],
                ),
                child: Icon(icon, color: color, size: 24),
              ),
              const SizedBox(height: 7),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GlassSearchField extends StatefulWidget {
  const _GlassSearchField({
    required this.controller,
    required this.focusNode,
    // ignore: unused_element_parameter
    this.onSubmitted,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final ValueChanged<String>? onSubmitted;

  @override
  State<_GlassSearchField> createState() => _GlassSearchFieldState();
}

class _GlassSearchFieldState extends State<_GlassSearchField> {
  bool _isFocused = false;

  @override
  void initState() {
    super.initState();
    widget.focusNode.addListener(_handleFocusChanged);
    _isFocused = widget.focusNode.hasFocus;
  }

  @override
  void dispose() {
    widget.focusNode.removeListener(_handleFocusChanged);
    super.dispose();
  }

  void _handleFocusChanged() {
    if (!mounted) return;
    setState(() => _isFocused = widget.focusNode.hasFocus);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: _isFocused
            ? Colors.white.withValues(alpha: 0.7)
            : Colors.white.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: _isFocused
              ? const Color(0xFF6D5EF9).withValues(alpha: 0.5)
              : Colors.white.withValues(alpha: 0.3),
          width: 1.5,
        ),
        boxShadow: _isFocused
            ? <BoxShadow>[
                BoxShadow(
                  color: const Color(0xFF6D5EF9).withValues(alpha: 0.1),
                  blurRadius: 10,
                  spreadRadius: 2,
                ),
              ]
            : const <BoxShadow>[],
      ),
      child: TextField(
        controller: widget.controller,
        focusNode: widget.focusNode,
        onSubmitted: widget.onSubmitted,
        textAlignVertical: TextAlignVertical.center,
        decoration: InputDecoration(
          hintText: '搜索感兴趣的活动...',
          hintStyle: TextStyle(color: Colors.grey[600], fontSize: 14),
          prefixIcon: Icon(
            Icons.search_rounded,
            color: _isFocused ? const Color(0xFF6D5EF9) : Colors.grey[600],
          ),
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(vertical: 12),
        ),
      ),
    );
  }
}

class _GradientIconButton extends StatelessWidget {
  const _GradientIconButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return _TapScaleTransition(
      onTap: onTap,
      borderRadius: BorderRadius.circular(27),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(27),
          gradient: LinearGradient(
            colors: <Color>[
              const Color(0xFF6A5AE0).withValues(alpha: 0.86),
              const Color(0xFFFF4FB8).withValues(alpha: 0.82),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: const Color(0xFF9D50BB).withValues(alpha: 0.22),
              blurRadius: 22,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Icon(icon, color: Colors.white),
      ),
    );
  }
}

class _TapScaleTransition extends StatefulWidget {
  const _TapScaleTransition({
    required this.child,
    required this.onTap,
    required this.borderRadius,
  });

  final Widget child;
  final VoidCallback onTap;
  final BorderRadius borderRadius;

  @override
  State<_TapScaleTransition> createState() => _TapScaleTransitionState();
}

class _TapScaleTransitionState extends State<_TapScaleTransition>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 120),
      reverseDuration: const Duration(milliseconds: 140),
      value: 1,
      lowerBound: 0.975,
      upperBound: 1,
    );
    _scale = CurvedAnimation(parent: _controller, curve: Curves.easeOut);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: widget.onTap,
      onTapDown: (_) => _controller.reverse(),
      onTapCancel: () => _controller.forward(),
      onTapUp: (_) => _controller.forward(),
      child: ScaleTransition(
        scale: _scale,
        child: Material(
          color: Colors.transparent,
          borderRadius: widget.borderRadius,
          child: widget.child,
        ),
      ),
    );
  }
}

class _PublishTile extends StatelessWidget {
  const _PublishTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(top: 8),
      child: ListTile(
        onTap: onTap,
        leading: Icon(icon, color: const Color(0xFF6D5EF9)),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(subtitle, style: const TextStyle(fontSize: 12)),
        trailing: const Icon(Icons.chevron_right),
      ),
    );
  }
}

class _HomeFilterSelection {
  const _HomeFilterSelection({
    required this.type,
    required this.price,
    required this.time,
    required this.distance,
  });

  final String type;
  final String price;
  final String time;
  final String distance;
}

class _HomeBannerCarousel extends StatefulWidget {
  const _HomeBannerCarousel({
    required this.activities,
    required this.onJoin,
    required this.onOpen,
  });

  final List<ActivityItem> activities;
  final Function(ActivityItem) onJoin;
  final Function(ActivityItem) onOpen;

  @override
  State<_HomeBannerCarousel> createState() => _HomeBannerCarouselState();
}

class _HomeBannerCarouselState extends State<_HomeBannerCarousel> {
  final PageController _controller = PageController();
  int _index = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();

    _timer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!mounted || widget.activities.isEmpty || !_controller.hasClients) {
        return;
      }
      _index = (_index + 1) % widget.activities.length;
      _controller.animateToPage(
        _index,
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  void didUpdateWidget(covariant _HomeBannerCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.activities.isEmpty) {
      _index = 0;
      return;
    }
    if (_index >= widget.activities.length) {
      _index = 0;
      if (_controller.hasClients) {
        _controller.jumpToPage(0);
      }
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.activities.isEmpty) return const SizedBox();

    final int count = widget.activities.length.clamp(0, 5);
    return Column(
      children: <Widget>[
        SizedBox(
          height: 186,
          child: PageView.builder(
            controller: _controller,
            itemCount: count,
            onPageChanged: (int i) => setState(() => _index = i),
            itemBuilder: (_, int i) {
              final ActivityItem item = widget.activities[i];
              return _GlassBannerCard(
                activity: item,
                onJoin: () => widget.onJoin(item),
                onOpen: () => widget.onOpen(item),
              );
            },
          ),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List<Widget>.generate(
            count,
            (int i) => AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              margin: const EdgeInsets.symmetric(horizontal: 3),
              width: _index == i ? 16 : 6,
              height: 6,
              decoration: BoxDecoration(
                color: _index == i
                    ? const Color(0xFF6A5AE0)
                    : Colors.grey.shade300,
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _GlassBannerCard extends StatelessWidget {
  const _GlassBannerCard({
    required this.activity,
    required this.onJoin,
    required this.onOpen,
  });

  final ActivityItem activity;
  final VoidCallback onJoin;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final int joined = activity.approvedCount;
    final int remain = (activity.maxParticipants - joined).clamp(
      0,
      activity.maxParticipants,
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 10, 8),
      child: _TapScaleTransition(
        onTap: onOpen,
        borderRadius: BorderRadius.circular(28),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(28),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: <Color>[
                    const Color(0xFF5B21B6).withValues(alpha: 0.72),
                    const Color(0xFFFF3CAD).withValues(alpha: 0.70),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(28),
                border: Border.all(
                  width: 1.5,
                  color: Colors.white.withValues(alpha: 0.30),
                ),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: const Color(0xFF6A5AE0).withValues(alpha: 0.18),
                    blurRadius: 30,
                    offset: const Offset(0, 18),
                  ),
                ],
              ),
              child: Stack(
                children: <Widget>[
                  Positioned(
                    right: -18,
                    bottom: -16,
                    child: Icon(
                      Icons.auto_awesome_rounded,
                      size: 112,
                      color: Colors.white.withValues(alpha: 0.16),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const Text(
                          '今日推荐',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            color: Colors.white70,
                            fontWeight: FontWeight.w600,
                            shadows: <Shadow>[
                              Shadow(
                                color: Color(0x66000000),
                                blurRadius: 12,
                                offset: Offset(0, 2),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          activity.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'Inter',
                            color: Colors.white,
                            fontSize: 24,
                            fontWeight: FontWeight.w700,
                            shadows: <Shadow>[
                              Shadow(
                                color: Color(0x73000000),
                                blurRadius: 16,
                                offset: Offset(0, 3),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '还差 $remain 人',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'Inter',
                            color: Colors.white70,
                          ),
                        ),
                        const Spacer(),
                        Row(
                          children: <Widget>[
                            _AvatarStack(activity: activity),
                            const Spacer(),
                            _SoftGradientButton(label: '立即抢位', onTap: onJoin),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SoftGradientButton extends StatelessWidget {
  const _SoftGradientButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return _TapScaleTransition(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        height: 38,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(999),
          gradient: const LinearGradient(
            colors: <Color>[Color(0xFFFFFFFF), Color(0xFFEDE9FE)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: Colors.white.withValues(alpha: 0.24),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Text(
          label,
          style: const TextStyle(
            fontFamily: 'Inter',
            color: Color(0xFF5B21B6),
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

// ignore: unused_element
class _BannerCard extends StatelessWidget {
  const _BannerCard({
    required this.activity,
    required this.onJoin,
    required this.onOpen,
  });

  final ActivityItem activity;
  final VoidCallback onJoin;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final int joined = activity.approvedCount;
    final int remain = (activity.maxParticipants - joined).clamp(
      0,
      activity.maxParticipants,
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 10, 8),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onOpen,
          borderRadius: BorderRadius.circular(24),
          child: Ink(
            decoration: BoxDecoration(
              color: const Color(0xFF8B5CF6),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(width: 3, color: Colors.black),
              boxShadow: const <BoxShadow>[
                BoxShadow(color: Colors.black, offset: Offset(6, 6)),
              ],
            ),
            child: Stack(
              children: <Widget>[
                Positioned(
                  right: -18,
                  bottom: -16,
                  child: Icon(
                    Icons.sports_esports_rounded,
                    size: 108,
                    color: Colors.white.withValues(alpha: 0.2),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      const Text(
                        '今日推荐',
                        style: TextStyle(
                          color: Colors.white70,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        activity.name,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 24,
                          fontWeight: FontWeight.w900,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '还差 $remain 人成行',
                        style: const TextStyle(color: Colors.white70),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const Spacer(),
                      Row(
                        children: <Widget>[
                          _AvatarStack(activity: activity),
                          const Spacer(),
                          ElevatedButton(
                            onPressed: onJoin,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: Colors.black,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                                side: const BorderSide(
                                  width: 2,
                                  color: Colors.black,
                                ),
                              ),
                            ),
                            child: const Text(
                              '立即抢位',
                              style: TextStyle(fontWeight: FontWeight.bold),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AvatarStack extends StatefulWidget {
  const _AvatarStack({required this.activity, this.onTap});

  final ActivityItem activity;
  final VoidCallback? onTap;

  @override
  State<_AvatarStack> createState() => _AvatarStackState();
}

class _AvatarStackState extends State<_AvatarStack> {
  final ScrollController _controller = ScrollController();
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (!_controller.hasClients) return;
      final double max = _controller.position.maxScrollExtent;
      if (max <= 0) return;
      final double next = _controller.offset >= max - 4
          ? 0
          : _controller.offset + 42;
      _controller.animateTo(
        next,
        duration: const Duration(milliseconds: 360),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final List<String> names = widget.activity.approvedParticipantNames;
    final List<String> avatars = widget.activity.approvedParticipantAvatars
        .map(_normalizeAvatarId)
        .whereType<String>()
        .toList();
    final String? creatorAvatar = _normalizeAvatarId(widget.activity.creatorAvatar);
    final List<String> resolvedAvatars = avatars.isEmpty && creatorAvatar != null
        ? <String>[creatorAvatar]
        : avatars;
    final int showCount = names.length.clamp(0, 12).toInt();
    if (showCount == 0) {
      return const SizedBox(
        width: 86,
        height: 32,
        child: Center(
          child: Text(
            '抢位',
            style: TextStyle(fontSize: 12, color: Color(0xFF6B7280)),
          ),
        ),
      );
    }

    final Widget avatarList = SizedBox(
      width: 116,
      height: 34,
      child: ListView.separated(
        controller: _controller,
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        itemCount: showCount,
        separatorBuilder: (_, _) => const SizedBox(width: 4),
        itemBuilder: (BuildContext context, int index) {
          final String name = index < names.length
              ? names[index]
              : '闂佺懓鐡ㄩ崝鏇㈠箟?{index + 1}';
          final String? avatar = index < resolvedAvatars.length
              ? resolvedAvatars[index]
              : null;
          return AvatarBadge(
            name: name,
            avatarId: avatar,
            radius: 15,
            showRing: true,
          );
        },
      ),
    );
    if (widget.onTap == null) return avatarList;
    return InkWell(
      onTap: widget.onTap,
      borderRadius: BorderRadius.circular(12),
      child: avatarList,
    );
  }
}

// ignore: unused_element
class _GlassActivityCard extends StatelessWidget {
  const _GlassActivityCard({
    required this.activity,
    required this.action,
    required this.onChat,
    required this.onOpen,
  });

  final ActivityItem activity;
  final Widget action;
  final VoidCallback onChat;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final int joined = activity.approvedCount;
    final int remain = (activity.maxParticipants - joined).clamp(
      0,
      activity.maxParticipants,
    );

    return _TapScaleTransition(
      onTap: onOpen,
      borderRadius: BorderRadius.circular(26),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(26),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.40),
              borderRadius: BorderRadius.circular(26),
              border: Border.all(
                width: 1.5,
                color: Colors.white.withValues(alpha: 0.30),
              ),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: const Color(0xFF0F172A).withValues(alpha: 0.05),
                  blurRadius: 25,
                  offset: const Offset(0, 14),
                ),
              ],
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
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
                            fontFamily: 'Inter',
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF273041),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.46),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.34),
                          ),
                        ),
                        child: Text(
                          '${activity.contractAmount}积分',
                          style: const TextStyle(
                            fontFamily: 'Inter',
                            color: Color(0xFF7C3AED),
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    activity.description ?? '这个局正在等你加入',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      color: Color(0xFF64748B),
                      fontSize: 14,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.34),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.28),
                      ),
                    ),
                    child: Row(
                      children: <Widget>[
                        _AvatarStack(activity: activity),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            '还差 $remain 人',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: 'Inter',
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF7C3AED),
                            ),
                          ),
                        ),
                        _PillGradientButton(label: '加入详情', onTap: onOpen),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PillGradientButton extends StatelessWidget {
  const _PillGradientButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return _TapScaleTransition(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        height: 34,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(999),
          gradient: const LinearGradient(
            colors: <Color>[Color(0xFF6A5AE0), Color(0xFFFF4FB8)],
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
          ),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: const Color(0xFF9D50BB).withValues(alpha: 0.18),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Text(
          label,
          style: const TextStyle(
            fontFamily: 'Inter',
            color: Colors.white,
            fontWeight: FontWeight.w700,
            fontSize: 12,
          ),
        ),
      ),
    );
  }
}

// ignore: unused_element
class _HomeActionButton extends StatelessWidget {
  const _HomeActionButton({
    required this.label,
    required this.onPressed,
    this.backgroundColor,
    this.gradient,
    this.outlined = false,
  });

  final String label;
  final VoidCallback onPressed;
  final Color? backgroundColor;
  final Gradient? gradient;
  final bool outlined;

  @override
  Widget build(BuildContext context) {
    final BorderRadius borderRadius = BorderRadius.circular(16);
    final TextStyle textStyle = const TextStyle(
      fontSize: 11.5,
      fontWeight: FontWeight.w800,
    );
    final Color resolvedForeground = outlined
        ? AppTheme.primary
        : (gradient != null ? Colors.white : const Color(0xFF5F5568));
    final Widget labelWidget = FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        label,
        maxLines: 1,
        style: textStyle.copyWith(color: resolvedForeground),
      ),
    );

    return SizedBox(
      width: 76,
      height: 30,
      child: outlined
          ? OutlinedButton(
              onPressed: onPressed,
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 7),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                visualDensity: VisualDensity.compact,
                side: const BorderSide(color: Color(0xFFE1D8FF)),
                foregroundColor: resolvedForeground,
                shape: RoundedRectangleBorder(borderRadius: borderRadius),
              ),
              child: labelWidget,
            )
          : DecoratedBox(
              decoration: BoxDecoration(
                color: gradient == null ? backgroundColor : null,
                gradient: gradient,
                borderRadius: borderRadius,
                boxShadow: const <BoxShadow>[
                  BoxShadow(
                    color: Color(0x226A5AE0),
                    blurRadius: 10,
                    offset: Offset(0, 4),
                  ),
                ],
              ),
              child: ElevatedButton(
                onPressed: onPressed,
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 7),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  visualDensity: VisualDensity.compact,
                  backgroundColor: Colors.transparent,
                  foregroundColor: resolvedForeground,
                  shadowColor: Colors.transparent,
                  shape: RoundedRectangleBorder(borderRadius: borderRadius),
                ),
                child: labelWidget,
              ),
            ),
    );
  }
}

// ignore: unused_element
class _HomeActivityCard extends StatelessWidget {
  const _HomeActivityCard({
    required this.activity,
    required this.action,
    required this.onChat,
    required this.onOpen,
  });

  final ActivityItem activity;
  final Widget action;
  final VoidCallback onChat;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final int joined = activity.approvedCount;
    final int remain = (activity.maxParticipants - joined).clamp(
      0,
      activity.maxParticipants,
    );

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onOpen,
        borderRadius: BorderRadius.circular(20),
        child: Ink(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(width: 2.5, color: Colors.black),
            boxShadow: const <BoxShadow>[
              BoxShadow(color: Colors.black, offset: Offset(4, 4)),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        activity.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0x1A8B5CF6),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '${activity.contractAmount}积分',
                        style: const TextStyle(
                          color: Color(0xFF8B5CF6),
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  activity.description ?? '这个局正在等你加入',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.grey, fontSize: 14),
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: const BoxDecoration(
                  color: Color(0xFFF9FAFB),
                  borderRadius: BorderRadius.only(
                    bottomLeft: Radius.circular(18),
                    bottomRight: Radius.circular(18),
                  ),
                  border: Border(
                    top: BorderSide(width: 2, color: Colors.black12),
                  ),
                ),
                child: Row(
                  children: <Widget>[
                    _AvatarStack(activity: activity),
                    const SizedBox(width: 8),
                    Text(
                      '还差 $remain 人',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Color(0xFFF97316),
                      ),
                    ),
                    const Spacer(),
                    TextButton(
                      onPressed: onOpen,
                      child: const Text(
                        '加入详情',
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          color: Colors.black,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HomeFilterBottomSheet extends StatefulWidget {
  const _HomeFilterBottomSheet({
    required this.typeOptions,
    required this.priceOptions,
    required this.timeOptions,
    required this.distanceOptions,
    required this.initialSelection,
  });
  final List<String> typeOptions;
  final List<String> priceOptions;
  final List<String> timeOptions;
  final List<String> distanceOptions;
  final _HomeFilterSelection initialSelection;
  @override
  State<_HomeFilterBottomSheet> createState() => _HomeFilterBottomSheetState();
}

class _HomeFilterBottomSheetState extends State<_HomeFilterBottomSheet> {
  late String _type;
  late String _price;
  late String _time;
  late String _distance;
  @override
  void initState() {
    super.initState();
    _type = widget.initialSelection.type;
    _price = widget.initialSelection.price;
    _time = widget.initialSelection.time;
    _distance = widget.initialSelection.distance;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.all(Radius.circular(24)),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Colors.black12,
            blurRadius: 20,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: SafeArea(
        top: true,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Center(
                child: Container(
                  width: 48,
                  height: 5,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE5E7EB),
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  const Text(
                    '\u7b5b\u9009\u6d3b\u52a8\u5c40',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF1F2937),
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      setState(() {
                        _type = widget.typeOptions.first;
                        _price = widget.priceOptions.first;
                        _time = widget.timeOptions.first;
                        _distance = widget.distanceOptions.first;
                      });
                    },
                    style: TextButton.styleFrom(
                      foregroundColor: const Color(0xFF6D5EF9),
                    ),
                    child: const Text(
                      '\u91cd\u7f6e',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              _FilterSection(
                title: '\u6d3b\u52a8\u7c7b\u578b',
                child: ViscousSegmentedControl(
                  options: widget.typeOptions,
                  value: _type,
                  onChanged: (String value) => setState(() => _type = value),
                ),
              ),
              _FilterSection(
                title: '\u4ef7\u683c\u533a\u95f4 (\u00a5)',
                child: ViscousSegmentedControl(
                  options: widget.priceOptions,
                  value: _price,
                  onChanged: (String value) => setState(() => _price = value),
                ),
              ),
              _FilterSection(
                title: '\u65f6\u95f4',
                child: ViscousSegmentedControl(
                  options: widget.timeOptions,
                  value: _time,
                  onChanged: (String value) => setState(() => _time = value),
                ),
              ),
              _FilterSection(
                title: '\u8ddd\u79bb',
                child: ViscousSegmentedControl(
                  options: widget.distanceOptions,
                  value: _distance,
                  onChanged: (String value) =>
                      setState(() => _distance = value),
                ),
              ),
              const SizedBox(height: 24),
              DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  gradient: const LinearGradient(
                    colors: <Color>[Color(0xFF6A5AE0), Color(0xFF9D50BB)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  boxShadow: const <BoxShadow>[
                    BoxShadow(
                      color: Color(0x4D6A5AE0),
                      blurRadius: 15,
                      offset: Offset(0, 6),
                    ),
                  ],
                ),
                child: _ScaleTap(
                  onTap: () {
                    Navigator.pop(
                      context,
                      _HomeFilterSelection(
                        type: _type,
                        price: _price,
                        time: _time,
                        distance: _distance,
                      ),
                    );
                  },
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    width: double.infinity,
                    height: 54,
                    alignment: Alignment.center,
                    child: const Text(
                      '\u786e \u8ba4',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 2,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FilterSection extends StatelessWidget {
  const _FilterSection({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            title,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: Color(0xFF374151),
            ),
          ),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }
}

class ViscousSegmentedControl extends StatefulWidget {
  const ViscousSegmentedControl({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
  });
  final List<String> options;
  final String value;
  final ValueChanged<String> onChanged;
  @override
  State<ViscousSegmentedControl> createState() =>
      _ViscousSegmentedControlState();
}

class _ViscousSegmentedControlState extends State<ViscousSegmentedControl>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late Tween<double> _positionTween;
  late Animation<double> _positionAnimation;
  @override
  void initState() {
    super.initState();
    final int initialIndex = widget.options.indexOf(widget.value);
    final double initialAlignmentX = _getAlignmentX(
      initialIndex < 0 ? 0 : initialIndex,
    );
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
    _positionTween = Tween<double>(
      begin: initialAlignmentX,
      end: initialAlignmentX,
    );
    _positionAnimation = _buildPositionAnimation();
  }

  @override
  void didUpdateWidget(covariant ViscousSegmentedControl oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value != oldWidget.value) {
      final int newIndex = widget.options.indexOf(widget.value);
      final double newAlignmentX = _getAlignmentX(newIndex < 0 ? 0 : newIndex);
      _positionTween = Tween<double>(
        begin: _positionAnimation.value,
        end: newAlignmentX,
      );
      _positionAnimation = _buildPositionAnimation();
      _controller
        ..reset()
        ..forward();
    }
  }

  Animation<double> _buildPositionAnimation() {
    return _positionTween.animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOutBack),
    )..addListener(() {
      setState(() {});
    });
  }

  double _getAlignmentX(int index) {
    if (widget.options.length <= 1) {
      return 0;
    }
    return -1 + (index * 2 / (widget.options.length - 1));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final double rawProgress = _controller.view.value;
    final double dragDistance = _positionTween.end! - _positionTween.begin!;
    double viscosity = math.sin(rawProgress * math.pi);
    if (_controller.isCompleted ||
        _controller.isDismissed ||
        dragDistance.abs() < 0.01) {
      viscosity = 0;
    }
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double totalWidth = constraints.maxWidth;
        const double height = 50;
        final double itemWidth = (totalWidth - 8) / widget.options.length;
        final double currentAlignX = _positionAnimation.value;
        void selectByDx(double dx) {
          final int index = ((dx - 4) / itemWidth).round().clamp(
            0,
            widget.options.length - 1,
          );
          widget.onChanged(widget.options[index]);
        }

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragUpdate: (DragUpdateDetails details) {
            selectByDx(details.localPosition.dx);
          },
          child: Container(
            height: height,
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: const Color(0xFFF3F4F6),
              borderRadius: BorderRadius.circular(height / 2),
            ),
            child: Stack(
              children: <Widget>[
                Align(
                  alignment: Alignment(currentAlignX, 0),
                  child: CustomPaint(
                    size: Size(itemWidth, height - 8),
                    painter: DropletPainter(
                      viscosity: viscosity,
                      direction: dragDistance.sign,
                    ),
                  ),
                ),
                Row(
                  children: widget.options.map((String option) {
                    final bool selected = option == widget.value;
                    return Expanded(
                      child: GestureDetector(
                        onTap: () => widget.onChanged(option),
                        behavior: HitTestBehavior.opaque,
                        child: Center(
                          child: AnimatedDefaultTextStyle(
                            duration: const Duration(milliseconds: 200),
                            curve: Curves.easeInOut,
                            style: TextStyle(
                              color: selected
                                  ? const Color(0xFF20163A)
                                  : const Color(0xFF6B7280),
                              fontWeight: selected
                                  ? FontWeight.w800
                                  : FontWeight.w600,
                              fontSize: 14,
                            ),
                            child: Text(option),
                          ),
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
}

class DropletPainter extends CustomPainter {
  DropletPainter({required this.viscosity, required this.direction});
  final double viscosity;
  final double direction;
  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..shader = const LinearGradient(
        colors: <Color>[Color(0xFFFFD976), Color(0xFFFFA86B)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ).createShader(Offset.zero & size)
      ..style = PaintingStyle.fill;
    final Path shadowPath = Path();
    final RRect shadowRect = RRect.fromRectAndRadius(
      Offset(0, 3) & Size(size.width, size.height),
      Radius.circular(size.height / 2),
    );
    shadowPath.addRRect(shadowRect);
    canvas.drawShadow(shadowPath, const Color(0x33FFB86B), 8, false);
    final Path path = Path();
    final double w = size.width;
    final double h = size.height;
    final double centerY = h / 2;
    final double radius = h / 2;
    if (viscosity.abs() < 0.001) {
      path.addRRect(
        RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)),
      );
    } else {
      const double maxStretch = 16;
      final double headOffset = 2 * viscosity * direction;
      final double trailOffset = -maxStretch * viscosity * direction;
      final Offset topLeft = Offset(radius + headOffset, 0);
      final Offset bottomLeft = Offset(radius + headOffset, h);
      final Offset topRight = Offset(w - radius + headOffset, 0);
      final Offset bottomRight = Offset(w - radius + headOffset, h);
      if (direction > 0) {
        final Offset trailTip = Offset(headOffset + trailOffset, centerY);
        path.moveTo(topRight.dx, topRight.dy);
        path.arcToPoint(bottomRight, radius: Radius.circular(radius));
        path.lineTo(bottomLeft.dx, bottomLeft.dy);
        path.cubicTo(
          bottomLeft.dx - radius * 0.5,
          bottomLeft.dy,
          trailTip.dx + radius * 0.2,
          centerY + radius * 0.5,
          trailTip.dx,
          trailTip.dy,
        );
        path.cubicTo(
          trailTip.dx + radius * 0.2,
          centerY - radius * 0.5,
          topLeft.dx - radius * 0.5,
          topLeft.dy,
          topLeft.dx,
          topLeft.dy,
        );
        path.close();
      } else {
        final Offset trailTip = Offset(w + headOffset + trailOffset, centerY);
        path.moveTo(topLeft.dx, topLeft.dy);
        path.arcToPoint(
          bottomLeft,
          radius: Radius.circular(radius),
          clockwise: false,
        );
        path.lineTo(bottomRight.dx, bottomRight.dy);
        path.cubicTo(
          bottomRight.dx + radius * 0.5,
          bottomRight.dy,
          trailTip.dx - radius * 0.2,
          centerY + radius * 0.5,
          trailTip.dx,
          trailTip.dy,
        );
        path.cubicTo(
          trailTip.dx - radius * 0.2,
          centerY - radius * 0.5,
          topRight.dx + radius * 0.5,
          topRight.dy,
          topRight.dx,
          topRight.dy,
        );
        path.close();
      }
    }
    canvas.drawPath(path, paint);
    final Paint lightPaint = Paint()
      ..color = const Color(0x33FFFFFF)
      ..style = PaintingStyle.fill;
    final RRect lightRect = RRect.fromRectAndRadius(
      Offset(size.width - 16, 8) & const Size(10, 10),
      const Radius.circular(5),
    );
    canvas.save();
    canvas.translate(2 * viscosity * direction, 0);
    canvas.drawRRect(lightRect, lightPaint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant DropletPainter oldDelegate) {
    return oldDelegate.viscosity != viscosity ||
        oldDelegate.direction != direction;
  }
}

class _ScaleTap extends StatefulWidget {
  const _ScaleTap({
    required this.child,
    required this.onTap,
    required this.borderRadius,
  });

  final Widget child;
  final VoidCallback? onTap;
  final BorderRadius borderRadius;

  @override
  State<_ScaleTap> createState() => _ScaleTapState();
}

class _ScaleTapState extends State<_ScaleTap> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapCancel: () => setState(() => _pressed = false),
      onTapUp: (_) => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed ? 0.96 : 1,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOut,
        child: Material(
          color: Colors.transparent,
          child: Ink(
            child: InkWell(
              onTap: widget.onTap,
              borderRadius: widget.borderRadius,
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}
