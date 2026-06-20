import 'package:hive/hive.dart';
import 'package:mongo_dart/mongo_dart.dart' show ObjectId;

part 'log_model.g.dart';

@HiveType(typeId: 0)
class LogModel {
  @HiveField(0)
  final String? id;

  @HiveField(1)
  final String title;

  @HiveField(2)
  final String description;

  @HiveField(3)
  final String category;

  @HiveField(4)
  final String date;

  @HiveField(5)
  final String author;

  @HiveField(6)
  final String teamId;

  // new field: privacy flag, defaults to `false` (private)
  @HiveField(7)
  final bool isPublic;

  LogModel({
    this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.date,
    required this.author,
    required this.teamId,
    this.isPublic = false,
  });

  factory LogModel.fromMap(Map<String, dynamic> map) {
    return LogModel(
      id: map['_id']?.toHexString(),
      title: map['title'] ?? '',
      description: map['description'] ?? '',
      category: map['category'] ?? 'Mechanical',
      date: map['date'] ?? '',
      author: map['author'] ?? '',
      teamId: map['teamId'] ?? '',
      isPublic: map['isPublic'] == true,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      '_id': id != null ? ObjectId.fromHexString(id!) : ObjectId(),
      'title': title,
      'description': description,
      'category': category,
      'date': date,
      'author': author,
      'teamId': teamId,
      'isPublic': isPublic,
    };
  }
}