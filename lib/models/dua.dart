class Dua {
  final String category;
  final String count;
  final String description;
  final String reference;
  final String content;

  const Dua({
    required this.category,
    required this.count,
    required this.description,
    required this.reference,
    required this.content,
  });

  factory Dua.fromJson(Map<String, dynamic> json) => Dua(
        category: json['category'] as String? ?? '',
        count: json['count'] as String? ?? '',
        description: json['description'] as String? ?? '',
        reference: json['reference'] as String? ?? '',
        content: json['content'] as String? ?? '',
      );
}
