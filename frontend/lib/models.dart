int _asInt(dynamic value, [int fallback = 0]) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value) ?? fallback;
  return fallback;
}

num _asNum(dynamic value, [num fallback = 0]) {
  if (value is num) return value;
  if (value is String) return num.tryParse(value) ?? fallback;
  return fallback;
}

List<String> _asStringList(dynamic value) {
  if (value is List) {
    return value.map((dynamic item) => item?.toString()).whereType<String>().where((String item) => item.isNotEmpty).toList();
  }
  if (value is String && value.isNotEmpty) return <String>[value];
  return <String>[];
}

class UserSession {
  UserSession({
    required this.userId,
    required this.username,
    required this.email,
    required this.phone,
    required this.token,
  });

  final int userId;
  final String username;
  final String? email;
  final String? phone;
  final String token;

  factory UserSession.fromLoginPayload(Map<String, dynamic> payload) {
    return UserSession(
      userId: _asInt(payload['userId']),
      username: (payload['username'] ?? '') as String,
      email: payload['email'] as String?,
      phone: payload['phone'] as String?,
      token: (payload['token'] ?? '') as String,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'userId': userId,
      'username': username,
      'email': email,
      'phone': phone,
      'token': token,
    };
  }

  factory UserSession.fromJson(Map<String, dynamic> json) {
    return UserSession(
      userId: _asInt(json['userId']),
      username: (json['username'] ?? '') as String,
      email: json['email'] as String?,
      phone: json['phone'] as String?,
      token: (json['token'] ?? '') as String,
    );
  }
}

class UserProfile {
  UserProfile({
    required this.userId,
    required this.username,
    this.displayName,
    this.gender,
    this.realNameVerified = false,
    this.bio,
    this.city,
    this.address,
    this.avatar,
    this.email,
    this.phone,
  });

  final int userId;
  final String username;
  final String? displayName;
  final String? gender;
  final bool realNameVerified;
  final String? bio;
  final String? city;
  final String? address;
  final String? avatar;
  final String? email;
  final String? phone;

  String? get avatarUrl => avatar;

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      userId: _asInt(json['userId']),
      username: (json['username'] ?? '') as String,
      displayName: json['displayName'] as String?,
      gender: json['gender'] as String?,
      realNameVerified: (json['realNameVerified'] ?? false) as bool,
      bio: json['bio'] as String?,
      city: json['city'] as String?,
      address: json['address'] as String?,
      avatar: (json['avatarUrl'] ?? json['avatar']) as String?,
      email: json['email'] as String?,
      phone: json['phone'] as String?,
    );
  }
}

class ActivityItem {
  ActivityItem({
    required this.id,
    required this.name,
    required this.description,
    required this.activityDate,
    required this.contractAmount,
    this.creatorId,
    required this.creatorName,
    this.imageBase64,
    this.locationName,
    this.address,
    this.latitude,
    this.longitude,
    this.joinStatus,
    this.pendingCount = 0,
    this.quitRequestedCount = 0,
    this.approvedCount = 0,
    this.refundBeforeMinutes = 10,
    this.refundBeforeMinutesRate = 0.5,
    this.refundBeforeHours = 3,
    this.refundBeforeHoursRate = 0.8,
    this.refundBeforeEarlyRate = 1.0,
    this.lateArrivalWindowHours = 2,
    this.lateArrivalPenaltyRate = 0.2,
    this.checkinDistanceMeters = 200,
    this.allowMemberDirectMessage = true,
    this.approvedParticipantAvatars = const <String>[],
    this.approvedParticipantNames = const <String>[],
    this.maxParticipants = 20,
    this.distanceMeters,
    this.distanceText,
    this.commentCount = 0,
    this.favoriteCount = 0,
    this.subtitle,
    this.district,
    this.city,
    this.tags = const <String>[],
    this.activityType,
    this.coverUrl,
    this.creatorAvatar,
    this.recommend = false,
    this.hot = false,
  });

