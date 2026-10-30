import 'package:cloud_firestore/cloud_firestore.dart';

class FirestoreService {
  final _db = FirebaseFirestore.instance;

  Future<void> toggleLike(String userId, String videoId) async {
    final likeId = "${userId}_$videoId";
    final likeRef = _db.collection('likes').doc(likeId);
    final videoRef = _db.collection('videos').doc(videoId);

    final doc = await likeRef.get();

    if (doc.exists) {
      await likeRef.delete();
      await videoRef.update({'likesCount': FieldValue.increment(-1)});
    } else {
      await likeRef.set({'createdAt': Timestamp.now()});
      await videoRef.update({'likesCount': FieldValue.increment(1)});
    }
  }

  Future<bool> isLiked(String userId, String videoId) async {
    final doc = await _db
        .collection('likes')
        .doc("${userId}_$videoId")
        .get();

    return doc.exists;
  }

  Future<void> toggleFollow(String currentUserId, String targetUserId) async {
    final followId = "${currentUserId}_$targetUserId";

    final followRef = _db.collection('follows').doc(followId);
    final userRef = _db.collection('users').doc(targetUserId);
    final currentUserRef = _db.collection('users').doc(currentUserId);

    final doc = await followRef.get();

    if (doc.exists) {
      await followRef.delete();

      await userRef.update({
        'followersCount': FieldValue.increment(-1)
      });

      await currentUserRef.update({
        'followingCount': FieldValue.increment(-1)
      });
    } else {
      await followRef.set({'createdAt': Timestamp.now()});

      await userRef.update({
        'followersCount': FieldValue.increment(1)
      });

      await currentUserRef.update({
        'followingCount': FieldValue.increment(1)
      });
    }
  }
}