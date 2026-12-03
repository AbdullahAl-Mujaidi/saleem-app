import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/firebase/firestore_backend.dart';
import '../../../../core/firebase/firestore_paths.dart';
import '../../domain/entities/app_notification.dart';
import '../../domain/repositories/notification_repository.dart';

class NotificationRepositoryImpl implements NotificationRepository {
  NotificationRepositoryImpl(this._ref);

  final Ref _ref;

  FirebaseFirestore? get _db => _ref.read(firestoreProvider);
  String? get _uid => _ref.read(firebaseAuthProvider)?.currentUser?.uid;
  FirestoreCache get _cache => _ref.read(firestoreCacheProvider);

  @override
  Future<List<AppNotification>> getMine() async {
    final db = _db;
    final uid = _uid;
    if (db == null || uid == null) return const [];
    return _cache.getOrFetch<List<AppNotification>>(
      'notifications:mine:$uid',
      () async {
        final snapshot = await db
            .collection(Fs.notifications)
            .where('recipient_user_id', isEqualTo: uid)
            .orderBy('created_at', descending: true)
            .limit(50)
            .get();
        return snapshot.docs
            .map(
              (doc) => _map(<String, dynamic>{'id': doc.id, ...doc.data()}),
            )
            .toList(growable: false);
      },
      tags: const [CacheTags.notifications],
      ttl: const Duration(seconds: 60),
      uid: uid,
      scope: db,
    );
  }

  @override
  Future<void> markRead(String id) async {
    final db = _db;
    final uid = _uid;
    if (db == null || uid == null) return;
    await db.collection(Fs.notifications).doc(id).update(<String, dynamic>{
      'status': 'READ',
      'read_at': nowIso(),
    });
    final cached = _cache.getIfValid<List<AppNotification>>(
      'notifications:mine:$uid',
      uid: uid,
      scope: db,
    );
    if (cached != null) {
      final updated = cached
          .map(
            (n) => n.id == id
                ? AppNotification(
                    id: n.id,
                    title: n.title,
                    body: n.body,
                    type: n.type,
                    createdAt: n.createdAt,
                    isRead: true,
                    relatedEntityType: n.relatedEntityType,
                    relatedEntityId: n.relatedEntityId,
                  )
                : n,
          )
          .toList(growable: false);
      _cache.put<List<AppNotification>>(
        'notifications:mine:$uid',
        updated,
        tags: const [CacheTags.notifications],
        ttl: const Duration(seconds: 60),
        uid: uid,
        scope: db,
      );
    } else {
      _cache.invalidateTags(const [CacheTags.notifications]);
    }
  }

  @override
  Future<int> unreadCount() async {
    final items = await getMine();
    return items.where((n) => !n.isRead).length;
  }

  AppNotification _map(Map<String, dynamic> row) => AppNotification(
        id: row['id'] as String,
        title: row['title'] as String? ?? '',
        body: row['body'] as String? ?? '',
        type: row['notification_type'] as String? ?? 'INFO',
        createdAt: datePart(isoText(row['created_at']) ?? ''),
        isRead: row['status'] == 'READ',
        relatedEntityType: row['related_entity_type'] as String?,
        relatedEntityId: row['related_entity_id'] as String?,
      );
}
