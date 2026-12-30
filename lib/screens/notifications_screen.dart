import 'package:flutter/material.dart';
import '../state/app_state.dart';

class NotificationsScreen extends StatelessWidget {
  final AppState state;
  const NotificationsScreen({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final list = state.notifications;
    return Scaffold(
      appBar: AppBar(backgroundColor: const Color(0xFF0A5C36), foregroundColor: Colors.white, title: const Text('Notifications & Offers')),
      body: list.isEmpty
          ? const Center(child: Text('No notifications yet.'))
          : ListView.separated(
              padding: const EdgeInsets.all(12),
              itemCount: list.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (_, i) => Card(
                child: ListTile(
                  leading: const CircleAvatar(backgroundColor: Color(0xFFECFDF5), child: Icon(Icons.campaign, color: Color(0xFF0A5C36))),
                  title: Text(list[i].title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                  subtitle: Text(list[i].message, style: const TextStyle(fontSize: 12.5)),
                ),
              ),
            ),
    );
  }
}
