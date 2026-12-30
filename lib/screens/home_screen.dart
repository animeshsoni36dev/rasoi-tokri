import 'dart:async';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../config/api_config.dart';
import '../models/models.dart';
import '../services/api_service.dart';
import '../state/app_state.dart';
import '../widgets/unified_login_sheet.dart';
import 'checkout_screen.dart';
import 'customer_dashboard_screen.dart';
import 'notifications_screen.dart';
import 'support_screen.dart';

class HomeScreen extends StatefulWidget {
  final AppState state;
  const HomeScreen({super.key, required this.state});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _scrollCtrl = ScrollController();
  final _searchCtrl = TextEditingController();
  Timer? _debounce;

  final List<ProductItem> _products = [];
  int _selectedCatId = 0;
  int _page = 1;
  bool _hasMore = true;
  bool _loadingMore = false;
  int _totalCount = 0;

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(_onScroll);
    _resetAndLoad();
  }

  @override
  void dispose() {
    _scrollCtrl.dispose();
    _searchCtrl.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollCtrl.position.pixels >= _scrollCtrl.position.maxScrollExtent - 280) _loadNextPage();
  }

  Future<void> _resetAndLoad() async {
    setState(() { _page = 1; _hasMore = true; _products.clear(); });
    await _loadNextPage();
  }

  Future<void> _loadNextPage() async {
    if (_loadingMore || !_hasMore) return;
    setState(() => _loadingMore = true);
    try {
      final res = await ApiService.getJson('products_page', {
        'page': '$_page', 'limit': '12', 'cat': '$_selectedCatId', 'q': _searchCtrl.text.trim(),
      });
      if (res['ok'] == true) {
        final list = ((res['products'] as List?) ?? []).map((e) => ProductItem.fromJson(e as Map<String, dynamic>)).toList();
        setState(() {
          _products.addAll(list);
          _totalCount = int.tryParse('${res['total'] ?? _products.length}') ?? _products.length;
          _hasMore = res['has_more'] == true;
          _page++;
        });
      } else {
        setState(() => _hasMore = false);
      }
    } catch (_) {
      setState(() => _hasMore = false);
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  Future<void> _negotiate(ProductItem p) async {
    final st = widget.state;
    final wa = st.settings.whatsappNumber;
    if (wa.isEmpty) return;
    final sel = st.getSelectedPack(p);
    final msg = 'Namaste ${st.settings.brandName}! I want price/bulk Negotiation for:\n'
        '• Item: ${p.title}${p.titleHi.isNotEmpty ? ' (${p.titleHi})' : ''}\n'
        '• Weight/Pack: ${sel.label}\n'
        '• Listed Rate: ₹${sel.price.toStringAsFixed(2)}';
    await launchUrl(Uri.parse('https://wa.me/$wa?text=${Uri.encodeComponent(msg)}'), mode: LaunchMode.externalApplication);
  }

  Future<void> _openLoginOrDash() async {
    final st = widget.state;
    if (st.custLoggedIn) {
      Navigator.push(context, MaterialPageRoute(builder: (_) => CustomerDashboardScreen(state: st)));
      return;
    }
    final role = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (_) => UnifiedLoginSheet(state: st),
    );
    if (role == 'customer' && mounted) {
      Navigator.push(context, MaterialPageRoute(builder: (_) => CustomerDashboardScreen(state: st)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final st = widget.state;
    final hi = st.isHindi;
    final totals = st.calcTotals();
    final logoUrl = ApiConfig.resolveMediaUrl(st.settings.brandLogoPath);

    return Scaffold(
      backgroundColor: const Color(0xFFF3F7F4),
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 1,
        titleSpacing: 12,
        title: Row(
          children: [
            ClipOval(
              child: logoUrl.isNotEmpty
                  ? Image.network(logoUrl, width: 38, height: 38, fit: BoxFit.contain, errorBuilder: (_, __, ___) => Image.asset('assets/images/logo.png', width: 38, height: 38))
                  : Image.asset('assets/images/logo.png', width: 38, height: 38),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(st.settings.brandName.toUpperCase(), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: Color(0xFF064E3B))),
                  Text(st.settings.brandTagline, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 9.5, color: Colors.black54)),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Support',
            icon: const Icon(Icons.headset_mic_outlined, color: Color(0xFF0A5C36)),
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SupportScreen(state: st))),
          ),
          IconButton(
            tooltip: 'Notifications',
            icon: const Icon(Icons.notifications_outlined, color: Colors.black87),
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => NotificationsScreen(state: st))),
          ),
          IconButton(
            tooltip: st.custLoggedIn ? 'Customer Dashboard' : 'Login (Customer / Delivery)',
            icon: Icon(st.custLoggedIn ? Icons.account_circle : Icons.login, color: const Color(0xFF0A5C36)),
            onPressed: _openLoginOrDash,
          ),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ActionChip(
              label: Text(hi ? 'EN' : 'हिं', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11)),
              visualDensity: VisualDensity.compact,
              onPressed: st.toggleLanguage,
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        color: const Color(0xFF0A5C36),
        onRefresh: () async { await st.refreshBootstrap(); await _resetAndLoad(); },
        child: CustomScrollView(
          controller: _scrollCtrl,
          slivers: [
            // Compact Next-Day Delivery Strip
            SliverToBoxAdapter(
              child: Container(
                margin: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [Color(0xFF064E3B), Color(0xFF0F7A47)]),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.event_available, color: Color(0xFFFDE68A), size: 15),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Next-Day Delivery (${st.settings.nextDayDate}) · Refer & Earn ₹${st.settings.referralRewardAmount.toStringAsFixed(0)}!',
                        style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w600),
                      ),
                    ),
                    InkWell(
                      onTap: _openLoginOrDash,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(color: const Color(0xFFF59E0B), borderRadius: BorderRadius.circular(20)),
                        child: Text(st.custLoggedIn ? '₹${st.custWallet.toStringAsFixed(0)}' : 'Refer', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800)),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: TextField(
                  controller: _searchCtrl,
                  onChanged: (_) { _debounce?.cancel(); _debounce = Timer(const Duration(milliseconds: 280), _resetAndLoad); },
                  decoration: InputDecoration(
                    hintText: hi ? 'ताज़ी सब्ज़ी, फल खोजें...' : 'Search fresh vegetables, fruits, groceries...',
                    prefixIcon: const Icon(Icons.search, color: Color(0xFF0A5C36)),
                    filled: true, fillColor: Colors.white, isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 10),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFDCE7E0))),
                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFDCE7E0))),
                  ),
                ),
              ),
            ),

            SliverToBoxAdapter(
              child: SizedBox(
                height: 48,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(hi ? 'सभी' : 'All ($_totalCount)'),
                        selected: _selectedCatId == 0,
                        selectedColor: const Color(0xFF0A5C36),
                        labelStyle: TextStyle(color: _selectedCatId == 0 ? Colors.white : Colors.black87, fontWeight: FontWeight.w600, fontSize: 12),
                        onSelected: (_) { setState(() => _selectedCatId = 0); _resetAndLoad(); },
                      ),
                    ),
                    ...st.categories.map((c) => Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(c.display(hi)),
                            selected: _selectedCatId == c.id,
                            selectedColor: const Color(0xFF0A5C36),
                            labelStyle: TextStyle(color: _selectedCatId == c.id ? Colors.white : Colors.black87, fontWeight: FontWeight.w600, fontSize: 12),
                            onSelected: (_) { setState(() => _selectedCatId = c.id); _resetAndLoad(); },
                          ),
                        )),
                  ],
                ),
              ),
            ),

            if (!_loadingMore && _products.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(hi ? 'अभी कोई उत्पाद नहीं है।' : 'No products found.', style: const TextStyle(color: Colors.black54)),
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 95),
                sliver: SliverGrid(
                  delegate: SliverChildBuilderDelegate((ctx, idx) => _buildProductCard(_products[idx], hi), childCount: _products.length),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, crossAxisSpacing: 10, mainAxisSpacing: 10, childAspectRatio: 0.56),
                ),
              ),

            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 95, top: 6),
                child: Center(child: _loadingMore ? const CircularProgressIndicator(color: Color(0xFF0A5C36)) : const SizedBox.shrink()),
              ),
            ),
          ],
        ),
      ),

      bottomSheet: st.cartItemCount > 0
          ? Container(
              margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFF0A5C36),
                borderRadius: BorderRadius.circular(16),
                boxShadow: const [BoxShadow(color: Color.fromRGBO(0, 0, 0, 0.22), blurRadius: 12, offset: Offset(0, 4))],
              ),
              child: Row(
                children: [
                  const Icon(Icons.shopping_cart_checkout, color: Color(0xFFFDE68A)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${st.cartItemCount} item(s) · Next-Day Delivery', style: const TextStyle(color: Colors.white70, fontSize: 11)),
                        Text('₹${totals['grand']!.toStringAsFixed(0)}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 16)),
                      ],
                    ),
                  ),
                  FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: const Color(0xFFF59E0B), foregroundColor: Colors.white),
                    onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => CheckoutScreen(state: st))),
                    child: const Text('Checkout →', style: TextStyle(fontWeight: FontWeight.w800)),
                  ),
                ],
              ),
            )
          : null,
    );
  }

  Widget _buildProductCard(ProductItem p, bool hi) {
    final st = widget.state;
    final sel = st.getSelectedPack(p);
    final price = sel.price;
    final mrp = (p.mrp > p.price ? p.mrp * sel.mult : 0.0);
    final offPct = (mrp > price && mrp > 0) ? (((mrp - price) / mrp) * 100).round() : 0;
    final inCart = st.qtyInCart(p);
    final imgUrl = ApiConfig.resolveMediaUrl(p.imageUrl);
    final out = p.stockQty <= 0;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2ECE6)),
        boxShadow: const [BoxShadow(color: Color.fromRGBO(0, 0, 0, 0.04), blurRadius: 8, offset: Offset(0, 2))],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 16 / 11,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (imgUrl.isNotEmpty)
                  Image.network(imgUrl, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Container(color: const Color(0xFFECFDF5), child: Image.asset('assets/images/logo.png', fit: BoxFit.contain)))
                else
                  Container(color: const Color(0xFFECFDF5), child: Image.asset('assets/images/logo.png', fit: BoxFit.contain)),
                if (p.badgeText.isNotEmpty)
                  Positioned(top: 6, left: 6, child: Container(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2), decoration: BoxDecoration(color: const Color(0xE6064E3B), borderRadius: BorderRadius.circular(99)), child: Text(p.badgeText, style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w700)))),
                if (offPct > 4)
                  Positioned(top: 6, right: 6, child: Container(padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2), decoration: BoxDecoration(color: const Color(0xFFF59E0B), borderRadius: BorderRadius.circular(6)), child: Text('$offPct% OFF', style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w800)))),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(p.displayTitle(hi), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12, height: 1.15)),
                  const SizedBox(height: 4),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: p.packs.map((pk) {
                        final active = pk.label == sel.label;
                        return GestureDetector(
                          onTap: () => st.selectPack(p.id, pk),
                          child: Container(
                            margin: const EdgeInsets.only(right: 4),
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: active ? const Color(0xFFECFDF5) : const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(5),
                              border: Border.all(color: active ? const Color(0xFF0A5C36) : Colors.grey.shade300),
                            ),
                            child: Text(pk.label, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: active ? const Color(0xFF0A5C36) : Colors.black87)),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text('₹${price.toStringAsFixed(price < 10 ? 2 : 0)}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: Color(0xFF0A5C36))),
                      if (mrp > price) ...[const SizedBox(width: 4), Text('₹${mrp.toStringAsFixed(0)}', style: const TextStyle(fontSize: 11, color: Colors.black45, decoration: TextDecoration.lineThrough))],
                    ],
                  ),
                  if (p.bulkNote.isNotEmpty)
                    Container(margin: const EdgeInsets.only(top: 3), padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2), decoration: BoxDecoration(color: const Color(0xFFFFFBEB), borderRadius: BorderRadius.circular(5), border: Border.all(color: const Color(0xFFFCD34D))), child: Text(p.bulkNote, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 9.5, color: Color(0xFF92400E), fontWeight: FontWeight.w600))),
                  const Spacer(),
                  SizedBox(
                    height: 30, width: double.infinity,
                    child: out
                        ? FilledButton(style: FilledButton.styleFrom(backgroundColor: Colors.grey, padding: EdgeInsets.zero), onPressed: null, child: const Text('Out of Stock', style: TextStyle(fontSize: 11)))
                        : (inCart > 0
                            ? Row(
                                children: [
                                  Expanded(child: OutlinedButton(style: OutlinedButton.styleFrom(padding: EdgeInsets.zero, side: const BorderSide(color: Color(0xFF0A5C36))), onPressed: () => st.changeCart(p, -1), child: const Text('−', style: TextStyle(fontWeight: FontWeight.w900, color: Color(0xFF0A5C36))))),
                                  Padding(padding: const EdgeInsets.symmetric(horizontal: 6), child: Text('$inCart', style: const TextStyle(fontWeight: FontWeight.w900))),
                                  Expanded(child: FilledButton(style: FilledButton.styleFrom(padding: EdgeInsets.zero, backgroundColor: const Color(0xFF0A5C36)), onPressed: () => st.changeCart(p, 1), child: const Text('+', style: TextStyle(fontWeight: FontWeight.w900)))),
                                ],
                              )
                            : FilledButton.icon(style: FilledButton.styleFrom(backgroundColor: const Color(0xFF0A5C36), padding: EdgeInsets.zero), icon: const Icon(Icons.add_shopping_cart, size: 14), label: const Text('Add to Cart', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700)), onPressed: () => st.changeCart(p, 1))),
                  ),
                  if (st.settings.negotiationEnabled) ...[
                    const SizedBox(height: 5),
                    SizedBox(
                      height: 28, width: double.infinity,
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(backgroundColor: const Color(0xFFECFDF5), foregroundColor: const Color(0xFF15803D), side: const BorderSide(color: Color(0xFF86EFAC)), padding: EdgeInsets.zero),
                        icon: const Icon(Icons.chat, size: 13),
                        label: const Text('Negotiation', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
                        onPressed: () => _negotiate(p),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