  final int id;
  final String name;
  final String? description;
  final String activityDate;
  final num contractAmount;
  final int? creatorId;
  final String creatorName;
  final String? imageBase64;
  final String? locationName;
  final String? address;
  final double? latitude;
  final double? longitude;
  final String? joinStatus;
  final int pendingCount;
  final int quitRequestedCount;
  final int approvedCount;
  final int refundBeforeMinutes;
  final num refundBeforeMinutesRate;
  final int refundBeforeHours;
  final num refundBeforeHoursRate;
  final num refundBeforeEarlyRate;
  final int lateArrivalWindowHours;
  final num lateArrivalPenaltyRate;
  final int checkinDistanceMeters;
  final bool allowMemberDirectMessage;
  final List<String> approvedParticipantAvatars;
  final List<String> approvedParticipantNames;
  final int maxParticipants;
  final double? distanceMeters;
  final String? distanceText;
  final int commentCount;
  final int favoriteCount;
  final String? subtitle;
  final String? district;
  final String? city;
  final List<String> tags;
  final String? activityType;
  final String? coverUrl;
  final String? creatorAvatar;
  final bool recommend;
  final bool hot;

  String? get title => name;
  String? get imageUrl => imageBase64;
  String? get location => locationName ?? address;
  int? get remainCount => (maxParticipants - approvedCount).clamp(0, maxParticipants).toInt();
  List<String> get imageUrls => <String>[?coverUrl, ?imageUrl].where((String item) => item.trim().isNotEmpty).toList();
  List<String> get participantAvatars => approvedParticipantAvatars;

  factory ActivityItem.fromJson(Map<String, dynamic> json) {
    return ActivityItem(
      id: _asInt(json['id']),
      name: (json['name'] ?? json['title'] ?? '') as String,
      description: json['description'] as String?,
      activityDate: (json['activityDate'] ?? '') as String,
      contractAmount: _asNum(json['contractAmount'] ?? json['contractPoints']),
      creatorId: json['creatorId'] == null ? null : _asInt(json['creatorId']),
      creatorName: (json['creatorName'] ?? 'Unknown') as String,
      imageBase64: (json['imageBase64'] ?? json['imageUrl']) as String?,
      locationName: json['locationName'] as String?,
      address: json['address'] as String?,
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      joinStatus: json['joinStatus'] as String?,
      pendingCount: _asInt(json['pendingCount']),
      quitRequestedCount: _asInt(json['quitRequestedCount']),
      approvedCount: _asInt(json['approvedCount']),
      refundBeforeMinutes: _asInt(json['refundBeforeMinutes'], 10),
      refundBeforeMinutesRate: _asNum(json['refundBeforeMinutesRate'], 0.5),
      refundBeforeHours: _asInt(json['refundBeforeHours'], 3),
      refundBeforeHoursRate: _asNum(json['refundBeforeHoursRate'], 0.8),
      refundBeforeEarlyRate: _asNum(json['refundBeforeEarlyRate'], 1.0),
      lateArrivalWindowHours: _asInt(json['lateArrivalWindowHours'], 2),
      lateArrivalPenaltyRate: _asNum(json['lateArrivalPenaltyRate'], 0.2),
      checkinDistanceMeters: _asInt(json['checkinDistanceMeters'], 200),
      allowMemberDirectMessage: (json['allowMemberDirectMessage'] ?? true) as bool,
      approvedParticipantAvatars: _asStringList(json['approvedParticipantAvatars'] ?? json['participantAvatars']),
      approvedParticipantNames: _asStringList(json['approvedParticipantNames']),
      maxParticipants: _asInt(json['maxParticipants'], 20),
      distanceMeters: (json['distanceMeters'] as num?)?.toDouble(),
      distanceText: json['distanceText'] as String?,
      commentCount: _asInt(json['commentCount']),
      favoriteCount: _asInt(json['favoriteCount']),
      subtitle: json['subtitle'] as String?,
      district: json['district'] as String?,
      city: json['city'] as String?,
      tags: _asStringList(json['tags']),
      activityType: json['activityType'] as String?,
      coverUrl: json['coverUrl'] as String?,
      creatorAvatar: (json['creatorAvatar'] ?? json['creatorAvatarUrl']) as String?,
      recommend: (json['recommend'] ?? json['recommendFlag'] ?? false) as bool,
      hot: (json['hot'] ?? false) as bool,
    );
  }
}

