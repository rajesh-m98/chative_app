class ClientEntry {
  final String id;
  final String name;
  final String shortname;
  final String url;
  final DateTime? createdAt;

  const ClientEntry({
    required this.id,
    required this.name,
    required this.shortname,
    required this.url,
    this.createdAt,
  });

  factory ClientEntry.fromJson(Map<String, dynamic> json) {
    return ClientEntry(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      shortname: json['shortname']?.toString() ?? '',
      url: json['url']?.toString() ?? '',
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())
          : null,
    );
  }
}

class ResolvedClient {
  final String name;
  final String shortname;
  final String url;

  const ResolvedClient({
    required this.name,
    required this.shortname,
    required this.url,
  });

  factory ResolvedClient.fromJson(Map<String, dynamic> json) {
    return ResolvedClient(
      name: json['name']?.toString() ?? '',
      shortname: json['shortname']?.toString() ?? '',
      url: json['url']?.toString().replaceAll(RegExp(r'/+$'), '') ?? '',
    );
  }
}

class UserSession {
  final int uId;
  final String username;
  final String clientName;
  final String shortname;
  final String clientUrl;

  const UserSession({
    required this.uId,
    required this.username,
    required this.clientName,
    required this.shortname,
    required this.clientUrl,
  });

  Map<String, dynamic> toJson() => {
        'uId': uId,
        'username': username,
        'clientName': clientName,
        'shortname': shortname,
        'clientUrl': clientUrl,
      };

  factory UserSession.fromJson(Map<String, dynamic> json) {
    return UserSession(
      uId: int.tryParse(json['uId']?.toString() ?? '') ?? 0,
      username: json['username']?.toString() ?? '',
      clientName: json['clientName']?.toString() ?? '',
      shortname: json['shortname']?.toString() ?? '',
      clientUrl: json['clientUrl']?.toString() ?? '',
    );
  }
}

class ChartPayload {
  final String defaultType;
  final String xKey;
  final List<String> yKeys;
  final String? colorKey;
  final String metricUnit;
  final List<Map<String, dynamic>> data;

  const ChartPayload({
    required this.defaultType,
    required this.xKey,
    required this.yKeys,
    required this.colorKey,
    required this.metricUnit,
    required this.data,
  });

  Map<String, dynamic> toJson() => {
        'default_type': defaultType,
        'x_key': xKey,
        'y_keys': yKeys,
        'color_key': colorKey,
        'metric_unit': metricUnit,
        'data': data,
      };

  factory ChartPayload.fromJson(Map<String, dynamic> json) {
    final rawRows = (json['data'] as List?) ?? const [];
    return ChartPayload(
      defaultType: json['default_type']?.toString() ?? 'bar',
      xKey: json['x_key']?.toString() ?? '',
      yKeys: ((json['y_keys'] as List?) ?? const []).map((e) => e.toString()).toList(),
      colorKey: json['color_key']?.toString(),
      metricUnit: json['metric_unit']?.toString() ?? '',
      data: rawRows
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList(),
    );
  }
}

class ChatMessage {
  final String role; // 'user' | 'assistant'
  final String content;
  final String? sql;
  final List<String> tables;
  final List<String> udfs;
  final List<ChartPayload> charts;
  final bool isClarification;
  final List<String> options;
  final List<String> followUps;
  final double? timeSeconds;
  final int? inputTokens;
  final int? outputTokens;
  final String? sourceQuestion;
  final bool allowExcelDownload;

  const ChatMessage({
    required this.role,
    required this.content,
    this.sql,
    this.tables = const [],
    this.udfs = const [],
    this.charts = const [],
    this.isClarification = false,
    this.options = const [],
    this.followUps = const [],
    this.timeSeconds,
    this.inputTokens,
    this.outputTokens,
    this.sourceQuestion,
    this.allowExcelDownload = false,
  });

  ChatMessage copyWith({
    String? content,
    String? sql,
    List<String>? tables,
    List<String>? udfs,
    List<ChartPayload>? charts,
    bool? isClarification,
    List<String>? options,
    List<String>? followUps,
    double? timeSeconds,
    int? inputTokens,
    int? outputTokens,
    String? sourceQuestion,
    bool? allowExcelDownload,
  }) {
    return ChatMessage(
      role: role,
      content: content ?? this.content,
      sql: sql ?? this.sql,
      tables: tables ?? this.tables,
      udfs: udfs ?? this.udfs,
      charts: charts ?? this.charts,
      isClarification: isClarification ?? this.isClarification,
      options: options ?? this.options,
      followUps: followUps ?? this.followUps,
      timeSeconds: timeSeconds ?? this.timeSeconds,
      inputTokens: inputTokens ?? this.inputTokens,
      outputTokens: outputTokens ?? this.outputTokens,
      sourceQuestion: sourceQuestion ?? this.sourceQuestion,
      allowExcelDownload: allowExcelDownload ?? this.allowExcelDownload,
    );
  }

  Map<String, dynamic> toJson() => {
        'role': role,
        'content': content,
        'sql': sql,
        'tables': tables,
        'udfs': udfs,
        'charts': charts.map((c) => c.toJson()).toList(),
        'isClarification': isClarification,
        'options': options,
        'followUps': followUps,
        'timeSeconds': timeSeconds,
        'inputTokens': inputTokens,
        'outputTokens': outputTokens,
        'sourceQuestion': sourceQuestion,
        'allowExcelDownload': allowExcelDownload,
      };

  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    return ChatMessage(
      role: json['role']?.toString() ?? 'assistant',
      content: json['content']?.toString() ?? '',
      sql: json['sql']?.toString(),
      tables: ((json['tables'] as List?) ?? const []).map((e) => e.toString()).toList(),
      udfs: ((json['udfs'] as List?) ?? const []).map((e) => e.toString()).toList(),
      charts: ((json['charts'] as List?) ?? const [])
          .whereType<Map>()
          .map((e) => ChartPayload.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      isClarification: json['isClarification'] == true,
      options: ((json['options'] as List?) ?? const []).map((e) => e.toString()).toList(),
      followUps: ((json['followUps'] as List?) ?? const []).map((e) => e.toString()).toList(),
      timeSeconds: (json['timeSeconds'] as num?)?.toDouble(),
      inputTokens: (json['inputTokens'] as num?)?.toInt(),
      outputTokens: (json['outputTokens'] as num?)?.toInt(),
      sourceQuestion: json['sourceQuestion']?.toString(),
      allowExcelDownload: json['allowExcelDownload'] == true,
    );
  }
}

class SavedChatSession {
  final int chatId;
  final String title;
  final int quesId;
  final DateTime updatedAt;
  final List<ChatMessage> messages;

  const SavedChatSession({
    required this.chatId,
    required this.title,
    required this.quesId,
    required this.updatedAt,
    required this.messages,
  });

  Map<String, dynamic> toJson() => {
        'chatId': chatId,
        'title': title,
        'quesId': quesId,
        'updatedAt': updatedAt.toIso8601String(),
        'messages': messages.map((m) => m.toJson()).toList(),
      };

  factory SavedChatSession.fromJson(Map<String, dynamic> json) {
    return SavedChatSession(
      chatId: (json['chatId'] as num?)?.toInt() ?? 1,
      title: json['title']?.toString() ?? 'New Conversation',
      quesId: (json['quesId'] as num?)?.toInt() ?? 1,
      updatedAt: DateTime.tryParse(json['updatedAt']?.toString() ?? '') ?? DateTime.now(),
      messages: ((json['messages'] as List?) ?? const [])
          .whereType<Map>()
          .map((e) => ChatMessage.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
    );
  }
}
