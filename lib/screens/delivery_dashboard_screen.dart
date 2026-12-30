import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/models.dart';
import '../services/api_service.dart';
import '../state/app_state.dart';

class DeliveryDashboardScreen extends StatefulWidget {
  final AppState state;
  const DeliveryDashboardScreen({super.key, required this.state});

  @override
  State<DeliveryDashboardScreen> createState() => _DeliveryDashboardScreenState();
}

class _DeliveryDashboardScreenState extends State<DeliveryDashboardScreen> {
  final _searchCtrl = TextEditingController();
  List<OrderRecord> _orders = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadAssigned();
  }

  Future<void> _loadAssigned() async {
    setState(() => _loading = true);
    final res = await ApiService.getJson('delivery_dashboard', {
      'delivery_token': widget.state.delToken,
      'q': _searchCtrl.text.trim(),
    });
    setState(() {
      _loading = false;
      _orders = ((res['orders'] as List?) ?? []).map((e) => OrderRecord.fromJson(e as Map<String, dynamic>)).toList();
    });
  }

  Future<void> _updateStatus(String code, String status) async {
    final res = await ApiService.postForm('delivery_update_status', {
      'delivery_token': widget.state.delToken,
      'order_code': code,
      'status': status,
    });
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${res['msg'] ?? ''}')));
    await _loadAssigned();
  }

  Future<void> _openLocation(OrderRecord o) async {
    final q = (o.lat.isNotEmpty && o.lng.isNotEmpty)
        ? '${o.lat},${o.lng}'
        : Uri.encodeComponent('${o.deliveryAddress} ${o.deliveryArea}');
    await launchUrl(Uri.parse('https://www.google.com/maps/search/?api=1&query=$q'), mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final st = widget.state;
    return Scaffold(
      backgroundColor: const Color(0xFFF3F7F4),
      appBar: AppBar(
        backgroundColor: const Color(0xFF064E3B),
        foregroundColor: Colors.white,
        title: Row(
          children: [
            Image.asset('assets/images/logo.png', width: 32, height: 32),
            const SizedBox(width: 8),
            Expanded(child: Text('Delivery · ${st.delName}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800))),
          ],
        ),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _loadAssigned),
          IconButton(icon: const Icon(Icons.logout), onPressed: () => st.clearDeliverySession()),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadAssigned,
        child: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            TextField(
              controller: _searchCtrl,
              onChanged: (_) => _loadAssigned(),
              decoration: InputDecoration(
                hintText: 'Search assigned order code, phone, area...',
                prefixIcon: const Icon(Icons.search),
                filled: true, fillColor: Colors.white, isDense: true,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            const SizedBox(height: 12),
            if (_loading) const Center(child: Padding(padding: EdgeInsets.all(32), child: CircularProgressIndicator()))
            else if (_orders.isEmpty) const Card(child: Padding(padding: EdgeInsets.all(20), child: Text('No assigned orders right now.')))
            else
              ..._orders.map((o) {
                final locked = o.status == 'delivered' || o.status == 'cancelled';
                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(o.orderCode, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
                            Chip(label: Text(o.status.toUpperCase(), style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold)), visualDensity: VisualDensity.compact),
                          ],
                        ),
                        Text('${o.customerName} · ${o.customerPhone}', style: const TextStyle(fontWeight: FontWeight.w700)),
                        Text('${o.deliveryAddress} (${o.deliveryArea})', style: const TextStyle(fontSize: 12, color: Colors.black54)),
                        Text('Next-Day Slot: ${o.slotDate} (${o.slotWindow}) · ₹${o.grandTotal.toStringAsFixed(2)} (${o.paymentMethod.toUpperCase()} / ${o.paymentStatus})', style: const TextStyle(fontSize: 12, color: Color(0xFF0A5C36), fontWeight: FontWeight.w600)),
                        if (o.cancelRemark.isNotEmpty) Text('Cancel Remark: ${o.cancelRemark}', style: const TextStyle(fontSize: 12, color: Colors.red)),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8, runSpacing: 6,
                          children: [
                            OutlinedButton.icon(
                              icon: const Icon(Icons.phone, size: 15),
                              label: const Text('Call', style: TextStyle(fontSize: 12)),
                              onPressed: () => launchUrl(Uri.parse('tel:${o.customerPhone}')),
                            ),
                            OutlinedButton.icon(
                              icon: const Icon(Icons.location_on, size: 15),
                              label: const Text('Check Location', style: TextStyle(fontSize: 12)),
                              onPressed: () => _openLocation(o),
                            ),
                            if (!locked) ...[
                              FilledButton(style: FilledButton.styleFrom(backgroundColor: Colors.orange), onPressed: () => _updateStatus(o.orderCode, 'out_for_delivery'), child: const Text('Out for Delivery', style: TextStyle(fontSize: 11))),
                              FilledButton(style: FilledButton.styleFrom(backgroundColor: const Color(0xFF0A5C36)), onPressed: () => _updateStatus(o.orderCode, 'delivered'), child: const Text('Delivered ✓', style: TextStyle(fontSize: 11))),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}
