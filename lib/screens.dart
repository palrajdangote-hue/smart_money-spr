import 'dart:math';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'db.dart';
import 'state.dart';

const green = Color(0xFF2E9E5B), red = Color(0xFFE5484D), blue = Color(0xFF3B82F6),
    purple = Color(0xFF8B5CF6), gold = Color(0xFFD4A017);

// ───────── generic form dialog ─────────
class F {
  final String k, l, t; // t: text | num | date | choice
  final List<String>? opts;
  const F(this.k, this.l, [this.t = 'text', this.opts]);
}

Future<R?> form(BuildContext c, String title, List<F> fs, [R? init]) {
  final v = R.from(init ?? {});
  final ctl = {
    for (final f in fs)
      f.k: TextEditingController(
          text: f.t == 'date' && v[f.k] == null ? fmt(DateTime.now()) : (v[f.k] == null || v[f.k] == 0 ? '' : '${v[f.k]}'))
  };
  return showDialog<R>(
    context: c,
    builder: (_) => StatefulBuilder(
      builder: (ctx, _) => AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            for (final f in fs)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: f.t == 'choice'
                    ? DropdownButtonFormField<String>(
                        value: f.opts!.contains(v[f.k]) ? v[f.k] : null,
                        decoration: InputDecoration(labelText: f.l),
                        items: [for (final o in f.opts!) DropdownMenuItem(value: o, child: Text(o))],
                        onChanged: (x) => v[f.k] = x)
                    : TextField(
                        controller: ctl[f.k],
                        readOnly: f.t == 'date',
                        keyboardType: f.t == 'num' ? const TextInputType.numberWithOptions(decimal: true) : null,
                        decoration: InputDecoration(labelText: f.l),
                        onTap: f.t != 'date'
                            ? null
                            : () async {
                                final d = await showDatePicker(
                                    context: ctx,
                                    initialDate: DateTime.tryParse(ctl[f.k]!.text) ?? DateTime.now(),
                                    firstDate: DateTime(2000),
                                    lastDate: DateTime(2100));
                                if (d != null) ctl[f.k]!.text = fmt(d);
                              }),
              )
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
              onPressed: () {
                for (final f in fs) {
                  if (f.t == 'choice') continue;
                  v[f.k] = f.t == 'num' ? (double.tryParse(ctl[f.k]!.text) ?? 0) : ctl[f.k]!.text;
                }
                Navigator.pop(ctx, v);
              },
              child: const Text('Save')),
        ],
      ),
    ),
  );
}

Future<bool> confirm(BuildContext c, String msg) async =>
    await showDialog<bool>(
        context: c,
        builder: (_) => AlertDialog(content: Text(msg), actions: [
              TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('No')),
              FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Delete')),
            ])) ??
    false;

