class AppNotification {
  const AppNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.type,
    required this.createdAt,
    this.isRead = false,
    this.relatedEntityType,
    this.relatedEntityId,
  });

  final String id;
  final String title;
  final String body;
  final String type;
  final String createdAt;
  final bool isRead;
  final String? relatedEntityType;
  final String? relatedEntityId;
}
