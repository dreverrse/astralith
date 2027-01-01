import 'dart:io';
import 'package:csv/csv.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';
import '../core/l10n/app_strings.dart';
import '../core/utils/currency_formatter.dart';
import '../data/models/transaction_record.dart';
import '../data/models/wallet_card.dart';

/// Export transactions to CSV or PDF (PRD Section 5.6.4)
class ExportService {
  static Future<String> exportCsv({
    required List<TransactionRecord> transactions,
    required Map<String, WalletCard> cardsById,
    required String displayCurrency,
    String languageCode = 'en',
  }) async {
    final s = AppStrings.of(languageCode);
    final isId = languageCode == 'id';
    final rows = <List<dynamic>>[
      isId
          ? [
              'Tanggal',
              'Merchant',
              'Kategori',
              'Jenis',
              'Dompet',
              'Nominal ($displayCurrency)',
              'Catatan',
              'Status',
            ]
          : [
              'Date',
              'Merchant',
              'Category',
              'Type',
              'Wallet',
              'Amount ($displayCurrency)',
              'Note',
              'Status',
            ],
    ];

    final df = DateFormat('yyyy-MM-dd HH:mm');
    for (final tx in transactions) {
      final card = tx.cardId != null ? cardsById[tx.cardId!] : null;
      final converted = CurrencyFormatter.convert(
        amount: tx.amount,
        fromCurrency: tx.currency,
        toCurrency: displayCurrency,
      );
      final walletLabel = card != null
          ? '${card.label} (**** ${card.lastFour})'
          : tx.displayWalletLabel(null, isId: isId);
      final amountCell = switch (tx.type) {
        TransactionType.income => converted.toStringAsFixed(2),
        TransactionType.transfer => converted.toStringAsFixed(2),
        TransactionType.expense => (-converted).toStringAsFixed(2),
      };
      rows.add([
        df.format(tx.createdAt),
        tx.merchantName,
        s.categoryLabel(tx.category),
        tx.type.dbValue,
        walletLabel,
        amountCell,
        tx.note ?? '',
        tx.status.dbValue,
      ]);
    }

    final csvString = const ListToCsvConverter().convert(rows);
    final dir = await getTemporaryDirectory();
    final filename =
        'astralith_report_${DateFormat('yyyyMMdd_HHmmss').format(DateTime.now())}.csv';
    final file = File(p.join(dir.path, filename));
    await file.writeAsString(csvString);

    await Share.shareXFiles(
      [XFile(file.path)],
      subject: 'Astralith Transactions Export (CSV)',
    );
    return file.path;
  }

  static Future<String> exportPdf({
    required List<TransactionRecord> transactions,
    required Map<String, WalletCard> cardsById,
    required String displayCurrency,
    required double totalBalance,
    String languageCode = 'en',
  }) async {
    final s = AppStrings.of(languageCode);
    final isId = languageCode == 'id';
    final pdf = pw.Document();
    final df = DateFormat('dd MMM yyyy, HH:mm');

    double totalExpense = 0;
    double totalIncome = 0;
    for (final tx in transactions) {
      final converted = CurrencyFormatter.convert(
        amount: tx.amount,
        fromCurrency: tx.currency,
        toCurrency: displayCurrency,
      );
      if (tx.isConsumptionExpense) totalExpense += converted;
      if (tx.isRealIncome) totalIncome += converted;
    }

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        build: (context) => [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    'ASTRALITH',
                    style: pw.TextStyle(
                      fontSize: 22,
                      fontWeight: pw.FontWeight.bold,
                      letterSpacing: 1.4,
                    ),
                  ),
                  pw.SizedBox(height: 4),
                  pw.Text(
                    'Personal Finance Statement',
                    style: const pw.TextStyle(fontSize: 11, color: PdfColors.grey700),
                  ),
                ],
              ),
              pw.Text(
                DateFormat('dd MMM yyyy').format(DateTime.now()),
                style: const pw.TextStyle(fontSize: 11, color: PdfColors.grey700),
              ),
            ],
          ),
          pw.SizedBox(height: 18),
          pw.Container(
            padding: const pw.EdgeInsets.all(14),
            decoration: pw.BoxDecoration(
              color: PdfColors.grey100,
              borderRadius: pw.BorderRadius.circular(8),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                _summaryCol(
                  'Total Active Balance',
                  CurrencyFormatter.formatInline(totalBalance, currency: displayCurrency),
                ),
                _summaryCol(
                  'Total Income',
                  CurrencyFormatter.formatInline(totalIncome, currency: displayCurrency),
                ),
                _summaryCol(
                  'Total Spending',
                  CurrencyFormatter.formatInline(totalExpense, currency: displayCurrency),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 20),
          pw.TableHelper.fromTextArray(
            headerStyle: pw.TextStyle(
              fontWeight: pw.FontWeight.bold,
              fontSize: 9,
              color: PdfColors.white,
            ),
            headerDecoration: const pw.BoxDecoration(color: PdfColors.black),
            cellStyle: const pw.TextStyle(fontSize: 9),
            cellPadding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 6),
            headers: isId
                ? const ['Tanggal', 'Merchant', 'Kategori', 'Dompet', 'Nominal']
                : const ['Date', 'Merchant', 'Category', 'Wallet', 'Amount'],
            data: transactions.map((tx) {
              final card = tx.cardId != null ? cardsById[tx.cardId!] : null;
              final amt = CurrencyFormatter.convert(
                amount: tx.amount,
                fromCurrency: tx.currency,
                toCurrency: displayCurrency,
              );
              final amtFormatted = tx.type == TransactionType.transfer
                  ? CurrencyFormatter.formatInline(
                      amt,
                      currency: displayCurrency,
                      languageCode: languageCode,
                    )
                  : CurrencyFormatter.formatTransactionRow(
                      amt,
                      currency: displayCurrency,
                      isIncome: tx.type == TransactionType.income,
                      languageCode: languageCode,
                    );
              return [
                df.format(tx.createdAt),
                tx.merchantName,
                s.categoryLabel(tx.category),
                tx.displayWalletLabel(card?.label, isId: isId),
                amtFormatted,
              ];
            }).toList(),
          ),
        ],
      ),
    );

    final dir = await getTemporaryDirectory();
    final filename =
        'astralith_statement_${DateFormat('yyyyMMdd_HHmmss').format(DateTime.now())}.pdf';
    final file = File(p.join(dir.path, filename));
    await file.writeAsBytes(await pdf.save());

    await Share.shareXFiles(
      [XFile(file.path)],
      subject: 'Astralith Financial Statement (PDF)',
    );
    return file.path;
  }

  static pw.Widget _summaryCol(String label, String value) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(label, style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
        pw.SizedBox(height: 4),
        pw.Text(
          value,
          style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold),
        ),
      ],
    );
  }
}
