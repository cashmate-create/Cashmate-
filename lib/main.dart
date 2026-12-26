import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const CashMateApp());
}

// ============================================================================
// THEME & BRAND AUTO-DETECTION
// ============================================================================

class BrandThemeHelper {
  static Color detectColor(String storeName) {
    final s = storeName.toLowerCase().trim();
    if (s.contains('smart bazar') || s.contains('smart bazaar')) {
      return const Color(0xFF154C79); // Smart Bazar Blue
    } else if (s.contains('reliance') || s.contains('fresh') || s.contains('trends')) {
      return const Color(0xFFD92323); // Reliance Red
    } else if (s.contains('dmart') || s.contains('d-mart')) {
      return const Color(0xFF0D8040); // DMart Green
    } else if (s.contains('spencer') || s.contains('more')) {
      return const Color(0xFFE65100); // Retail Orange
    } else if (s.contains('tata') || s.contains('star') || s.contains('croma')) {
      return const Color(0xFF2B3075); // Tata Indigo
    }
    return const Color(0xFF154C79); // Default Professional Blue
  }

  static const List<Color> presetColors = [
    Color(0xFF154C79), // Smart Bazar Blue
    Color(0xFFD92323), // Reliance Red
    Color(0xFF0D8040), // DMart Green
    Color(0xFFE65100), // Sunset Orange
    Color(0xFF2B3075), // Indigo Navy
    Color(0xFF00796B), // Teal Mint
    Color(0xFF6A1B9A), // Royal Violet
    Color(0xFF880E4F), // Burgundy
    Color(0xFF37474F), // Steel Dark
    Color(0xFF4E342E), // Classic Brown
  ];
}

// ============================================================================
// DATA MODEL
// ============================================================================

class CashDeclaration {
  final String id;
  final DateTime date;
  final String storeName;
  final String storeCode;
  final String cashierName;
  final String cashierId;
  final String shift;
  final String posNo;
  final Map<int, int> counts;
  final int systemCash;
  final int pickup;
  final int openingFloat;
  final int loan;
  final String note;

  CashDeclaration({
    required this.id,
    required this.date,
    required this.storeName,
    required this.storeCode,
    required this.cashierName,
    required this.cashierId,
    required this.shift,
    required this.posNo,
    required this.counts,
    required this.systemCash,
    required this.pickup,
    required this.openingFloat,
    required this.loan,
    required this.note,
  });

  int get totalNotes => counts.values.fold(0, (a, b) => a + b);
  int get totalCounted =>
      counts.entries.fold(0, (sum, e) => sum + (e.key * e.value));
  int get finalCashInHand => totalCounted;
  int get difference => totalCounted - systemCash;

  Map<String, dynamic> toJson() => {
        'id': id,
        'date': date.toIso8601String(),
        'storeName': storeName,
        'storeCode': storeCode,
        'cashierName': cashierName,
        'cashierId': cashierId,
        'shift': shift,
        'posNo': posNo,
        'counts': counts.map((k, v) => MapEntry(k.toString(), v)),
        'systemCash': systemCash,
        'pickup': pickup,
        'openingFloat': openingFloat,
        'loan': loan,
        'note': note,
      };

  factory CashDeclaration.fromJson(Map<String, dynamic> json) {
    final rawCounts = (json['counts'] as Map<String, dynamic>? ?? {});
    final filteredCounts = <int, int>{};
    rawCounts.forEach((k, v) {
      final denom = int.tryParse(k);
      if (denom != null && denom != 2000) {
        filteredCounts[denom] = (v as num).toInt();
      }
    });
    return CashDeclaration(
      id: json['id'] ?? DateTime.now().millisecondsSinceEpoch.toString(),
      date: DateTime.tryParse(json['date'] ?? '') ?? DateTime.now(),
      storeName: json['storeName'] ?? '',
      storeCode: json['storeCode'] ?? '',
      cashierName: json['cashierName'] ?? '',
      cashierId: json['cashierId'] ?? '',
      shift: json['shift'] ?? 'Morning',
      posNo: json['posNo'] ?? 'POS-01',
      counts: filteredCounts,
      systemCash: (json['systemCash'] as num?)?.toInt() ?? 0,
      pickup: (json['pickup'] as num?)?.toInt() ?? 0,
      openingFloat: (json['openingFloat'] as num?)?.toInt() ?? 0,
      loan: (json['loan'] as num?)?.toInt() ?? 0,
      note: json['note'] ?? '',
    );
  }
}

// ============================================================================
// APP STATE & ROOT
// ============================================================================

class CashMateApp extends StatefulWidget {
  const CashMateApp({super.key});

  @override
  State<CashMateApp> createState() => _CashMateAppState();
}

class _CashMateAppState extends State<CashMateApp> {
  bool _loading = true;
  bool _darkMode = false;
  bool _autoBrandTheme = true;
  bool _hapticEnabled = true;
  Color _manualColor = const Color(0xFF154C79);

  String _cashierId = '';
  String _cashierName = '';
  String _storeName = '';
  String _storeCode = '';
  String _defaultShift = 'Evening';
  String _defaultPos = 'POS-01';

  List<CashDeclaration> _history = [];

  @override
  void initState() {
    super.initState();
    _loadPrefs();
  }

  Future<void> _loadPrefs() async {
    final p = await SharedPreferences.getInstance();
    final historyRaw = p.getStringList('cm_history') ?? [];
    setState(() {
      _darkMode = p.getBool('cm_darkMode') ?? false;
      _autoBrandTheme = p.getBool('cm_autoBrandTheme') ?? true;
      _hapticEnabled = p.getBool('cm_haptic') ?? true;
      final savedColor = p.getInt('cm_manualColor');
      if (savedColor != null) _manualColor = Color(savedColor);
      _cashierId = p.getString('cm_cashierId') ?? '';
      _cashierName = p.getString('cm_cashierName') ?? '';
      _storeName = p.getString('cm_storeName') ?? '';
      _storeCode = p.getString('cm_storeCode') ?? '';
      _defaultShift = p.getString('cm_defaultShift') ?? 'Evening';
      _defaultPos = p.getString('cm_defaultPos') ?? 'POS-01';
      _history = historyRaw
          .map((e) => CashDeclaration.fromJson(jsonDecode(e)))
          .toList()
        ..sort((a, b) => b.date.compareTo(a.date));
      _loading = false;
    });
  }

