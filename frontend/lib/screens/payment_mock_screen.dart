import 'dart:async';

import 'package:flutter/material.dart';

import '../app_localization.dart';
import '../models.dart';
import '../services/api_service.dart';
import '../session_controller.dart';
import '../theme/app_theme.dart';

class PaymentMockScreen extends StatefulWidget {
  const PaymentMockScreen({
    super.key,
    required this.activity,
    required this.localization,
    required this.sessionController,
  });

  final ActivityItem activity;
  final AppLocalization localization;
  final SessionController sessionController;

  @override
  State<PaymentMockScreen> createState() => _PaymentMockScreenState();
}

class _PaymentMockScreenState extends State<PaymentMockScreen> {
  int _selectedMethod = 0;
  bool _submitting = false;

  PaymentOrder? _paymentOrder;
  bool _paymentPolling = false;
  Timer? _pollTimer;
  int _pollCount = 0;
  static const int _maxPollCount = 60;

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  Future<void> _confirmPay() async {
    if (_selectedMethod != 0) {
      setState(() => _submitting = true);
      await Future<void>.delayed(const Duration(milliseconds: 650));
      if (!mounted) return;
      Navigator.pop(context, true);
      return;
    }

    setState(() => _submitting = true);
    try {
      final PaymentOrder order = await ApiService.instance.createPayment(
        activityId: widget.activity.id,
        amount: widget.activity.contractAmount,
        subject: widget.activity.name,
        paymentMethod: 'alipay',
      );

      if (!mounted) return;
      setState(() {
        _paymentOrder = order;
        _submitting = false;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _submitting = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  void _startPolling() {
    if (_paymentPolling || _paymentOrder == null) return;

    setState(() {
      _paymentPolling = true;
      _pollCount = 0;
    });

    _pollTimer = Timer.periodic(const Duration(seconds: 2), (Timer timer) async {
      _pollCount++;
      if (_pollCount > _maxPollCount) {
        timer.cancel();
        if (!mounted) return;
        setState(() => _paymentPolling = false);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(widget.localization.tr('paymentTimeout'))));
        return;
      }

      try {
        final PaymentOrder order = await ApiService.instance.queryPaymentOrder(
          _paymentOrder!.orderNo,
        );
        if (!mounted) return;

        if (order.status == 'paid') {
          timer.cancel();
          setState(() => _paymentPolling = false);
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(widget.localization.tr('paymentSuccess'))));
          Navigator.pop(context, true);
        }
      } on ApiException {
        // 继续轮询
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalization i18n = widget.localization;

    if (_paymentOrder != null) {
      return _buildPaymentWaitingView(i18n);
    }

    return Scaffold(
      appBar: AppBar(title: Text(i18n.tr('payTitle'))),
      body: Container(
        decoration: const BoxDecoration(gradient: AppTheme.pageGradient),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: <Widget>[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      widget.activity.name,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      i18n.tr('paySubtitle'),
                      style: const TextStyle(color: Color(0xFF6B7280)),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      '${i18n.tr('payAmount')}: ${widget.activity.contractAmount}',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            _PaymentMethodTile(
              icon: Icons.account_balance_wallet_outlined,
              title: '支付宝',
              selected: _selectedMethod == 0,
              onTap: () => setState(() => _selectedMethod = 0),
            ),
            _PaymentMethodTile(
              icon: Icons.chat_outlined,
              title: '微信支付',
              selected: _selectedMethod == 1,
              onTap: () => setState(() => _selectedMethod = 1),
            ),
            _PaymentMethodTile(
              icon: Icons.credit_card_outlined,
              title: '银行卡',
              selected: _selectedMethod == 2,
              onTap: () => setState(() => _selectedMethod = 2),
            ),
            const SizedBox(height: 16),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: AppTheme.brandGradient,
                borderRadius: BorderRadius.circular(14),
              ),
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _submitting ? null : _confirmPay,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.transparent,
                    shadowColor: Colors.transparent,
                  ),
                  icon: const Icon(Icons.check_circle_outline),
                  label: Text(
                    _submitting ? '${i18n.tr('payNow')}...' : i18n.tr('payNow'),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPaymentWaitingView(AppLocalization i18n) {
    final bool isMock = _paymentOrder!.qrCode.startsWith('MOCK_QR');

    if (!_paymentPolling && _pollCount == 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _startPolling());
    }

    return Scaffold(
      appBar: AppBar(title: Text(i18n.tr('payWithAlipay'))),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: <Widget>[
            const SizedBox(height: 20),
            Text(
              i18n.tr('paymentProcessing'),
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Text(
              '${i18n.tr('orderNo')}: ${_paymentOrder!.orderNo}',
              style: const TextStyle(color: Color(0xFF6B7280), fontSize: 13),
            ),
            const SizedBox(height: 24),
            Container(
              width: 200,
              height: 200,
              decoration: BoxDecoration(
                border: Border.all(color: const Color(0xFFE5E7EB)),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  const Icon(
                    Icons.qr_code_2,
                    size: 80,
                    color: Color(0xFF1677FF),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    isMock ? '模拟支付宝支付' : '支付宝扫码支付',
                    style: TextStyle(
                      color: const Color(0xFF6B7280),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            if (_paymentOrder!.status == 'pending')
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            const SizedBox(height: 16),
            if (isMock)
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _submitting ? null : () => _simulatePayment(i18n),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1677FF),
                    foregroundColor: Colors.white,
                  ),
                  child: Text(i18n.tr('simulatePayment')),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _simulatePayment(AppLocalization i18n) async {
    setState(() => _submitting = true);
    try {
      await ApiService.instance.simulatePaymentNotify(
        orderNo: _paymentOrder!.orderNo,
        tradeNo: 'MOCK_ALIPAY_${DateTime.now().millisecondsSinceEpoch}',
        totalAmount: _paymentOrder!.amount.toString(),
      );

      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('${i18n.tr('paymentFailed')}: $error')));
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }
}

class _PaymentMethodTile extends StatelessWidget {
  const _PaymentMethodTile({
    required this.icon,
    required this.title,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        onTap: onTap,
        leading: Icon(icon),
        title: Text(title),
        trailing: selected
            ? const Icon(Icons.check_circle, color: Color(0xFF22C55E))
            : const Icon(Icons.radio_button_unchecked),
      ),
    );
  }
}