// ───────── Dashboard ─────────
class Dashboard extends StatelessWidget {
  const Dashboard({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final now = DateTime.now(), m0 = DateTime(now.year, now.month);
    void go(Widget w) => Navigator.push(context, MaterialPageRoute(builder: (_) => w));
    Widget card(String t, IconData i, Color c, String v, Widget page) => InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => go(page),
          child: Card(
            color: c.withOpacity(.14),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Icon(i, color: c, size: 30),
                Text(t, style: const TextStyle(fontWeight: FontWeight.w600)),
                Text(v, style: TextStyle(color: c, fontWeight: FontWeight.w800, fontSize: 16)),
              ]),
            ),
          ),
        );
    Widget tile(String l, String v, Color c) => Expanded(
        child: Card(
            color: c.withOpacity(.08),
            child: Padding(
                padding: const EdgeInsets.all(10),
                child: Column(children: [
                  Text(l, style: const TextStyle(fontSize: 11), textAlign: TextAlign.center),
                  const SizedBox(height: 4),
                  Text(v, style: TextStyle(color: c, fontWeight: FontWeight.bold, fontSize: 13)),
                ]))));
    return Scaffold(
      appBar: AppBar(title: const Text('Smart Money'), actions: [
        IconButton(icon: const Icon(Icons.search), onPressed: () => showSearch(context: context, delegate: GlobalSearch(s))),
        IconButton(icon: const Icon(Icons.bar_chart), onPressed: () => go(const ReportsPage())),
        IconButton(icon: const Icon(Icons.settings), onPressed: () => go(const SettingsPage())),
      ]),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFFB8860B), gold]), borderRadius: BorderRadius.circular(24)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Current Balance', style: TextStyle(color: Colors.white70)),
            Text(s.m(s.balance), style: const TextStyle(color: Colors.white, fontSize: 34, fontWeight: FontWeight.bold)),
            Text('This month savings: ${s.m(s.net(f: m0))}',
                style: const TextStyle(color: Colors.white)),
          ]),
        ),
        const SizedBox(height: 12),
        Row(children: [
          tile('Total Income', s.m(s.incm()), green),
          tile('Total Expense', s.m(s.expn()), red),
          tile('Loan Outstanding', s.m(s.loanLeft), blue),
          tile('Investment', s.m(s.invested), purple),
        ]),
        const SizedBox(height: 8),
        GridView.count(
          crossAxisCount: 2, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
          childAspectRatio: 1.35, mainAxisSpacing: 10, crossAxisSpacing: 10,
          children: [
            card('Income', Icons.trending_up, green, s.m(s.incm()), const TxnPage('income')),
            card('Expense', Icons.trending_down, red, s.m(s.expn()), const TxnPage('expense')),
            card('Loan', Icons.account_balance, blue, s.m(s.loanLeft), const LoanPage()),
            card('Investment', Icons.savings, purple, s.m(s.curValue), const InvestPage()),
            card('Balance Money', Icons.account_balance_wallet, gold, s.m(s.balance), const BalancePage()),
          ],
        ),
        const SizedBox(height: 16),
        const Text('This month: Income vs Expense', style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        bars(['Income', 'Expense'], [s.incm(f: m0), s.expn(f: m0)], [green, red]),
      ]),
    );
  }
}

Widget bars(List<String> labels, List<double> vals, List<Color> cs) => SizedBox(
    height: 180,
    child: BarChart(BarChartData(
      borderData: FlBorderData(show: false),
      gridData: const FlGridData(show: false),
      titlesData: FlTitlesData(
        topTitles: const AxisTitles(), rightTitles: const AxisTitles(), leftTitles: const AxisTitles(),
        bottomTitles: AxisTitles(
            sideTitles: SideTitles(
                showTitles: true,
                getTitlesWidget: (v, _) => Padding(
                    padding: const EdgeInsets.only(top: 6), child: Text(labels[v.toInt()], style: const TextStyle(fontSize: 11))))),
      ),
      barGroups: [
        for (var i = 0; i < vals.length; i++)
          BarChartGroupData(x: i, barRods: [BarChartRodData(toY: max(vals[i], 0), color: cs[i], width: 26, borderRadius: BorderRadius.circular(6))])
      ],
    )));

// ───────── Income / Expense ─────────
class TxnPage extends StatefulWidget {
  final String type;
  const TxnPage(this.type, {super.key});
  @override
  State<TxnPage> createState() => _TxnPageState();
}

class _TxnPageState extends State<TxnPage> {
  String q = '';
  DateTimeRange? rg;
  bool get inc => widget.type == 'income';

