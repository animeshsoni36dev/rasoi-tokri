import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/models.dart';
import '../services/api_service.dart';
import '../state/app_state.dart';

class SupportScreen extends StatefulWidget {
  final AppState state;
  const SupportScreen({super.key, required this.state});

  @override
  State<SupportScreen> createState() => _SupportScreenState();
}

class _SupportScreenState extends State<SupportScreen> {
  final _phoneCtrl = TextEditingController();
  final _orderCtrl = TextEditingController();
  final _subjCtrl = TextEditingController();
  final _msgCtrl = TextEditingController();
  List<SupportTicket> _tickets = [];
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _phoneCtrl.text = widget.state.custPhone;
    if (_phoneCtrl.text.isNotEmpty) _loadTickets();
  }

  Future<void> _loadTickets() async {
    final ph = _phoneCtrl.text.trim();
    if (ph.length < 10) return;
    setState(() => _loading = true);
    final res = await ApiService.getJson('my_complaints', {'phone': ph});
    setState(() {
      _loading = false;
      _tickets = ((res['tickets'] as List?) ?? []).map((e) => SupportTicket.fromJson(e as Map<String, dynamic>)).toList();
    });
  }

  Future<void> _submit() async {
    if (_phoneCtrl.text.trim().length < 10 || _msgCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Enter mobile number and support message.')));
      return;
    }
    final res = await ApiService.postForm('add_complaint', {
      'phone': _phoneCtrl.text.trim(),
      'order_code': _orderCtrl.text.trim(),
      'subject': _subjCtrl.text.trim(),
      'message': _msgCtrl.text.trim(),
    });
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${res['msg'] ?? ''}')));
    if (res['ok'] == true) { _msgCtrl.clear(); await _loadTickets(); }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state.settings;
    return Scaffold(
      appBar: AppBar(backgroundColor: const Color(0xFF0A5C36), foregroundColor: Colors.white, title: Text(s.supportTitle.isEmpty ? 'Support' : s.supportTitle)),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          if (s.supportIntro.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(s.supportIntro, style: const TextStyle(color: Colors.black54, fontSize: 13))),
          Card(
            child: Column(
              children: [
                if (s.supportPhone.isNotEmpty)
                  ListTile(
                    dense: true,
                    leading: const Icon(Icons.phone, color: Color(0xFF0A5C36)),
                    title: Text(s.supportPhone, style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text(s.supportHours),
                    onTap: () => launchUrl(Uri.parse('tel:${s.supportPhone.replaceAll(RegExp(r'\s+'), '')}')),
                  ),
                if (s.supportEmail.isNotEmpty)
                  ListTile(
                    dense: true,
                    leading: const Icon(Icons.email, color: Color(0xFF0A5C36)),
                    title: Text(s.supportEmail, style: const TextStyle(fontWeight: FontWeight.bold)),
                    onTap: () => launchUrl(Uri.parse('mailto:${s.supportEmail}')),
                  ),
                if (s.supportPolicy.isNotEmpty)
                  Padding(padding: const EdgeInsets.fromLTRB(16, 4, 16, 12), child: Text('Policy: ${s.supportPolicy}', style: const TextStyle(fontSize: 12, color: Colors.black54))),
              ],
            ),
          ),
          const SizedBox(height: 12),
          const Text('SUBMIT SUPPORT TICKET', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12, color: Color(0xFF0A5C36))),
          const SizedBox(height: 8),
          TextField(controller: _phoneCtrl, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Mobile Number *', border: OutlineInputBorder(), isDense: true)),
          const SizedBox(height: 8),
          TextField(controller: _orderCtrl, decoration: const InputDecoration(labelText: 'Order Code (optional)', border: OutlineInputBorder(), isDense: true)),
          const SizedBox(height: 8),
          TextField(controller: _subjCtrl, decoration: const InputDecoration(labelText: 'Subject', border: OutlineInputBorder(), isDense: true)),
          const SizedBox(height: 8),
          TextField(controller: _msgCtrl, maxLines: 3, decoration: const InputDecoration(labelText: 'Describe your issue *', border: OutlineInputBorder(), isDense: true)),
          const SizedBox(height: 8),
          FilledButton.icon(style: FilledButton.styleFrom(backgroundColor: const Color(0xFF0A5C36)), icon: const Icon(Icons.send), label: const Text('Submit Support Ticket'), onPressed: _submit),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('MY TICKETS & REPLIES', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12)),
              TextButton(onPressed: _loadTickets, child: const Text('Refresh')),
            ],
          ),
          if (_loading) const Center(child: CircularProgressIndicator())
          else if (_tickets.isEmpty) const Text('No tickets yet.', style: TextStyle(fontSize: 12, color: Colors.black54))
          else
            ..._tickets.map((t) => Card(
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(t.subject, style: const TextStyle(fontWeight: FontWeight.bold)), Chip(label: Text(t.status.toUpperCase(), style: const TextStyle(fontSize: 10)), visualDensity: VisualDensity.compact)]),
                        Text(t.message, style: const TextStyle(fontSize: 12.5)),
                        if (t.adminReply.isNotEmpty) Container(margin: const EdgeInsets.only(top: 6), padding: const EdgeInsets.all(8), decoration: BoxDecoration(color: const Color(0xFFECFDF5), borderRadius: BorderRadius.circular(8)), child: Text('Admin Reply: ${t.adminReply}', style: const TextStyle(fontSize: 12, color: Color(0xFF064E3B), fontWeight: FontWeight.w600))),
                      ],
                    ),
                  ),
                )),
        ],
      ),
    );
  }
}