class ParticipantItem {
  ParticipantItem({
    required this.id,
    required this.userId,
    required this.username,
    this.avatar,
    required this.email,
    required this.phone,
    required this.status,
    required this.quitRequested,
    this.gender,
    this.realNameVerified = false,
  });

  final int id;
  final int userId;
  final String username;
  final String? avatar;
  final String? email;
  final String? phone;
  final String status;
  final bool quitRequested;
  final String? gender;
  final bool realNameVerified;

  String? get avatarUrl => avatar;

  factory ParticipantItem.fromJson(Map<String, dynamic> json) {
    return ParticipantItem(
      id: _asInt(json['id']),
      userId: _asInt(json['userId']),
      username: (json['username'] ?? '') as String,
      avatar: (json['avatarUrl'] ?? json['avatar']) as String?,
      email: json['email'] as String?,
      phone: json['phone'] as String?,
      status: (json['status'] ?? '') as String,
      quitRequested: (json['quitRequested'] ?? false) as bool,
      gender: json['gender'] as String?,
      realNameVerified: (json['realNameVerified'] ?? false) as bool,
    );
  }
}

class QuitPolicyPreview {
  QuitPolicyPreview({required this.ruleMatched, required this.refundRate, required this.refundAmount, required this.penaltyAmount, required this.message});
  final String ruleMatched;
  final num refundRate;
  final num refundAmount;
  final num penaltyAmount;
  final String message;
  factory QuitPolicyPreview.fromJson(Map<String, dynamic> json) => QuitPolicyPreview(
        ruleMatched: (json['ruleMatched'] ?? '') as String,
        refundRate: _asNum(json['refundRate']),
        refundAmount: _asNum(json['refundAmount']),
        penaltyAmount: _asNum(json['penaltyAmount']),
        message: (json['message'] ?? '') as String,
      );
}

class ChatMessage {
  ChatMessage({required this.id, required this.activityId, required this.senderId, required this.senderName, required this.content, required this.messageType, required this.createdAt});
  final int id;
  final int activityId;
  final int senderId;
  final String senderName;
  final String content;
  final String messageType;
  final String createdAt;
  factory ChatMessage.fromJson(Map<String, dynamic> json) => ChatMessage(
        id: _asInt(json['id']),
        activityId: _asInt(json['activityId']),
        senderId: _asInt(json['senderId']),
        senderName: (json['senderName'] ?? '') as String,
        content: (json['content'] ?? '') as String,
        messageType: (json['messageType'] ?? 'text') as String,
        createdAt: (json['createdAt'] ?? '') as String,
      );
}

class ParticipantLocation {
  ParticipantLocation({required this.userId, required this.username, required this.latitude, required this.longitude, this.address, this.updatedAt, required this.attended});
  final int userId;
  final String username;
  final double latitude;
  final double longitude;
  final String? address;
  final String? updatedAt;
  final bool attended;
  factory ParticipantLocation.fromJson(Map<String, dynamic> json) => ParticipantLocation(
        userId: _asInt(json['userId']),
        username: (json['username'] ?? '') as String,
        latitude: (json['latitude'] as num).toDouble(),
        longitude: (json['longitude'] as num).toDouble(),
        address: json['address'] as String?,
        updatedAt: json['updatedAt'] as String?,
        attended: (json['attended'] ?? false) as bool,
      );
}

class ChatConversationSummary {
  ChatConversationSummary({required this.activityId, required this.activityName, this.lastMessageId, this.lastMessageContent, this.lastMessageTime, this.lastSenderId, this.lastSenderName});
  final int activityId;
  final String activityName;
  final int? lastMessageId;
  final String? lastMessageContent;
  final String? lastMessageTime;
  final int? lastSenderId;
  final String? lastSenderName;
  factory ChatConversationSummary.fromJson(Map<String, dynamic> json) => ChatConversationSummary(
        activityId: _asInt(json['activityId']),
        activityName: (json['activityName'] ?? '') as String,
        lastMessageId: json['lastMessageId'] == null ? null : _asInt(json['lastMessageId']),
        lastMessageContent: json['lastMessageContent'] as String?,
        lastMessageTime: json['lastMessageTime'] as String?,
        lastSenderId: json['lastSenderId'] == null ? null : _asInt(json['lastSenderId']),
        lastSenderName: json['lastSenderName'] as String?,
      );
}

