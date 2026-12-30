import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../config/api_config.dart';
import '../models/models.dart';
import '../services/api_service.dart';
import '../state/app_state.dart';

class CustomerDashboardScreen extends StatefulWidget {
  final AppState state;
  const CustomerDashboardScreen({super.key, required this.state});

  @override
  State<CustomerDashboardScreen> createState() => _CustomerDashboardScreenState();
}

class _CustomerDashboardScreenState extends State<CustomerDashboardScreen> {
  List<OrderRecord> _orders = [];
  List<Map<String, dynamic>> _txns = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadDash();
  }

  Future<void> _loadDash() async {
    setState(() => _loading = true);
    final res = await ApiService.getJson('cust_dashboard', {'auth_token': widget.state.authToken, 'phone': widget.state.custPhone});
    setState(() {
      _loading = false;
      _orders = ((res['orders'] as List?) ?? []).map((e) => OrderRecord.fromJson(e as Map<String, dynamic>)).toList();
      _txns = ((res['wallet_txns'] as List?) ?? []).cast<Map<String, dynamic>>();
    });
    await widget.state.refreshBootstrap();
  }

  Future<void> _promptCancel(String orderCode) async {
    final remarkCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('Cancel $orderCode?'),
        content: TextField(
          controller: remarkCtrl,
          maxLines: 2,
          decoration: const InputDecoration(labelText: 'Remark / Reason (optional — not mandatory)', border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Keep')),
          FilledButton(style: FilledButton.styleFrom(backgroundColor: Colors.red), onPressed: () => Navigator.pop(context, true), child: const Text('Confirm Cancel')),
        ],
      ),
    );
    if (ok == true) {
      final res = await ApiService.postForm('cancel_order', {'order_code': orderCode, 'remark': remarkCtrl.text.trim(), 'auth_token': widget.state.authToken});
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${res['msg'] ?? ''}')));
      await _loadDash();
    }
  }

  Future<void> _shareReferral() async {
    final st = widget.state;
    final rAmt = st.settings.referralRewardAmount.toStringAsFixed(0);
    final fAmt = st.settings.referralFriendAmount.toStringAsFixed(0);
    final msg = 'Order fresh daily produce from ${st.settings.brandName}! Use my referral code ${st.custRefCode} — You get ₹$fAmt & I get ₹$rAmt in wallet after your 1st delivered order! ${ApiConfig.baseUrl}?ref=${st.custRefCode}';
    await launchUrl(Uri.parse('https://wa.me/?text=${Uri.encodeComponent(msg)}'), mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final st = widget.state;
    final rAmt = st.settings.referralRewardAmount.toStringAsFixed(0);
    final fAmt = st.settings.referralFriendAmount.toStringAsFixed(0);
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF0A5C36),
        foregroundColor: Colors.white,
        title: const Text('Customer Dashboard'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () async {
              await st.logoutCustomer();
              if (context.mounted) Navigator.pop(context);
            },
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadDash,
        child: ListView(
          padding: const EdgeInsets.all(14),
          children: [
            // Wallet & Refer & Earn Card
            Card(
              color: const Color(0xFFECFDF5),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('WALLET BALANCE', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Colors.black54)),
                            Text('₹${st.custWallet.toStringAsFixed(2)}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: Color(0xFF0A5C36))),
                          ],
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            const Text('REFERRAL CODE', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Colors.black54)),
                            Text(st.custRefCode.isEmpty ? '-' : st.custRefCode, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text('Refer a friend: ₹$rAmt added to your wallet AND ₹$fAmt to your friend after their 1st delivered order!', style: const TextStyle(fontSize: 12, color: Colors.black87)),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            icon: const Icon(Icons.copy, size: 15),
                            label: const Text('Copy Code'),
                            onPressed: () {
                              Clipboard.setData(ClipboardData(text: st.custRefCode));
                              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Copied: ${st.custRefCode}')));
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(backgroundColor: const Color(0xFF16A34A)),
                            icon: const Icon(Icons.share, size: 15),
                            label: const Text('Refer Friend'),
                            onPressed: _shareReferral,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            const Text('MY ORDERS', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13, color: Color(0xFF064E3B))),
            const SizedBox(height: 8),
            if (_loading) const Center(child: Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator()))
            else if (_orders.isEmpty) const Card(child: Padding(padding: EdgeInsets.all(16), child: Text('No orders yet.')))
            else
              ..._orders.map((o) => Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(o.orderCode, style: const TextStyle(fontWeight: FontWeight.w900)),
                              Chip(label: Text(o.status.toUpperCase(), style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold)), visualDensity: VisualDensity.compact),
                            ],
                          ),
                          Text('Next-Day Slot: ${o.slotDate} (${o.slotWindow}) · ${o.paymentMethod.toUpperCase()} (${o.paymentStatus})', style: const TextStyle(fontSize: 12, color: Colors.black54)),
                          Text('Total: ₹${o.grandTotal.toStringAsFixed(2)}${o.walletUsed > 0 ? ' (Wallet: -₹${o.walletUsed.toStringAsFixed(0)})' : ''}', style: const TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF0A5C36))),
                          if (o.deliveryBoyName.isNotEmpty) Text('Delivery Boy: ${o.deliveryBoyName} (${o.deliveryBoyPhone})', style: const TextStyle(fontSize: 12, color: Color(0xFF0A5C36))),
                          if (o.cancelRemark.isNotEmpty) Text('Cancel Remark: ${o.cancelRemark}', style: const TextStyle(fontSize: 12, color: Colors.red)),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              OutlinedButton.icon(
                                icon: const Icon(Icons.receipt, size: 15),
                                label: const Text('Invoice', style: TextStyle(fontSize: 12)),
                                onPressed: () => launchUrl(Uri.parse('${ApiConfig.invoiceBaseUrl}${o.orderCode}'), mode: LaunchMode.externalApplication),
                              ),
                              const SizedBox(width: 8),
                              if (o.canCancel)
                                OutlinedButton(
                                  style: OutlinedButton.styleFrom(foregroundColor: Colors.red),
                                  onPressed: () => _promptCancel(o.orderCode),
                                  child: const Text('Cancel Order', style: TextStyle(fontSize: 12)),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  )),
            if (_txns.isNotEmpty) ...[
              const SizedBox(height: 14),
              const Text('WALLET TRANSACTIONS', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13, color: Color(0xFF064E3B))),
              const SizedBox(height: 6),
              ..._txns.map((t) => ListTile(
                    dense: true,
                    title: Text('${t['note'] ?? ''}', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                    subtitle: Text('${t['created_at'] ?? ''}', style: const TextStyle(fontSize: 11)),
                    trailing: Text('${t['type'] == 'credit' ? '+' : '-'}₹${t['amount'] ?? 0}', style: TextStyle(fontWeight: FontWeight.w900, color: t['type'] == 'credit' ? const Color(0xFF0A5C36) : Colors.red)),
                  )),
            ],
          ],
        ),
      ),
    );
  }
}