  Future<void> _savePrefs() async {
    final p = await SharedPreferences.getInstance();
    await p.setBool('cm_darkMode', _darkMode);
    await p.setBool('cm_autoBrandTheme', _autoBrandTheme);
    await p.setBool('cm_haptic', _hapticEnabled);
    await p.setInt('cm_manualColor', _manualColor.value);
    await p.setString('cm_cashierId', _cashierId);
    await p.setString('cm_cashierName', _cashierName);
    await p.setString('cm_storeName', _storeName);
    await p.setString('cm_storeCode', _storeCode);
    await p.setString('cm_defaultShift', _defaultShift);
    await p.setString('cm_defaultPos', _defaultPos);
    await p.setStringList(
        'cm_history', _history.map((e) => jsonEncode(e.toJson())).toList());
  }

  Color get _activeSeedColor =>
      _autoBrandTheme ? BrandThemeHelper.detectColor(_storeName) : _manualColor;

  void _updateProfile({
    String? cashierId,
    String? cashierName,
    String? storeName,
    String? storeCode,
    String? defaultShift,
    String? defaultPos,
  }) {
    setState(() {
      if (cashierId != null) _cashierId = cashierId;
      if (cashierName != null) _cashierName = cashierName;
      if (storeName != null) _storeName = storeName;
      if (storeCode != null) _storeCode = storeCode;
      if (defaultShift != null) _defaultShift = defaultShift;
      if (defaultPos != null) _defaultPos = defaultPos;
    });
    _savePrefs();
  }

  void _updateTheme({bool? darkMode, bool? autoBrand, Color? manualColor}) {
    setState(() {
      if (darkMode != null) _darkMode = darkMode;
      if (autoBrand != null) _autoBrandTheme = autoBrand;
      if (manualColor != null) _manualColor = manualColor;
    });
    _savePrefs();
  }

  void _updateHaptic(bool haptic) {
    setState(() => _hapticEnabled = haptic);
    _savePrefs();
  }

  void _saveDeclaration(CashDeclaration decl) {
    setState(() {
      final idx = _history.indexWhere((e) => e.id == decl.id);
      if (idx >= 0) {
        _history[idx] = decl;
      } else {
        _history.insert(0, decl);
      }
      _history.sort((a, b) => b.date.compareTo(a.date));
    });
    _savePrefs();
  }

  void _deleteDeclarations(Set<String> ids) {
    setState(() {
      _history.removeWhere((e) => ids.contains(e.id));
    });
    _savePrefs();
  }

  void _clearAllHistory() {
    setState(() => _history.clear());
    _savePrefs();
  }

  void _logout() {
    setState(() {
      _cashierId = '';
      _cashierName = '';
      _storeName = '';
      _storeCode = '';
    });
    _savePrefs();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Scaffold(body: Center(child: CircularProgressIndicator())),
      );
    }

    final seed = _activeSeedColor;
    final lightTheme = ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(seedColor: seed, brightness: Brightness.light),
      scaffoldBackgroundColor: const Color(0xFFF3F6FA),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      ),
    );

    final darkTheme = ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(seedColor: seed, brightness: Brightness.dark),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      ),
    );

    Widget startScreen;
    if (_cashierId.isEmpty || _cashierName.isEmpty) {
      startScreen = CashierLoginScreen(
        onNext: (id, name) => _updateProfile(cashierId: id, cashierName: name),
      );
    } else if (_storeName.isEmpty || _storeCode.isEmpty) {
      startScreen = StoreSetupScreen(
        initialStoreName: _storeName,
        initialStoreCode: _storeCode,
        initialShift: _defaultShift,
        initialPos: _defaultPos,
        onComplete: (storeName, storeCode, shift, pos) => _updateProfile(
          storeName: storeName,
          storeCode: storeCode,
          defaultShift: shift,
          defaultPos: pos,
        ),
      );
    } else {
      startScreen = DashboardScreen(
        storeName: _storeName,
        storeCode: _storeCode,
        cashierName: _cashierName,
        cashierId: _cashierId,
        defaultShift: _defaultShift,
        defaultPos: _defaultPos,
        hapticEnabled: _hapticEnabled,
        darkMode: _darkMode,
        autoBrandTheme: _autoBrandTheme,
        accentColor: seed,
        history: _history,
        onSaveDeclaration: _saveDeclaration,
        onDeleteDeclarations: _deleteDeclarations,
        onClearAllHistory: _clearAllHistory,
        onUpdateProfile: _updateProfile,
        onUpdateTheme: _updateTheme,
        onUpdateHaptic: _updateHaptic,
        onLogout: _logout,
      );
    }

    return MaterialApp(
      title: 'CashMate: Cash Declaration',
      debugShowCheckedModeBanner: false,
      theme: lightTheme,
      darkTheme: darkTheme,
      themeMode: _darkMode ? ThemeMode.dark : ThemeMode.light,
      home: startScreen,
    );
  }
}

// ============================================================================
// SCREEN 1: CASHIER LOGIN
// ============================================================================

class CashierLoginScreen extends StatefulWidget {
  final void Function(String id, String name) onNext;
  const CashierLoginScreen({super.key, required this.onNext});

  @override
  State<CashierLoginScreen> createState() => _CashierLoginScreenState();
}

class _CashierLoginScreenState extends State<CashierLoginScreen> {
  final _idCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();

