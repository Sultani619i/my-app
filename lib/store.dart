import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// Field spec: "Label:type" where type is n (number), t (text), p (photo).
const defaultModules = <String, List<String>>{
  'Daily Production': ['Shed:t', 'Flock/Batch:t', 'Live birds:n', 'Eggs collected:n', 'Broken eggs:n', 'Mortality:n', 'Remarks:t'],
  'Postmortem Report': ['Shed:t', 'Birds examined:n', 'Findings:t', 'Suspected cause:t', 'Vet advice:t', 'Photo:p'],
  'Attendance Register': ['Shift:t', 'Present:n', 'Absent:n', 'Register photo:p'],
  'Feed Note & Builty': ['Type (receive/shift):t', 'Builty no:t', 'From:t', 'To:t', 'Vehicle:t', 'Bags:n', 'Weight kg:n', 'Builty photo:p'],
  'Medicine': ['Shed:t', 'Medicine:t', 'Quantity:n', 'Unit:t', 'Given by:t'],
  'Consumption': ['Shed:t', 'Feed kg:n', 'Water litres:n'],
};

class Store extends ChangeNotifier {
  late File _file;
  Map<String, dynamic> db = {};
  Map<String, dynamic>? user;

  Future<void> load() async {
    final dir = await getApplicationDocumentsDirectory();
    _file = File('${dir.path}/ipms.json');
    if (await _file.exists()) {
      db = jsonDecode(await _file.readAsString());
    } else {
      db = {
        'users': [{'name': 'admin', 'pin': '1234', 'role': 'admin'}],
        'modules': defaultModules,
        'records': [],
        'pending': [],
      };
      db = jsonDecode(jsonEncode(db)); // make the defaults editable
      await save();
    }
  }

  Future<void> save() async {
    final tmp = File('${_file.path}.tmp');
    await tmp.writeAsString(jsonEncode(db), flush: true);
    await tmp.rename(_file.path);
    notifyListeners();
  }

  List get users => db['users'];
  List get pending => db['pending'];
  String get role => user!['role'];
  bool get isAdmin => role == 'admin';
  bool get canCustomize => role != 'operator';
  List<String> get modules => (db['modules'] as Map).keys.cast<String>().toList();
  List<String> fields(String m) => List<String>.from(db['modules'][m]);

  List<Map<String, dynamic>> records(String m) =>
      (db['records'] as List).cast<Map<String, dynamic>>().where((r) => r['module'] == m).toList()
        ..sort((a, b) => b['date'].compareTo(a['date']));

  bool login(String name, String pin) {
    for (final u in users) {
      if (u['name'] == name.trim() && u['pin'] == pin) user = u;
    }
    notifyListeners();
    return user != null;
  }

  /// New entries save directly. Edits and form changes need admin approval.
  Future<String> submit(Map<String, dynamic> change) async {
    change['by'] = user!['name'];
    final isNewRecord = change['kind'] == 'record' && change['isNew'] == true;
    if (isAdmin || isNewRecord) {
      _apply(change);
      await save();
      return 'Saved';
    }
    pending.add(change);
    await save();
    return 'Sent to admin for approval';
  }

  void _apply(Map c) {
    if (c['kind'] == 'fields') {
      db['modules'][c['module']] = c['fields'];
    } else {
      final list = db['records'] as List;
      list.removeWhere((r) => r['id'] == c['data']['id']);
      list.add(c['data']);
    }
  }

  Future<void> decide(int i, bool approve) async {
    final c = pending.removeAt(i);
    if (approve) _apply(c);
    await save();
  }

  /// Last 7 days, including today.
  Map<String, String> weekly() {
    final now = DateTime.now();
    final from = DateTime(now.year, now.month, now.day - 6).toIso8601String().substring(0, 10);
    Iterable<Map> week(String m) => records(m).where((r) => r['date'].compareTo(from) >= 0);
    double sum(String m, String f) =>
        week(m).fold(0, (t, r) => t + (double.tryParse('${r['values'][f] ?? ''}') ?? 0));

    final eggs = sum('Daily Production', 'Eggs collected');
    final broken = sum('Daily Production', 'Broken eggs');
    final dead = sum('Daily Production', 'Mortality');
    final birdDays = sum('Daily Production', 'Live birds');
    final feed = sum('Consumption', 'Feed kg');
    String pct(double a, double b) => b > 0 ? '${(a * 100 / b).toStringAsFixed(2)}%' : 'No data';
    return {
      'Period': '$from to ${now.toIso8601String().substring(0, 10)}',
      'Eggs collected': eggs.toStringAsFixed(0),
      'Hen-day production': pct(eggs, birdDays),
      'Broken eggs': pct(broken, eggs),
      'Mortality (per bird-day)': pct(dead, birdDays),
      'Total deaths': dead.toStringAsFixed(0),
      'Feed used (kg)': feed.toStringAsFixed(1),
      'Feed per egg (g)': eggs > 0 && feed > 0 ? (feed * 1000 / eggs).toStringAsFixed(0) : 'No data',
      'Water (litres)': sum('Consumption', 'Water litres').toStringAsFixed(0),
      'Feed bags moved': sum('Feed Note & Builty', 'Bags').toStringAsFixed(0),
      'Postmortem reports': '${week('Postmortem Report').length}',
    };
  }
}

final store = Store();
