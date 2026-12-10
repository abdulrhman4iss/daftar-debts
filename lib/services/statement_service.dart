import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../app/format.dart';
import '../models/customer.dart';

/// كشف حساب الزبون: نصي منسق (واتساب/SMS/نسخ) أو PDF — صاحب المحل يختار.
class StatementService {
  static String textStatement(Customer c) {
    final entries = [...c.entries]..sort((a, b) => a.date.compareTo(b.date));
    final b = StringBuffer()
      ..writeln('🧾 كشف حساب — ${c.name}')
      ..writeln('📅 ${dateFormat.format(DateTime.now())}')
      ..writeln('------------------------');
    if (entries.isEmpty) {
      b.writeln('لا توجد حركات بعد');
    }
    for (final e in entries) {
      b.writeln(
          '• ${dateFormat.format(e.date)}  ${e.isDebt ? 'دين' : 'دفعة'}: ${fmt(e.amount)}${e.note.isEmpty ? '' : '  (${e.note})'}');
    }
    b
      ..writeln('------------------------')
      ..writeln('💰 المبلغ الباقي: ${fmt(c.balance)}')
      ..writeln('شكرًا لتعاملك معنا 🌹');
    return b.toString();
  }

  static String _intlPhone(String phone) {
    var d = phone.replaceAll(RegExp(r'[^0-9]'), '');
    if (d.startsWith('00')) d = d.substring(2);
    if (d.startsWith('0')) d = d.substring(1);
    if (d.length == 9) d = '967$d'; // يمني بدون مفتاح الدولة
    return d;
  }

  static Future<void> whatsapp(Customer c) async {
    final phone = _intlPhone(c.phone);
    final text = Uri.encodeComponent(textStatement(c));
    final uri = Uri.parse(
        phone.isEmpty ? 'https://wa.me/?text=$text' : 'https://wa.me/$phone?text=$text');
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  static Future<void> sms(Customer c) async {
    final uri = Uri(
      scheme: 'sms',
      path: c.phone,
      queryParameters: {'body': textStatement(c)},
    );
    await launchUrl(uri);
  }

  static Future<void> copy(BuildContext context, Customer c) async {
    await Clipboard.setData(ClipboardData(text: textStatement(c)));
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم نسخ كشف الحساب ✅ الصقه في أي مكان')),
      );
    }
  }

  static Future<void> shareText(Customer c) =>
      Share.share(textStatement(c), subject: 'كشف حساب ${c.name}');

  /// PDF عربي بخط Almarai (يُجلب من Google Fonts أول مرة، فيحتاج إنترنت
  /// أول استخدام فقط). إن تعذر جلب الخط نولّد الملف بالخط الافتراضي
  /// حتى لا تتعطل الميزة.
  static Future<void> sharePdf(Customer c) async {
    pw.Font? regular;
    pw.Font? bold;
    try {
      regular = await PdfGoogleFonts.almaraiRegular();
      bold = await PdfGoogleFonts.almaraiBold();
    } catch (_) {
      regular = null;
      bold = null;
    }
    final entries = [...c.entries]..sort((a, b) => a.date.compareTo(b.date));
    final doc = pw.Document();
    final base = pw.TextStyle(font: regular, fontSize: 12);
    final boldStyle =
        pw.TextStyle(font: bold ?? regular, fontSize: 12, fontWeight: pw.FontWeight.bold);
    pw.Widget cell(String t, {bool header = false, PdfColor? color}) =>
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: pw.Text(
            t,
            textDirection: pw.TextDirection.rtl,
            style: (header ? boldStyle : base).copyWith(color: color),
          ),
        );
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(36),
        build: (_) => [
          pw.Directionality(
            textDirection: pw.TextDirection.rtl,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.stretch,
              children: [
                pw.Text('دفتر الديون',
                    textDirection: pw.TextDirection.rtl,
                    style: pw.TextStyle(
                        font: bold ?? regular,
                        fontSize: 24,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColor.fromInt(0xFFE65100))),
                pw.SizedBox(height: 4),
                pw.Text('كشف حساب — ${c.name}',
                    textDirection: pw.TextDirection.rtl,
                    style: pw.TextStyle(
                        font: bold ?? regular,
                        fontSize: 17,
                        fontWeight: pw.FontWeight.bold)),
                pw.Text('التاريخ: ${dateFormat.format(DateTime.now())}',
                    textDirection: pw.TextDirection.rtl, style: base),
                if (c.phone.isNotEmpty)
                  pw.Text('الجوال: ${c.phone}',
                      textDirection: pw.TextDirection.rtl, style: base),
                pw.SizedBox(height: 16),
                pw.Table(
                  border: pw.TableBorder.all(color: PdfColors.grey300),
                  children: [
                    pw.TableRow(
                      decoration:
                          const pw.BoxDecoration(color: PdfColor.fromInt(0xFFFFE0B2)),
                      children: [
                        cell('التاريخ', header: true),
                        cell('النوع', header: true),
                        cell('المبلغ', header: true),
                        cell('ملاحظة', header: true),
                      ],
                    ),
                    for (final e in entries)
                      pw.TableRow(children: [
                        cell(dateFormat.format(e.date)),
                        cell(e.isDebt ? 'دين' : 'دفعة',
                            color: e.isDebt ? PdfColors.red800 : PdfColors.green800),
                        cell(fmt(e.amount)),
                        cell(e.note),
                      ]),
                  ],
                ),
                pw.SizedBox(height: 16),
                pw.Container(
                  padding: const pw.EdgeInsets.all(14),
                  decoration: pw.BoxDecoration(
                    color: const PdfColor.fromInt(0xFFFFF3E0),
                    borderRadius: pw.BorderRadius.circular(10),
                  ),
                  child: pw.Text('المبلغ الباقي: ${fmt(c.balance)}',
                      textDirection: pw.TextDirection.rtl,
                      style: pw.TextStyle(
                          font: bold ?? regular,
                          fontSize: 16,
                          fontWeight: pw.FontWeight.bold)),
                ),
                pw.SizedBox(height: 10),
                pw.Text('شكرًا لتعاملك معنا — © issa',
                    textDirection: pw.TextDirection.rtl, style: base),
              ],
            ),
          ),
        ],
      ),
    );
    await Printing.sharePdf(
      bytes: await doc.save(),
      filename: 'كشف-حساب-${c.name}.pdf',
    );
  }
}
