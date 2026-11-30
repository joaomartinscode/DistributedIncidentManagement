const List<String> incidentCategories = [
  'hardware',
  'software',
  'network',
  'accesses',
  'others',
];

const List<String> incidentPriorities = [
  'low',
  'medium',
  'high',
];

const List<String> incidentStatuses = [
  'open',
  'processing',
  'completed',
];

class Incident {
  final int id;
  final String title;
  final String description;
  final String category;
  final String priority;
  final String status;
  final String createdAt;
  final String? assignee;

  Incident(
    this.id,
    this.title,
    this.description,
    this.category,
    this.priority,
    this.status,
    this.createdAt,
    this.assignee,
  );

  factory Incident.fromJson(Map<String, dynamic> json) {
    return Incident(
      json['id'] as int,
      json['title'] as String,
      json['description'] as String,
      json['category'] as String,
      json['priority'] as String,
      json['status'] as String,
      json['created_at'] as String,
      json['assignee'] as String?,
    );
  }
}
