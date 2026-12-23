import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() => runApp(const CashMateApp());

class CashMateApp extends StatelessWidget {
  const CashMateApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'CashMate', debugShowCheckedModeBanner: false,
    theme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF155B49)), useMaterial3: true, scaffoldBackgroundColor: const Color(0xFFF4F7F6)),
    home: const DeclarationPage(),
  );
}

class DeclarationPage extends StatefulWidget {
  const DeclarationPage({super.key});
  @override
  State<DeclarationPage> createState() => _DeclarationPageState();
}

class _DeclarationPageState extends State<DeclarationPage> {
  static const denominations = [2000, 1000, 500, 200, 100, 50, 20, 10, 5, 2, 1];
  final qty = List.generate(11, (_) => TextEditingController());
  final storeCode = TextEditingController(), storeName = TextEditingController(), posNo = TextEditingController(), cashierId = TextEditingController(), cashierName = TextEditingController();
  final pickup = TextEditingController(), floatAmt = TextEditingController(), loan = TextEditingController();
  DateTime date = DateTime.now();
  final money = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 2);
  int get totalCash => List.generate(11, (i) => denominations[i] * (int.tryParse(qty[i].text) ?? 0)).fold(0, (a,b) => a+b);
  int get cashInHand => totalCash - _n(pickup) - _n(floatAmt) - _n(loan);
  int _n(TextEditingController c) => int.tryParse(c.text) ?? 0;
  String _fmt(int n) => NumberFormat('#,##,##0').format(n);
  @override
  void initState() { super.initState(); for (final c in [...qty, pickup, floatAmt, loan]) { c.addListener(_refresh); } }
  void _refresh() { if (mounted) setState(() {}); }
  @override
  void dispose() { for (final c in [...qty, storeCode, storeName, posNo, cashierId, cashierName, pickup, floatAmt, loan]) { c.dispose(); } super.dispose(); }
  InputDecoration _dec(String label, {String? hint}) => InputDecoration(labelText: label, hintText: hint, isDense: true, filled: true, fillColor: Colors.white, border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none));
  Widget _field(String label, TextEditingController c, {bool number = false}) => TextField(controller: c, keyboardType: number ? TextInputType.number : TextInputType.text, decoration: _dec(label));
  Widget _section(String title, Widget child) => Container(width: double.infinity, margin: const EdgeInsets.only(bottom: 14), padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: Color(0xFF164D40))), const SizedBox(height: 14), child]));
  Future<void> _chooseDate() async { final d = await showDatePicker(context: context, initialDate: date, firstDate: DateTime(2020), lastDate: DateTime(2100)); if (d != null) setState(() => date = d); }
  Map<String, dynamic> _record() => {'date': date.toIso8601String(), 'storeCode': storeCode.text, 'storeName': storeName.text, 'posNo': posNo.text, 'cashierId': cashierId.text, 'cashierName': cashierName.text, 'quantities': qty.map((c) => c.text).toList(), 'pickup': pickup.text, 'float': floatAmt.text, 'loan': loan.text, 'totalCash': totalCash, 'cashInHand': cashInHand};
  Future<void> _save() async { final prefs = await SharedPreferences.getInstance(); final list = prefs.getStringList('declarations') ?? []; list.insert(0, jsonEncode(_record())); await prefs.setStringList('declarations', list); if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Declaration saved on this device'))); }
  Future<void> _history() async { final prefs = await SharedPreferences.getInstance(); final list = prefs.getStringList('declarations') ?? []; if (!mounted) return; showModalBottomSheet(context: context, isScrollControlled: true, builder: (_) => SafeArea(child: SizedBox(height: 420, child: Column(children: [const Padding(padding: EdgeInsets.all(16), child: Text('Previous Declarations', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold))), Expanded(child: list.isEmpty ? const Center(child: Text('No saved declarations yet')) : ListView.builder(itemCount: list.length, itemBuilder: (_, i) { final r = jsonDecode(list[i]) as Map<String,dynamic>; return ListTile(title: Text((r['storeName']?.toString().isNotEmpty ?? false) ? r['storeName'] : 'Cash Declaration'), subtitle: Text('${DateFormat('dd MMM yyyy').format(DateTime.parse(r['date']))} • ${r['cashierName'] ?? ''}'), trailing: Text(money.format(r['cashInHand'] ?? 0))); }))])))); }
  Future<void> _pdf() async {
    final doc = pw.Document();
    final rows = <List<String>>[];
    for (var i=0;i<denominations.length;i++) { final q = int.tryParse(qty[i].text) ?? 0; rows.add(['Rs. ${denominations[i]}${i==10 ? ' Coins' : ''} x', '$q', _fmt(q*denominations[i])]); }
    doc.addPage(pw.Page(pageFormat: PdfPageFormat.a4, margin: const pw.EdgeInsets.all(28), build: (_) => pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
      pw.Center(child: pw.Text('CASH DECLARATION SUMMARY', style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold))), pw.SizedBox(height: 14),
      pw.Text('Store Code: ${storeCode.text}     Store Name: ${storeName.text}     Date: ${DateFormat('dd/MM/yyyy').format(date)}'), pw.SizedBox(height: 5),
      pw.Text('POS No.: ${posNo.text}     Cashier ID: ${cashierId.text}     Cashier Name: ${cashierName.text}'), pw.SizedBox(height: 14),
      pw.Table.fromTextArray(headers: ['Denominations','No.','Amount (Rs.)'], data: rows, headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold), border: pw.TableBorder.all(color: PdfColors.grey700), cellPadding: const pw.EdgeInsets.all(6)),
      pw.SizedBox(height: 8), pw.Container(alignment: pw.Alignment.centerRight, child: pw.Text('TOTAL CASH: Rs. ${_fmt(totalCash)}', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 12))), pw.SizedBox(height: 16),
      pw.Text('CASH ADJUSTMENTS', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 13)), pw.SizedBox(height: 6),
      pw.Table.fromTextArray(headers: ['Details','Amount (Rs.)'], data: [['Pick-up (-)',_fmt(_n(pickup))],['Float (-)',_fmt(_n(floatAmt))],['Loan (-)',_fmt(_n(loan))]], border: pw.TableBorder.all(color: PdfColors.grey700), cellPadding: const pw.EdgeInsets.all(7)), pw.SizedBox(height: 10),
      pw.Container(padding: const pw.EdgeInsets.all(10), color: PdfColors.grey200, child: pw.Text('CASH IN HAND: Rs. ${_fmt(cashInHand)}', style: pw.TextStyle(fontSize: 15, fontWeight: pw.FontWeight.bold))), pw.Spacer(),
      pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [pw.Text('Cashier Signature: __________________'), pw.Text('C&A / MOD Signature: __________________')])
    ])));
    await Printing.layoutPdf(onLayout: (_) async => doc.save());
  }
  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('CashMate', style: TextStyle(fontWeight: FontWeight.w800)), actions: [IconButton(tooltip: 'Previous records', onPressed: _history, icon: const Icon(Icons.history))]), body: ListView(padding: const EdgeInsets.all(16), children: [
    Container(padding: const EdgeInsets.all(20), decoration: BoxDecoration(color: const Color(0xFF155B49), borderRadius: BorderRadius.circular(20)), child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('CASH DECLARATION', style: TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w900)), SizedBox(height: 4), Text('Fast • Accurate • Simple', style: TextStyle(color: Colors.white70))]),), const SizedBox(height: 14),
    _section('Store & Cashier Details', Column(children: [Row(children: [Expanded(child: _field('Store Code',storeCode)), const SizedBox(width: 10), Expanded(child: _field('Store Name',storeName))]), const SizedBox(height: 10), Row(children: [Expanded(child: _field('POS No.',posNo)), const SizedBox(width: 10), Expanded(child: _field('Cashier ID',cashierId))]), const SizedBox(height: 10), _field('Cashier Name',cashierName), const SizedBox(height: 10), InkWell(onTap: _chooseDate, child: InputDecorator(decoration: _dec('Declaration Date'), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(DateFormat('dd/MM/yyyy').format(date)), const Icon(Icons.calendar_month)])))])),
    _section('Cash Denomination', Column(children: [Container(padding: const EdgeInsets.symmetric(vertical: 9), decoration: BoxDecoration(color: const Color(0xFFEAF2EF), borderRadius: BorderRadius.circular(10)), child: const Row(children: [Expanded(flex: 3, child: Text('  Denomination', style: TextStyle(fontWeight: FontWeight.bold))), Expanded(flex: 2, child: Text('Quantity', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.bold))), Expanded(flex: 2, child: Text('Amount', textAlign: TextAlign.end, style: TextStyle(fontWeight: FontWeight.bold)))])), ...List.generate(denominations.length, (i) { final q = int.tryParse(qty[i].text) ?? 0; return Padding(padding: const EdgeInsets.symmetric(vertical: 5), child: Row(children: [Expanded(flex: 3, child: Text('₹${denominations[i]}${i==10 ? ' Coin' : ''}')), Expanded(flex: 2, child: SizedBox(height: 42, child: TextField(controller: qty[i], keyboardType: TextInputType.number, textAlign: TextAlign.center, decoration: _dec('0')))), Expanded(flex: 2, child: Text('₹${_fmt(q*denominations[i])}', textAlign: TextAlign.end, style: const TextStyle(fontWeight: FontWeight.w600)))])); }), const Divider(height: 22), Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [const Text('TOTAL CASH', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)), Text('₹${_fmt(totalCash)}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18, color: Color(0xFF155B49)))])])),
    _section('Cash Adjustments (Minus)', Column(children: [Row(children: [Expanded(child: _field('Pick-up (-)',pickup,number:true)), const SizedBox(width: 10), Expanded(child: _field('Float (-)',floatAmt,number:true))]), const SizedBox(height: 10), _field('Loan (-)',loan,number:true)])),
    Container(padding: const EdgeInsets.all(20), decoration: BoxDecoration(color: const Color(0xFF155B49), borderRadius: BorderRadius.circular(18)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('FINAL CASH IN HAND', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.bold, letterSpacing: 1)), const SizedBox(height: 7), Text('₹${_fmt(cashInHand)}', style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w900)), const SizedBox(height: 4), const Text('Total Cash − Pick-up − Float − Loan', style: TextStyle(color: Colors.white70, fontSize: 12))])), const SizedBox(height: 14),
    Row(children: [Expanded(child: FilledButton.icon(onPressed: _save, icon: const Icon(Icons.save), label: const Text('Save'))), const SizedBox(width: 10), Expanded(child: FilledButton.icon(onPressed: _pdf, icon: const Icon(Icons.picture_as_pdf), label: const Text('PDF / Print')))]), const SizedBox(height: 20), const Center(child: Text('CashMate • Cash Declaration Calculator', style: TextStyle(color: Colors.grey, fontSize: 11)))
  ]));
}
