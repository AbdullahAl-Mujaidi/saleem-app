import '../entities/app_notification.dart';

abstract class NotificationRepository {
  Future<List<AppNotification>> getMine();
  Future<void> markRead(String id);
  Future<int> unreadCount();
}
