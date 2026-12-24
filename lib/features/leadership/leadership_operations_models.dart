import 'dart:convert';
import 'dart:math';

typedef OperationRow = Map<String, dynamic>;
List<OperationRow> operationRows(Object? value) {
  if (value is! List) throw const FormatException('Invalid response');
  return value.map((row) => Map<String, dynamic>.from(row as Map)).toList();
}
String operationRequestId() {
  final random = Random.secure();
  return List.generate(16, (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
}
const careCategories = ['Personal meeting','Welcome and orientation','Sadhana review','General follow-up'];
String careStatus(OperationRow row, DateTime now) {
  if (row['completedAt'] != null) return 'Completed';
  final due = DateTime.tryParse(row['dueAt']?.toString() ?? '');
  if (due == null) return 'Date unavailable';
  if (due.isBefore(now)) return 'Overdue';
  if (due.difference(now) <= const Duration(hours: 24)) return 'Due within 24 hours';
  return 'Upcoming';
}

class SignedJapaExport {
  final String payload, signature, day, timezone;
  final List<OperationRow> participants;
  const SignedJapaExport._(this.payload, this.signature, this.day, this.timezone, this.participants);
  factory SignedJapaExport.parse(String input) {
    if (input.length > 185000) throw const FormatException('Report too large');
    final envelope = Map<String,dynamic>.from(jsonDecode(input) as Map);
    final payload = envelope['payload'], signature = envelope['signature'];
    if (payload is! String || signature is! String ||
        !RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(payload) ||
        !RegExp(r'^[a-f0-9]{64}$').hasMatch(signature)) {
      throw const FormatException('Invalid export envelope');
    }
    final data = Map<String,dynamic>.from(jsonDecode(utf8.decode(base64Url.decode(base64Url.normalize(payload)))) as Map);
    final rows = operationRows(data['participants']);
    if (data['version'] != 1 || data['day'] is! String || data['timezone'] is! String ||
        DateTime.tryParse(data['day'] as String) == null ||
        rows.length > 500 || rows.any((r) => r['name'] is! String ||
          r['minutes'] is! int || (r['minutes'] as int) < 0 || (r['minutes'] as int) > 1440)) {
      throw const FormatException('Invalid report data');
    }
    return SignedJapaExport._(payload, signature, data['day'] as String, data['timezone'] as String, rows);
  }
  Map<String,dynamic> request(Map<int,String> matches) => {
    'payload':payload,'signature':signature,
    'matches':matches.entries.map((e)=>{'index':e.key,'memberId':e.value}).toList(),
  };
}
