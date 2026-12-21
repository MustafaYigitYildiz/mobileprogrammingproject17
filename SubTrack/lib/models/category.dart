import 'package:flutter/material.dart';

/// A group of subscriptions such as Films or Education.
/// Built-in categories have fixed ids; users can add their own with "+ New".
class Category {
  final String id;
  final String name;
  final Color color;
  final String iconKey;
  final bool builtIn;
  final int sortOrder;

  const Category({
    required this.id,
    required this.name,
    required this.color,
    required this.iconKey,
    this.builtIn = false,
    this.sortOrder = 100,
  });

  IconData get icon => categoryIcons[iconKey] ?? Icons.category_outlined;

  Map<String, Object?> toMap() => {
    'id': id,
    'name': name,
    'color': color.toARGB32(),
    'icon_key': iconKey,
    'built_in': builtIn ? 1 : 0,
    'sort_order': sortOrder,
  };

  factory Category.fromMap(Map<String, Object?> m) => Category(
    id: m['id'] as String,
    name: m['name'] as String,
    color: Color(m['color'] as int),
    iconKey: m['icon_key'] as String,
    builtIn: (m['built_in'] as int) == 1,
    sortOrder: m['sort_order'] as int,
  );

  // ---- built-in categories (colours from the style guide) ----
  static const education = 'education';
  static const films = 'films';
  static const gaming = 'gaming';
  static const music = 'music';
  static const sports = 'sports';
  static const productivity = 'productivity';
  static const other = 'other';

  static const List<Category> defaults = [
    Category(id: education, name: 'Education', color: Color(0xFF2563EB), iconKey: 'book', builtIn: true, sortOrder: 1),
    Category(id: films, name: 'Films', color: Color(0xFF9333EA), iconKey: 'film', builtIn: true, sortOrder: 2),
    Category(id: gaming, name: 'Gaming', color: Color(0xFFEA580C), iconKey: 'gamepad', builtIn: true, sortOrder: 3),
    Category(id: music, name: 'Music', color: Color(0xFFDB2777), iconKey: 'music', builtIn: true, sortOrder: 4),
    Category(id: sports, name: 'Sports', color: Color(0xFF16A34A), iconKey: 'sports', builtIn: true, sortOrder: 5),
    Category(id: productivity, name: 'Productivity', color: Color(0xFF0891B2), iconKey: 'checklist', builtIn: true, sortOrder: 6),
    Category(id: other, name: 'Other', color: Color(0xFF64748B), iconKey: 'other', builtIn: true, sortOrder: 99),
  ];

  /// Colours handed out to categories the user creates.
  static const List<Color> customPalette = [
    Color(0xFF0D9488),
    Color(0xFFCA8A04),
    Color(0xFFE11D48),
    Color(0xFF0284C7),
    Color(0xFF65A30D),
    Color(0xFF7C3AED),
  ];
}

const Map<String, IconData> categoryIcons = {
  'book': Icons.menu_book_outlined,
  'film': Icons.movie_outlined,
  'gamepad': Icons.sports_esports_outlined,
  'music': Icons.music_note_outlined,
  'sports': Icons.sports_soccer_outlined,
  'checklist': Icons.checklist_rounded,
  'other': Icons.category_outlined,
  'star': Icons.star_outline_rounded,
};
