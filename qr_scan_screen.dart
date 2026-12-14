import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'bill_screen.dart';

class QRScanScreen extends StatefulWidget {
  const QRScanScreen({super.key});
  @override
  State<QRScanScreen> createState() => _QRScanScreenState();
}

class _QRScanScreenState extends State<QRScanScreen> {
  bool _handled = false;

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_handled) return;
    final trolleyId = capture.barcodes.first.rawValue;
    if (trolleyId == null) return;

    setState(() => _handled = true);

    try {
      final user = FirebaseAuth.instance.currentUser;
      final sessionRef = FirebaseFirestore.instance
          .collection('sessions')
          .doc();

      await sessionRef.set({
        'user_id': user?.uid,
        'trolley_id': trolleyId,
        'status': 'active',
        'items': [],
        'total': 0,
        'created_at': FieldValue.serverTimestamp(),
      });

      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) =>
              BillScreen(sessionId: sessionRef.id, trolleyId: trolleyId),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Failed to start session: $e')));
      setState(() => _handled = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Scan Trolley QR')),
      body: MobileScanner(onDetect: _onDetect),
    );
  }
}
