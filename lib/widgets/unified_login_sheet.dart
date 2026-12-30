import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../state/app_state.dart';

class UnifiedLoginSheet extends StatefulWidget {
  final AppState state;
  const UnifiedLoginSheet({super.key, required this.state});

  @override
  State<UnifiedLoginSheet> createState() => _UnifiedLoginSheetState();
}

class _UnifiedLoginSheetState extends State<UnifiedLoginSheet> {
  int _tab = 0; // 0 = Customer, 1 = Delivery Boy
  final _phoneCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _refCtrl = TextEditingController();
  final _otpCtrl = TextEditingController();
  final _dPhoneCtrl = TextEditingController();
  final _dPassCtrl = TextEditingController();

  bool _otpSent = false;
  bool _busy = false;
  String _msg = '';

  Future<void> _sendOtp() async {
    if (_phoneCtrl.text.trim().length < 10) { setState(() => _msg = 'Enter valid 10-digit mobile number.'); return; }
    setState(() { _busy = true; _msg = ''; });
    final res = await ApiService.postForm('send_otp', {'phone': _phoneCtrl.text.trim()});
    setState(() {
      _busy = false;
      if (res['ok'] == true) {
        _otpSent = true;
        _msg = res['otp_mode'] == 'default_1122' ? 'Default OTP active — enter 1122' : '${res['msg'] ?? 'OTP sent'}';
      } else {
        _msg = '${res['msg'] ?? 'Failed to send OTP'}';
      }
    });
  }

  Future<void> _verifyCust() async {
    setState(() { _busy = true; _msg = ''; });
    final res = await ApiService.postForm('verify_otp', {
      'phone': _phoneCtrl.text.trim(),
      'otp': _otpCtrl.text.trim(),
      'name': _nameCtrl.text.trim(),
      'referral_code': _refCtrl.text.trim(),
    });
    setState(() => _busy = false);
    if (res['ok'] == true) {
      final c = (res['customer'] as Map<String, dynamic>?) ?? {};
      await widget.state.saveCustomerSession(
        phone: '${c['phone'] ?? _phoneCtrl.text.trim()}',
        name: '${c['name'] ?? _nameCtrl.text.trim()}',
        area: '${c['area'] ?? ''}',
        address: '${c['address'] ?? ''}',
        refCode: '${c['referral_code'] ?? ''}',
        wallet: double.tryParse('${c['wallet_balance'] ?? 0}') ?? 0.0,
        token: '${c['auth_token'] ?? ''}',
      );
      if (mounted) Navigator.pop(context, 'customer');
    } else {
      setState(() => _msg = '${res['msg'] ?? 'Invalid OTP'}');
    }
  }

  Future<void> _loginDelivery() async {
    setState(() { _busy = true; _msg = ''; });
    final res = await ApiService.postForm('delivery_login', {
      'phone': _dPhoneCtrl.text.trim(),
      'password': _dPassCtrl.text.trim(),
    });
    setState(() => _busy = false);
    if (res['ok'] == true) {
      final d = (res['delivery_boy'] as Map<String, dynamic>?) ?? {};
      await widget.state.saveDeliverySession(
        name: '${d['name'] ?? 'Delivery Boy'}',
        phone: '${d['phone'] ?? _dPhoneCtrl.text.trim()}',
        token: '${d['delivery_token'] ?? ''}',
      );
      if (mounted) Navigator.pop(context, 'delivery');
    } else {
      setState(() => _msg = '${res['msg'] ?? 'Invalid credentials'}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final st = widget.state;
    return Padding(
      padding: EdgeInsets.only(left: 20, right: 20, top: 18, bottom: MediaQuery.of(context).viewInsets.bottom + 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Image.asset('assets/images/logo.png', width: 34, height: 34),
              const SizedBox(width: 8),
              Text('Sign In · ${st.settings.brandName}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
            ],
          ),
          const SizedBox(height: 12),
          SegmentedButton<int>(
            segments: const [
              ButtonSegment(value: 0, icon: Icon(Icons.person), label: Text('Customer')),
              ButtonSegment(value: 1, icon: Icon(Icons.local_shipping), label: Text('Delivery Boy')),
            ],
            selected: {_tab},
            onSelectionChanged: (v) => setState(() { _tab = v.first; _msg = ''; }),
          ),
          const SizedBox(height: 12),
          if (_tab == 0) ...[
            TextField(controller: _phoneCtrl, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: '10-digit Mobile Number *', border: OutlineInputBorder(), isDense: true)),
            const SizedBox(height: 8),
            TextField(controller: _nameCtrl, decoration: const InputDecoration(labelText: 'Your Name (optional)', border: OutlineInputBorder(), isDense: true)),
            const SizedBox(height: 8),
            TextField(controller: _refCtrl, textCapitalization: TextCapitalization.characters, decoration: const InputDecoration(labelText: 'Referral Code (optional)', border: OutlineInputBorder(), isDense: true)),
            if (_otpSent || !st.settings.isLiveOtp) ...[
              const SizedBox(height: 8),
              TextField(controller: _otpCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: st.settings.isLiveOtp ? 'Enter SMS OTP *' : 'Enter OTP (Default: 1122) *', border: const OutlineInputBorder(), isDense: true)),
            ],
            if (_msg.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(_msg, style: const TextStyle(fontSize: 12, color: Color(0xFF0A5C36), fontWeight: FontWeight.w600))),
            const SizedBox(height: 12),
            Row(
              children: [
                if (st.settings.isLiveOtp) Expanded(child: OutlinedButton(onPressed: _busy ? null : _sendOtp, child: Text(_otpSent ? 'Resend' : 'Send OTP'))),
                if (st.settings.isLiveOtp) const SizedBox(width: 8),
                Expanded(child: FilledButton(style: FilledButton.styleFrom(backgroundColor: const Color(0xFF0A5C36)), onPressed: _busy ? null : (_otpSent || !st.settings.isLiveOtp ? _verifyCust : _sendOtp), child: Text(_busy ? 'Wait...' : 'Verify & Login'))),
              ],
            ),
          ] else ...[
            TextField(controller: _dPhoneCtrl, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Delivery Boy Phone *', border: OutlineInputBorder(), isDense: true)),
            const SizedBox(height: 8),
            TextField(controller: _dPassCtrl, obscureText: true, decoration: const InputDecoration(labelText: 'Password *', border: OutlineInputBorder(), isDense: true)),
            if (_msg.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(_msg, style: const TextStyle(fontSize: 12, color: Colors.red, fontWeight: FontWeight.w600))),
            const SizedBox(height: 12),
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFFF59E0B), foregroundColor: Colors.white),
              icon: const Icon(Icons.local_shipping),
              label: Text(_busy ? 'Signing in...' : 'Login to Delivery Dashboard', style: const TextStyle(fontWeight: FontWeight.w800)),
              onPressed: _busy ? null : _loginDelivery,
            ),
          ],
        ],
      ),
    );
  }
}
