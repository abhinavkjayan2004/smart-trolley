import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'mqtt_service.dart';
import 'unlock_screen.dart';

enum PaymentMethod { upi, netbanking, cash }

class PaymentScreen extends StatefulWidget {
  final String sessionId;
  final String trolleyId;
  final double total;

  const PaymentScreen({
    super.key,
    required this.sessionId,
    required this.trolleyId,
    required this.total,
  });

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  PaymentMethod _selected = PaymentMethod.upi;
  bool _processing = false;

  Future<void> _confirmPayment() async {
    setState(() => _processing = true);

    await Future.delayed(const Duration(seconds: 2));

    await FirebaseFirestore.instance
        .collection('sessions')
        .doc(widget.sessionId)
        .update({
          'status': 'paid',
          'payment_method': _selected.name,
          'paid_at': FieldValue.serverTimestamp(),
        });

    await MqttService.publishOnce(
      topic: 'trolley/${widget.trolleyId}/checkout',
      message: 'UNLOCK_FINAL',
    );

    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const UnlockScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    const green = Color(0xFF8BC34A);

    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.black87),
        title: const Text('Payment', style: TextStyle(color: Colors.black87)),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.06),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    const Text(
                      'Amount to Pay',
                      style: TextStyle(color: Colors.black54),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '₹${widget.total.toStringAsFixed(2)}',
                      style: const TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 28),
              const Text(
                'Select Payment Method',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 12),
              _PaymentOptionTile(
                icon: Icons.qr_code,
                label: 'UPI',
                value: PaymentMethod.upi,
                groupValue: _selected,
                enabled: true,
                onTap: () => setState(() => _selected = PaymentMethod.upi),
              ),
              const SizedBox(height: 12),
              _PaymentOptionTile(
                icon: Icons.account_balance,
                label: 'Net Banking',
                value: PaymentMethod.netbanking,
                groupValue: _selected,
                enabled: false,
                subtitle: 'Coming soon',
                onTap: () {},
              ),
              const SizedBox(height: 12),
              _PaymentOptionTile(
                icon: Icons.payments_outlined,
                label: 'Cash',
                value: PaymentMethod.cash,
                groupValue: _selected,
                enabled: true,
                subtitle: 'Pay at the counter',
                onTap: () => setState(() => _selected = PaymentMethod.cash),
              ),
              const Spacer(),
              SizedBox(
                height: 48,
                child: ElevatedButton(
                  onPressed: _processing ? null : _confirmPayment,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _processing ? Colors.grey.shade400 : green,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24),
                    ),
                    elevation: 0,
                  ),
                  child: _processing
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(
                          _selected == PaymentMethod.cash
                              ? 'Confirm Cash Payment'
                              : 'Pay ₹${widget.total.toStringAsFixed(2)}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                            fontSize: 16,
                          ),
                        ),
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}

class _PaymentOptionTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String? subtitle;
  final PaymentMethod value;
  final PaymentMethod groupValue;
  final bool enabled;
  final VoidCallback onTap;

  const _PaymentOptionTile({
    required this.icon,
    required this.label,
    this.subtitle,
    required this.value,
    required this.groupValue,
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    const green = Color(0xFF8BC34A);
    final selected = value == groupValue;

    return Opacity(
      opacity: enabled ? 1.0 : 0.5,
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? green : Colors.grey.shade200,
              width: selected ? 2 : 1,
            ),
          ),
          child: Row(
            children: [
              Icon(icon, color: selected ? green : Colors.black54),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: const TextStyle(fontSize: 15)),
                    if (subtitle != null)
                      Text(
                        subtitle!,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.black45,
                        ),
                      ),
                  ],
                ),
              ),
              if (selected) Icon(Icons.check_circle, color: green),
            ],
          ),
        ),
      ),
    );
  }
}
