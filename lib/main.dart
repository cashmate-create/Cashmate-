import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

void main() => runApp(const CashMateApp());

const red = Color(0xFFE31E24);
const blue = Color(0xFF174A8B);
const paleBlue = Color(0xFFEAF1FA);
const pageBg = Color(0xFFF5F7FA);
const storeDefault = 'Barrackpore Smart bazar';

class CashMateApp extends StatefulWidget {
  const CashMateApp({super.key});
  @override
  State<CashMateApp> createState() => _CashMateAppState();
}

class _CashMateAppState extends State<CashMateApp> {
  bool dark = false;

  @override
  void initState() {
    super.initState();
    _loadTheme();
  }

  Future<void> _loadTheme() async {
    final p = await SharedPreferences.getInstance();
    if (mounted) {
      setState(() => dark = p.getBool('darkMode') ?? false);
    }
  }

  Future<void> _setTheme(bool v) async {
    setState(() => dark = v);
    final p = await SharedPreferences.getInstance();
    await p.setBool('darkMode', v);
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'CashMate',
        debugShowCheckedModeBanner: false,
        themeMode: dark ? ThemeMode.dark : ThemeMode.light,
        theme: ThemeData(
          useMaterial3: true,
          colorScheme:
              ColorScheme.fromSeed(seedColor: blue, primary: blue, secondary: red),
          scaffoldBackgroundColor: pageBg,
          cardColor: Colors.white,
          appBarTheme: const AppBarTheme(
              backgroundColor: pageBg,
              surfaceTintColor: Colors.transparent,
              elevation: 0),
          inputDecorationTheme: InputDecorationTheme(
            filled: true,
            fillColor: Colors.white,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 15, vertical: 17),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: Color(0xFFCBD3DE)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: blue, width: 1.8),
            ),
          ),
          filledButtonTheme: FilledButtonThemeData(
            style: FilledButton.styleFrom(
              backgroundColor: blue,
              foregroundColor: Colors.white,
              minimumSize: const Size(48, 50),
              shape:
                  RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
          ),
          outlinedButtonTheme: OutlinedButtonThemeData(
            style: OutlinedButton.styleFrom(
              foregroundColor: blue,
              minimumSize: const Size(48, 50),
              side: const BorderSide(color: blue),
              shape:
                  RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
          ),
        ),
        darkTheme: ThemeData(
          useMaterial3: true,
          brightness: Brightness.dark,
          colorScheme: ColorScheme.fromSeed(
              seedColor: const Color(0xFF82AEE8), brightness: Brightness.dark),
        ),
        home: GatePage(dark: dark, onTheme: _setTheme),
      );
}

class GatePage extends StatefulWidget {
  final bool dark;
  final ValueChanged<bool> onTheme;
  const GatePage({super.key, required this.dark, required this.onTheme});
  @override
  State<GatePage> createState() => _GatePageState();
}

