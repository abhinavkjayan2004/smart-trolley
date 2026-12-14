import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'payment_screen.dart';

class BillScreen extends StatefulWidget {
  final String sessionId;
  final String trolleyId;

  const BillScreen({
    super.key,
    required this.sessionId,
    required this.trolleyId,
  });

  @override
  State<BillScreen> createState() => _BillScreenState();
}

class _BillScreenState extends State<BillScreen> {
  static const double taxRatePercent = 5.0;
  static const Color _green = Color(0xFF8BC34A);

  late final MobileScannerController _scannerController;

  bool _isProcessing = false;
  String? _lastCode;
  DateTime _lastCodeTime = DateTime.fromMillisecondsSinceEpoch(0);

  static const Duration _sameCodeCooldown = Duration(seconds: 3);

  @override
  void initState() {
    super.initState();

    _scannerController = MobileScannerController(
      formats: const [BarcodeFormat.ean13],
      detectionSpeed: DetectionSpeed.normal,
      // explicitly enable or let autoStart handle it cleanly
      autoStart: true,
    );
  }

  @override
  void dispose() {
    _scannerController.dispose();
    super.dispose();
  }

  // Helper to suppress unawaited futures lints safely
  void _unawaited(Future<void> future) {}

  Future<void> _handleBarcodeCapture(BarcodeCapture capture) async {
    if (_isProcessing) return;

    final List<Barcode> barcodes = capture.barcodes;
    if (barcodes.isEmpty) return;

    final String? barcode = barcodes.first.rawValue;
    if (barcode == null || barcode.isEmpty) return;

    final DateTime now = DateTime.now();

    if (barcode == _lastCode &&
        now.difference(_lastCodeTime) < _sameCodeCooldown) {
      return;
    }

    _isProcessing = true;
    _lastCode = barcode;
    _lastCodeTime = now;

    try {
      final productDoc = await FirebaseFirestore.instance
          .collection('products')
          .doc(barcode)
          .get();

      if (!mounted) return;

      if (!productDoc.exists) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Product not found: $barcode')));
        return;
      }

      final Map<String, dynamic> productData = productDoc.data()!;

      final String name = (productData['name'] ?? 'Unknown').toString();
      final double price = (productData['price'] as num? ?? 0).toDouble();
      final double discount = (productData['discount'] as num? ?? 0).toDouble();
      final double finalPrice = price - discount;

      final sessionRef = FirebaseFirestore.instance
          .collection('sessions')
          .doc(widget.sessionId);

      await sessionRef.update({
        'items': FieldValue.arrayUnion([
          {
            'sku': barcode,
            'name': name,
            'price': price,
            'discount': discount,
            'final_price': finalPrice,
            'scanned_at': DateTime.now().microsecondsSinceEpoch,
          },
        ]),
        'total': FieldValue.increment(finalPrice),
      });

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Added: $name (₹${finalPrice.toStringAsFixed(2)})'),
          backgroundColor: _green,
          duration: const Duration(seconds: 2),
        ),
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Error adding item: $error')));
    } finally {
      if (mounted) {
        setState(() {
          _isProcessing = false;
        });
      } else {
        _isProcessing = false;
      }
    }
  }

  List<Map<String, dynamic>> _groupItems(List<Map<String, dynamic>> items) {
    final Map<String, Map<String, dynamic>> groupedItems = {};

    for (final Map<String, dynamic> item in items) {
      final String sku = (item['sku'] ?? item['name'] ?? 'unknown').toString();
      final double itemPrice = (item['final_price'] as num? ?? 0).toDouble();

      if (groupedItems.containsKey(sku)) {
        groupedItems[sku]!['qty'] = (groupedItems[sku]!['qty'] as int) + 1;
        groupedItems[sku]!['amount'] =
            (groupedItems[sku]!['amount'] as double) + itemPrice;
      } else {
        groupedItems[sku] = {
          'name': (item['name'] ?? item['sku'] ?? 'Unknown').toString(),
          'rate': itemPrice,
          'qty': 1,
          'amount': itemPrice,
        };
      }
    }

    return groupedItems.values.toList();
  }

  List<Map<String, dynamic>> _readItems(dynamic value) {
    if (value is! List) return <Map<String, dynamic>>[];

    return value
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 1,
        iconTheme: const IconThemeData(color: Colors.black87),
        title: Row(
          children: [
            const Icon(Icons.shopping_cart, color: _green, size: 24),
            const SizedBox(width: 8),
            Text(
              'Trolley: ${widget.trolleyId}',
              style: const TextStyle(
                color: Colors.black87,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Top section: live barcode camera scanner.
            Expanded(
              flex: 4,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: MobileScanner(
                      controller: _scannerController,
                      onDetect: _handleBarcodeCapture,
                      errorBuilder: (context, error) {
                        return Center(
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(16),
                            color: Colors.white,
                            child: Text(
                              'Camera error: ${error.errorCode.name}',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Colors.red,
                                fontSize: 14,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  IgnorePointer(
                    child: Center(
                      child: Container(
                        width: 240,
                        height: 120,
                        decoration: BoxDecoration(
                          border: Border.all(color: _green, width: 3),
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: 12,
                    left: 0,
                    right: 0,
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black54,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Text(
                          'Align barcode within frame to scan',
                          style: TextStyle(color: Colors.white, fontSize: 12),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Bottom section: live tax invoice and cart.
            Expanded(
              flex: 6,
              child: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                stream: FirebaseFirestore.instance
                    .collection('sessions')
                    .doc(widget.sessionId)
                    .snapshots(),
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(
                          'Unable to load bill: ${snapshot.error}',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    );
                  }

                  if (!snapshot.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  final Map<String, dynamic>? data = snapshot.data!.data();

                  if (data == null) {
                    return const Center(child: Text('Session not found'));
                  }

                  final List<Map<String, dynamic>> rawItems = _readItems(
                    data['items'],
                  );
                  final List<Map<String, dynamic>> groupedItems = _groupItems(
                    rawItems,
                  );

                  final double amount = (data['total'] as num? ?? 0).toDouble();
                  final double taxAmount = amount * taxRatePercent / 100;
                  final double grandTotal = amount + taxAmount;

                  final dynamic createdAtValue = data['created_at'];
                  final DateTime createdAt = createdAtValue is Timestamp
                      ? createdAtValue.toDate()
                      : DateTime.now();

                  final String billNo = widget.sessionId.length >= 6
                      ? widget.sessionId.substring(0, 6).toUpperCase()
                      : widget.sessionId.toUpperCase();

                  return Column(
                    children: [
                      Expanded(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(16),
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(16),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.05),
                                  blurRadius: 10,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                const Center(
                                  child: Text(
                                    'TAX INVOICE',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                      letterSpacing: 1,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                const Divider(),
                                _invoiceMetaRow('Bill No', billNo),
                                _invoiceMetaRow(
                                  'Date',
                                  DateFormat(
                                    'yyyy-MM-dd HH:mm',
                                  ).format(createdAt),
                                ),
                                _invoiceMetaRow('Trolley', widget.trolleyId),
                                const Divider(),
                                const Padding(
                                  padding: EdgeInsets.symmetric(vertical: 4),
                                  child: Row(
                                    children: [
                                      SizedBox(
                                        width: 24,
                                        child: Text(
                                          'No',
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 11,
                                          ),
                                        ),
                                      ),
                                      Expanded(
                                        flex: 3,
                                        child: Text(
                                          'ITEM NAME',
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 11,
                                          ),
                                        ),
                                      ),
                                      Expanded(
                                        flex: 1,
                                        child: Text(
                                          'QTY',
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 11,
                                          ),
                                        ),
                                      ),
                                      Expanded(
                                        flex: 2,
                                        child: Text(
                                          'RATE',
                                          textAlign: TextAlign.right,
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 11,
                                          ),
                                        ),
                                      ),
                                      Expanded(
                                        flex: 2,
                                        child: Text(
                                          'AMNT ₹',
                                          textAlign: TextAlign.right,
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 11,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const Divider(height: 1),
                                if (groupedItems.isEmpty)
                                  const Padding(
                                    padding: EdgeInsets.symmetric(vertical: 16),
                                    child: Center(
                                      child: Text(
                                        'Waiting for items to be scanned...',
                                        style: TextStyle(
                                          color: Colors.black45,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ),
                                  )
                                else
                                  ...groupedItems.asMap().entries.map((entry) {
                                    final int index = entry.key + 1;
                                    final Map<String, dynamic> item =
                                        entry.value;

                                    return Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 4,
                                      ),
                                      child: Row(
                                        children: [
                                          SizedBox(
                                            width: 24,
                                            child: Text(
                                              '$index',
                                              style: const TextStyle(
                                                fontSize: 12,
                                              ),
                                            ),
                                          ),
                                          Expanded(
                                            flex: 3,
                                            child: Text(
                                              item['name'].toString(),
                                              style: const TextStyle(
                                                fontSize: 12,
                                              ),
                                            ),
                                          ),
                                          Expanded(
                                            flex: 1,
                                            child: Text(
                                              '${item['qty']}',
                                              textAlign: TextAlign.center,
                                              style: const TextStyle(
                                                fontSize: 12,
                                              ),
                                            ),
                                          ),
                                          Expanded(
                                            flex: 2,
                                            child: Text(
                                              (item['rate'] as num)
                                                  .toStringAsFixed(2),
                                              textAlign: TextAlign.right,
                                              style: const TextStyle(
                                                fontSize: 12,
                                              ),
                                            ),
                                          ),
                                          Expanded(
                                            flex: 2,
                                            child: Text(
                                              (item['amount'] as num)
                                                  .toStringAsFixed(2),
                                              textAlign: TextAlign.right,
                                              style: const TextStyle(
                                                fontSize: 12,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                  }),
                                const Divider(),
                                _invoiceTotalRow('Amount ₹', amount),
                                _invoiceTotalRow(
                                  'Tax Amount @'
                                  '${taxRatePercent.toStringAsFixed(0)}%',
                                  taxAmount,
                                ),
                                const Divider(),
                                _invoiceTotalRow(
                                  'Total Amount ₹',
                                  grandTotal,
                                  bold: true,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                        color: Colors.white,
                        child: SizedBox(
                          width: double.infinity,
                          height: 48,
                          child: ElevatedButton(
                            onPressed: rawItems.isEmpty
                                ? null
                                : () async {
                                    await _scannerController.stop();

                                    if (!context.mounted) return;

                                    await Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => PaymentScreen(
                                          sessionId: widget.sessionId,
                                          trolleyId: widget.trolleyId,
                                          total: grandTotal,
                                        ),
                                      ),
                                    );
                                  },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: rawItems.isEmpty
                                  ? Colors.grey.shade300
                                  : _green,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(24),
                              ),
                              elevation: 0,
                            ),
                            child: const Text(
                              'Finish Shopping',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                                fontSize: 16,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _invoiceMetaRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 12, color: Colors.black54),
          ),
          Text(value, style: const TextStyle(fontSize: 12)),
        ],
      ),
    );
  }

  Widget _invoiceTotalRow(String label, double value, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: bold ? 14 : 12,
              fontWeight: bold ? FontWeight.bold : FontWeight.normal,
            ),
          ),
          Text(
            value.toStringAsFixed(2),
            style: TextStyle(
              fontSize: bold ? 14 : 12,
              fontWeight: bold ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ],
      ),
    );
  }
}