  Future<void> edit([R? row]) async {
    final s = context.read<AppState>();
    final r = await form(context, row == null ? 'Add ${inc ? 'Income' : 'Expense'}' : 'Edit', [
      const F('date', 'Date', 'date'),
      F('category', 'Category', 'choice', s.catNames(widget.type)),
      F('description', inc ? 'Income Source / Description' : 'Description'),
      const F('amount', 'Amount', 'num'),
    ], row);
    if (r == null || n(r['amount']) <= 0) return;
    r['type'] = widget.type;
    await s.save('txn', r);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = inc ? green : red;
    final list = s.txns.where((e) {
      if (e['type'] != widget.type) return false;
      if (rg != null && (e['date'].compareTo(fmt(rg!.start)) < 0 || e['date'].compareTo(fmt(rg!.end)) > 0)) return false;
      final t = '${e['category']} ${e['description']}'.toLowerCase();
      return t.contains(q.toLowerCase());
    }).toList();
    return Scaffold(
      appBar: AppBar(title: Text(inc ? 'Income' : 'Expense'), actions: [
        IconButton(
            icon: Icon(rg == null ? Icons.date_range : Icons.filter_alt_off),
            onPressed: () async {
              if (rg != null) return setState(() => rg = null);
              final r = await showDateRangePicker(context: context, firstDate: DateTime(2000), lastDate: DateTime(2100));
              if (r != null) setState(() => rg = r);
            }),
        IconButton(icon: const Icon(Icons.category), onPressed: () => manageCats(context, widget.type)),
      ]),
      floatingActionButton: FloatingActionButton(backgroundColor: c, foregroundColor: Colors.white, onPressed: () => edit(), child: const Icon(Icons.add)),
      body: Column(children: [
        Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
                decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: 'Search', border: OutlineInputBorder(borderRadius: BorderRadius.circular(16))),
                onChanged: (v) => setState(() => q = v))),
        Text('Total: ${s.m(list.fold(0.0, (a, e) => a + n(e['amount'])))}', style: TextStyle(color: c, fontWeight: FontWeight.bold)),
        Expanded(
            child: ListView(children: [
          for (final e in list)
            Dismissible(
              key: ValueKey(e['id']),
              confirmDismiss: (_) => confirm(context, 'Delete this entry?'),
              onDismissed: (_) => s.del('txn', e['id']),
              background: Container(color: red),
              child: ListTile(
                onTap: () => edit(e),
                leading: CircleAvatar(backgroundColor: c.withOpacity(.15), child: Icon(inc ? Icons.arrow_downward : Icons.arrow_upward, color: c)),
                title: Text('${e['category']}'),
                subtitle: Text('${e['date']}  ${e['description'] ?? ''}'),
                trailing: Text('${inc ? '+' : '-'}${s.m(n(e['amount']))}', style: TextStyle(color: c, fontWeight: FontWeight.bold)),
              ),
            )
        ])),
      ]),
    );
  }
}

void manageCats(BuildContext context, String kind) {
  showDialog(
      context: context,
      builder: (_) => Consumer<AppState>(builder: (ctx, s, _) {
            final l = s.cats.where((c) => c['kind'] == kind).toList();
            return AlertDialog(
              title: const Text('Categories'),
              content: SizedBox(
                  width: double.maxFinite,
                  child: ListView(shrinkWrap: true, children: [
                    for (final c in l)
                      ListTile(
                        title: Text(c['name']),
                        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                          IconButton(icon: const Icon(Icons.edit), onPressed: () async {
                            final r = await form(ctx, 'Edit category', [const F('name', 'Name')], c);
                            if (r != null && r['name'].toString().isNotEmpty) s.save('category', r);
                          }),
                          IconButton(icon: const Icon(Icons.delete), onPressed: () => s.del('category', c['id'])),
                        ]),
                      )
                  ])),
              actions: [
                TextButton(onPressed: () async {
                  final r = await form(ctx, 'New category', [const F('name', 'Name')]);
                  if (r != null && r['name'].toString().isNotEmpty) { r['kind'] = kind; s.save('category', r); }
                }, child: const Text('Add')),
                TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
              ],
            );
          }));
}

// ───────── Loans ─────────
double calcEmi(double p, double rate, int n) {
  if (n <= 0) return 0;
  if (rate == 0) return p / n;
  final r = rate / 1200, x = pow(1 + r, n).toDouble();
  return p * r * x / (x - 1);
}

