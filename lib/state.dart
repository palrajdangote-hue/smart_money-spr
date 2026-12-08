import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'db.dart';

typedef R = Map<String, dynamic>;
String fmt(DateTime d) => DateFormat('yyyy-MM-dd').format(d);
double n(dynamic v) => (v as num?)?.toDouble() ?? 0;

class AppState extends ChangeNotifier {
  double opening = 0;
  String cur = '₹';
  bool dark = false;
  List<R> txns = [], loans = [], invs = [], cats = [];
  late SharedPreferences p;

  Future<void> load() async {
    p = await SharedPreferences.getInstance();
    opening = p.getDouble('opening') ?? 0;
    cur = p.getString('cur') ?? '₹';
    dark = p.getBool('dark') ?? false;
    final d = await DB.db;
    txns = await d.query('txn', orderBy: 'date DESC, id DESC');
    loans = await d.query('loan', orderBy: 'id DESC');
    invs = await d.query('investment', orderBy: 'date DESC, id DESC');
    cats = await d.query('category', orderBy: 'id');
    notifyListeners();
  }

  Future<void> save(String t, R m) async { await DB.save(t, m); await load(); }
  Future<void> del(String t, int id) async { await DB.delete(t, id); await load(); }
  Future<void> setOpening(double v) async { await p.setDouble('opening', v); opening = v; notifyListeners(); }
  Future<void> setCur(String v) async { await p.setString('cur', v); cur = v; notifyListeners(); }
  Future<void> setDark(bool v) async { await p.setBool('dark', v); dark = v; notifyListeners(); }

  String m(double v) => '$cur${NumberFormat('#,##0.##').format(v)}';

  bool _in(String d, DateTime? f, DateTime? t) =>
      (f == null || d.compareTo(fmt(f)) >= 0) && (t == null || d.compareTo(fmt(t)) <= 0);
  double _s(Iterable<R> l, String k, bool Function(R) w) =>
      l.where(w).fold(0.0, (a, e) => a + n(e[k]));

  double incm({DateTime? f, DateTime? t}) => _s(txns, 'amount', (e) => e['type'] == 'income' && _in(e['date'], f, t));
  double expn({DateTime? f, DateTime? t}) => _s(txns, 'amount', (e) => e['type'] == 'expense' && _in(e['date'], f, t));
  double emis({DateTime? f, DateTime? t}) => _s(txns, 'amount', (e) => e['type'] == 'emi' && _in(e['date'], f, t));
  double rets({DateTime? f, DateTime? t}) => _s(invs, 'actual', (e) => _in(e['date'], f, t));

  /// Opening + Income - Expense - Loan Payment + Investment Returns
  double net({DateTime? f, DateTime? t}) => incm(f: f, t: t) - expn(f: f, t: t) - emis(f: f, t: t) + rets(f: f, t: t);
  double get balance => opening + net();
  /// Closing balance of a period == opening of the next one (automatic carry-over).
  double balanceBefore(DateTime d) => opening + net(t: d.subtract(const Duration(days: 1)));

  double get loanTotal => _s(loans, 'total', (_) => true);
  double get loanPaid => emis();
  double get loanLeft => (loanTotal - loanPaid).clamp(0, double.infinity);
  double paid(int id) => _s(txns, 'amount', (e) => e['type'] == 'emi' && e['ref_id'] == id);
  double get invested => _s(invs, 'invested', (_) => true);
  double get profit => rets();
  double get curValue => invested + profit;
  List<String> catNames(String kind) => [for (final c in cats) if (c['kind'] == kind) c['name'] as String];
}
