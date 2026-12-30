import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';
import '../config/api_config.dart';
import '../services/api_service.dart';
import '../state/app_state.dart';

class CheckoutScreen extends StatefulWidget {
  final AppState state;
  const CheckoutScreen({super.key, required this.state});

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  final _nameCtrl = TextEditingController();
  final _areaCtrl = TextEditingController();
  final _addrCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _otpCtrl = TextEditingController();
  final _couponCtrl = TextEditingController();
  final _refCtrl = TextEditingController();
  final _payRefCtrl = TextEditingController();

  String _payMethod = 'cod';
  String _selectedSlot = '';
  bool _useWallet = false;
  double _couponDiscount = 0.0;
  String _appliedCoupon = '';
  String _couponMsg = '';
  String _lat = '';
  String _lng = '';
  bool _otpSent = false;
  String _otpMsg = '';
  bool _placing = false;
  String? _placedCode;
  String _placedSlot = '';
  double _placedTotal = 0.0;

  @override
  void initState() {
    super.initState();
    final st = widget.state;
    _nameCtrl.text = st.custName;
    _areaCtrl.text = st.custArea;
    _addrCtrl.text = st.custAddress;
    _phoneCtrl.text = st.custPhone;
    if (st.deliverySlots.isNotEmpty) _selectedSlot = st.deliverySlots.first.label;
  }