class LoanPage extends StatelessWidget {
  const LoanPage({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    return Scaffold(
      appBar: AppBar(title: const Text('Loans')),
      floatingActionButton: FloatingActionButton(
          backgroundColor: blue, foregroundColor: Colors.white,
          onPressed: () async {
            final r = await form(context, 'New Loan', [
              const F('name', 'Loan Name'), const F('lender', 'Bank / Person'), const F('principal', 'Loan Amount', 'num'),
              const F('rate', 'Interest Rate (%)', 'num'), const F('start', 'Start Date', 'date'), const F('months', 'Tenure (Months)', 'num'),
            ]);
            if (r == null || n(r['principal']) <= 0 || n(r['months']) < 1) return;
            final mo = n(r['months']).round();
            r['months'] = mo;
            r['emi'] = calcEmi(n(r['principal']), n(r['rate']), mo);
            r['total'] = n(r['emi']) * mo;
            s.save('loan', r);
          },
          child: const Icon(Icons.add)),
      body: ListView(padding: const EdgeInsets.all(12), children: [
        Row(children: [
          _sum('Total Loan', s.m(s.loanTotal), blue), _sum('Paid', s.m(s.loanPaid), green), _sum('Remaining', s.m(s.loanLeft), red),
        ]),
        for (final l in s.loans)
          Card(
            child: ListTile(
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => LoanDetail(l['id']))),
              title: Text('${l['name']} • ${l['lender']}'),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 8),
                child: LinearProgressIndicator(value: n(l['total']) == 0 ? 0 : (s.paid(l['id']) / n(l['total'])).clamp(0, 1), color: blue),
              ),
              trailing: Text('EMI\n${s.m(n(l['emi']))}', textAlign: TextAlign.end),
            ),
          ),
      ]),
    );
  }
}

Widget _sum(String l, String v, Color c) => Expanded(
    child: Card(
        color: c.withOpacity(.1),
        child: Padding(padding: const EdgeInsets.all(10), child: Column(children: [
          Text(l, style: const TextStyle(fontSize: 11)),
          Text(v, style: TextStyle(color: c, fontWeight: FontWeight.bold, fontSize: 13)),
        ]))));

class LoanDetail extends StatelessWidget {
  final int id;
  const LoanDetail(this.id, {super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final i = s.loans.indexWhere((e) => e['id'] == id);
    if (i < 0) return const Scaffold();
    final l = s.loans[i];
    final paid = s.paid(id), total = n(l['total']), interest = total - n(l['principal']);
    final hist = s.txns.where((e) => e['type'] == 'emi' && e['ref_id'] == id).toList();
    return Scaffold(
      appBar: AppBar(title: Text('${l['name']}'), actions: [
        IconButton(icon: const Icon(Icons.delete), onPressed: () async {
          if (await confirm(context, 'Delete loan and its EMI history?')) {
            for (final h in hist) { await DB.delete('txn', h['id']); }
            await s.del('loan', id);
            if (context.mounted) Navigator.pop(context);
          }
        }),
      ]),
      floatingActionButton: FloatingActionButton.extended(
          backgroundColor: blue, foregroundColor: Colors.white,
          label: const Text('Pay EMI'), icon: const Icon(Icons.payments),
          onPressed: () async {
            final r = await form(context, 'Pay EMI', [const F('date', 'Payment Date', 'date'), const F('amount', 'EMI Amount', 'num')], {'amount': l['emi']});
            if (r == null || n(r['amount']) <= 0) return;
            await s.save('txn', {'type': 'emi', 'date': r['date'], 'category': l['name'], 'description': 'EMI - ${l['lender']}', 'amount': r['amount'], 'ref_id': id});
          }),
      body: ListView(padding: const EdgeInsets.all(12), children: [
        Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Lender: ${l['lender']}'),
          Text('Principal: ${s.m(n(l['principal']))}   Rate: ${l['rate']}%'),
          Text('Start: ${l['start']}   Tenure: ${l['months']} months'),
          Text('EMI: ${s.m(n(l['emi']))}'),
          Text('Interest: ${s.m(interest)}   Total payable: ${s.m(total)}'),
          const Divider(),
          Text('Paid: ${s.m(paid)}', style: const TextStyle(color: green, fontWeight: FontWeight.bold)),
          Text('Remaining: ${s.m((total - paid).clamp(0, double.infinity))}', style: const TextStyle(color: red, fontWeight: FontWeight.bold)),
        ]))),
        const Padding(padding: EdgeInsets.all(8), child: Text('EMI History', style: TextStyle(fontWeight: FontWeight.bold))),
        for (final h in hist)
          ListTile(
            leading: const Icon(Icons.check_circle, color: green),
            title: Text(s.m(n(h['amount']))), subtitle: Text('${h['date']}'),
            trailing: IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => s.del('txn', h['id'])),
          ),
      ]),
    );
  }
}

