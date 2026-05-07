import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models.dart';
import '../services/api_service.dart';
import '../session_controller.dart';
import '../widgets/avatar_badge.dart';
import 'group_detail_screen.dart';

class ActivityChatScreen extends StatefulWidget {
  const ActivityChatScreen({
    super.key,
    required this.activity,
    required this.sessionController,
  });

  final ActivityItem activity;
  final SessionController sessionController;

  @override
  State<ActivityChatScreen> createState() => _ActivityChatScreenState();
}

class _ActivityChatScreenState extends State<ActivityChatScreen> {
  final TextEditingController _inputController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final MapController _mapController = MapController();
  List<ChatMessage> _messages = <ChatMessage>[];
  List<ParticipantLocation> _locations = <ParticipantLocation>[];
  Timer? _pollingTimer;
  bool _loading = true;
  bool _sending = false;
  bool _locating = false;
  bool _pollingInFlight = false;
  bool _locationPollingInFlight = false;
  bool _locationEnabled = false;
  bool _mapExpanded = false;
  int? _lastMessageId;

  static const LatLng _fallbackMapCenter = LatLng(34.3416, 108.9398);

  int? get _userId => widget.sessionController.session?.userId;

  LatLng? get _activityPoint {
    final double? latitude = widget.activity.latitude;
    final double? longitude = widget.activity.longitude;
    if (latitude == null || longitude == null) return null;
    return LatLng(latitude, longitude);
  }

  String get _activityPlaceLabel {
    final String? locationName = widget.activity.locationName?.trim();
    if (locationName != null && locationName.isNotEmpty) return locationName;
    final String? address = widget.activity.address?.trim();
    if (address != null && address.isNotEmpty) return address;
    return '集合点';
  }

