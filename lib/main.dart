import 'package:flutter/material.dart';
import 'screens/delivery_dashboard_screen.dart';
import 'screens/home_screen.dart';
import 'state/app_state.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final state = AppState();
  await state.init();
  runApp(RasoiTokriApp(state: state));
}

class RasoiTokriApp extends StatelessWidget {
  final AppState state;
  const RasoiTokriApp({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: state,
      builder: (_, __) => MaterialApp(
        title: state.settings.brandName,
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF0A5C36)),
          scaffoldBackgroundColor: const Color(0xFFF3F7F4),
        ),
        home: state.delLoggedIn ? DeliveryDashboardScreen(state: state) : HomeScreen(state: state),
      ),
    );
  }
}