// ───────── Investments ─────────
class InvestPage extends StatelessWidget {
  const InvestPage({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    Future<void> edit([R? row]) async {
      final r = await form(context, row == null ? 'Add Investment' : 'Edit Investment', [
        const F('date', 'Date', 'date'),
        const F('type', 'Type', 'choice', ['FD', 'Mutual Fund', 'Stock', 'Gold', 'Agriculture Investment', 'Business Investment']),
        const F('invested', 'Amount Invested', 'num'), const F('expected', 'Expected Return (profit)', 'num'),
        const F('actual', 'Actual Return (profit, negative = loss)', 'num'), const F('notes', 'Notes'),
      ], row);
      if (r != null && n(r['invested']) > 0) s.save('investment', r);
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Investments')),
      floatingActionButton: FloatingActionButton(backgroundColor: purple, foregroundColor: Colors.white, onPressed: () => edit(), child: const Icon(Icons.add)),
      body: ListView(padding: const EdgeInsets.all(12), children: [
        Row(children: [
          _sum('Invested', s.m(s.invested), purple), _sum('Current Value', s.m(s.curValue), blue),
          _sum(s.profit >= 0 ? 'Profit' : 'Loss', s.m(s.profit.abs()), s.profit >= 0 ? green : red),
        ]),
        for (final e in s.invs)
          Dismissible(
            key: ValueKey(e['id']),
            confirmDismiss: (_) => confirm(context, 'Delete investment?'),
            onDismissed: (_) => s.del('investment', e['id']),
            background: Container(color: red),
            child: Card(child: ListTile(
              onTap: () => edit(e),
              title: Text('${e['type']} • ${s.m(n(e['invested']))}'),
              subtitle: Text('${e['date']}  Expected: ${s.m(n(e['expected']))}\n${e['notes'] ?? ''}'),
              trailing: Text(s.m(n(e['actual'])), style: TextStyle(color: n(e['actual']) >= 0 ? green : red, fontWeight: FontWeight.bold)),
            )),
          ),
      ]),
    );
  }
}

// ───────── Balance ─────────
class BalancePage extends StatefulWidget {
  const BalancePage({super.key});
  @override
  State<BalancePage> createState() => _BalanceState();
}

class _BalanceState extends State<BalancePage> {
  String per = 'Monthly';
  DateTime start(DateTime d) => switch (per) {
        'Daily' => DateTime(d.year, d.month, d.day),
        'Weekly' => DateTime(d.year, d.month, d.day - (d.weekday - 1)),
        'Monthly' => DateTime(d.year, d.month),
        'Quarterly' => DateTime(d.year, ((d.month - 1) ~/ 3) * 3 + 1),
        _ => DateTime(d.year),
      };
  DateTime shift(DateTime s, int k) => switch (per) {
        'Daily' => DateTime(s.year, s.month, s.day + k),
        'Weekly' => DateTime(s.year, s.month, s.day + 7 * k),
        'Monthly' => DateTime(s.year, s.month + k),
        'Quarterly' => DateTime(s.year, s.month + 3 * k),
        _ => DateTime(s.year + k),
      };

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final rows = <Widget>[];
    var st = start(DateTime.now());
    for (var i = 0; i < 12; i++) {
      final end = shift(st, 1).subtract(const Duration(days: 1));
      final open = s.balanceBefore(st), inc = s.incm(f: st, t: end) + s.rets(f: st, t: end), out = s.expn(f: st, t: end) + s.emis(f: st, t: end);
      rows.add(Card(child: ListTile(
        title: Text('${fmt(st)} → ${fmt(end)}', style: const TextStyle(fontSize: 13)),
        subtitle: Text('Opening ${s.m(open)}\n+${s.m(inc)}  −${s.m(out)}'),
        trailing: Text(s.m(open + inc - out), style: const TextStyle(color: gold, fontWeight: FontWeight.bold)),
      )));
      st = shift(st, -1);
    }
    final hist = s.txns.take(50).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Balance Money')),
      body: ListView(padding: const EdgeInsets.all(12), children: [
        Card(color: gold.withOpacity(.15), child: Padding(padding: const EdgeInsets.all(20), child: Column(children: [
          const Text('Current Balance'),
          Text(s.m(s.balance), style: const TextStyle(color: gold, fontSize: 30, fontWeight: FontWeight.bold)),
          Text('Opening balance: ${s.m(s.opening)}'),
        ]))),
        Wrap(spacing: 6, children: [
          for (final p in ['Daily', 'Weekly', 'Monthly', 'Quarterly', 'Yearly'])
            ChoiceChip(label: Text(p), selected: per == p, onSelected: (_) => setState(() => per = p))
        ]),
        ...rows,
        const Padding(padding: EdgeInsets.all(8), child: Text('Recent transactions', style: TextStyle(fontWeight: FontWeight.bold))),
        for (final e in hist)
          ListTile(
            dense: true,
            title: Text('${e['category']} ${e['description'] ?? ''}'),
            subtitle: Text('${e['date']} • ${e['type']}'),
            trailing: Text(s.m(n(e['amount'])), style: TextStyle(color: e['type'] == 'income' ? green : red)),
          ),
      ]),
    );
  }
}

