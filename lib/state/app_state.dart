import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/models.dart';
import '../services/api_service.dart';

class AppState extends ChangeNotifier {
  AppSettings settings = const AppSettings();
  List<CategoryItem> categories = [];
  List<DeliverySlotItem> deliverySlots = [];
  List<AppNotification> notifications = [];

  bool isHindi = false;
  bool loadingBootstrap = true;
  String? bootstrapError;

  // Customer session
  bool custLoggedIn = false;
  String custPhone = '';
  String custName = '';
  String custArea = '';
  String custAddress = '';
  String custRefCode = '';
  double custWallet = 0.0;
  String authToken = '';

  // Delivery Boy session (Unified Front-Page Login!)
  bool delLoggedIn = false;
  String delName = '';
  String delPhone = '';
  String delToken = '';

  final Map<String, CartLine> cart = {};
  final Map<int, WeightPack> selectedPacks = {};

  Future<void> init() async {
    final sp = await SharedPreferences.getInstance();
    isHindi = sp.getBool('rt_hi') ?? false;
    authToken = sp.getString('rt_token') ?? '';
    custPhone = sp.getString('rt_phone') ?? '';
    custName = sp.getString('rt_name') ?? '';
    custArea = sp.getString('rt_area') ?? '';
    custAddress = sp.getString('rt_addr') ?? '';
    custRefCode = sp.getString('rt_ref') ?? '';
    custLoggedIn = authToken.isNotEmpty && custPhone.isNotEmpty;

    delToken = sp.getString('rt_del_token') ?? '';
    delName = sp.getString('rt_del_name') ?? '';
    delPhone = sp.getString('rt_del_phone') ?? '';
    delLoggedIn = delToken.isNotEmpty && delPhone.isNotEmpty;

    final rawCart = sp.getString('rt_cart');
    if (rawCart != null && rawCart.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawCart) as Map<String, dynamic>;
        decoded.forEach((k, v) {
          if (v is Map<String, dynamic>) cart[k] = CartLine.fromJson(v);
        });
      } catch (_) {}
    }
    notifyListeners();
    await refreshBootstrap();
  }

  Future<void> refreshBootstrap() async {
    loadingBootstrap = true;
    bootstrapError = null;
    notifyListeners();
    try {
      final params = <String, String>{};
      if (authToken.isNotEmpty) params['auth_token'] = authToken;
      if (delToken.isNotEmpty) params['delivery_token'] = delToken;
      final res = await ApiService.getJson('bootstrap', params);
      if (res['ok'] == true) {
        settings = AppSettings.fromBootstrap(res);
        categories = ((res['categories'] as List?) ?? []).map((e) => CategoryItem.fromJson(e as Map<String, dynamic>)).toList();
        deliverySlots = ((res['delivery_slots'] as List?) ?? []).map((e) => DeliverySlotItem.fromJson(e as Map<String, dynamic>)).toList();
        notifications = ((res['notifications'] as List?) ?? []).map((e) => AppNotification.fromJson(e as Map<String, dynamic>)).toList();

        final c = (res['customer'] as Map<String, dynamic>?) ?? {};
        if (c['logged_in'] == true) {
          custLoggedIn = true;
          custPhone = '${c['phone'] ?? custPhone}';
          custName = '${c['name'] ?? custName}';
          custArea = '${c['area'] ?? custArea}';
          custAddress = '${c['address'] ?? custAddress}';
          custRefCode = '${c['referral_code'] ?? custRefCode}';
          custWallet = double.tryParse('${c['wallet_balance'] ?? 0}') ?? 0.0;
          if ('${c['auth_token'] ?? ''}'.isNotEmpty) authToken = '${c['auth_token']}';
          await _persistCustomer();
        }
        final d = (res['delivery_boy'] as Map<String, dynamic>?) ?? {};
        if (d['logged_in'] == true) {
          delLoggedIn = true;
          delName = '${d['name'] ?? delName}';
          delPhone = '${d['phone'] ?? delPhone}';
          if ('${d['delivery_token'] ?? ''}'.isNotEmpty) delToken = '${d['delivery_token']}';
          await _persistDelivery();
        }
      } else {
        bootstrapError = '${res['msg'] ?? 'Failed to connect'}';
      }
    } catch (e) {
      bootstrapError = 'Network error: $e';
    } finally {
      loadingBootstrap = false;
      notifyListeners();
    }
  }

  void toggleLanguage() async {
    isHindi = !isHindi;
    notifyListeners();
    final sp = await SharedPreferences.getInstance();
    await sp.setBool('rt_hi', isHindi);
  }

  WeightPack getSelectedPack(ProductItem p) {
    return selectedPacks[p.id] ?? p.packs.firstWhere((e) => e.mult == 1.0, orElse: () => p.packs.first);
  }

  void selectPack(int productId, WeightPack pack) {
    selectedPacks[productId] = pack;
    notifyListeners();
  }

  int qtyInCart(ProductItem p) => cart['${p.id}__${getSelectedPack(p).label}']?.qty ?? 0;

  void changeCart(ProductItem p, int delta) {
    final pk = getSelectedPack(p);
    final key = '${p.id}__${pk.label}';
    final nextQty = (cart[key]?.qty ?? 0) + delta;
    if (nextQty <= 0) {
      cart.remove(key);
    } else {
      cart[key] = CartLine(
        productId: p.id, title: p.title, packLabel: pk.label, mult: pk.mult,
        unitPrice: pk.price, taxPercent: p.taxPercent > 0 ? p.taxPercent : settings.defaultTaxPercent,
        imageUrl: p.imageUrl, qty: nextQty,
      );
    }
    _persistCart();
    notifyListeners();
  }

  void changeCartByKey(String key, int delta) {
    final item = cart[key];
    if (item == null) return;
    item.qty += delta;
    if (item.qty <= 0) cart.remove(key);
    _persistCart();
    notifyListeners();
  }

  void clearCart() { cart.clear(); _persistCart(); notifyListeners(); }
  int get cartItemCount => cart.length;

  Map<String, double> calcTotals({double discount = 0.0, bool useWallet = false}) {
    double sub = 0.0;
    for (final l in cart.values) sub += l.lineSubtotal;
    final disc = discount.clamp(0.0, sub);
    double tax = 0.0;
    for (final l in cart.values) {
      final share = sub > 0 ? (l.lineSubtotal / sub) * disc : 0.0;
      tax += (l.lineSubtotal - share).clamp(0.0, double.infinity) * (l.taxPercent / 100.0);
    }
    final beforeW = (sub - disc + tax).clamp(0.0, double.infinity);
    final wUsed = (useWallet && custLoggedIn && custWallet > 0) ? custWallet.clamp(0.0, beforeW) : 0.0;
    return {'subtotal': sub, 'discount': disc, 'tax': tax, 'wallet': wUsed, 'grand': (beforeW - wUsed).clamp(0.0, double.infinity)};
  }

  Future<void> saveCustomerSession({required String phone, required String name, String area = '', String address = '', String refCode = '', double wallet = 0.0, required String token}) async {
    await clearDeliverySession();
    custLoggedIn = true; custPhone = phone; custName = name;
    if (area.isNotEmpty) custArea = area;
    if (address.isNotEmpty) custAddress = address;
    if (refCode.isNotEmpty) custRefCode = refCode;
    custWallet = wallet; authToken = token;
    await _persistCustomer();
    notifyListeners();
  }

  Future<void> saveDeliverySession({required String name, required String phone, required String token}) async {
    await logoutCustomer();
    delLoggedIn = true; delName = name; delPhone = phone; delToken = token;
    await _persistDelivery();
    notifyListeners();
  }

  Future<void> logoutCustomer() async {
    custLoggedIn = false; authToken = ''; custPhone = ''; custName = ''; custRefCode = ''; custWallet = 0.0;
    final sp = await SharedPreferences.getInstance();
    for (final k in ['rt_token', 'rt_phone', 'rt_name', 'rt_ref']) await sp.remove(k);
    notifyListeners();
  }

  Future<void> clearDeliverySession() async {
    delLoggedIn = false; delToken = ''; delName = ''; delPhone = '';
    final sp = await SharedPreferences.getInstance();
    for (final k in ['rt_del_token', 'rt_del_name', 'rt_del_phone']) await sp.remove(k);
    notifyListeners();
  }

  Future<void> _persistCart() async {
    final sp = await SharedPreferences.getInstance();
    final map = <String, dynamic>{};
    cart.forEach((k, v) => map[k] = v.toJson());
    await sp.setString('rt_cart', jsonEncode(map));
  }

  Future<void> _persistCustomer() async {
    final sp = await SharedPreferences.getInstance();
    await sp.setString('rt_token', authToken);
    await sp.setString('rt_phone', custPhone);
    await sp.setString('rt_name', custName);
    await sp.setString('rt_area', custArea);
    await sp.setString('rt_addr', custAddress);
    await sp.setString('rt_ref', custRefCode);
  }

  Future<void> _persistDelivery() async {
    final sp = await SharedPreferences.getInstance();
    await sp.setString('rt_del_token', delToken);
    await sp.setString('rt_del_name', delName);
    await sp.setString('rt_del_phone', delPhone);
  }
}