class _GatePageState extends State<GatePage> {
  bool loading = true, configured = false, loggedIn = false;
  String cashierId = '', cashierName = '', storeCode = '';
  final idC = TextEditingController(),
      nameC = TextEditingController(),
      codeC = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    setState(() {
      cashierId = p.getString('cashierId') ?? '';
      cashierName = p.getString('cashierName') ?? '';
      storeCode = p.getString('storeCode') ?? '';
      configured = p.getBool('profileConfigured') ?? false;
      loggedIn = cashierId.isNotEmpty && cashierName.isNotEmpty;
      idC.text = cashierId;
      nameC.text = cashierName;
      codeC.text = storeCode;
      loading = false;
    });
  }

  Future<void> _login() async {
    if (idC.text.trim().isEmpty || nameC.text.trim().isEmpty) {
      _msg('Enter cashier ID and full name');
      return;
    }
    final p = await SharedPreferences.getInstance();
    await p.setString('cashierId', idC.text.trim());
    await p.setString('cashierName', nameC.text.trim());
    if (!configured) {
      await p.setString('storeCode', codeC.text.trim());
      await p.setBool('profileConfigured', true);
    }
    setState(() {
      cashierId = idC.text.trim();
      cashierName = nameC.text.trim();
      if (!configured) storeCode = codeC.text.trim();
      loggedIn = true;
      configured = true;
    });
  }

  void _msg(String s) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (loggedIn) {
      return DeclarationPage(
        cashierId: cashierId,
        cashierName: cashierName,
        storeCode: storeCode,
        dark: widget.dark,
        onTheme: widget.onTheme,
        onStoreCodeChanged: (newCode) => setState(() => storeCode = newCode),
        onLogout: () async {
          final p = await SharedPreferences.getInstance();
          await p.remove('cashierId');
          await p.remove('cashierName');
          setState(() => loggedIn = false);
        },
      );
    }
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                          colors: [blue, Color(0xFF0E3264)]),
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.point_of_sale, color: Colors.white, size: 38),
                        SizedBox(height: 18),
                        Text('CashMate',
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 30,
                                fontWeight: FontWeight.w900)),
                        Text('SMART BAZAR • CASH DECLARATION',
                            style: TextStyle(
                                color: Colors.white70,
                                fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 28),
                  Text(configured ? 'Cashier Login' : 'Create Cashier Profile',
                      style: const TextStyle(
                          fontSize: 22, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  const Text('Enter cashier details to continue.'),
                  const SizedBox(height: 20),
                  TextField(
                    controller: idC,
                    decoration: const InputDecoration(
                        labelText: 'Cashier ID',
                        prefixIcon: Icon(Icons.badge_outlined)),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: nameC,
                    decoration: const InputDecoration(
                        labelText: 'Cashier Full Name',
                        prefixIcon: Icon(Icons.person_outline)),
                  ),
                  if (!configured) ...[
                    const SizedBox(height: 14),
                    TextField(
                      controller: codeC,
                      decoration: const InputDecoration(
                          labelText: 'Store Code (one-time setup)',
                          prefixIcon: Icon(Icons.storefront_outlined)),
                    ),
                  ],
                  const SizedBox(height: 22),
                  FilledButton.icon(
                    onPressed: _login,
                    icon: const Icon(Icons.login),
                    label: Text(
                        configured ? 'Login' : 'Save Profile & Continue'),
                  ),
                  const SizedBox(height: 12),
                  const Text('Store: Barrackpore Smart bazar',
                      textAlign: TextAlign.center,
                      style:
                          TextStyle(color: blue, fontWeight: FontWeight.w700)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class DeclarationPage extends StatefulWidget {
  final String cashierId, cashierName, storeCode;
  final bool dark;
  final ValueChanged<bool> onTheme;
  final ValueChanged<String> onStoreCodeChanged;
  final VoidCallback onLogout;
  const DeclarationPage({
    super.key,
    required this.cashierId,
    required this.cashierName,
    required this.storeCode,
    required this.dark,
    required this.onTheme,
    required this.onStoreCodeChanged,
    required this.onLogout,
  });
  @override
  State<DeclarationPage> createState() => _DeclarationPageState();
}

class _DeclarationPageState extends State<DeclarationPage> {
  // ₹2,000 note completely removed
  static const denoms = [500, 200, 100, 50, 20, 10, 5, 2, 1];
  late final List<TextEditingController> qty =
      List.generate(denoms.length, (_) => TextEditingController());
  final pos = TextEditingController(),
      pickup = TextEditingController(),
      opening = TextEditingController(),
      loan = TextEditingController(),
      systemCash = TextEditingController(),
      noteC = TextEditingController();
  final money = NumberFormat('#,##,##0');
  String shift = DateTime.now().hour < 15 ? 'Morning' : 'Evening';
  DateTime date = DateTime.now();
  String? editingId;
  Timer? saveTimer;

  int n(TextEditingController c) => int.tryParse(c.text.trim()) ?? 0;
  int get total =>
      List.generate(denoms.length, (i) => denoms[i] * n(qty[i]))
          .fold(0, (a, b) => a + b);
  int get count =>
      List.generate(denoms.length, (i) => n(qty[i])).fold(0, (a, b) => a + b);
  int get finalCash => total - n(pickup) - n(opening) + n(loan);
  int get variance => finalCash - n(systemCash);
  String fmt(int v) => money.format(v);

  @override
  void initState() {
    super.initState();
    for (final c in [...qty, pos, pickup, opening, loan, systemCash, noteC]) {
      c.addListener(_changed);
    }
    _autoRestoreDraft();
  }

  void _changed() {
    if (mounted) setState(() {});
    _scheduleAutoSave();
  }

  void _scheduleAutoSave() {
    saveTimer?.cancel();
    saveTimer = Timer(const Duration(milliseconds: 650), _autoSave);
  }

  Map<String, dynamic> _record() {
    editingId ??= DateTime.now().microsecondsSinceEpoch.toString();
    return {
      'id': editingId!,
      'date': DateTime(date.year, date.month, date.day).toIso8601String(),
      'shift': shift,
      'storeName': storeDefault,
      'storeCode': widget.storeCode,
      'pos': pos.text,
      'cashierId': widget.cashierId,
      'cashierName': widget.cashierName,
      'quantities': qty.map((e) => e.text).toList(),
      'pickup': pickup.text,
      'opening': opening.text,
      'loan': loan.text,
      'systemCash': systemCash.text,
      'note': noteC.text.trim(),
      'total': total,
      'finalCash': finalCash,
      'notes': count,
    };
  }

  Future<void> _autoRestoreDraft() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString('cashmate_draft_${widget.cashierId}');
    if (raw == null) return;
    try {
      final r = jsonDecode(raw) as Map<String, dynamic>;
      if (r['date'] ==
          DateTime(date.year, date.month, date.day).toIso8601String()) {
        _loadRecord(r, notify: false);
      }
    } catch (_) {}
  }

  Future<void> _autoSave() async {
    final p = await SharedPreferences.getInstance();
    final r = _record();
    await p.setString('cashmate_draft_${widget.cashierId}', jsonEncode(r));
    await _persistRecord();
  }

  Future<void> _persistRecord() async {
    final p = await SharedPreferences.getInstance();
    final list = p.getStringList('declarations') ?? [];
    final r = _record();
    final id = r['id'];
    final ix = list.indexWhere((s) {
      try {
        return jsonDecode(s)['id'] == id;
      } catch (_) {
        return false;
      }
    });
    if (ix >= 0) {
      list[ix] = jsonEncode(r);
    } else {
      list.insert(0, jsonEncode(r));
    }
    await p.setStringList('declarations', list);
  }

  void _loadRecord(Map<String, dynamic> r, {bool notify = true}) {
    editingId = r['id']?.toString();
    date = DateTime.tryParse(r['date'] ?? '') ?? DateTime.now();
    shift = (r['shift'] == 'Evening') ? 'Evening' : 'Morning';
    pos.text = r['pos'] ?? '';
    final qs = (r['quantities'] as List?) ?? [];
    // Support both old 10-length (with 2000 at index 0) and new 9-length arrays
    final offset = qs.length == 10 ? 1 : 0;
    for (var i = 0; i < qty.length; i++) {
      final srcIdx = i + offset;
      qty[i].text = srcIdx < qs.length ? '${qs[srcIdx]}' : '';
    }
    pickup.text = r['pickup'] ?? '';
    opening.text = r['opening'] ?? '';
    loan.text = r['loan'] ?? '';
    systemCash.text = r['systemCash'] ?? '';
    noteC.text = r['note'] ?? '';
    if (notify) setState(() {});
  }

  Future<void> _saveNow() async {
    await _persistRecord();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Declaration saved automatically on this device')),
      );
    }
  }

  Future<void> _clear() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Clear current declaration?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Clear')),
        ],
      ),
    );
    if (ok != true) return;
    for (final c in [...qty, pos, pickup, opening, loan, systemCash, noteC]) {
      c.clear();
    }
    editingId = null;
    shift = DateTime.now().hour < 15 ? 'Morning' : 'Evening';
    setState(() {});
  }

  Future<void> _newDeclaration() async {
    await _persistRecord();
    for (final c in [...qty, pos, pickup, opening, loan, systemCash, noteC]) {
      c.clear();
    }
    editingId = null;
    date = DateTime.now();
    shift = DateTime.now().hour < 15 ? 'Morning' : 'Evening';
    setState(() {});
    _scheduleAutoSave();
  }

  Future<void> _clearAllHistory() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Clear all saved history?'),
        content:
            const Text('This will delete all saved declarations permanently.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: red),
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Delete All'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final p = await SharedPreferences.getInstance();
    await p.remove('declarations');
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('All saved history cleared')),
      );
    }
  }

  Future<Uint8List> _pdfBytes() async {
    final font =
        pw.Font.ttf(await rootBundle.load('assets/fonts/DejaVuSans.ttf'));
    final bold =
        pw.Font.ttf(await rootBundle.load('assets/fonts/DejaVuSans-Bold.ttf'));
    final doc = pw.Document(theme: pw.ThemeData.withFont(base: font, bold: bold));
    final rows = <List<String>>[];
    for (var i = 0; i < denoms.length; i++) {
      final q = n(qty[i]);
      rows.add(['₹${denoms[i]}', '$q', '₹${fmt(q * denoms[i])}']);
    }

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(24),
        theme: pw.ThemeData.withFont(base: font, bold: bold),
        build: (ctx) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            pw.Container(
              color: PdfColor.fromInt(blue.value),
              padding: const pw.EdgeInsets.all(12),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text('SMART BAZAR • CASH DECLARATION',
                          style: pw.TextStyle(
                              color: PdfColors.white,
                              fontSize: 15,
                              fontWeight: pw.FontWeight.bold)),
                      pw.Text(
                          '$storeDefault  |  Code: ${widget.storeCode.isEmpty ? "Not set" : widget.storeCode}',
                          style: const pw.TextStyle(
                              color: PdfColors.white, fontSize: 9)),
                    ],
                  ),
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      pw.Text('Date: ${DateFormat('dd/MM/yyyy').format(date)}',
                          style: pw.TextStyle(
                              color: PdfColors.white,
                              fontSize: 10,
                              fontWeight: pw.FontWeight.bold)),
                      pw.Text('Shift: $shift  |  POS: ${pos.text}',
                          style: const pw.TextStyle(
                              color: PdfColors.white, fontSize: 9)),
                    ],
                  ),
                ],
              ),
            ),
            pw.SizedBox(height: 8),
            pw.Container(
              padding: const pw.EdgeInsets.all(8),
              decoration: pw.BoxDecoration(
                  color: PdfColor.fromInt(paleBlue.value),
                  border: pw.Border.all(color: PdfColors.grey400)),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text('Cashier: ${widget.cashierName}',
                      style: pw.TextStyle(
                          fontSize: 10, fontWeight: pw.FontWeight.bold)),
                  pw.Text('Cashier ID: ${widget.cashierId}',
                      style: pw.TextStyle(
                          fontSize: 10, fontWeight: pw.FontWeight.bold)),
                ],
              ),
            ),
            pw.SizedBox(height: 12),
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                    children: [
                      pw.Text('1. CASH DENOMINATION DETAILS',
                          style: pw.TextStyle(
                              fontSize: 10, fontWeight: pw.FontWeight.bold)),
                      pw.SizedBox(height: 4),
                      pw.Table.fromTextArray(
                        headers: ['Note / Coin', 'Qty', 'Amount'],
                        data: rows,
                        headerStyle: pw.TextStyle(
                            fontSize: 9, fontWeight: pw.FontWeight.bold),
                        cellStyle: const pw.TextStyle(fontSize: 9),
                        border: pw.TableBorder.all(color: PdfColors.grey400),
                        cellPadding: const pw.EdgeInsets.all(5),
                      ),
                      pw.SizedBox(height: 6),
                      pw.Text('Total notes / coins: $count',
                          style: const pw.TextStyle(fontSize: 9)),
                      pw.Text('TOTAL CASH: ₹${fmt(total)}',
                          style: pw.TextStyle(
                              fontSize: 11, fontWeight: pw.FontWeight.bold)),
                    ],
                  ),
                ),
                pw.SizedBox(width: 12),
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                    children: [
                      pw.Text('2. CASH RECONCILIATION',
                          style: pw.TextStyle(
                              fontSize: 10, fontWeight: pw.FontWeight.bold)),
                      pw.SizedBox(height: 4),
                      pw.Table.fromTextArray(
                        headers: ['Particulars', 'Amount'],
                        data: [
                          ['System Cash', '₹${fmt(n(systemCash))}'],
                          ['Cash counted', '₹${fmt(total)}'],
                          ['Pick-up (-)', '₹${fmt(n(pickup))}'],
                          ['Opening Float (-)', '₹${fmt(n(opening))}'],
                          ['Loan (+)', '₹${fmt(n(loan))}'],
                          ['FINAL CASH IN HAND', '₹${fmt(finalCash)}'],
                          [
                            'Difference vs System',
                            '${variance >= 0 ? '+' : ''}₹${fmt(variance)} (${variance == 0 ? 'MATCHED' : variance < 0 ? 'SHORT' : 'EXCESS'})'
                          ],
                        ],
                        headerStyle: pw.TextStyle(
                            fontSize: 9, fontWeight: pw.FontWeight.bold),
                        cellStyle: const pw.TextStyle(fontSize: 9),
                        border: pw.TableBorder.all(color: PdfColors.grey400),
                        cellPadding: const pw.EdgeInsets.all(5),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (noteC.text.trim().isNotEmpty) ...[
              pw.SizedBox(height: 12),
              pw.Container(
                padding: const pw.EdgeInsets.all(8),
                decoration: pw.BoxDecoration(
                    color: PdfColor.fromInt(paleBlue.value),
                    border: pw.Border.all(color: PdfColors.grey400)),
                child: pw.Text('Note: ${noteC.text.trim()}',
                    style: const pw.TextStyle(fontSize: 9.5)),
              ),
            ],
            pw.Spacer(),
            pw.Text(
                'Declaration: The above cash details have been entered by the cashier named above.',
                style: const pw.TextStyle(fontSize: 9)),
            pw.SizedBox(height: 28),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text('Cashier Signature: __________________',
                    style: const pw.TextStyle(fontSize: 10)),
                pw.Text('Supervisor Signature: __________________',
                    style: const pw.TextStyle(fontSize: 10)),
              ],
            ),
            pw.SizedBox(height: 10),
            pw.Align(
              alignment: pw.Alignment.center,
              child: pw.Text('CashMate • $storeDefault',
                  style: const pw.TextStyle(color: PdfColors.grey, fontSize: 8)),
            ),
          ],
        ),
      ),
    );
    return doc.save();
  }

  Future<void> _pdf({bool share = false}) async {
    await _persistRecord();
    final bytes = await _pdfBytes();
    if (share) {
      await Printing.sharePdf(
          bytes: bytes,
          filename:
              'CashMate_${DateFormat('yyyyMMdd').format(date)}_${pos.text}.pdf');
    } else {
      await Printing.layoutPdf(onLayout: (_) => bytes);
    }
  }

  Future<void> _history() async {
    final p = await SharedPreferences.getInstance();
    List<String> all = p.getStringList('declarations') ?? [];
    final selected = <String>{};
    if (!mounted) return;
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => SafeArea(
          child: SizedBox(
            height: MediaQuery.of(ctx).size.height * .85,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 10, 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          selected.isEmpty
                              ? 'Saved Declarations • Edit'
                              : '${selected.length} selected',
                          style: const TextStyle(
                              fontSize: 19, fontWeight: FontWeight.bold),
                        ),
                      ),
                      if (selected.isNotEmpty)
                        IconButton(
                          tooltip: 'Delete selected',
                          icon: const Icon(Icons.delete_rounded, color: red),
                          onPressed: () async {
                            all.removeWhere((s) {
                              try {
                                return selected.contains(jsonDecode(s)['id']);
                              } catch (_) {
                                return false;
                              }
                            });
                            await p.setStringList('declarations', all);
                            setSheet(() => selected.clear());
                          },
                        ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: all.isEmpty
                      ? const Center(child: Text('No saved records yet'))
                      : ListView.builder(
                          itemCount: all.length,
                          itemBuilder: (c, i) {
                            final r = jsonDecode(all[i]) as Map<String, dynamic>;
                            final id = r['id']?.toString() ?? '$i';
                            final d = DateTime.tryParse(r['date'] ?? '') ??
                                DateTime.now();
                            final checked = selected.contains(id);
                            return ListTile(
                              leading: Checkbox(
                                value: checked,
                                onChanged: (v) => setSheet(() {
                                  if (v == true) {
                                    selected.add(id);
                                  } else {
                                    selected.remove(id);
                                  }
                                }),
                              ),
                              title: Text('${r['storeName']} • POS ${r['pos']}'),
                              subtitle: Text(
                                  '${DateFormat('dd MMM yyyy').format(d)} • ${r['cashierName']} • ${r['shift']}${(r['note'] ?? '').toString().isNotEmpty ? '\nNote: ${r['note']}' : ''}'),
                              trailing: Text(
                                  '₹${fmt((r['finalCash'] ?? 0) as int)}',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold, color: blue)),
                              onTap: () {
                                _loadRecord(r);
                                Navigator.pop(ctx);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                      content: Text(
                                          'Record loaded. Changes will auto-save.')),
                                );
                              },
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  int _sumRecords(List> records) =>
      records.fold(0, (s, r) => s + ((r['finalCash'] ?? 0) as int));

  Future<void> _analytics() async {
    final p = await SharedPreferences.getInstance();
    final all = (p.getStringList('declarations') ?? [])
        .map((s) => jsonDecode(s) as Map<String, dynamic>)
        .toList();
    if (!mounted) return;
    DateTime selected = DateTime.now();
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          final month = all.where((r) {
            final d = DateTime.tryParse(r['date'] ?? '');
            return d != null &&
                d.year == selected.year &&
                d.month == selected.month;
          }).toList();
          final weekStart =
              selected.subtract(Duration(days: selected.weekday - 1));
          final week = all.where((r) {
            final d = DateTime.tryParse(r['date'] ?? '');
            return d != null &&
                !d.isBefore(
                    DateTime(weekStart.year, weekStart.month, weekStart.day)) &&
                d.isBefore(DateTime(
                    weekStart.year, weekStart.month, weekStart.day + 7));
          }).toList();
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: SizedBox(
                height: MediaQuery.of(ctx).size.height * .72,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text('Cash Analysis',
                        style: TextStyle(
                            fontSize: 21, fontWeight: FontWeight.w900)),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                            child: Text(DateFormat('MMMM yyyy').format(selected),
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold))),
                        IconButton(
                            onPressed: () => setSheet(() => selected =
                                DateTime(selected.year, selected.month - 1, 1)),
                            icon: const Icon(Icons.chevron_left)),
                        IconButton(
                            onPressed: () => setSheet(() => selected =
                                DateTime(selected.year, selected.month + 1, 1)),
                            icon: const Icon(Icons.chevron_right)),
                      ],
                    ),
                    _metric('Monthly cash total', _sumRecords(month), month.length),
                    const SizedBox(height: 12),
                    Text(
                        'Current week (${DateFormat('dd MMM').format(weekStart)} – ${DateFormat('dd MMM').format(weekStart.add(const Duration(days: 6)))})',
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    _metric('Weekly cash total', _sumRecords(week), week.length),
                    const SizedBox(height: 12),
                    const Text('Daily breakdown',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                    Expanded(
                      child: ListView.builder(
                        itemCount: month.length,
                        itemBuilder: (c, i) {
                          final r = month[i];
                          final d = DateTime.tryParse(r['date'] ?? '') ?? selected;
                          return ListTile(
                            dense: true,
                            title: Text(DateFormat('EEE, dd MMM').format(d)),
                            subtitle: Text('POS ${r['pos']} • ${r['shift']}'),
                            trailing: Text(
                                '₹${fmt((r['finalCash'] ?? 0) as int)}'),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _openSettings() async {
    final codeC = TextEditingController(text: widget.storeCode);
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
              18, 18, 18, 18 + MediaQuery.of(ctx).viewInsets.bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Settings',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
              const SizedBox(height: 10),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Dark Mode'),
                value: widget.dark,
                onChanged: (v) {
                  widget.onTheme(v);
                  Navigator.pop(ctx);
                },
              ),
              const SizedBox(height: 8),
              TextField(
                controller: codeC,
                decoration: const InputDecoration(
                    labelText: 'Store Code',
                    prefixIcon: Icon(Icons.storefront_outlined)),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () async {
                  final p = await SharedPreferences.getInstance();
                  await p.setString('storeCode', codeC.text.trim());
                  widget.onStoreCodeChanged(codeC.text.trim());
                  if (ctx.mounted) Navigator.pop(ctx);
                },
                child: const Text('Save Store Code'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openHelp() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => HelpSupportPage(
          cashierName: widget.cashierName,
          cashierId: widget.cashierId,
          storeCode: widget.storeCode,
        ),
      ),
    );
  }

  Widget _metric(String label, int amount, int records) => Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
            color: paleBlue, borderRadius: BorderRadius.circular(16)),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      style: const TextStyle(
                          fontWeight: FontWeight.w700, color: blue)),
                  Text('$records declarations',
                      style:
                          const TextStyle(fontSize: 12, color: Colors.black54)),
                ],
              ),
            ),
            Text('₹${fmt(amount)}',
                style: const TextStyle(
                    fontSize: 21, fontWeight: FontWeight.w900, color: blue)),
          ],
        ),
      );

  Widget section(String title, Widget child) => Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(19),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withOpacity(.035),
                blurRadius: 12,
                offset: const Offset(0, 4))
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title,
                style: const TextStyle(
                    fontWeight: FontWeight.w900, fontSize: 17, color: blue)),
            const SizedBox(height: 14),
            child,
          ],
        ),
      );

  Widget field(String label, TextEditingController c, {bool numeric = false}) =>
      TextField(
        controller: c,
        keyboardType: numeric ? TextInputType.number : TextInputType.text,
        inputFormatters: numeric ? [FilteringTextInputFormatter.digitsOnly] : null,
        decoration: InputDecoration(labelText: label),
      );

  @override
  void dispose() {
    saveTimer?.cancel();
    for (final c in [...qty, pos, pickup, opening, loan, systemCash, noteC]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('CashMate',
              style: TextStyle(fontWeight: FontWeight.w900)),
          actions: [
            IconButton(
                tooltip: 'History / Edit',
                onPressed: _history,
                icon: const Icon(Icons.history)),
            IconButton(
                tooltip: 'Clear current',
                onPressed: _clear,
                icon: const Icon(Icons.cleaning_services_outlined)),
            IconButton(
                tooltip: 'Settings',
                onPressed: _openSettings,
                icon: const Icon(Icons.settings_outlined)),
          ],
        ),
        drawer: Drawer(
          child: SafeArea(
            child: Column(
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  color: blue,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.point_of_sale,
                          color: Colors.white, size: 34),
                      const SizedBox(height: 10),
                      Text(widget.cashierName,
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 17,
                              fontWeight: FontWeight.bold)),
                      Text(
                          'ID ${widget.cashierId} • $storeDefault',
                          style: const TextStyle(
                              color: Colors.white70, fontSize: 12)),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.add_box_outlined),
                        title: const Text('New Declaration'),
                        onTap: () {
                          Navigator.pop(context);
                          _newDeclaration();
                        },
                      ),
                      ListTile(
                        leading: const Icon(Icons.history),
                        title: const Text('Saved Declarations'),
                        onTap: () {
                          Navigator.pop(context);
                          _history();
                        },
                      ),
                      ListTile(
                        leading: const Icon(Icons.bar_chart),
                        title: const Text('Cash Analysis'),
                        onTap: () {
                          Navigator.pop(context);
                          _analytics();
                        },
                      ),
                      ListTile(
                        leading: const Icon(Icons.settings_outlined),
                        title: const Text('Settings'),
                        onTap: () {
                          Navigator.pop(context);
                          _openSettings();
                        },
                      ),
                      ListTile(
                        leading: const Icon(Icons.cleaning_services_outlined),
                        title: const Text('Clear Current Draft'),
                        onTap: () {
                          Navigator.pop(context);
                          _clear();
                        },
                      ),
                      ListTile(
                        leading: const Icon(Icons.delete_forever_outlined,
                            color: red),
                        title: const Text('Clear All History',
                            style: TextStyle(color: red)),
                        onTap: () {
                          Navigator.pop(context);
                          _clearAllHistory();
                        },
                      ),
                      const Divider(),
                      ListTile(
                        leading: const Icon(Icons.help_outline),
                        title: const Text('Help & Support'),
                        onTap: () {
                          Navigator.pop(context);
                          _openHelp();
                        },
                      ),
                      ListTile(
                        leading: const Icon(Icons.logout),
                        title: const Text('Logout'),
                        onTap: () {
                          Navigator.pop(context);
                          widget.onLogout();
                        },
                      ),
                    ],
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.all(12),
                  child: Text('CashMate • v1.2.0',
                      style: TextStyle(color: Colors.grey, fontSize: 12)),
                ),
              ],
            ),
          ),
        ),
        body: ListView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(15, 10, 15, 28),
          children: [
            Container(
              padding: const EdgeInsets.all(21),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [blue, Color(0xFF0B3267)]),
                borderRadius: BorderRadius.circular(22),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('SMART BAZAR',
                      style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                          fontSize: 22)),
                  const SizedBox(height: 4),
                  const Text('CASH DECLARATION',
                      style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 16)),
                  Text('${widget.cashierName}  •  ID ${widget.cashierId}',
                      style: const TextStyle(color: Colors.white70)),
                ],
              ),
            ),
            const SizedBox(height: 14),
            section(
              'Store & Shift Details',
              Column(
                children: [
                  _infoRow('Store', storeDefault),
                  _infoRow('Store Code',
                      widget.storeCode.isEmpty ? 'Not set' : widget.storeCode),
                  _infoRow('Cashier', widget.cashierName),
                  _infoRow('Cashier ID', widget.cashierId),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(child: field('POS No.', pos, numeric: true)),
                      const SizedBox(width: 10),
                      Expanded(
                        child: InputDecorator(
                          decoration: const InputDecoration(labelText: 'Date'),
                          child: Text(DateFormat('dd/MM/yyyy').format(date)),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    value: shift,
                    decoration: const InputDecoration(labelText: 'Shift'),
                    items: const ['Morning', 'Evening']
                        .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => shift = v);
                      _scheduleAutoSave();
                    },
                  ),
                ],
              ),
            ),
            section(
              'System Cash • Enter Before Counting',
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                      'Enter the system / expected cash first. The app will compare it with the counted cash.',
                      style: TextStyle(color: Colors.black54, fontSize: 12)),
                  const SizedBox(height: 10),
                  TextField(
                    controller: systemCash,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    style: const TextStyle(
                        fontSize: 22, fontWeight: FontWeight.w800, color: blue),
                    decoration: const InputDecoration(
                        prefixText: '₹ ',
                        labelText: 'System Cash / Expected Cash'),
                  ),
                ],
              ),
            ),
            section(
              'Cash Denomination',
              Column(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 12),
                    decoration: BoxDecoration(
                        color: paleBlue,
                        borderRadius: BorderRadius.circular(12)),
                    child: const Row(
                      children: [
                        Expanded(
                            flex: 3,
                            child: Text('NOTE / COIN',
                                style: TextStyle(
                                    fontWeight: FontWeight.w900, color: blue))),
                        Expanded(
                            flex: 5,
                            child: Text('QUANTITY',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                    fontWeight: FontWeight.w900, color: blue))),
                        Expanded(
                            flex: 3,
                            child: Text('AMOUNT',
                                textAlign: TextAlign.end,
                                style: TextStyle(
                                    fontWeight: FontWeight.w900, color: blue))),
                      ],
                    ),
                  ),
                  ...List.generate(denoms.length, (i) {
                    final q = n(qty[i]);
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        children: [
                          Expanded(
                            flex: 3,
                            child: Text('₹${denoms[i]}${i >= 6 ? ' coin' : ''}',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w800, fontSize: 14)),
                          ),
                          Expanded(
                            flex: 5,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                _qtyButton(
                                    Icons.remove,
                                    () => qty[i].text =
                                        '${(q - 1).clamp(0, 999999)}'),
                                const SizedBox(width: 5),
                                SizedBox(
                                  width: 76,
                                  height: 52,
                                  child: TextField(
                                    controller: qty[i],
                                    keyboardType: TextInputType.number,
                                    inputFormatters: [
                                      FilteringTextInputFormatter.digitsOnly
                                    ],
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                        fontSize: 19,
                                        fontWeight: FontWeight.w800),
                                    decoration: InputDecoration(
                                      hintText: '0',
                                      isDense: true,
                                      contentPadding:
                                          const EdgeInsets.symmetric(
                                              vertical: 13, horizontal: 3),
                                      filled: true,
                                      fillColor:
                                          Theme.of(context).colorScheme.surface,
                                      border: OutlineInputBorder(
                                          borderRadius:
                                              BorderRadius.circular(12)),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 5),
                                _qtyButton(Icons.add,
                                    () => qty[i].text = '${q + 1}'),
                              ],
                            ),
                          ),
                          Expanded(
                            flex: 3,
                            child: Text('₹${fmt(q * denoms[i])}',
                                textAlign: TextAlign.end,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 13,
                                    color: blue)),
                          ),
                        ],
                      ),
                    );
                  }),
                  const Divider(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('TOTAL CASH',
                          style: TextStyle(
                              fontWeight: FontWeight.w900, fontSize: 17)),
                      Text('₹${fmt(total)}',
                          style: const TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 20,
                              color: blue)),
                    ],
                  ),
                  Text('$count notes / coins',
                      style:
                          const TextStyle(color: Colors.black54, fontSize: 12)),
                ],
              ),
            ),
            section(
              'Cash Adjustments',
              Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                          child: field('Pick-up (-)', pickup, numeric: true)),
                      const SizedBox(width: 10),
                      Expanded(
                          child: field('Opening Float (-)', opening,
                              numeric: true)),
                    ],
                  ),
                  const SizedBox(height: 10),
                  field('Loan (+) • Added to cash', loan, numeric: true),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.all(19),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [red, Color(0xFFB9141A)]),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('FINAL CASH IN HAND',
                      style: TextStyle(
                          color: Colors.white70,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1)),
                  Text('₹${fmt(finalCash)}',
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 32,
                          fontWeight: FontWeight.w900)),
                  const SizedBox(height: 8),
                  Text('System cash: ₹${fmt(n(systemCash))}',
                      style: const TextStyle(color: Colors.white)),
                  Text(
                      'Difference: ${variance >= 0 ? '+' : ''}₹${fmt(variance)}  •  ${variance == 0 ? 'MATCHED' : variance < 0 ? 'SHORT' : 'EXCESS'}',
                      style: const TextStyle(
                          color: Colors.white, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 6),
                  const Text('Counted cash − Pick-up − Opening Float + Loan',
                      style: TextStyle(color: Colors.white70, fontSize: 12)),
                ],
              ),
            ),
            const SizedBox(height: 12),
            // Compact Additional Note Box
            TextField(
              controller: noteC,
              maxLength: 100,
              decoration: const InputDecoration(
                labelText: 'Additional Note (Optional)',
                hintText: 'e.g. ₹10 coin shortage, handed to supervisor',
                prefixIcon: Icon(Icons.edit_note_rounded),
                isDense: true,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _saveNow,
                    icon: const Icon(Icons.cloud_done_outlined),
                    label: const Text('Save Now'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _pdf(share: true),
                    icon: const Icon(Icons.share),
                    label: const Text('Share Full Slip'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 9),
            OutlinedButton.icon(
              onPressed: () => _pdf(),
              icon: const Icon(Icons.picture_as_pdf),
              label: const Text('Full PDF / Print'),
            ),
            const SizedBox(height: 12),
            const Center(
              child: Text('Auto-save enabled • CashMate',
                  style: TextStyle(color: Colors.grey, fontSize: 11)),
            ),
          ],
        ),
        bottomNavigationBar: SafeArea(
          child: Container(
            padding: const EdgeInsets.fromLTRB(15, 10, 15, 10),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              boxShadow: [
                BoxShadow(
                    color: Colors.black.withOpacity(.08),
                    blurRadius: 12,
                    offset: const Offset(0, -3))
              ],
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('₹${fmt(finalCash)}',
                          style: const TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w900,
                              color: blue)),
                      Text('$count notes / coins',
                          style: Theme.of(context).textTheme.labelSmall),
                    ],
                  ),
                ),
                FilledButton.icon(
                  onPressed: () => _pdf(share: true),
                  icon: const Icon(Icons.ios_share),
                  label: const Text('Generate Slip'),
                ),
              ],
            ),
          ),
        ),
      );

  Widget _infoRow(String a, String b) => Padding(
        padding: const EdgeInsets.only(bottom: 5),
        child: Row(
          children: [
            Expanded(
                child: Text(a, style: const TextStyle(color: Colors.black54))),
            Expanded(
                child: Text(b,
                    style: const TextStyle(fontWeight: FontWeight.w700))),
          ],
        ),
      );

  Widget _qtyButton(IconData icon, VoidCallback action) => SizedBox(
        width: 34,
        height: 42,
        child: IconButton(
          onPressed: action,
          padding: EdgeInsets.zero,
          icon: Icon(icon, color: blue, size: 24),
        ),
      );
}

