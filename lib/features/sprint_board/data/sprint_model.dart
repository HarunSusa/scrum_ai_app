class SprintModel {
  final String id;
  final String projectId;
  final String name;
  final String status; // 'planned', 'active', 'completed'
  final DateTime? startDate;
  final DateTime? endDate;
  final DateTime createdAt;

  SprintModel({
    required this.id,
    required this.projectId,
    required this.name,
    required this.status,
    this.startDate,
    this.endDate,
    required this.createdAt,
  });

  // Mapiranje iz Supabase (PostgreSQL) u Dart objekat
  factory SprintModel.fromMap(Map<String, dynamic> map) {
    return SprintModel(
      id: map['id']?.toString() ?? '',
      projectId: map['project_id']?.toString() ?? '',
      name: map['name'] ?? 'Bez naziva',
      status: map['status'] ?? 'planned',
      startDate: map['start_date'] != null ? DateTime.parse(map['start_date']) : null,
      endDate: map['end_date'] != null ? DateTime.parse(map['end_date']) : null,
      createdAt: DateTime.parse(map['created_at'] ?? DateTime.now().toString()),
    );
  }

  // Pretvaranje u Map za slanje nazad u Supabase (ako zatreba)
  Map<String, dynamic> toMap() {
    return {
      'project_id': projectId,
      'name': name,
      'status': status,
      'start_date': startDate?.toIso8601String(),
      'end_date': endDate?.toIso8601String(),
    };
  }
}