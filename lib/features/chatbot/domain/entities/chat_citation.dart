import 'package:equatable/equatable.dart';

/// A verified Zim Herbs record cited by the RAG AI assistant.
class ChatCitation extends Equatable {
  /// `'remedy_case'` or `'herb_profile'`
  final String docType;

  /// UUID of the cited remedy or herb in Supabase.
  final String id;

  /// Display title (Remedy name or Herb English name).
  final String title;

  /// Secondary label (Ailment name or Scientific name).
  final String subtitle;

  /// Cosine similarity score from hybrid search (0.0 - 1.0).
  final double similarity;

  const ChatCitation({
    required this.docType,
    required this.id,
    required this.title,
    this.subtitle = '',
    this.similarity = 0.0,
  });

  bool get isRemedy => docType == 'remedy_case';
  bool get isHerb => docType == 'herb_profile';

  factory ChatCitation.fromJson(Map<String, dynamic> json) {
    return ChatCitation(
      docType: (json['docType'] ?? json['doc_type'] ?? 'herb_profile').toString(),
      id: (json['id'] ?? '').toString(),
      title: (json['title'] ?? 'Verified Record').toString(),
      subtitle: (json['subtitle'] ?? '').toString(),
      similarity: (json['similarity'] as num?)?.toDouble() ?? 0.0,
    );
  }

  @override
  List<Object?> get props => [docType, id, title, subtitle, similarity];
}