class PaymentOrder {
  PaymentOrder({required this.orderNo, required this.amount, required this.subject, required this.paymentMethod, required this.status, required this.qrCode, String? createdAt}) : createdAt = createdAt ?? DateTime.now().toIso8601String();
  final String orderNo;
  final num amount;
  final String subject;
  final String paymentMethod;
  final String status;
  final String qrCode;
  final String createdAt;

  PaymentOrder copyWith({String? status}) => PaymentOrder(orderNo: orderNo, amount: amount, subject: subject, paymentMethod: paymentMethod, status: status ?? this.status, qrCode: qrCode, createdAt: createdAt);

  factory PaymentOrder.fromJson(Map<String, dynamic> json) => PaymentOrder(
        orderNo: (json['orderNo'] ?? '') as String,
        amount: _asNum(json['amount'] ?? json['totalAmount']),
        subject: (json['subject'] ?? '') as String,
        paymentMethod: (json['paymentMethod'] ?? 'alipay') as String,
        status: (json['status'] ?? 'pending') as String,
        qrCode: (json['qrCode'] ?? 'MOCK_QR') as String,
        createdAt: json['createdAt'] as String?,
      );
}

class FeedItem {
  FeedItem({required this.id, this.activity, this.authorName = '', this.authorAvatar, this.content, this.createdAt});
  final int id;
  final ActivityItem? activity;
  final String authorName;
  final String? authorAvatar;
  final String? content;
  final String? createdAt;
  factory FeedItem.fromJson(Map<String, dynamic> json) => FeedItem(
        id: _asInt(json['id']),
        activity: json['activity'] is Map<String, dynamic> ? ActivityItem.fromJson(json['activity'] as Map<String, dynamic>) : null,
        authorName: (json['authorName'] ?? '') as String,
        authorAvatar: json['authorAvatar'] as String?,
        content: json['content'] as String?,
        createdAt: json['createdAt'] as String?,
      );
}

class UserPublicProfile {
  UserPublicProfile({required this.userId, required this.username, this.displayName, this.avatar, this.avatarUrl, this.bio, this.city, this.gender, this.createdActivityCount = 0, this.joinedActivityCount = 0, this.followerCount = 0, this.followingCount = 0, this.followed = false});
  final int userId;
  final String username;
  final String? displayName;
  final String? avatar;
  final String? avatarUrl;
  final String? bio;
  final String? city;
  final String? gender;
  final int createdActivityCount;
  final int joinedActivityCount;
  final int followerCount;
  final int followingCount;
  final bool followed;

  factory UserPublicProfile.fromProfile(UserProfile profile, {int createdActivityCount = 0, int joinedActivityCount = 0, bool followed = false}) => UserPublicProfile(
        userId: profile.userId,
        username: profile.username,
        displayName: profile.displayName,
        avatar: profile.avatar,
        avatarUrl: profile.avatarUrl,
        bio: profile.bio,
        city: profile.city,
        gender: profile.gender,
        createdActivityCount: createdActivityCount,
        joinedActivityCount: joinedActivityCount,
        followed: followed,
      );
}

class ActivityFeed {
  ActivityFeed({this.activity, this.feeds = const <FeedItem>[]});
  final ActivityItem? activity;
  final List<FeedItem> feeds;
}

class RelationInfo {
  RelationInfo({this.sameActivityCount = 0, this.mutualActivities = const <RelationActivity>[]});
  final int sameActivityCount;
  final List<RelationActivity> mutualActivities;

  int get commonActivityCount => sameActivityCount;
  List<RelationActivity> get commonActivities => mutualActivities;
}

class RelationActivity {
  RelationActivity({required this.activityId, required this.activityName, this.coverUrl});
  final int activityId;
  final String activityName;
  final String? coverUrl;
}

class FollowResult {
  FollowResult({required this.followed, this.followerCount = 0});
  final bool followed;
  final int followerCount;
}