// ───────── Reports ─────────
class ReportsPage extends StatefulWidget {
  const ReportsPage({super.key});
  @override
  State<ReportsPage> createState() => _ReportsState();
}

class _ReportsState extends State<ReportsPage> {
  String f = 'Monthly';
  DateTimeRange? custom;
  static const opts = ['Today', 'Last 7 Days', 'Last 30 Days', 'Monthly', 'Quarterly', 'Yearly', 'Custom'];

  (DateTime, DateTime) range() {
    final now = DateTime.now(), today = DateTime(now.year, now.month, now.day);
    return switch (f) {
      'Today' => (today, today),
      'Last 7 Days' => (today.subtract(const Duration(days: 6)), today),
      'Last 30 Days' => (today.subtract(const Duration(days: 29)), today),
      'Monthly' => (DateTime(now.year, now.month), today),
      'Quarterly' => (DateTime(now.year, ((now.month - 1) ~/ 3) * 3 + 1), today),
      'Yearly' => (DateTime(now.year), today),
      _ => custom == null ? (today, today) : (custom!.start, custom!.end),
    };
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final (a, b) = range();
    final byCat = <String, double>{};
    for (final e in s.txns) {
      if (e['type'] == 'expense' && e['date'].compareTo(fmt(a)) >= 0 && e['date'].compareTo(fmt(b)) <= 0) {
        byCat[e['category']] = (byCat[e['category']] ?? 0) + n(e['amount']);
      }
    }
    final cols = [red, blue, green, purple, gold, Colors.teal, Colors.orange, Colors.pink, Colors.grey];
    final keys = byCat.keys.toList();
    Widget h(String t) => Padding(padding: const EdgeInsets.fromLTRB(0, 20, 0, 6), child: Text(t, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)));
    return Scaffold(
      appBar: AppBar(title: const Text('Reports & Analytics')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Wrap(spacing: 6, children: [
          for (final o in opts)
            ChoiceChip(label: Text(o), selected: f == o, onSelected: (_) async {
              if (o == 'Custom') {
                final r = await showDateRangePicker(context: context, firstDate: DateTime(2000), lastDate: DateTime(2100));
                if (r == null) return;
                custom = r;
              }
              setState(() => f = o);
            })
        ]),
        h('Income vs Expense'),
        bars(['Income', 'Expense', 'Savings'], [s.incm(f: a, t: b), s.expn(f: a, t: b), s.net(f: a, t: b)], [green, red, gold]),
        h('Expense Breakdown'),
        if (byCat.isEmpty) const Text('No expenses in this period')
        else SizedBox(height: 220, child: PieChart(PieChartData(sectionsSpace: 2, centerSpaceRadius: 36, sections: [
          for (var i = 0; i < keys.length; i++)
            PieChartSectionData(value: byCat[keys[i]]!, color: cols[i % cols.length], radius: 70, title: keys[i].split(' ').first, titleStyle: const TextStyle(fontSize: 10, color: Colors.white, fontWeight: FontWeight.bold))
        ]))),
        h('Loan Status'),
        bars(['Total', 'Paid', 'Remaining'], [s.loanTotal, s.loanPaid, s.loanLeft], [blue, green, red]),
        h('Investment Status'),
        bars(['Invested', 'Value', 'P/L'], [s.invested, s.curValue, s.profit], [purple, blue, s.profit >= 0 ? green : red]),
      ]),
    );
  }
}