  void _continue() {
    if (_idCtrl.text.trim().isEmpty || _nameCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter Cashier ID and Full Name')),
      );
      return;
    }
    widget.onNext(_idCtrl.text.trim(), _nameCtrl.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final subColor = Theme.of(context).textTheme.bodyMedium?.color?.withOpacity(0.7);
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 28),
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [primary, primary.withOpacity(0.78)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.point_of_sale_rounded, color: Colors.white, size: 42),
                    SizedBox(height: 16),
                    Text(
                      'CashMate',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 30,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'CASH DECLARATION',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 13,
                        letterSpacing: 1.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 32),
              const Text(
                'Cashier Login',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              Text('Enter cashier details to continue.', style: TextStyle(color: subColor)),
              const SizedBox(height: 24),
              TextField(
                controller: _idCtrl,
                decoration: const InputDecoration(
                  labelText: 'Cashier ID',
                  prefixIcon: Icon(Icons.badge_outlined),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _nameCtrl,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Cashier Full Name',
                  prefixIcon: Icon(Icons.person_outline),
                ),
              ),
              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: _continue,
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                icon: const Icon(Icons.arrow_forward_rounded),
                label: const Text('Continue', style: TextStyle(fontSize: 16)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// SCREEN 2: STORE SETUP
// ============================================================================

class StoreSetupScreen extends StatefulWidget {
  final String initialStoreName;
  final String initialStoreCode;
  final String initialShift;
  final String initialPos;
  final void Function(String storeName, String storeCode, String shift, String pos) onComplete;

  const StoreSetupScreen({
    super.key,
    required this.initialStoreName,
    required this.initialStoreCode,
    required this.initialShift,
    required this.initialPos,
    required this.onComplete,
  });

  @override
  State<StoreSetupScreen> createState() => _StoreSetupScreenState();
}

class _StoreSetupScreenState extends State<StoreSetupScreen> {
  late TextEditingController _storeCtrl;
  late TextEditingController _codeCtrl;
  late TextEditingController _posCtrl;
  late String _shift;

  @override
  void initState() {
    super.initState();
    _storeCtrl = TextEditingController(text: widget.initialStoreName);
    _codeCtrl = TextEditingController(text: widget.initialStoreCode);
    _posCtrl = TextEditingController(text: widget.initialPos);
    _shift = widget.initialShift;
  }

  void _finish() {
    if (_storeCtrl.text.trim().isEmpty || _codeCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter Store Name and Store Code')),
      );
      return;
    }
    widget.onComplete(
      _storeCtrl.text.trim(),
      _codeCtrl.text.trim().toUpperCase(),
      _shift,
      _posCtrl.text.trim().isEmpty ? 'POS-01' : _posCtrl.text.trim().toUpperCase(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final previewColor = BrandThemeHelper.detectColor(_storeCtrl.text);
    return Scaffold(
      appBar: AppBar(title: const Text('Store Setup (Step 2 of 2)')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Enter Store Details',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            Text(
              'Your store name and code will appear on the dashboard and PDF slips.',
              style: TextStyle(
                color: Theme.of(context).textTheme.bodyMedium?.color?.withOpacity(0.7),
              ),
            ),
            const SizedBox(height: 24),
            TextField(
              controller: _storeCtrl,
              textCapitalization: TextCapitalization.words,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: 'Store Name',
                hintText: 'e.g. Smart Bazar, DMart, Reliance Fresh',
                prefixIcon: Icon(Icons.storefront_outlined),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _codeCtrl,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(
                labelText: 'Store Code',
                hintText: 'e.g. TIT6',
                prefixIcon: Icon(Icons.tag_rounded),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _posCtrl,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(
                labelText: 'Default POS Counter No.',
                prefixIcon: Icon(Icons.computer_rounded),
              ),
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              value: _shift,
              decoration: const InputDecoration(
                labelText: 'Default Shift',
                prefixIcon: Icon(Icons.schedule_rounded),
              ),
              items: const [
                DropdownMenuItem(value: 'Morning', child: Text('Morning')),
                DropdownMenuItem(value: 'Afternoon', child: Text('Afternoon')),
                DropdownMenuItem(value: 'Evening', child: Text('Evening')),
                DropdownMenuItem(value: 'Night', child: Text('Night')),
              ],
              onChanged: (v) => setState(() => _shift = v ?? 'Evening'),
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: previewColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: previewColor.withOpacity(0.4)),
              ),
              child: Row(
                children: [
                  CircleAvatar(radius: 12, backgroundColor: previewColor),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      'App theme color adjusts automatically for your store.',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: _finish,
              style: FilledButton.styleFrom(
                backgroundColor: previewColor,
                padding: const EdgeInsets.symmetric(vertical: 15),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              icon: const Icon(Icons.check_circle_outline),
              label: const Text('Start Shift', style: TextStyle(fontSize: 16)),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================================
// PDF GENERATOR (STYLE 3 + STYLE 2 HYBRID — SINGLE PAGE 1/1)
// ============================================================================

Future<void> shareCashDeclarationPdf(CashDeclaration d, Color accent) async {
  final pdf = pw.Document();
  final fmt = NumberFormat.decimalPattern('en_IN');
  final dateStr = DateFormat('dd/MM/yyyy').format(d.date);
  final pdfAccent = PdfColor.fromInt(accent.value);
  final lightBg = PdfColor.fromInt(0xFFF3F6FA);
  final borderClr = PdfColor.fromInt(0xFFD0D7E2);

  final diff = d.difference;
  final statusText = diff == 0
      ? 'MATCHED (Rs.0)'
      : diff > 0
          ? 'EXCESS (+Rs.${fmt.format(diff)})'
          : 'SHORT (-Rs.${fmt.format(diff.abs())})';
  final statusBg = diff == 0
      ? PdfColor.fromInt(0xFFE6F4EA)
      : diff > 0
          ? PdfColor.fromInt(0xFFE8F0FE)
          : PdfColor.fromInt(0xFFFCE8E6);
  final statusFg = diff == 0
      ? PdfColor.fromInt(0xFF137333)
      : diff > 0
          ? PdfColor.fromInt(0xFF1967D2)
          : PdfColor.fromInt(0xFFC5221F);

  final denoms = d.counts.keys.where((k) => k != 2000).toList()
    ..sort((a, b) => b.compareTo(a));

  pdf.addPage(
    pw.Page(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(20),
      build: (context) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: pw.BoxDecoration(
              color: pdfAccent,
              borderRadius: pw.BorderRadius.circular(6),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      d.storeName.toUpperCase(),
                      style: pw.TextStyle(
                        color: PdfColors.white,
                        fontSize: 16,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.Text(
                      'Store Code: ${d.storeCode}  |  Powered by CashMate',
                      style: const pw.TextStyle(color: PdfColors.white, fontSize: 9),
                    ),
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text(
                      'CASH DECLARATION',
                      style: pw.TextStyle(
                        color: PdfColors.white,
                        fontSize: 13,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.Text(
                      'Date: $dateStr',
                      style: const pw.TextStyle(color: PdfColors.white, fontSize: 9),
                    ),
                  ],
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 10),
          pw.Container(
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(
              color: lightBg,
              border: pw.Border.all(color: borderClr),
              borderRadius: pw.BorderRadius.circular(6),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text('CASHIER NAME', style: pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
                    pw.Text(d.cashierName, style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text('CASHIER ID', style: pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
                    pw.Text(d.cashierId, style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text('SHIFT / POS NO.', style: pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
                    pw.Text('${d.shift} / ${d.posNo}', style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
                  ],
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 12),
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(
                flex: 5,
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                  children: [
                    pw.Container(
                      padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                      color: pdfAccent,
                      child: pw.Text(
                        '1. DENOMINATION DETAILS',
                        style: pw.TextStyle(color: PdfColors.white, fontSize: 9, fontWeight: pw.FontWeight.bold),
                      ),
                    ),
                    pw.Table(
                      border: pw.TableBorder.all(color: borderClr, width: 0.6),
                      children: [
                        pw.TableRow(
                          decoration: pw.BoxDecoration(color: lightBg),
                          children: [
                            _pdfCell('Note / Coin', bold: true),
                            _pdfCell('Qty', bold: true, align: pw.TextAlign.center),
                            _pdfCell('Amount (Rs.)', bold: true, align: pw.TextAlign.right),
                          ],
                        ),
                        ...denoms.map((val) {
                          final q = d.counts[val] ?? 0;
                          return pw.TableRow(
                            children: [
                              _pdfCell('Rs.$val'),
                              _pdfCell('$q', align: pw.TextAlign.center),
                              _pdfCell(fmt.format(val * q), align: pw.TextAlign.right),
                            ],
                          );
                        }),
                        pw.TableRow(
                          decoration: pw.BoxDecoration(color: lightBg),
                          children: [
                            _pdfCell('TOTAL COUNT', bold: true),
                            _pdfCell('${d.totalNotes}', bold: true, align: pw.TextAlign.center),
                            _pdfCell(fmt.format(d.totalCounted), bold: true, align: pw.TextAlign.right),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              pw.SizedBox(width: 12),
              pw.Expanded(
                flex: 5,
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                  children: [
                    pw.Container(
                      padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                      color: pdfAccent,
                      child: pw.Text(
                        '2. RECONCILIATION SUMMARY',
                        style: pw.TextStyle(color: PdfColors.white, fontSize: 9, fontWeight: pw.FontWeight.bold),
                      ),
                    ),
                    pw.Table(
                      border: pw.TableBorder.all(color: borderClr, width: 0.6),
                      children: [
                        pw.TableRow(children: [
                          _pdfCell('System Cash'),
                          _pdfCell('Rs.${fmt.format(d.systemCash)}', align: pw.TextAlign.right),
                        ]),
                        pw.TableRow(children: [
                          _pdfCell('Total Counted'),
                          _pdfCell('Rs.${fmt.format(d.totalCounted)}', align: pw.TextAlign.right),
                        ]),
                        pw.TableRow(children: [
                          _pdfCell('Pick-up (-)'),
                          _pdfCell('Rs.${fmt.format(d.pickup)}', align: pw.TextAlign.right),
                        ]),
                        pw.TableRow(children: [
                          _pdfCell('Opening Float (-)'),
                          _pdfCell('Rs.${fmt.format(d.openingFloat)}', align: pw.TextAlign.right),
                        ]),
                        pw.TableRow(children: [
                          _pdfCell('Loan (+)'),
                          _pdfCell('Rs.${fmt.format(d.loan)}', align: pw.TextAlign.right),
                        ]),
                        pw.TableRow(
                          decoration: pw.BoxDecoration(color: lightBg),
                          children: [
                            _pdfCell('FINAL CASH IN HAND', bold: true),
                            _pdfCell('Rs.${fmt.format(d.finalCashInHand)}', bold: true, align: pw.TextAlign.right),
                          ],
                        ),
                      ],
                    ),
                    pw.SizedBox(height: 8),
                    pw.Container(
                      padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      decoration: pw.BoxDecoration(
                        color: statusBg,
                        border: pw.Border.all(color: statusFg, width: 0.8),
                        borderRadius: pw.BorderRadius.circular(5),
                      ),
                      child: pw.Row(
                        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                        children: [
                          pw.Text('DIFFERENCE', style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: statusFg)),
                          pw.Text(statusText, style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: statusFg)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (d.note.trim().isNotEmpty) ...[
            pw.SizedBox(height: 12),
            pw.Container(
              padding: const pw.EdgeInsets.all(8),
              decoration: pw.BoxDecoration(
                color: lightBg,
                border: pw.Border.all(color: borderClr),
                borderRadius: pw.BorderRadius.circular(4),
              ),
              child: pw.Text(
                'Note / Remarks: ${d.note.trim()}',
                style: const pw.TextStyle(fontSize: 9),
              ),
            ),
          ],
          pw.Spacer(),
          pw.Text(
            'Declaration: I hereby declare that the above cash details have been counted and verified accurately by me.',
            style: pw.TextStyle(fontSize: 8.5, fontStyle: pw.FontStyle.italic, color: PdfColors.grey700),
          ),
          pw.SizedBox(height: 32),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Column(
                children: [
                  pw.Container(width: 150, height: 0.8, color: PdfColors.black),
                  pw.SizedBox(height: 4),
                  pw.Text('Cashier Signature', style: const pw.TextStyle(fontSize: 9)),
                ],
              ),
              pw.Column(
                children: [
                  pw.Container(width: 150, height: 0.8, color: PdfColors.black),
                  pw.SizedBox(height: 4),
                  pw.Text('Supervisor Signature', style: const pw.TextStyle(fontSize: 9)),
                ],
              ),
            ],
          ),
        ],
      ),
    ),
  );

  await Printing.sharePdf(
    bytes: await pdf.save(),
    filename: 'CashDeclaration_${d.storeCode}_${DateFormat('yyyyMMdd').format(d.date)}.pdf',
  );
}

pw.Widget _pdfCell(String text, {bool bold = false, pw.TextAlign align = pw.TextAlign.left}) {
  return pw.Padding(
    padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 4.5),
    child: pw.Text(
      text,
      textAlign: align,
      style: pw.TextStyle(
        fontSize: 9,
        fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
      ),
    ),
  );
}

// ============================================================================
// MAIN DASHBOARD (WITH 3-LINE NAVIGATION DRAWER)
// ============================================================================

class DashboardScreen extends StatefulWidget {
  final String storeName, storeCode, cashierName, cashierId, defaultShift, defaultPos;
  final bool hapticEnabled, darkMode, autoBrandTheme;
  final Color accentColor;
  final List<CashDeclaration> history;
  final void Function(CashDeclaration) onSaveDeclaration;
  final void Function(Set<String>) onDeleteDeclarations;
  final VoidCallback onClearAllHistory;
  final void Function({
    String? cashierId,
    String? cashierName,
    String? storeName,
    String? storeCode,
    String? defaultShift,
    String? defaultPos,
  }) onUpdateProfile;
  final void Function({bool? darkMode, bool? autoBrand, Color? manualColor}) onUpdateTheme;
  final void Function(bool haptic) onUpdateHaptic;
  final VoidCallback onLogout;

  const DashboardScreen({
    super.key,
    required this.storeName,
    required this.storeCode,
    required this.cashierName,
    required this.cashierId,
    required this.defaultShift,
    required this.defaultPos,
    required this.hapticEnabled,
    required this.darkMode,
    required this.autoBrandTheme,
    required this.accentColor,
    required this.history,
    required this.onSaveDeclaration,
    required this.onDeleteDeclarations,
    required this.onClearAllHistory,
    required this.onUpdateProfile,
    required this.onUpdateTheme,
    required this.onUpdateHaptic,
    required this.onLogout,
  });

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final _fmt = NumberFormat.decimalPattern('en_IN');
  final Map<int, TextEditingController> _qtyCtrls = {};
  final _sysCashCtrl = TextEditingController();
  final _pickupCtrl = TextEditingController();
  final _floatCtrl = TextEditingController();
  final _loanCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();

  static const List<int> _denoms = [500, 200, 100, 50, 20, 10, 5, 2, 1];

  @override
  void initState() {
    super.initState();
    for (final d in _denoms) {
      _qtyCtrls[d] = TextEditingController();
    }
  }

  int _val(TextEditingController c) => int.tryParse(c.text.trim()) ?? 0;

  int get _totalCounted {
    int sum = 0;
    for (final d in _denoms) {
      sum += d * _val(_qtyCtrls[d]!);
    }
    return sum;
  }

  void _clearDraft() {
    if (widget.hapticEnabled) HapticFeedback.lightImpact();
    setState(() {
      for (final c in _qtyCtrls.values) {
        c.clear();
      }
      _sysCashCtrl.clear();
      _pickupCtrl.clear();
      _floatCtrl.clear();
      _loanCtrl.clear();
      _noteCtrl.clear();
    });
  }

  void _confirmClearAllHistory() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear All History?'),
        content: Text('Delete all ${widget.history.length} saved declarations permanently?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () {
              widget.onClearAllHistory();
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('All history cleared')),
              );
            },
            child: const Text('Delete All'),
          ),
        ],
      ),
    );
  }

  CashDeclaration _buildCurrent() {
    final counts = <int, int>{};
    for (final d in _denoms) {
      counts[d] = _val(_qtyCtrls[d]!);
    }
    return CashDeclaration(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      date: DateTime.now(),
      storeName: widget.storeName,
      storeCode: widget.storeCode,
      cashierName: widget.cashierName,
      cashierId: widget.cashierId,
      shift: widget.defaultShift,
      posNo: widget.defaultPos,
      counts: counts,
      systemCash: _val(_sysCashCtrl),
      pickup: _val(_pickupCtrl),
      openingFloat: _val(_floatCtrl),
      loan: _val(_loanCtrl),
      note: _noteCtrl.text.trim(),
    );
  }

  void _generateAndSave() async {
    if (widget.hapticEnabled) HapticFeedback.mediumImpact();
    final decl = _buildCurrent();
    widget.onSaveDeclaration(decl);
    await shareCashDeclarationPdf(decl, widget.accentColor);
  }

  @override
  Widget build(BuildContext context) {
    final total = _totalCounted;
    final diff = total - _val(_sysCashCtrl);
    final diffColor = diff == 0
        ? Colors.green
        : diff > 0
            ? Colors.blue
            : Colors.red;

    return Scaffold(
      appBar: AppBar(
        title: const Text('CashMate', style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          IconButton(
            tooltip: 'New Declaration',
            icon: const Icon(Icons.add_box_outlined),
            onPressed: _clearDraft,
          ),
        ],
      ),
      drawer: Drawer(
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    CircleAvatar(
                      radius: 34,
                      backgroundColor: widget.accentColor.withOpacity(0.15),
                      child: Icon(Icons.person_rounded, size: 38, color: widget.accentColor),
                    ),
                    const SizedBox(height: 10),
                    Text(widget.cashierName,
                        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                    Text('ID: ${widget.cashierId}',
                        style: TextStyle(
                          color: Theme.of(context).textTheme.bodyMedium?.color?.withOpacity(0.7),
                        )),
                    const SizedBox(height: 6),
                    Chip(
                      label: Text('${widget.storeName} • ${widget.storeCode}'),
                      visualDensity: VisualDensity.compact,
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: ListView(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.add_circle_outline),
                      title: const Text('New Declaration'),
                      onTap: () {
                        Navigator.pop(context);
                        _clearDraft();
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.history_rounded),
                      title: const Text('Saved Declarations'),
                      trailing: CircleAvatar(
                        radius: 12,
                        backgroundColor: widget.accentColor.withOpacity(0.15),
                        child: Text(
                          '${widget.history.length}',
                          style: TextStyle(fontSize: 11, color: widget.accentColor),
                        ),
                      ),
                      onTap: () {
                        Navigator.pop(context);
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => HistoryListScreen(
                              history: widget.history,
                              accentColor: widget.accentColor,
                              onDelete: widget.onDeleteDeclarations,
                              onUpdate: widget.onSaveDeclaration,
                            ),
                          ),
                        );
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.settings_outlined),
                      title: const Text('Settings & Profile'),
                      onTap: () {
                        Navigator.pop(context);
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => SettingsScreen(
                              storeName: widget.storeName,
                              storeCode: widget.storeCode,
                              cashierName: widget.cashierName,
                              cashierId: widget.cashierId,
                              defaultShift: widget.defaultShift,
                              defaultPos: widget.defaultPos,
                              darkMode: widget.darkMode,
                              autoBrandTheme: widget.autoBrandTheme,
                              accentColor: widget.accentColor,
                              hapticEnabled: widget.hapticEnabled,
                              onUpdateProfile: widget.onUpdateProfile,
                              onUpdateTheme: widget.onUpdateTheme,
                              onUpdateHaptic: widget.onUpdateHaptic,
                              onClearAllHistory: _confirmClearAllHistory,
                              onLogout: widget.onLogout,
                            ),
                          ),
                        );
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.cleaning_services_outlined),
                      title: const Text('Clear Current Draft'),
                      onTap: () {
                        Navigator.pop(context);
                        _clearDraft();
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.delete_forever_outlined, color: Colors.red),
                      title: const Text('Clear All History', style: TextStyle(color: Colors.red)),
                      onTap: () {
                        Navigator.pop(context);
                        _confirmClearAllHistory();
                      },
                    ),
                    const Divider(),
                    ListTile(
                      leading: const Icon(Icons.help_outline_rounded),
                      title: const Text('Help & Support'),
                      onTap: () {
                        Navigator.pop(context);
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => HelpSupportScreen(
                              storeName: widget.storeName,
                              storeCode: widget.storeCode,
                              cashierName: widget.cashierName,
                              cashierId: widget.cashierId,
                            ),
                          ),
                        );
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.logout_rounded),
                      title: const Text('Logout'),
                      onTap: () {
                        Navigator.pop(context);
                        widget.onLogout();
                      },
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  'CashMate v2.1.0',
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(context).textTheme.bodyMedium?.color?.withOpacity(0.55),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: widget.accentColor,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${widget.storeName.toUpperCase()} • CASH DECLARATION',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${widget.cashierName} (${widget.cashierId})  •  ${widget.storeCode}  •  ${widget.defaultPos}',
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Card(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Cash Denomination',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 10),
                    ..._denoms.map((d) {
                      final q = _val(_qtyCtrls[d]!);
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 58,
                              child: Text('₹$d',
                                  style: const TextStyle(
                                      fontSize: 15, fontWeight: FontWeight.w600)),
                            ),
                            Expanded(
                              child: TextField(
                                controller: _qtyCtrls[d],
                                keyboardType: TextInputType.number,
                                onChanged: (_) => setState(() {}),
                                decoration: const InputDecoration(
                                  hintText: 'Qty',
                                  isDense: true,
                                  contentPadding:
                                      EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                ),
                              ),
                            ),
                            SizedBox(
                              width: 92,
                              child: Text(
                                '₹${_fmt.format(d * q)}',
                                textAlign: TextAlign.right,
                                style: const TextStyle(fontWeight: FontWeight.w600),
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Cash Adjustments',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _sysCashCtrl,
                            keyboardType: TextInputType.number,
                            onChanged: (_) => setState(() {}),
                            decoration: const InputDecoration(labelText: 'System Cash', isDense: true),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: _pickupCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(labelText: 'Pick-up (-)', isDense: true),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _floatCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(labelText: 'Opening Float (-)', isDense: true),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: _loanCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(labelText: 'Loan (+)', isDense: true),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('FINAL CASH IN HAND', style: TextStyle(fontSize: 12)),
                        Text(
                          '₹${_fmt.format(total)}',
                          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: diffColor.withOpacity(0.14),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: diffColor),
                      ),
                      child: Text(
                        diff == 0
                            ? 'MATCHED'
                            : diff > 0
                                ? '+₹${_fmt.format(diff)}'
                                : '-₹${_fmt.format(diff.abs())}',
                        style: TextStyle(color: diffColor, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _noteCtrl,
              maxLength: 100,
              decoration: const InputDecoration(
                labelText: 'Additional Note (Optional)',
                hintText: 'e.g. ₹10 coin shortage, handed to supervisor',
                prefixIcon: Icon(Icons.edit_note_rounded),
                isDense: true,
              ),
            ),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: _generateAndSave,
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 15),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              icon: const Icon(Icons.picture_as_pdf_rounded),
              label: const Text('Save & Generate 1-Page PDF', style: TextStyle(fontSize: 16)),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================================
// HISTORY MANAGEMENT (LIST + BULK DELETE -> DETAIL -> EDIT)
// ============================================================================

class HistoryListScreen extends StatefulWidget {
  final List<CashDeclaration> history;
  final Color accentColor;
  final void Function(Set<String>) onDelete;
  final void Function(CashDeclaration) onUpdate;

  const HistoryListScreen({
    super.key,
    required this.history,
    required this.accentColor,
    required this.onDelete,
    required this.onUpdate,
  });

  @override
  State<HistoryListScreen> createState() => _HistoryListScreenState();
}

class _HistoryListScreenState extends State<HistoryListScreen> {
  final Set<String> _selected = {};
  String _query = '';
  final _fmt = NumberFormat.decimalPattern('en_IN');

  @override
  Widget build(BuildContext context) {
    final filtered = widget.history.where((e) {
      final q = _query.toLowerCase();
      return e.storeName.toLowerCase().contains(q) ||
          e.cashierName.toLowerCase().contains(q) ||
          e.posNo.toLowerCase().contains(q);
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(_selected.isEmpty
            ? 'Saved Declarations'
            : '${_selected.length} Selected'),
        actions: [
          if (_selected.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.delete_rounded, color: Colors.red),
              onPressed: () {
                widget.onDelete(Set.from(_selected));
                setState(() => _selected.clear());
              },
            ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              onChanged: (v) => setState(() => _query = v),
              decoration: const InputDecoration(
                hintText: 'Search store, cashier or POS...',
                prefixIcon: Icon(Icons.search),
                isDense: true,
              ),
            ),
          ),
          if (filtered.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  Checkbox(
                    value: _selected.length == filtered.length && filtered.isNotEmpty,
                    onChanged: (v) {
                      setState(() {
                        if (v == true) {
                          _selected.addAll(filtered.map((e) => e.id));
                        } else {
                          _selected.clear();
                        }
                      });
                    },
                  ),
                  const Text('Select All'),
                ],
              ),
            ),
          Expanded(
            child: filtered.isEmpty
                ? const Center(child: Text('No saved declarations found.'))
                : ListView.builder(
                    itemCount: filtered.length,
                    itemBuilder: (_, i) {
                      final d = filtered[i];
                      final checked = _selected.contains(d.id);
                      return Card(
                        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                        child: ListTile(
                          leading: Checkbox(
                            value: checked,
                            onChanged: (v) {
                              setState(() {
                                if (v == true) {
                                  _selected.add(d.id);
                                } else {
                                  _selected.remove(d.id);
                                }
                              });
                            },
                          ),
                          title: Text('${d.storeName} • ${d.posNo}',
                              style: const TextStyle(fontWeight: FontWeight.bold)),
                          subtitle: Text(
                              '${DateFormat('dd MMM yyyy').format(d.date)} • ${d.cashierName} • ${d.shift}'),
                          trailing: Text('₹${_fmt.format(d.totalCounted)}',
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => DeclarationDetailScreen(
                                  declaration: d,
                                  accentColor: widget.accentColor,
                                  onUpdate: (updated) {
                                    widget.onUpdate(updated);
                                    setState(() {});
                                  },
                                  onDelete: () {
                                    widget.onDelete({d.id});
                                    setState(() {});
                                    Navigator.pop(context);
                                  },
                                ),
                              ),
                            );
                          },
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class DeclarationDetailScreen extends StatefulWidget {
  final CashDeclaration declaration;
  final Color accentColor;
  final void Function(CashDeclaration) onUpdate;
  final VoidCallback onDelete;

  const DeclarationDetailScreen({
    super.key,
    required this.declaration,
    required this.accentColor,
    required this.onUpdate,
    required this.onDelete,
  });

  @override
  State<DeclarationDetailScreen> createState() => _DeclarationDetailScreenState();
}

class _DeclarationDetailScreenState extends State<DeclarationDetailScreen> {
  late CashDeclaration _d;
  final _fmt = NumberFormat.decimalPattern('en_IN');

  @override
  void initState() {
    super.initState();
    _d = widget.declaration;
  }

  @override
  Widget build(BuildContext context) {
    final denoms = _d.counts.keys.where((k) => k != 2000).toList()
      ..sort((a, b) => b.compareTo(a));
    return Scaffold(
      appBar: AppBar(
        title: const Text('Declaration Details'),
        actions: [
          IconButton(
            tooltip: 'Edit',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () async {
              final updated = await Navigator.push<CashDeclaration>(
                context,
                MaterialPageRoute(builder: (_) => EditDeclarationScreen(declaration: _d)),
              );
              if (updated != null) {
                setState(() => _d = updated);
                widget.onUpdate(updated);
              }
            },
          ),
          IconButton(
            tooltip: 'Share PDF',
            icon: const Icon(Icons.share_outlined),
            onPressed: () => shareCashDeclarationPdf(_d, widget.accentColor),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Card(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('${_d.storeName.toUpperCase()} • ${_d.storeCode}',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                Text('${DateFormat('dd/MM/yyyy').format(_d.date)} • ${_d.cashierName} (${_d.cashierId})'),
                Text('Shift: ${_d.shift} • POS: ${_d.posNo}'),
                const Divider(height: 24),
                ...denoms.where((k) => (_d.counts[k] ?? 0) > 0).map((k) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('₹$k × ${_d.counts[k]}'),
                          Text('₹${_fmt.format(k * (_d.counts[k] ?? 0))}'),
                        ],
                      ),
                    )),
                const Divider(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('TOTAL COUNTED', style: TextStyle(fontWeight: FontWeight.bold)),
                    Text('₹${_fmt.format(_d.totalCounted)}',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  ],
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('System Cash'),
                    Text('₹${_fmt.format(_d.systemCash)}'),
                  ],
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Difference'),
                    Text('₹${_fmt.format(_d.difference)}'),
                  ],
                ),
                if (_d.note.isNotEmpty) ...[
                  const Divider(height: 24),
                  Text('Note: ${_d.note}'),
                ],
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () => shareCashDeclarationPdf(_d, widget.accentColor),
                        icon: const Icon(Icons.picture_as_pdf),
                        label: const Text('Share PDF'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    OutlinedButton.icon(
                      onPressed: widget.onDelete,
                      icon: const Icon(Icons.delete_outline, color: Colors.red),
                      label: const Text('Delete', style: TextStyle(color: Colors.red)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class EditDeclarationScreen extends StatefulWidget {
  final CashDeclaration declaration;
  const EditDeclarationScreen({super.key, required this.declaration});

  @override
  State<EditDeclarationScreen> createState() => _EditDeclarationScreenState();
}

class _EditDeclarationScreenState extends State<EditDeclarationScreen> {
  late TextEditingController _storeCtrl, _codeCtrl, _posCtrl, _sysCtrl, _pickupCtrl, _noteCtrl;
  late String _shift;
  late Map<int, int> _counts;

  @override
  void initState() {
    super.initState();
    final d = widget.declaration;
    _storeCtrl = TextEditingController(text: d.storeName);
    _codeCtrl = TextEditingController(text: d.storeCode);
    _posCtrl = TextEditingController(text: d.posNo);
    _sysCtrl = TextEditingController(text: '${d.systemCash}');
    _pickupCtrl = TextEditingController(text: '${d.pickup}');
    _noteCtrl = TextEditingController(text: d.note);
    _shift = d.shift;
    _counts = Map.fromEntries(d.counts.entries.where((e) => e.key != 2000));
  }

  void _save() {
    final updated = CashDeclaration(
      id: widget.declaration.id,
      date: widget.declaration.date,
      storeName: _storeCtrl.text.trim(),
      storeCode: _codeCtrl.text.trim(),
      cashierName: widget.declaration.cashierName,
      cashierId: widget.declaration.cashierId,
      shift: _shift,
      posNo: _posCtrl.text.trim(),
      counts: _counts,
      systemCash: int.tryParse(_sysCtrl.text) ?? 0,
      pickup: int.tryParse(_pickupCtrl.text) ?? 0,
      openingFloat: widget.declaration.openingFloat,
      loan: widget.declaration.loan,
      note: _noteCtrl.text.trim(),
    );
    Navigator.pop(context, updated);
  }

  @override
  Widget build(BuildContext context) {
    final denoms = _counts.keys.toList()..sort((a, b) => b.compareTo(a));
    return Scaffold(
      appBar: AppBar(
        title: const Text('Edit Declaration'),
        actions: [TextButton(onPressed: _save, child: const Text('Save'))],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(controller: _storeCtrl, decoration: const InputDecoration(labelText: 'Store Name')),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: TextField(controller: _codeCtrl, decoration: const InputDecoration(labelText: 'Store Code'))),
              const SizedBox(width: 10),
              Expanded(child: TextField(controller: _posCtrl, decoration: const InputDecoration(labelText: 'POS No.'))),
            ]),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              value: _shift,
              decoration: const InputDecoration(labelText: 'Shift'),
              items: const [
                DropdownMenuItem(value: 'Morning', child: Text('Morning')),
                DropdownMenuItem(value: 'Afternoon', child: Text('Afternoon')),
                DropdownMenuItem(value: 'Evening', child: Text('Evening')),
                DropdownMenuItem(value: 'Night', child: Text('Night')),
              ],
              onChanged: (v) => setState(() => _shift = v ?? _shift),
            ),
            const SizedBox(height: 14),
            ...denoms.map((k) => Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('₹$k', style: const TextStyle(fontWeight: FontWeight.bold)),
                    Row(children: [
                      IconButton(
                        icon: const Icon(Icons.remove_circle_outline),
                        onPressed: () => setState(() {
                          if ((_counts[k] ?? 0) > 0) _counts[k] = (_counts[k] ?? 0) - 1;
                        }),
                      ),
                      Text('${_counts[k] ?? 0}', style: const TextStyle(fontSize: 16)),
                      IconButton(
                        icon: const Icon(Icons.add_circle_outline),
                        onPressed: () => setState(() => _counts[k] = (_counts[k] ?? 0) + 1),
                      ),
                    ]),
                  ],
                )),
            const SizedBox(height: 10),
            TextField(controller: _sysCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'System Cash')),
            const SizedBox(height: 10),
            TextField(controller: _pickupCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Pick-up (-)')),
            const SizedBox(height: 10),
            TextField(controller: _noteCtrl, maxLength: 100, decoration: const InputDecoration(labelText: 'Additional Note')),
            const SizedBox(height: 16),
            FilledButton(onPressed: _save, child: const Text('Save Changes')),
          ],
        ),
      ),
    );
  }
}

// ============================================================================
// SETTINGS & PROFILE SCREEN
// ============================================================================

class SettingsScreen extends StatefulWidget {
  final String storeName, storeCode, cashierName, cashierId, defaultShift, defaultPos;
  final bool darkMode, autoBrandTheme, hapticEnabled;
  final Color accentColor;
  final void Function({
    String? cashierId,
    String? cashierName,
    String? storeName,
    String? storeCode,
    String? defaultShift,
    String? defaultPos,
  }) onUpdateProfile;
  final void Function({bool? darkMode, bool? autoBrand, Color? manualColor}) onUpdateTheme;
  final void Function(bool haptic) onUpdateHaptic;
  final VoidCallback onClearAllHistory;
  final VoidCallback onLogout;

  const SettingsScreen({
    super.key,
    required this.storeName,
    required this.storeCode,
    required this.cashierName,
    required this.cashierId,
    required this.defaultShift,
    required this.defaultPos,
    required this.darkMode,
    required this.autoBrandTheme,
    required this.accentColor,
    required this.hapticEnabled,
    required this.onUpdateProfile,
    required this.onUpdateTheme,
    required this.onUpdateHaptic,
    required this.onClearAllHistory,
    required this.onLogout,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late bool _dark, _auto, _haptic;
  late Color _color;

  @override
  void initState() {
    super.initState();
    _dark = widget.darkMode;
    _auto = widget.autoBrandTheme;
    _haptic = widget.hapticEnabled;
    _color = widget.accentColor;
  }

  void _editProfileDialog() {
    final nameCtrl = TextEditingController(text: widget.cashierName);
    final idCtrl = TextEditingController(text: widget.cashierId);
    final storeCtrl = TextEditingController(text: widget.storeName);
    final codeCtrl = TextEditingController(text: widget.storeCode);
    final posCtrl = TextEditingController(text: widget.defaultPos);

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit Profile & Store'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Cashier Name')),
              const SizedBox(height: 8),
              TextField(controller: idCtrl, decoration: const InputDecoration(labelText: 'Cashier ID')),
              const SizedBox(height: 8),
              TextField(controller: storeCtrl, decoration: const InputDecoration(labelText: 'Store Name')),
              const SizedBox(height: 8),
              TextField(controller: codeCtrl, decoration: const InputDecoration(labelText: 'Store Code')),
              const SizedBox(height: 8),
              TextField(controller: posCtrl, decoration: const InputDecoration(labelText: 'Default POS No.')),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              widget.onUpdateProfile(
                cashierName: nameCtrl.text.trim(),
                cashierId: idCtrl.text.trim(),
                storeName: storeCtrl.text.trim(),
                storeCode: codeCtrl.text.trim().toUpperCase(),
                defaultPos: posCtrl.text.trim().toUpperCase(),
              );
              Navigator.pop(ctx);
              Navigator.pop(context);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings & Profile')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: _color.withOpacity(0.15),
                child: Icon(Icons.person, color: _color),
              ),
              title: Text(widget.cashierName, style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text('ID: ${widget.cashierId} • ${widget.storeName} (${widget.storeCode})'),
              trailing: const Icon(Icons.edit_outlined),
              onTap: _editProfileDialog,
            ),
          ),
          const SizedBox(height: 12),
          SwitchListTile(
            title: const Text('Dark Mode'),
            subtitle: const Text('Switch between light and dark theme'),
            value: _dark,
            onChanged: (v) {
              setState(() => _dark = v);
              widget.onUpdateTheme(darkMode: v);
            },
          ),
          SwitchListTile(
            title: const Text('Auto Brand Theme'),
            subtitle: const Text('Automatically match color to your store name'),
            value: _auto,
            onChanged: (v) {
              setState(() => _auto = v);
              widget.onUpdateTheme(autoBrand: v);
            },
          ),
          if (!_auto) ...[
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Text('Manual Accent Color', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Wrap(
                spacing: 10,
                runSpacing: 10,
                children: BrandThemeHelper.presetColors.map((c) {
                  return GestureDetector(
                    onTap: () {
                      setState(() => _color = c);
                      widget.onUpdateTheme(manualColor: c, autoBrand: false);
                    },
                    child: CircleAvatar(
                      radius: 18,
                      backgroundColor: c,
                      child: _color.value == c.value
                          ? const Icon(Icons.check, color: Colors.white, size: 18)
                          : null,
                    ),
                  );
                }).toList(),
              ),
            ),
          ],
          const Divider(),
          SwitchListTile(
            title: const Text('Haptic Feedback'),
            value: _haptic,
            onChanged: (v) {
              setState(() => _haptic = v);
              widget.onUpdateHaptic(v);
            },
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.delete_forever_outlined, color: Colors.red),
            title: const Text('Clear All Saved History', style: TextStyle(color: Colors.red)),
            onTap: widget.onClearAllHistory,
          ),
          ListTile(
            leading: const Icon(Icons.logout_rounded),
            title: const Text('Logout / Switch Cashier'),
            onTap: () {
              Navigator.pop(context);
              widget.onLogout();
            },
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// HELP & SUPPORT SCREEN (WITH HELPFUL TIPS & DIRECT EMAIL)
// ============================================================================

class HelpSupportScreen extends StatelessWidget {
  final String storeName, storeCode, cashierName, cashierId;
  const HelpSupportScreen({
    super.key,
    required this.storeName,
    required this.storeCode,
    required this.cashierName,
    required this.cashierId,
  });

  Future<void> _sendEmail() async {
    final uri = Uri(
      scheme: 'mailto',
      path: 'ganeshkumar200475@gmail.com',
      queryParameters: {
        'subject': '[CashMate Support] Query / Feedback - $cashierName ($cashierId)',
        'body': 'Store: $storeName ($storeCode)\nCashier: $cashierName ($cashierId)\n\n',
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
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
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
            subtitle: Text('Open it for Saved Declarations, Settings, Clear All History, Help & Support, and Logout.'),
          ),
          const ListTile(
            leading: Icon(Icons.picture_as_pdf_outlined),
            title: Text('1-Page PDF Slip'),
            subtitle: Text('Enter note counts, adjustments, and optional note, then tap Save & Generate 1-Page PDF.'),
          ),
          const ListTile(
            leading: Icon(Icons.history),
            title: Text('View, Edit & Bulk Delete History'),
            subtitle: Text('Select checkboxes to delete multiple records, or tap any entry to view details and edit it.'),
          ),
          const ListTile(
            leading: Icon(Icons.palette_outlined),
            title: Text('Auto-Theme & Manual Colors'),
            subtitle: Text('App matches your store color automatically. Turn off Auto Brand Theme in Settings to pick your own color.'),
          ),
          const ListTile(
            leading: Icon(Icons.edit_note),
            title: Text('Compact Additional Note'),
            subtitle: Text('Add a short remark (up to 100 chars) at the bottom of the declaration—it prints right on the PDF.'),
          ),
        ],
      ),
    );
  }
}
