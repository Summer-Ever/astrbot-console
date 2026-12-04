import 'ansi.dart';

class PluginInfo {
  PluginInfo({
    required this.id,
    required this.displayName,
    required this.description,
    required this.version,
    required this.author,
    required this.activated,
    required this.reserved,
  });

  final String id;
  final String displayName;
  final String description;
  final String version;
  final String author;
  final bool activated;
  final bool reserved;

  String get title => displayName.isNotEmpty ? displayName : id;

  factory PluginInfo.fromJson(Map<String, dynamic> json) {
    return PluginInfo(
      id: (json['name'] ?? '').toString(),
      displayName: (json['display_name'] ?? '').toString(),
      description: (json['desc'] ?? '').toString(),
      version: (json['version'] ?? '').toString(),
      author: (json['author'] ?? '').toString(),
      activated: json['activated'] == true,
      reserved: json['reserved'] == true,
    );
  }
}

class LogEntry {
  LogEntry({
    required this.level,
    required this.time,
    required this.text,
    this.eventId,
  });

  final String level;
  final DateTime time;
  final String text;
  final String? eventId;

  factory LogEntry.fromJson(Map<String, dynamic> json) {
    final rawTime = json['time'];
    final seconds = rawTime is num ? rawTime.toDouble() : 0.0;
    final rawText = (json['data'] ?? '').toString();
    return LogEntry(
      level: (json['level'] ?? 'INFO').toString().toUpperCase(),
      time: DateTime.fromMillisecondsSinceEpoch((seconds * 1000).round()),
      text: stripAnsi(rawText),
      eventId: json['event_id']?.toString(),
    );
  }

  bool matches(String query, String levelFilter) {
    if (levelFilter != 'ALL') {
      if (levelFilter == 'WARN') {
        if (level != 'WARNING' && level != 'WARN') return false;
      } else if (level != levelFilter) {
        return false;
      }
    }
    if (query.isEmpty) return true;
    final q = query.toLowerCase();
    return text.toLowerCase().contains(q) || level.toLowerCase().contains(q);
  }
}