  @override
  void initState() {
    super.initState();
    _loadInitial();
    _pollingTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      _pollNewMessages();
      if (_locationEnabled) {
        _loadLocations();
      }
    });
  }

  @override
  void dispose() {
    _markConversationRead();
    _pollingTimer?.cancel();
    _inputController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadInitial() async {
    final int? userId = _userId;
    if (userId == null) return;
    try {
      final List<ChatMessage> data = await ApiService.instance.getChatMessages(
        activityId: widget.activity.id,
        userId: userId,
      );
      if (!mounted) return;
      setState(() {
        _messages = data;
        _lastMessageId = data.isNotEmpty ? data.last.id : null;
        _loading = false;
      });
      await _markConversationRead();
      if (_locationEnabled) {
        await _loadLocations();
      }
      _scrollToBottom();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      _showMessage(e.message);
    }
  }

  Future<void> _pollNewMessages() async {
    if (_pollingInFlight) return;
    final int? userId = _userId;
    if (userId == null) return;
    _pollingInFlight = true;
    try {
      final List<ChatMessage> delta = await ApiService.instance.getChatMessages(
        activityId: widget.activity.id,
        userId: userId,
        afterId: _lastMessageId,
      );
      if (delta.isEmpty || !mounted) return;
      setState(() {
        _messages = <ChatMessage>[..._messages, ...delta];
        _lastMessageId = _messages.last.id;
      });
      await _markConversationRead();
      _scrollToBottom();
    } catch (_) {
      // Keep silent during polling.
    } finally {
      _pollingInFlight = false;
    }
  }

  Future<void> _send() async {
    final int? userId = _userId;
    if (userId == null) return;
    final String content = _inputController.text.trim();
    if (content.isEmpty) return;
    setState(() => _sending = true);
    try {
      final ChatMessage message = await ApiService.instance.sendChatMessage(
        activityId: widget.activity.id,
        userId: userId,
        content: content,
      );
      if (!mounted) return;
      setState(() {
        _inputController.clear();
        _messages = <ChatMessage>[..._messages, message];
        _lastMessageId = message.id;
      });
      await _markConversationRead();
      _scrollToBottom();
    } on ApiException catch (e) {
      _showMessage(e.message);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _shareLocationAndCheckin() async {
    final int? userId = _userId;
    if (userId == null) return;
    if (!_locationEnabled) {
      _showMessage('请先在右上角打开定位模式');
      return;
    }
    setState(() => _locating = true);
    try {
      final LocationPermission permission = await _ensureLocationPermission();
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        _showMessage('没有定位权限，暂时无法打卡');
        return;
      }

      final Position pos = await _resolveCurrentPosition();
      await ApiService.instance.shareLocation(
        activityId: widget.activity.id,
        userId: userId,
        latitude: pos.latitude,
        longitude: pos.longitude,
        accuracyMeters: pos.accuracy,
      );
      await _loadLocations(fitMap: true);
      await ApiService.instance.autoCheckin(
        activityId: widget.activity.id,
        userId: userId,
      );
      await _loadLocations();
      _showMessage('已共享当前位置并完成自动打卡');
    } on ApiException catch (e) {
      _showMessage(e.message);
    } catch (error) {
      _showMessage(_locationFailureMessage(error));
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Future<LocationPermission> _ensureLocationPermission() async {
    if (!kIsWeb) {
      final bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        throw Exception('location-service-disabled');
      }
    }
    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (!kIsWeb && permission == LocationPermission.deniedForever) {
      await Geolocator.openAppSettings();
    }
    return permission;
  }

  Future<Position> _resolveCurrentPosition() async {
    Position? fallback;
    try {
      fallback = await Geolocator.getLastKnownPosition();
    } catch (_) {
      fallback = null;
    }
    try {
      return await Geolocator.getCurrentPosition(
        desiredAccuracy: kIsWeb
            ? LocationAccuracy.high
            : LocationAccuracy.bestForNavigation,
        timeLimit: Duration(seconds: kIsWeb ? 30 : 15),
      );
    } catch (_) {
      if (fallback != null) return fallback;
      rethrow;
    }
  }

  String _locationFailureMessage(Object error) {
    final String text = error.toString().toLowerCase();
    if (error is TimeoutException || text.contains('timeout')) {
      return '定位超时，请确认浏览器允许定位后重试';
    }
    if (text.contains('denied') || text.contains('permission')) {
      return '没有定位权限，请在浏览器地址栏允许定位后重试';
    }
    if (text.contains('disabled') ||
        text.contains('service_status_disabled') ||
        text.contains('location-service-disabled')) {
      return kIsWeb ? '浏览器定位不可用，请确认系统定位服务和浏览器定位权限已开启' : '定位服务未开启，请先打开设备定位服务';
    }
    return kIsWeb ? '浏览器定位失败，请确认地址栏定位权限和系统定位服务已开启' : '定位失败，请检查设备定位服务';
  }

  Future<void> _toggleLocationMode() async {
    if (_locationEnabled) {
      setState(() {
        _locationEnabled = false;
        _mapExpanded = false;
      });
      return;
    }
    setState(() => _locationEnabled = true);
    await _loadLocations(fitMap: true);
  }

  Future<void> _loadLocations({bool fitMap = false}) async {
    final int? userId = _userId;
    if (userId == null || !_locationEnabled) return;
    if (_locationPollingInFlight) return;
    _locationPollingInFlight = true;
    try {
      final List<ParticipantLocation> data = await ApiService.instance
          .getParticipantLocations(
            activityId: widget.activity.id,
            userId: userId,
          );
      if (!mounted) return;
      setState(() => _locations = data);
      if (fitMap) {
        _fitMapToActivityAndLocations(data);
      }
    } catch (_) {
      // Location refresh is best-effort so chat polling stays quiet.
    } finally {
      _locationPollingInFlight = false;
    }
  }

  void _fitMapToActivityAndLocations(List<ParticipantLocation> locations) {
    final List<LatLng> points = <LatLng>[
      ?_activityPoint,
      ...locations.map(
        (ParticipantLocation p) => LatLng(p.latitude, p.longitude),
      ),
    ];
    if (points.isEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      try {
        if (points.length == 1) {
          _mapController.move(points.first, 16);
        } else {
          _mapController.fitCamera(
            CameraFit.bounds(
              bounds: LatLngBounds.fromPoints(points),
              padding: const EdgeInsets.fromLTRB(36, 72, 36, 42),
            ),
          );
        }
      } catch (_) {
        // The map controller is only attached after the map has rendered.
      }
    });
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOut,
      );
    });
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

  Future<void> _markConversationRead() async {
    final int? userId = _userId;
    final int? lastId = _lastMessageId;
    if (userId == null || lastId == null || lastId <= 0) return;
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setInt(
      'chat_last_read_${userId}_${widget.activity.id}',
      lastId,
    );
  }

  Future<void> _openGroupDetail() async {
    final int? userId = _userId;
    if (userId == null) return;
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) =>
            GroupDetailScreen(activity: widget.activity, currentUserId: userId),
      ),
    );
  }

  Widget _buildLocationMap(BuildContext context) {
    final double height = _mapExpanded
        ? (MediaQuery.of(context).size.height * 0.62).clamp(260.0, 560.0)
        : 188.0;
    final LatLng? activityPoint = _activityPoint;
    final bool hasLiveLocations = _locations.isNotEmpty;
    final bool hasActivityPoint = activityPoint != null;
    final int checkinRadiusMeters = widget.activity.checkinDistanceMeters > 0
        ? widget.activity.checkinDistanceMeters
        : 200;
    final LatLng initialCenter = hasLiveLocations
        ? LatLng(_locations.first.latitude, _locations.first.longitude)
        : (activityPoint ?? _fallbackMapCenter);
    final bool hasAnyLocationData = hasLiveLocations || hasActivityPoint;
    final String mapStatusText = hasActivityPoint
        ? '打卡范围 $checkinRadiusMeters 米 · ${_locations.length} 人共享位置'
        : (hasLiveLocations ? '${_locations.length} 人共享位置' : '暂无集合点或成员实时定位');
    final List<Marker> markers = <Marker>[
      if (activityPoint != null)
        Marker(
          point: activityPoint,
          width: 156,
          height: 76,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xF2FFFFFF),
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: const <BoxShadow>[
                    BoxShadow(
                      color: Color(0x1A000000),
                      blurRadius: 8,
                      offset: Offset(0, 3),
                    ),
                  ],
                ),
                child: Text(
                  _activityPlaceLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const Icon(
                Icons.flag_rounded,
                color: Color(0xFF6A5AE0),
                size: 32,
              ),
            ],
          ),
        ),
      ..._locations.map((ParticipantLocation p) {
        return Marker(
          point: LatLng(p.latitude, p.longitude),
          width: 120,
          height: 64,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: const <BoxShadow>[
                    BoxShadow(
                      color: Color(0x14000000),
                      blurRadius: 6,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
                child: Text(
                  p.userId == _userId ? '我' : p.username,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11),
                ),
              ),
              Icon(
                Icons.location_on_rounded,
                color: p.userId == _userId
                    ? const Color(0xFF2563EB)
                    : p.attended
                    ? const Color(0xFF16A34A)
                    : const Color(0xFFEF4444),
                size: 30,
              ),
            ],
          ),
        );
      }),
    ];
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      height: height,
      margin: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x12000000),
            blurRadius: 16,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Stack(
          children: <Widget>[
            Positioned.fill(
              child: FlutterMap(
                mapController: _mapController,
                options: MapOptions(
                  initialCenter: initialCenter,
                  initialZoom: hasLiveLocations
                      ? 13.8
                      : hasActivityPoint
                      ? 15
                      : 5,
                ),
                children: <Widget>[
                  TileLayer(
                    urlTemplate:
                        'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'com.followfun',
                  ),
                  if (activityPoint != null)
                    CircleLayer(
                      circles: <CircleMarker>[
                        CircleMarker(
                          point: activityPoint,
                          radius: checkinRadiusMeters.toDouble(),
                          useRadiusInMeter: true,
                          color: const Color(0x332EA7FF),
                          borderColor: const Color(0xCC38BDF8),
                          borderStrokeWidth: 2,
                        ),
                      ],
                    ),
                  MarkerLayer(markers: markers),
                ],
              ),
            ),
            Positioned(
              left: 14,
              right: 14,
              bottom: 12,
              child: Align(
                alignment: Alignment.bottomLeft,
                child: _MapInfoPill(
                  text: !hasLiveLocations && hasAnyLocationData
                      ? '$mapStatusText · 暂无成员实时定位'
                      : mapStatusText,
                ),
              ),
            ),
            Positioned(
              top: 10,
              right: 10,
              child: Row(
                children: <Widget>[
                  FilledButton.icon(
                    onPressed: _locating ? null : _shareLocationAndCheckin,
                    icon: const Icon(Icons.my_location_outlined, size: 18),
                    label: Text(_locating ? '定位中' : '打卡'),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: () =>
                        setState(() => _mapExpanded = !_mapExpanded),
                    icon: Icon(
                      _mapExpanded
                          ? Icons.fullscreen_exit_rounded
                          : Icons.fullscreen_rounded,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final int? userId = _userId;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.activity.name),
        actions: <Widget>[
          IconButton(
            tooltip: _locationEnabled ? '关闭定位视图' : '开启定位视图',
            onPressed: _toggleLocationMode,
            icon: Icon(
              _locationEnabled
                  ? Icons.location_on_rounded
                  : Icons.location_off_rounded,
            ),
          ),
          PopupMenuButton<String>(
            onSelected: (String value) {
              if (value == 'detail') {
                _openGroupDetail();
              }
            },
            itemBuilder: (BuildContext context) =>
                const <PopupMenuEntry<String>>[
                  PopupMenuItem<String>(value: 'detail', child: Text('群详情')),
                ],
          ),
        ],
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: <Color>[Color(0xFFF3F6FF), Color(0xFFF9FBFF)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: Column(
          children: <Widget>[
            if (_locationEnabled) _buildLocationMap(context),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : ListView.builder(
                      controller: _scrollController,
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                      itemCount: _messages.length,
                      itemBuilder: (BuildContext context, int index) {
                        final ChatMessage msg = _messages[index];
                        final bool mine = msg.senderId == userId;
                        return Align(
                          alignment: mine
                              ? Alignment.centerRight
                              : Alignment.centerLeft,
                          child: Container(
                            constraints: const BoxConstraints(maxWidth: 280),
                            margin: const EdgeInsets.symmetric(vertical: 5),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              gradient: mine
                                  ? const LinearGradient(
                                      colors: <Color>[
                                        Color(0xFF6A5AE0),
                                        Color(0xFF8C7BFF),
                                      ],
                                    )
                                  : null,
                              color: mine ? null : Colors.white,
                              borderRadius: BorderRadius.circular(20),
                              boxShadow: const <BoxShadow>[
                                BoxShadow(
                                  color: Color(0x0F000000),
                                  blurRadius: 10,
                                  offset: Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                if (!mine)
                                  Padding(
                                    padding: const EdgeInsets.only(right: 10),
                                    child: AvatarBadge(
                                      name: msg.senderName,
                                      radius: 16,
                                    ),
                                  ),
                                Flexible(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        msg.senderName,
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: mine
                                              ? const Color(0xFFE9E7FF)
                                              : const Color(0xFF6B7280),
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        msg.content,
                                        style: TextStyle(
                                          color: mine
                                              ? Colors.white
                                              : const Color(0xFF111827),
                                          height: 1.45,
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
                    ),
            ),
            SafeArea(
              top: false,
              child: Container(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  border: Border(top: BorderSide(color: Color(0xFFE6EAF5))),
                ),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: TextField(
                        controller: _inputController,
                        minLines: 1,
                        maxLines: 4,
                        decoration: InputDecoration(
                          hintText: '说点什么，组局气氛靠你了',
                          filled: true,
                          fillColor: const Color(0xFFF5F6FB),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(18),
                            borderSide: BorderSide.none,
                          ),
                        ),
                        onSubmitted: (_) => _send(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(18),
                        gradient: const LinearGradient(
                          colors: <Color>[Color(0xFF6A5AE0), Color(0xFF9D50BB)],
                        ),
                      ),
                      child: ElevatedButton(
                        onPressed: _sending ? null : _send,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.transparent,
                          foregroundColor: Colors.white,
                          shadowColor: Colors.transparent,
                          minimumSize: const Size(72, 48),
                        ),
                        child: Text(_sending ? '发送中' : '发送'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MapInfoPill extends StatelessWidget {
  const _MapInfoPill({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 280),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xEFFFFFFF),
        borderRadius: BorderRadius.circular(12),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x14000000),
            blurRadius: 8,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Text(
        text,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          color: Color(0xFF4B5563),
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