class HelpSupportPage extends StatelessWidget {
  final String cashierName, cashierId, storeCode;
  const HelpSupportPage({
    super.key,
    required this.cashierName,
    required this.cashierId,
    required this.storeCode,
  });

  Future<void> _sendEmail() async {
    final uri = Uri(
      scheme: 'mailto',
      path: 'ganeshkumar200475@gmail.com',
      queryParameters: {
        'subject': '[CashMate Support] $cashierName ($cashierId)',
        'body':
            'Store: $storeDefault ($storeCode)\nCashier: $cashierName ($cashierId)\n\n',
      },
    );
    await launchUrl(uri);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Help & Support')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('Email Support',
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  const Text('ganeshkumar200475@gmail.com'),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: _sendEmail,
                    icon: const Icon(Icons.email_outlined),
                    label: const Text('Send Email'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Text('Helpful Tips & App Guide',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          const ListTile(
            leading: Icon(Icons.menu),
            title: Text('3-Line Menu (Top-Left)'),
            subtitle: Text(
                'Open it for New Declaration, Saved Declarations, Cash Analysis, Settings, Clear All History, Help & Support, and Logout.'),
          ),
          const ListTile(
            leading: Icon(Icons.history),
            title: Text('Saved Declarations & Bulk Delete'),
            subtitle: Text(
                'Tap any saved slip to load & edit it. Check the boxes to delete multiple records at once.'),
          ),
          const ListTile(
            leading: Icon(Icons.cleaning_services_outlined),
            title: Text('Clear Current Draft'),
            subtitle: Text(
                'Resets all numbers on the dashboard without deleting your saved history.'),
          ),
          const ListTile(
            leading: Icon(Icons.edit_note),
            title: Text('Additional Note (Optional)'),
            subtitle: Text(
                'Add a short remark (up to 100 chars) below Final Cash in Hand. It prints right on the 1-page PDF slip.'),
          ),
          const ListTile(
            leading: Icon(Icons.picture_as_pdf_outlined),
            title: Text('Generate Slip / Full PDF'),
            subtitle: Text(
                'Saves the record automatically and exports a clean 1-page PDF with ₹ symbol support.'),
          ),
        ],
      ),
    );
  }
}