// ───────── Settings ─────────
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    void msg(String t) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(children: [
        SwitchListTile(title: const Text('Dark mode'), value: s.dark, onChanged: s.setDark),
        ListTile(
          title: const Text('Currency'),
          trailing: DropdownButton<String>(value: s.cur, items: [for (final c in ['₹', '\$', '€', '£', '₦', 'Rs', '¥']) DropdownMenuItem(value: c, child: Text(c))], onChanged: (v) => s.setCur(v!)),
        ),
        ListTile(
          title: const Text('Opening balance'), subtitle: Text(s.m(s.opening)),
          onTap: () async {
            final r = await form(context, 'Opening balance', [const F('v', 'Amount', 'num')], {'v': s.opening});
            if (r != null) s.setOpening(n(r['v']));
          },
        ),
        ListTile(leading: const Icon(Icons.backup), title: const Text('Local backup'), onTap: () async => msg('Saved: ${await DB.backup()}')),
        ListTile(leading: const Icon(Icons.restore), title: const Text('Restore backup'), onTap: () async {
          msg(await DB.restore() ? 'Restored' : 'No backup found');
          await s.load();
        }),
      ]),
    );
  }
}

// ───────── Global search ─────────
class GlobalSearch extends SearchDelegate<void> {
  final AppState s;
  GlobalSearch(this.s);
  @override
  List<Widget> buildActions(BuildContext c) => [IconButton(icon: const Icon(Icons.clear), onPressed: () => query = '')];
  @override
  Widget buildLeading(BuildContext c) => IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => close(c, null));
  @override
  Widget buildSuggestions(BuildContext c) => buildResults(c);
  @override
  Widget buildResults(BuildContext c) {
    final q = query.toLowerCase();
    bool hit(Object? x) => '$x'.toLowerCase().contains(q);
    return ListView(children: [
      for (final e in s.txns.where((e) => hit('${e['category']} ${e['description']} ${e['date']} ${e['amount']}')))
        ListTile(title: Text('${e['category']} • ${s.m(n(e['amount']))}'), subtitle: Text('${e['type']} • ${e['date']} ${e['description'] ?? ''}')),
      for (final l in s.loans.where((l) => hit('${l['name']} ${l['lender']}')))
        ListTile(leading: const Icon(Icons.account_balance, color: blue), title: Text('${l['name']}'), subtitle: Text('Loan • ${l['lender']}')),
      for (final i in s.invs.where((i) => hit('${i['type']} ${i['notes']} ${i['date']}')))
        ListTile(leading: const Icon(Icons.savings, color: purple), title: Text('${i['type']}'), subtitle: Text('Investment • ${s.m(n(i['invested']))}')),
    ]);
  }
}
