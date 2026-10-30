

class VideoModel {
  final String id;
  final String url;
  final String title;
  final String category;
  final String creatorId;
  final int likes;
  final int views;
  final int likesCount;
  VideoModel({
    required this.id,
    required this.url,
    required this.title,
    required this.category,
    required this.creatorId,
    required this.likes,
    required this.views,
    required this.likesCount
  });

  factory VideoModel.fromMap(Map<String, dynamic> map, String id) {
    return VideoModel(
      id: id,
      url: map['url'] ?? '',
      title: map['title'] ?? '',
      category: map['category'] ?? '',
      creatorId: map['creatorId'] ?? '',
      likes: map['likes'] ?? 0,
      views: map['views'] ?? 0,
      likesCount: map['likesCount'] ?? 0,
    );
  }
}


