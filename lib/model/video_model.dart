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
    required this.likesCount,
  });

  factory VideoModel.fromMap(Map<String, dynamic> map, String id) {
    return VideoModel(
      id: id,
      url: (map['url'] ?? '').toString(),
      title: (map['title'] ?? '').toString(),
      category: (map['category'] ?? '').toString(),
      creatorId: (map['creatorId'] ?? '').toString(),
      likes: (map['likes'] ?? 0) as int,
      views: (map['views'] ?? 0) as int,
      likesCount: (map['likesCount'] ?? 0) as int,
    );
  }
}
