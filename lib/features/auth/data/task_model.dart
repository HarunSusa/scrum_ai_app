enum TaskStatus { todo, in_progress, in_review, done }

class TaskModel {
  final String id;
  final String title;
  final String? description;
  final TaskStatus status;
  final String? assignedTo;
  final int storyPoints;

  TaskModel({
    required this.id,
    required this.title,
    this.description,
    required this.status,
    this.assignedTo,
    this.storyPoints = 0,
  });

  
  factory TaskModel.fromJson(Map<String, dynamic> json) {
    return TaskModel(
      id: json['id'],
      title: json['title'],
      description: json['description'],
      status: _parseStatus(json['status']),
      assignedTo: json['assigned_to'],
      storyPoints: json['story_points'] ?? 0,
    );
  }

  static TaskStatus _parseStatus(String status) {
    switch (status) {
      case 'in_progress': return TaskStatus.in_progress;
      case 'in_review': return TaskStatus.in_review;
      case 'done': return TaskStatus.done;
      default: return TaskStatus.todo;
    }
  }
}