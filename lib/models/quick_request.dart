class QuickRequestInterest {
  final Map<String, dynamic> teacher;
  final String message;
  final DateTime? respondedAt;

  const QuickRequestInterest({
    required this.teacher,
    this.message = '',
    this.respondedAt,
  });

  factory QuickRequestInterest.fromJson(Map<String, dynamic> json) {
    final teacherJson = json['teacherId'];
    return QuickRequestInterest(
      teacher: teacherJson is Map
          ? Map<String, dynamic>.from(teacherJson)
          : <String, dynamic>{},
      message: json['message']?.toString() ?? '',
      respondedAt: DateTime.tryParse(json['respondedAt']?.toString() ?? ''),
    );
  }
}

class QuickRequest {
  final String id;
  final List<String> subjects;
  final String classGrade;
  final num? minBudget;
  final num? maxBudget;
  final bool budgetFlexible;
  final String genderPreference;
  final List<String> timings;
  final String locationLabel;
  final num radiusKm;
  final String status;
  final DateTime? expiresAt;
  final DateTime? createdAt;
  final String? matchedTeacherId;
  final List<QuickRequestInterest> interestedTeachers;

  const QuickRequest({
    required this.id,
    required this.subjects,
    required this.classGrade,
    required this.minBudget,
    required this.maxBudget,
    required this.budgetFlexible,
    required this.genderPreference,
    required this.timings,
    required this.locationLabel,
    required this.radiusKm,
    required this.status,
    required this.expiresAt,
    required this.createdAt,
    required this.matchedTeacherId,
    required this.interestedTeachers,
  });

  factory QuickRequest.fromJson(Map<String, dynamic> json) {
    final rawInterests = json['interestedTeachers'];
    return QuickRequest(
      id: json['_id']?.toString() ?? json['id']?.toString() ?? '',
      subjects: (json['subjects'] as List? ?? const [])
          .map((value) => value.toString())
          .toList(),
      classGrade: json['classGrade']?.toString() ?? '',
      minBudget: json['minBudget'] as num?,
      maxBudget: json['maxBudget'] as num?,
      budgetFlexible: json['budgetFlexible'] == true,
      genderPreference: json['genderPreference']?.toString() ?? 'any',
      timings: (json['timings'] as List? ?? const [])
          .map((value) => value.toString())
          .toList(),
      locationLabel: json['locationLabel']?.toString() ?? '',
      radiusKm: json['radiusKm'] as num? ?? 10,
      status: json['status']?.toString() ?? 'open',
      expiresAt: DateTime.tryParse(json['expiresAt']?.toString() ?? ''),
      createdAt: DateTime.tryParse(json['createdAt']?.toString() ?? ''),
      matchedTeacherId: json['matchedTeacherId'] is Map
          ? (json['matchedTeacherId'] as Map)['_id']?.toString()
          : json['matchedTeacherId']?.toString(),
      interestedTeachers: rawInterests is List
          ? rawInterests
              .whereType<Map>()
              .map((entry) => QuickRequestInterest.fromJson(
                    Map<String, dynamic>.from(entry),
                  ))
              .toList()
          : const [],
    );
  }

  String get budgetLabel {
    if (minBudget == null && maxBudget == null) return 'Budget flexible';
    if (minBudget == null) return 'Up to ₹${maxBudget!.toStringAsFixed(0)}';
    if (maxBudget == null) return 'From ₹${minBudget!.toStringAsFixed(0)}';
    return '₹${minBudget!.toStringAsFixed(0)}–₹${maxBudget!.toStringAsFixed(0)}';
  }
}

class QuickRequestLead {
  final String alertId;
  final QuickRequest request;
  final num? distanceKm;
  final DateTime? readAt;
  final String responseStatus;

  const QuickRequestLead({
    required this.alertId,
    required this.request,
    required this.distanceKm,
    required this.readAt,
    required this.responseStatus,
  });

  factory QuickRequestLead.fromJson(Map<String, dynamic> json) {
    final requestJson = json['request'] is Map
        ? Map<String, dynamic>.from(json['request'] as Map)
        : <String, dynamic>{};
    return QuickRequestLead(
      alertId: json['alertId']?.toString() ?? '',
      request: QuickRequest.fromJson(requestJson),
      distanceKm: json['distanceKm'] as num?,
      readAt: DateTime.tryParse(json['readAt']?.toString() ?? ''),
      responseStatus: json['responseStatus']?.toString() ?? 'none',
    );
  }
}

class QuickRequestAlert {
  final String id;
  final String type;
  final String? requestId;
  final String actorName;
  final String? classGrade;
  final String? subject;
  final DateTime? createdAt;
  final DateTime? readAt;

  const QuickRequestAlert({
    required this.id,
    required this.type,
    required this.requestId,
    required this.actorName,
    required this.classGrade,
    required this.subject,
    required this.createdAt,
    required this.readAt,
  });

  factory QuickRequestAlert.fromJson(Map<String, dynamic> json) {
    final request = json['requestId'] is Map
        ? Map<String, dynamic>.from(json['requestId'] as Map)
        : const <String, dynamic>{};
    final actor = json['actorId'] is Map
        ? Map<String, dynamic>.from(json['actorId'] as Map)
        : const <String, dynamic>{};
    final subjects = request['subjects'] as List? ?? const [];
    return QuickRequestAlert(
      id: json['_id']?.toString() ?? '',
      type: json['type']?.toString() ?? '',
      requestId: request['_id']?.toString(),
      actorName: actor['name']?.toString() ?? 'A tutor',
      classGrade: request['classGrade']?.toString(),
      subject: subjects.isEmpty ? null : subjects.first.toString(),
      createdAt: DateTime.tryParse(json['createdAt']?.toString() ?? ''),
      readAt: DateTime.tryParse(json['readAt']?.toString() ?? ''),
    );
  }
}
