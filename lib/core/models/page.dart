class Page<T> {
  final List<T> content;
  final int page;
  final int size;
  final int totalElements;
  final int totalPages;

  const Page({
    required this.content,
    required this.page,
    required this.size,
    required this.totalElements,
    required this.totalPages,
  });

  bool get hasMore => page + 1 < totalPages;

  factory Page.fromJson(
    Map<String, dynamic> json,
    T Function(Map<String, dynamic>) itemFromJson,
  ) {
    final raw = (json['content'] as List? ?? const []);
    return Page(
      content: raw
          .map((e) => itemFromJson(e as Map<String, dynamic>))
          .toList(growable: false),
      page: (json['page'] ?? 0) as int,
      size: (json['size'] ?? 0) as int,
      totalElements: (json['totalElements'] ?? 0) as int,
      totalPages: (json['totalPages'] ?? 0) as int,
    );
  }
}