  Future<void> _captureGps() async {
    try {
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
      if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) return;
      final pos = await Geolocator.getCurrentPosition();
      setState(() { _lat = pos.latitude.toStringAsFixed(6); _lng = pos.longitude.toStringAsFixed(6); });
    } catch (_) {}
  }

  Future<void> _applyCoupon() async {
    final sub = widget.state.calcTotals()['subtotal'] ?? 0.0;
    final res = await ApiService.postForm('check_coupon', {'code': _couponCtrl.text.trim(), 'subtotal': sub.toStringAsFixed(2)});
    setState(() {
      if (res['ok'] == true) {
        _appliedCoupon = '${res['code'] ?? _couponCtrl.text.trim()}';
        _couponDiscount = double.tryParse('${res['discount'] ?? 0}') ?? 0.0;
        _couponMsg = '${res['msg'] ?? 'Applied!'}';
      } else {
        _appliedCoupon = ''; _couponDiscount = 0.0; _couponMsg = '${res['msg'] ?? 'Invalid'}';
      }
    });
  }

  Future<void> _sendOtp() async {
    final res = await ApiService.postForm('send_otp', {'phone': _phoneCtrl.text.trim()});
    setState(() {
      if (res['ok'] == true) {
        _otpSent = true;
        _otpMsg = res['otp_mode'] == 'default_1122' ? 'Default OTP active — enter 1122' : '${res['msg'] ?? 'OTP sent'}';
      } else {
        _otpMsg = '${res['msg'] ?? 'OTP failed'}';
      }
    });
  }

  Future<void> _placeOrder() async {
    final st = widget.state;
    if (_nameCtrl.text.trim().isEmpty || _addrCtrl.text.trim().isEmpty || _phoneCtrl.text.trim().length < 10) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Fill Name, Address & 10-digit Mobile Number.')));
      return;
    }
    setState(() => _placing = true);
    final itemsPayload = st.cart.values.map((l) => {'id': l.productId, 'qty': l.qty, 'pack_label': l.packLabel, 'mult': l.mult}).toList();
    final res = await ApiService.postForm('place_order', {
      'source': ApiService.platformSource(),
      'auth_token': st.authToken,
      'phone': _phoneCtrl.text.trim(),
      'otp': _otpCtrl.text.trim(),
      'name': _nameCtrl.text.trim(),
      'area': _areaCtrl.text.trim(),
      'address': _addrCtrl.text.trim(),
      'lat': _lat, 'lng': _lng,
      'slot_window': _selectedSlot,
      'referral_code': _refCtrl.text.trim(),
      'use_wallet': _useWallet ? '1' : '0',
      'payment_method': _payMethod,
      'payment_ref': _payRefCtrl.text.trim(),
      'coupon_code': _appliedCoupon,
      'items_json': jsonEncode(itemsPayload),
    });
    setState(() => _placing = false);
    if (res['ok'] == true) {
      await st.saveCustomerSession(
        phone: _phoneCtrl.text.trim(), name: _nameCtrl.text.trim(), area: _areaCtrl.text.trim(), address: _addrCtrl.text.trim(),
        refCode: '${res['referral_code'] ?? st.custRefCode}', token: '${res['auth_token'] ?? st.authToken}',
      );
      await st.refreshBootstrap();
      final sl = (res['slot'] as Map<String, dynamic>?) ?? {};
      final tot = (res['totals'] as Map<String, dynamic>?) ?? {};
      st.clearCart();
      setState(() {
        _placedCode = '${res['order_code'] ?? ''}';
        _placedSlot = '${sl['slot_date'] ?? ''} (${sl['slot_window'] ?? ''})';
        _placedTotal = double.tryParse('${tot['grand'] ?? 0}') ?? 0.0;
      });
    } else if (res['need_otp'] == true) {
      await _sendOtp();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${res['msg'] ?? 'Verify OTP'}')));
    } else {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${res['msg'] ?? 'Order failed'}')));
    }
  }

  Future<void> _negotiateCart() async {
    final st = widget.state;
    final wa = st.settings.whatsappNumber;
    if (wa.isEmpty) return;
    final totals = st.calcTotals(discount: _couponDiscount, useWallet: _useWallet);
    final lines = st.cart.values.map((l) => '- ${l.title} (${l.packLabel} x ${l.qty}): ₹${l.lineSubtotal.toStringAsFixed(2)}').join('\n');
    final txt = _placedCode != null
        ? 'Namaste ${st.settings.brandName}! I placed order $_placedCode and want price/bulk Negotiation.'
        : 'Namaste ${st.settings.brandName}! Negotiation Request:\n$lines\nTotal: ₹${totals['grand']!.toStringAsFixed(2)}';
    await launchUrl(Uri.parse('https://wa.me/$wa?text=${Uri.encodeComponent(txt)}'), mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final st = widget.state;
    return AnimatedBuilder(
      animation: st,
      builder: (_, __) {
        final totals = st.calcTotals(discount: _couponDiscount, useWallet: _useWallet);
        final qrUrl = ApiConfig.resolveMediaUrl(st.settings.qrImagePath);
        return Scaffold(
          appBar: AppBar(backgroundColor: const Color(0xFF0A5C36), foregroundColor: Colors.white, title: const Text('Next-Day Checkout', style: TextStyle(fontWeight: FontWeight.w800))),
          body: _placedCode != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Image.asset('assets/images/logo.png', width: 76, height: 76),
                        const SizedBox(height: 12),
                        Text('Order Confirmed: $_placedCode', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Color(0xFF0A5C36))),
                        const SizedBox(height: 6),
                        Text('Next-Day Slot: $_placedSlot\nPayable: ₹${_placedTotal.toStringAsFixed(2)}', textAlign: TextAlign.center),
                        const SizedBox(height: 18),
                        Wrap(
                          spacing: 10, runSpacing: 10, alignment: WrapAlignment.center,
                          children: [
                            FilledButton.icon(style: FilledButton.styleFrom(backgroundColor: Colors.black87), icon: const Icon(Icons.receipt_long), label: const Text('Cash Invoice'), onPressed: () => launchUrl(Uri.parse('${ApiConfig.invoiceBaseUrl}$_placedCode'), mode: LaunchMode.externalApplication)),
                            if (st.settings.negotiationEnabled)
                              FilledButton.icon(style: FilledButton.styleFrom(backgroundColor: const Color(0xFF16A34A)), icon: const Icon(Icons.chat), label: const Text('Negotiation'), onPressed: _negotiateCart),
                          ],
                        ),
                      ],
                    ),
                  ),
                )
              : st.cart.isEmpty
                  ? const Center(child: Text('Your cart is empty.'))
                  : ListView(
                      padding: const EdgeInsets.all(14),
                      children: [
                        Card(
                          child: Column(
                            children: st.cart.values.map((l) => ListTile(
                                  dense: true,
                                  title: Text('${l.title} (${l.packLabel})', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                                  subtitle: Text('₹${l.unitPrice.toStringAsFixed(2)} · Tax ${l.taxPercent}%'),
                                  trailing: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      IconButton(icon: const Icon(Icons.remove_circle_outline, size: 20), onPressed: () => st.changeCartByKey(l.key, -1)),
                                      Text('${l.qty}', style: const TextStyle(fontWeight: FontWeight.bold)),
                                      IconButton(icon: const Icon(Icons.add_circle_outline, size: 20, color: Color(0xFF0A5C36)), onPressed: () => st.changeCartByKey(l.key, 1)),
                                    ],
                                  ),
                                )).toList(),
                          ),
                        ),
                        const SizedBox(height: 10),

                        // Admin-Created Next-Day Delivery Slots
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(color: const Color(0xFFECFDF5), borderRadius: BorderRadius.circular(10), border: Border.all(color: const Color(0xFF86EFAC))),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Next-Day Delivery Slot (${st.settings.nextDayDate})', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12, color: Color(0xFF064E3B))),
                              const SizedBox(height: 6),
                              DropdownButtonFormField<String>(
                                value: st.deliverySlots.any((s) => s.label == _selectedSlot) ? _selectedSlot : (st.deliverySlots.isNotEmpty ? st.deliverySlots.first.label : null),
                                decoration: const InputDecoration(filled: true, fillColor: Colors.white, border: OutlineInputBorder(), isDense: true),
                                items: st.deliverySlots.map((s) => DropdownMenuItem(value: s.label, child: Text(s.label))).toList(),
                                onChanged: (v) => setState(() => _selectedSlot = v ?? ''),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),

                        Row(
                          children: [
                            Expanded(child: TextField(controller: _couponCtrl, textCapitalization: TextCapitalization.characters, decoration: const InputDecoration(labelText: 'Coupon Code', border: OutlineInputBorder(), isDense: true))),
                            const SizedBox(width: 8),
                            FilledButton(style: FilledButton.styleFrom(backgroundColor: Colors.black87), onPressed: _applyCoupon, child: const Text('Apply')),
                          ],
                        ),
                        if (_couponMsg.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text(_couponMsg, style: const TextStyle(fontSize: 12, color: Color(0xFF0A5C36)))),
                        const SizedBox(height: 8),
                        TextField(controller: _refCtrl, textCapitalization: TextCapitalization.characters, decoration: InputDecoration(labelText: 'Friend Referral Code (Optional — Get ₹${st.settings.referralFriendAmount.toStringAsFixed(0)})', border: const OutlineInputBorder(), isDense: true)),
                        if (st.custLoggedIn && st.custWallet > 0)
                          CheckboxListTile(
                            dense: true, contentPadding: EdgeInsets.zero,
                            title: Text('Use Wallet Balance (₹${st.custWallet.toStringAsFixed(2)})', style: const TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF0A5C36))),
                            value: _useWallet,
                            onChanged: (v) => setState(() => _useWallet = v ?? false),
                          ),
                        const SizedBox(height: 8),

                        Card(
                          color: const Color(0xFFF8FAFC),
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              children: [
                                _row('Subtotal', '₹${totals['subtotal']!.toStringAsFixed(2)}'),
                                _row('Discount', '-₹${totals['discount']!.toStringAsFixed(2)}', green: true),
                                _row('Tax', '₹${totals['tax']!.toStringAsFixed(2)}'),
                                if (totals['wallet']! > 0) _row('Wallet Redeemed', '-₹${totals['wallet']!.toStringAsFixed(2)}', green: true),
                                const Divider(),
                                _row('Payable Total', '₹${totals['grand']!.toStringAsFixed(2)}', bold: true, green: true),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),

                        const Text('1. DELIVERY ADDRESS & LOCATION', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12, color: Color(0xFF0A5C36))),
                        const SizedBox(height: 6),
                        TextField(controller: _nameCtrl, decoration: const InputDecoration(labelText: 'Full Name *', border: OutlineInputBorder(), isDense: true)),
                        const SizedBox(height: 8),
                        TextField(controller: _areaCtrl, decoration: const InputDecoration(labelText: 'Area / Locality *', border: OutlineInputBorder(), isDense: true)),
                        const SizedBox(height: 8),
                        TextField(controller: _addrCtrl, maxLines: 2, decoration: const InputDecoration(labelText: 'Complete Address *', border: OutlineInputBorder(), isDense: true)),
                        Row(
                          children: [
                            OutlinedButton.icon(onPressed: _captureGps, icon: const Icon(Icons.my_location, size: 16), label: const Text('Capture GPS')),
                            const SizedBox(width: 10),
                            if (_lat.isNotEmpty) Text('$_lat, $_lng', style: const TextStyle(fontSize: 11, color: Colors.black54)),
                          ],
                        ),
                        const SizedBox(height: 10),

                        const Text('2. PAYMENT METHOD', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12, color: Color(0xFF0A5C36))),
                        const SizedBox(height: 6),
                        DropdownButtonFormField<String>(
                          value: _payMethod,
                          decoration: const InputDecoration(border: OutlineInputBorder(), isDense: true),
                          items: [
                            const DropdownMenuItem(value: 'cod', child: Text('Cash on Delivery (COD)')),
                            DropdownMenuItem(value: 'online', child: Text('Online Gateway (${st.settings.activeGateway.toUpperCase()})')),
                            const DropdownMenuItem(value: 'qr_upi', child: Text('Static Merchant QR UPI (Manual)')),
                          ],
                          onChanged: (v) => setState(() => _payMethod = v ?? 'cod'),
                        ),
                        if (_payMethod == 'qr_upi')
                          Card(
                            margin: const EdgeInsets.only(top: 8),
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Column(
                                children: [
                                  if (qrUrl.isNotEmpty) Image.network(qrUrl, height: 170) else const Text('Merchant QR not uploaded yet.', style: TextStyle(fontSize: 12)),
                                  if (st.settings.upiId.isNotEmpty) Text('UPI: ${st.settings.upiId}', style: const TextStyle(fontWeight: FontWeight.bold)),
                                  const SizedBox(height: 6),
                                  TextField(controller: _payRefCtrl, decoration: const InputDecoration(labelText: 'UPI UTR / Ref (optional)', border: OutlineInputBorder(), isDense: true)),
                                ],
                              ),
                            ),
                          ),
                        const SizedBox(height: 10),

                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(color: const Color(0xFFECFDF5), borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFF86EFAC))),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  const Text('3. FINAL STEP — MOBILE & OTP', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12, color: Color(0xFF064E3B))),
                                  Chip(label: Text(st.custLoggedIn ? 'Verified ✓' : (st.settings.isLiveOtp ? 'SMS OTP' : 'OTP: 1122'), style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold)), visualDensity: VisualDensity.compact),
                                ],
                              ),
                              const SizedBox(height: 6),
                              TextField(controller: _phoneCtrl, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: '10-digit Mobile Number *', filled: true, fillColor: Colors.white, border: OutlineInputBorder(), isDense: true)),
                              if (!st.custLoggedIn || _phoneCtrl.text.trim() != st.custPhone) ...[
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    if (st.settings.isLiveOtp) ...[OutlinedButton(onPressed: _sendOtp, child: Text(_otpSent ? 'Resend' : 'Send OTP')), const SizedBox(width: 8)],
                                    Expanded(child: TextField(controller: _otpCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: st.settings.isLiveOtp ? 'Enter SMS OTP *' : 'Enter OTP (1122) *', filled: true, fillColor: Colors.white, border: const OutlineInputBorder(), isDense: true))),
                                  ],
                                ),
                                if (_otpMsg.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(_otpMsg, style: const TextStyle(fontSize: 11.5, color: Color(0xFF0A5C36), fontWeight: FontWeight.w600))),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        FilledButton.icon(
                          style: FilledButton.styleFrom(backgroundColor: const Color(0xFF0A5C36), padding: const EdgeInsets.symmetric(vertical: 14)),
                          icon: const Icon(Icons.check_circle_outline),
                          label: Text(_placing ? 'Placing Order...' : 'Confirm & Place Order (₹${totals['grand']!.toStringAsFixed(0)})', style: const TextStyle(fontWeight: FontWeight.w800)),
                          onPressed: _placing ? null : _placeOrder,
                        ),
                        if (st.settings.negotiationEnabled) ...[
                          const SizedBox(height: 8),
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(foregroundColor: const Color(0xFF15803D), side: const BorderSide(color: Color(0xFF86EFAC)), padding: const EdgeInsets.symmetric(vertical: 12)),
                            icon: const Icon(Icons.chat),
                            label: const Text('Negotiation on WhatsApp', style: TextStyle(fontWeight: FontWeight.w800)),
                            onPressed: _negotiateCart,
                          ),
                        ],
                        const SizedBox(height: 24),
                      ],
                    ),
        );
      },
    );
  }

  Widget _row(String k, String v, {bool bold = false, bool green = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(k, style: TextStyle(fontWeight: bold ? FontWeight.w800 : FontWeight.w500)),
          Text(v, style: TextStyle(fontWeight: bold ? FontWeight.w900 : FontWeight.w700, color: green ? const Color(0xFF0A5C36) : Colors.black87, fontSize: bold ? 16 : 13)),
        ]),
      );
}
