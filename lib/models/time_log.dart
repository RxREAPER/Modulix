class TimeLog {
  final String id;
  final String subjectId;
  final String? topicId;
  final String? taskId;
  final String? goalId;
  final String? projectId;
  final String topicType; // 'video' | 'qbank' | 'notes' | 'standalone'
  final String topicTitle;
  final String chapterName;
  final int durationSecs;
  final DateTime timestamp;

  const TimeLog({
    required this.id,
    required this.subjectId,
    this.topicId,
    this.taskId,
    this.goalId,
    this.projectId,
    required this.topicType,
    required this.topicTitle,
    this.chapterName = '',
    required this.durationSecs,
    required this.timestamp,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'subjectId': subjectId,
        'topicId': topicId,
        if (taskId != null && taskId!.isNotEmpty) 'taskId': taskId,
        if (goalId != null && goalId!.isNotEmpty) 'goalId': goalId,
        'projectId': projectId,
        'topicType': topicType,
        'topicTitle': topicTitle,
        'chapterName': chapterName,
        'durationSecs': durationSecs,
        'timestamp': timestamp.toIso8601String(),
      };

  factory TimeLog.fromJson(Map<String, dynamic> json) => TimeLog(
        id: json['id']?.toString() ?? '',
        subjectId: json['subjectId']?.toString() ?? '',
        topicId: json['topicId']?.toString(),
        taskId: _nonEmptyString(json['taskId']),
        goalId: _nonEmptyString(json['goalId']),
        projectId: json['projectId']?.toString(),
        topicType: json['topicType']?.toString() ?? 'standalone',
        topicTitle: json['topicTitle']?.toString() ?? '',
        chapterName: json['chapterName']?.toString() ?? '',
        durationSecs: _parseInt(json['durationSecs'], 0),
        timestamp: DateTime.tryParse(json['timestamp']?.toString() ?? '') ??
            DateTime.now(),
      );
}

String? _nonEmptyString(dynamic val) {
  final str = val?.toString().trim();
  return (str == null || str.isEmpty) ? null : str;
}

int _parseInt(dynamic val, [int fallback = 0]) {
  if (val == null) return fallback;
  if (val is num) return val.toInt();
  if (val is String) {
    return int.tryParse(val) ?? double.tryParse(val)?.toInt() ?? fallback;
  }
  return fallback;
}
