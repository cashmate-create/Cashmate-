import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() => runApp(const CashMateApp());

const green = Color(0xFF155B49);
const paleGreen = Color(0xFFEAF2EF);

class CashMateApp extends StatefulWidget {
  const CashMateApp({super.key});
  @override
  State<CashMateApp> createState() => _CashMateAppState();
}

class _CashMateAppState extends State<CashMateApp> {
  bool dark = false;
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'CashMate', debugShowCheckedModeBanner: false,
    themeMode: dark ? ThemeMode.dark : ThemeMode.light,
    theme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: green), useMaterial3: true, scaffoldBackgroundColor: const Color(0xFFF4F7F6), inputDecorationTheme: const InputDecorationTheme(filled: true, fillColor: Colors.white, border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12))))),
    darkTheme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF62B99E), brightness: Brightness.dark), useMaterial3: true),
    home: DeclarationPage(dark: dark, onThemeChanged: (v) => setState(() => dark = v)),
  );
}

class DeclarationPage extends StatefulWidget {
  final bool dark;
  final ValueChanged<bool> onThemeChanged;
  const DeclarationPage({super.key, required this.dark, required this.onThemeChanged});
  @override
  State<DeclarationPage> createState() => _DeclarationPageState();
}

class _DeclarationPageState extends State<DeclarationPage> {
  static const denominations = [2000, 500, 200, 100, 50, 20, 10, 5, 2, 1];
  final qty = List.generate(10, (_) => TextEditingController());
  final storeCode = TextEditingController(), storeName = TextEditingController(), posNo = TextEditingController(), cashierId = TextEditingController(), cashierName = TextEditingController();
  final pickup = TextEditingController(), floatAmt = TextEditingController(), loan = TextEditingController(), expected = TextEditingController();
  DateTime date = DateTime.now();
  String shift = 'Morning';
  bool show2000 = false, saveDefault = false;
  final money = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);
  int get totalCash => List.generate(10, (i) => (!show2000 && i == 0 ? 0 : denominations[i] * _n(qty[i]))).fold(0, (a,b) => a+b);
  int get notesCount => List.generate(10, (i) => (!show2000 && i == 0 ? 0 : _n(qty[i]))).fold(0, (a,b) => a+b);
  int get cashInHand => totalCash - _n(pickup) - _n(floatAmt) - _n(loan);
  int? get difference => expected.text.trim().isEmpty ? null : cashInHand - _n(expected);
  int _n(TextEditingController c) => int.tryParse(c.text) ?? 0;
  String _fmt(int n) => NumberFormat('#,##,##0').format(n);

  @override
  void initState() { super.initState(); for (final c in [...qty, pickup, floatAmt, loan, expected]) { c.addListener(_refresh); } _loadDefault(); }
  void _refresh() { if (mounted) setState(() {}); }
  @override
  void dispose() { for (final c in [...qty, storeCode, storeName, posNo, cashierId, cashierName, pickup, floatAmt, loan, expected]) { c.dispose(); } super.dispose(); }
  int _noteCount() => notesCount;
  InputDecoration _dec(String label, {String? hint}) => InputDecoration(labelText: label, hintText: hint, isDense: true, filled: true, border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)));
  Widget _field(String label, TextEditingController c, {bool number = false}) => TextField(controller: c, keyboardType: number ? TextInputType.number : TextInputType.text, decoration: _dec(label));
  Widget _section(String title, Widget child) => Container(width: double.infinity, margin: const EdgeInsets.only(bottom: 14), padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: Theme.of(context).cardColor, borderRadius: BorderRadius.circular(18)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: green)), const SizedBox(height: 14), child]));
  Future<void> _loadDefault() async { final p = await SharedPreferences.getInstance(); final raw = p.getString('defaultProfile'); if (raw == null) return; final m = jsonDecode(raw) as Map<String,dynamic>; if (!mounted) return; setState(() { storeCode.text=m['storeCode']??''; storeName.text=m['storeName']??''; posNo.text=m['posNo']??''; cashierId.text=m['cashierId']??''; cashierName.text=m['cashierName']??''; }); }
  Future<void> _saveDefault() async { final p=await SharedPreferences.getInstance(); await p.setString('defaultProfile', jsonEncode({'storeCode':storeCode.text,'storeName':storeName.text,'posNo':posNo.text,'cashierId':cashierId.text,'cashierName':cashierName.text})); }
  Future<void> _chooseDate() async { final d=await showDatePicker(context:context, initialDate:date, firstDate:DateTime(2020), lastDate:DateTime(2100)); if(d!=null) setState(()=>date=d); }
  Map<String,dynamic> _record() => {'date':date.toIso8601String(),'shift':shift,'storeCode':storeCode.text,'storeName':storeName.text,'posNo':posNo.text,'cashierId':cashierId.text,'cashierName':cashierName.text,'quantities':qty.map((c)=>c.text).toList(),'show2000':show2000,'pickup':pickup.text,'float':floatAmt.text,'loan':loan.text,'expected':expected.text,'totalCash':totalCash,'cashInHand':cashInHand,'notesCount':notesCount};
  Future<void> _save() async { if(saveDefault) await _saveDefault(); final p=await SharedPreferences.getInstance(); final list=p.getStringList('declarations')??[]; list.insert(0,jsonEncode(_record())); await p.setStringList('declarations',list); if(mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Declaration saved on this device'))); }
  Future<void> _clear() async { final ok=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(title:const Text('Clear all entries?'),content:const Text('All current quantities and cash details will be reset.'),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(c,true),child:const Text('Clear'))])); if(ok!=true)return; for(final c in [...qty,pickup,floatAmt,loan,expected]) { c.clear(); } setState(()=>shift='Morning'); }
  Future<Uint8List> _makePdf() async {
    final doc=pw.Document(); final rows=<List<String>>[];
    for(var i=0;i<denominations.length;i++){ if(i==0&&!show2000)continue; final q=_n(qty[i]); rows.add(['₹${denominations[i]}','${q}','₹${_fmt(q*denominations[i])}']); }
    doc.addPage(pw.Page(pageFormat:PdfPageFormat.a4,margin:const pw.EdgeInsets.all(28),build:(_)=>pw.Column(crossAxisAlignment:pw.CrossAxisAlignment.stretch,children:[
      pw.Center(child:pw.Text('CASHMATE — CASH DECLARATION',style:pw.TextStyle(fontSize:18,fontWeight:pw.FontWeight.bold))),pw.SizedBox(height:12),
      pw.Text('Store: ${storeName.text} (${storeCode.text})     Date: ${DateFormat('dd/MM/yyyy').format(date)}'),pw.Text('POS: ${posNo.text}     Cashier: ${cashierName.text} (${cashierId.text})     Shift: $shift'),pw.SizedBox(height:12),
      pw.Table.fromTextArray(headers:['Denomination','Quantity','Amount'],data:rows,headerStyle:pw.TextStyle(fontWeight:pw.FontWeight.bold),border:pw.TableBorder.all(color:PdfColors.grey700),cellPadding:const pw.EdgeInsets.all(6)),pw.SizedBox(height:8),
      pw.Text('Total notes / coins: ${_noteCount()}'),pw.Text('Total cash: ₹${_fmt(totalCash)}',style:pw.TextStyle(fontWeight:pw.FontWeight.bold)),pw.SizedBox(height:8),
      pw.Table.fromTextArray(headers:['Adjustment','Amount'],data:[['Pick-up (-)','₹${_fmt(_n(pickup))}'],['Opening Float / Petty Cash (-)','₹${_fmt(_n(floatAmt))}'],['Loan (-)','₹${_fmt(_n(loan))}']],border:pw.TableBorder.all(color:PdfColors.grey700),cellPadding:const pw.EdgeInsets.all(6)),pw.SizedBox(height:8),
      pw.Text('CASH IN HAND: ₹${_fmt(cashInHand)}',style:pw.TextStyle(fontSize:15,fontWeight:pw.FontWeight.bold)),if(expected.text.isNotEmpty)pw.Text('Expected: ₹${_fmt(_n(expected))}    Difference: ${difference!>=0?'+':''}₹${_fmt(difference!)}'),pw.Spacer(),
      pw.Row(mainAxisAlignment:pw.MainAxisAlignment.spaceBetween,children:[pw.Text('Cashier Signature: __________________'),pw.Text('Supervisor Signature: __________________')])
    ]))); return doc.save();
  }
  Future<void> _pdf({bool share=false}) async { final bytes=await _makePdf(); if(share){await Printing.sharePdf(bytes:bytes,filename:'CashMate_${DateFormat('yyyyMMdd').format(date)}.pdf');}else{await Printing.layoutPdf(onLayout:(_)=>bytes);} }

  Future<void> _history() async {
    final p=await SharedPreferences.getInstance(); final all=p.getStringList('declarations')??[]; if(!mounted)return;
    final search=TextEditingController(); DateTime? filterDate;
    await showModalBottomSheet(context:context,isScrollControlled:true,builder:(sheetContext)=>StatefulBuilder(builder:(ctx,setSheet)=>SafeArea(child:SizedBox(height:MediaQuery.of(ctx).size.height*.82,child:Column(children:[
      const Padding(padding:EdgeInsets.all(16),child:Text('Declaration History',style:TextStyle(fontSize:19,fontWeight:FontWeight.bold))),
      Padding(padding:const EdgeInsets.symmetric(horizontal:14),child:Row(children:[Expanded(child:TextField(controller:search,onChanged:(_)=>setSheet((){}),decoration:const InputDecoration(prefixIcon:Icon(Icons.search),hintText:'Search store / cashier'))),IconButton(tooltip:'Filter date',onPressed:()async{final d=await showDatePicker(context:ctx,initialDate:filterDate??DateTime.now(),firstDate:DateTime(2020),lastDate:DateTime(2100));setSheet(()=>filterDate=d);},icon:const Icon(Icons.calendar_month)),if(filterDate!=null)IconButton(onPressed:()=>setSheet(()=>filterDate=null),icon:const Icon(Icons.filter_alt_off))])),
      if(filterDate!=null)Padding(padding:const EdgeInsets.all(6),child:Text('Date: ${DateFormat('dd MMM yyyy').format(filterDate!)}')),
      Expanded(child:Builder(builder:(_){final filtered=all.where((s){final r=jsonDecode(s) as Map<String,dynamic>;final hay='${r['storeName']} ${r['cashierName']} ${r['storeCode']}'.toLowerCase();final d=DateTime.tryParse(r['date']??'');return hay.contains(search.text.toLowerCase())&&(filterDate==null||(d!=null&&d.year==filterDate!.year&&d.month==filterDate!.month&&d.day==filterDate!.day));}).toList(); if(filtered.isEmpty)return const Center(child:Text('No matching declarations'));return ListView.builder(itemCount:filtered.length,itemBuilder:(_,i){final r=jsonDecode(filtered[i]) as Map<String,dynamic>;final d=DateTime.tryParse(r['date']??'')??DateTime.now();return ListTile(leading:const CircleAvatar(child:Icon(Icons.receipt_long)),title:Text((r['storeName']??'Cash Declaration').toString()),subtitle:Text('${DateFormat('dd MMM yyyy').format(d)} • ${r['cashierName']??''} • ${r['shift']??''}'),trailing:Text('₹${_fmt((r['cashInHand']??0) as int)}'));});}))
    ])))));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar:AppBar(title:const Text('CashMate',style:TextStyle(fontWeight:FontWeight.w800)),actions:[IconButton(tooltip:'History',onPressed:_history,icon:const Icon(Icons.history)),IconButton(tooltip:widget.dark?'Light mode':'Dark mode',onPressed:()=>widget.onThemeChanged(!widget.dark),icon:Icon(widget.dark?Icons.light_mode:Icons.dark_mode)),IconButton(tooltip:'Clear all',onPressed:_clear,icon:const Icon(Icons.delete_outline))]),
    body:ListView(padding:const EdgeInsets.fromLTRB(16,12,16,18),children:[
      Container(padding:const EdgeInsets.all(20),decoration:BoxDecoration(color:green,borderRadius:BorderRadius.circular(20)),child:const Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('CASH DECLARATION',style:TextStyle(color:Colors.white,fontSize:21,fontWeight:FontWeight.w900)),SizedBox(height:4),Text('Fast • Accurate • Simple',style:TextStyle(color:Colors.white70))]),),const SizedBox(height:14),
      _section('Store & Cashier Details',Column(children:[Row(children:[Expanded(child:_field('Store Code',storeCode)),const SizedBox(width:10),Expanded(child:_field('Store Name',storeName))]),const SizedBox(height:10),Row(children:[Expanded(child:_field('POS No.',posNo)),const SizedBox(width:10),Expanded(child:_field('Cashier ID',cashierId))]),const SizedBox(height:10),_field('Cashier Name',cashierName),CheckboxListTile(contentPadding:EdgeInsets.zero,value:saveDefault,onChanged:(v)=>setState(()=>saveDefault=v??false),title:const Text('Save as Default Profile'),controlAffinity:ListTileControlAffinity.leading),const SizedBox(height:4),Row(children:[Expanded(child:DropdownButtonFormField<String>(value:shift,decoration:_dec('Shift'),items:['Morning','Evening','Closing'].map((s)=>DropdownMenuItem(value:s,child:Text(s))).toList(),onChanged:(v)=>setState(()=>shift=v??'Morning'))),const SizedBox(width:10),Expanded(child:InkWell(onTap:_chooseDate,child:InputDecorator(decoration:_dec('Date'),child:Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[Text(DateFormat('dd/MM/yy').format(date)),const Icon(Icons.calendar_month,size:18)]))))])])),
      _section('Cash Denomination',Column(children:[SwitchListTile(contentPadding:EdgeInsets.zero,title:const Text('Show ₹2,000 note (optional)'),subtitle:const Text('Withdrawn from circulation; enable only if needed'),value:show2000,onChanged:(v)=>setState(()=>show2000=v)),Container(padding:const EdgeInsets.symmetric(vertical:9),decoration:BoxDecoration(color:paleGreen,borderRadius:BorderRadius.circular(10)),child:const Row(children:[Expanded(flex:3,child:Text('  Denomination',style:TextStyle(fontWeight:FontWeight.bold))),Expanded(flex:4,child:Text('Quantity  − / +',textAlign:TextAlign.center,style:TextStyle(fontWeight:FontWeight.bold))),Expanded(flex:2,child:Text('Amount',textAlign:TextAlign.end,style:TextStyle(fontWeight:FontWeight.bold)))])),...List.generate(denominations.length,(i){final enabled=i!=0||show2000;final q=_n(qty[i]);return Opacity(opacity:enabled?1:.35,child:Padding(padding:const EdgeInsets.symmetric(vertical:5),child:Row(children:[Expanded(flex:3,child:Text('₹${denominations[i]}${i>=7?' Coin':''}',style:const TextStyle(fontWeight:FontWeight.w600))),Expanded(flex:4,child:Row(mainAxisAlignment:MainAxisAlignment.center,children:[IconButton(visualDensity:VisualDensity.compact,onPressed:!enabled?null:()=>qty[i].text='${(q-1).clamp(0,999999)}',icon:const Icon(Icons.remove_circle_outline)),SizedBox(width:48,height:40,child:TextField(enabled:enabled,controller:qty[i],keyboardType:TextInputType.number,textAlign:TextAlign.center,decoration:_dec('0'))),IconButton(visualDensity:VisualDensity.compact,onPressed:!enabled?null:()=>qty[i].text='${q+1}',icon:const Icon(Icons.add_circle_outline))])),Expanded(flex:2,child:Text('₹${_fmt(enabled?q*denominations[i]:0)}',textAlign:TextAlign.end,style:const TextStyle(fontWeight:FontWeight.w600)))])));}),const Divider(height:22),Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[const Text('TOTAL CASH',style:TextStyle(fontWeight:FontWeight.w900,fontSize:16)),Text('₹${_fmt(totalCash)}',style:const TextStyle(fontWeight:FontWeight.w900,fontSize:18,color:green))])])),
      _section('Cash Adjustments',Column(children:[Row(children:[Expanded(child:_field('Pick-up (-)',pickup,number:true)),const SizedBox(width:10),Expanded(child:_field('Opening Float / Petty Cash (-)',floatAmt,number:true))]),const SizedBox(height:10),_field('Loan (-)',loan,number:true),const SizedBox(height:10),_field('System Cash / Expected Cash',expected,number:true)])),
      Container(padding:const EdgeInsets.all(18),decoration:BoxDecoration(color:green,borderRadius:BorderRadius.circular(18)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Text('FINAL CASH IN HAND',style:TextStyle(color:Colors.white70,fontWeight:FontWeight.bold,letterSpacing:1)),const SizedBox(height:7),Text('₹${_fmt(cashInHand)}',style:const TextStyle(color:Colors.white,fontSize:30,fontWeight:FontWeight.w900)),const SizedBox(height:8),if(difference!=null)Container(width:double.infinity,padding:const EdgeInsets.all(10),decoration:BoxDecoration(color:difference==0?Colors.green:difference!<0?Colors.red:Colors.orange,borderRadius:BorderRadius.circular(10)),child:Text(difference==0?'MATCHED • ₹0':difference!<0?'SHORT • ₹${_fmt(difference!.abs())}':'EXCESS • +₹${_fmt(difference!)}',style:const TextStyle(color:Colors.white,fontWeight:FontWeight.bold))),const SizedBox(height:4),const Text('Total Cash − Pick-up − Opening Float − Loan',style:TextStyle(color:Colors.white70,fontSize:12))])),const SizedBox(height:14),
      Row(children:[Expanded(child:FilledButton.icon(onPressed:_save,icon:const Icon(Icons.save),label:const Text('Save Declaration'))),const SizedBox(width:10),Expanded(child:OutlinedButton.icon(onPressed:()=>_pdf(share:true),icon:const Icon(Icons.share),label:const Text('Share Slip')))]),const SizedBox(height:8),OutlinedButton.icon(onPressed:()=>_pdf(),icon:const Icon(Icons.picture_as_pdf),label:const Text('PDF / Print')),
      const SizedBox(height:18),const Center(child:Text('CashMate • Cash Declaration Calculator',style:TextStyle(color:Colors.grey,fontSize:11)))
    ]),
    bottomNavigationBar:SafeArea(child:Container(padding:const EdgeInsets.fromLTRB(16,10,16,10),decoration:BoxDecoration(color:Theme.of(context).cardColor,boxShadow:[BoxShadow(color:Colors.black.withOpacity(.08),blurRadius:12,offset:const Offset(0,-3))]),child:Row(children:[Expanded(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[Text('₹${_fmt(totalCash)}',style:const TextStyle(fontSize:19,fontWeight:FontWeight.w900,color:green)),Text('${_noteCount()} notes / coins',style:Theme.of(context).textTheme.labelSmall)])),FilledButton.icon(onPressed:()=>_pdf(share:true),icon:const Icon(Icons.send),label:const Text('Generate / Share Slip'))]))),
  );
}
