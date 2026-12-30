class WeightPack {
  final String label;
  final double mult;
  final double price;

  const WeightPack({required this.label, required this.mult, required this.price});
}

class DeliverySlotItem {
  final int id;
  final String label;

  const DeliverySlotItem({required this.id, required this.label});

  factory DeliverySlotItem.fromJson(Map<String, dynamic> j) => DeliverySlotItem(
        id: int.tryParse('${j['id'] ?? 0}') ?? 0,
        label: '${j['label'] ?? ''}'.trim(),
      );
}

class CategoryItem {
  final int id;
  final String name;
  final String nameHi;

  const CategoryItem({required this.id, required this.name, required this.nameHi});

  factory CategoryItem.fromJson(Map<String, dynamic> j) => CategoryItem(
        id: int.tryParse('${j['id'] ?? 0}') ?? 0,
        name: '${j['name'] ?? ''}'.trim(),
        nameHi: '${j['name_hi'] ?? ''}'.trim(),
      );

  String display(bool hi) => (hi && nameHi.isNotEmpty) ? nameHi : name;
}

class ProductItem {
  final int id;
  final int categoryId;
  final String title;
  final String titleHi;
  final String unit;
  final double price;
  final double mrp;
  final double taxPercent;
  final double stockQty;
  final String imageUrl;
  final String weightOptions;
  final String bulkNote;
  final String originTag;
  final String badgeText;
  final List<WeightPack> packs;

  const ProductItem({
    required this.id,
    required this.categoryId,
    required this.title,
    required this.titleHi,
    required this.unit,
    required this.price,
    required this.mrp,
    required this.taxPercent,
    required this.stockQty,
    required this.imageUrl,
    required this.weightOptions,
    required this.bulkNote,
    required this.originTag,
    required this.badgeText,
    required this.packs,
  });

  factory ProductItem.fromJson(Map<String, dynamic> j) {
    final bp = double.tryParse('${j['price'] ?? 0}') ?? 0.0;
    final u = '${j['unit'] ?? 'kg'}'.trim();
    final rawPacks = (j['packs'] as List?) ?? [];
    final parsed = <WeightPack>[];
    for (final p in rawPacks) {
      if (p is Map<String, dynamic>) {
        final lbl = '${p['label'] ?? ''}'.trim();
        if (lbl.isEmpty) continue;
        final m = double.tryParse('${p['mult'] ?? 1}') ?? 1.0;
        final pr = double.tryParse('${p['price'] ?? (bp * m)}') ?? (bp * m);
        parsed.add(WeightPack(label: lbl, mult: m > 0 ? m : 1.0, price: pr));
      }
    }
    if (parsed.isEmpty) {
      final raw = '${j['weight_options'] ?? ''}'.trim();
      if (raw.isNotEmpty) {
        for (final part in raw.split(',')) {
          final kv = part.split(':').map((e) => e.trim()).toList();
          if (kv.isEmpty || kv[0].isEmpty) continue;
          final m = kv.length > 1 ? (double.tryParse(kv[1]) ?? 1.0) : 1.0;
          final pr = (kv.length > 2 && (double.tryParse(kv[2]) ?? 0) > 0)
              ? double.parse(kv[2])
              : bp * m;
          parsed.add(WeightPack(label: kv[0], mult: m > 0 ? m : 1.0, price: pr));
        }
      }
    }
    if (parsed.isEmpty) {
      parsed.add(WeightPack(label: '1 ${u.isEmpty ? 'kg' : u}', mult: 1.0, price: bp));
    }
    return ProductItem(
      id: int.tryParse('${j['id'] ?? 0}') ?? 0,
      categoryId: int.tryParse('${j['category_id'] ?? 0}') ?? 0,
      title: '${j['title'] ?? ''}'.trim(),
      titleHi: '${j['title_hi'] ?? ''}'.trim(),
      unit: u,
      price: bp,
      mrp: double.tryParse('${j['mrp'] ?? 0}') ?? 0.0,
      taxPercent: double.tryParse('${j['tax_percent'] ?? 0}') ?? 0.0,
      stockQty: double.tryParse('${j['stock_qty'] ?? 0}') ?? 0.0,
      imageUrl: '${j['image_url'] ?? ''}'.trim(),
      weightOptions: '${j['weight_options'] ?? ''}'.trim(),
      bulkNote: '${j['bulk_note'] ?? ''}'.trim(),
      originTag: '${j['origin_tag'] ?? ''}'.trim(),
      badgeText: '${j['badge_text'] ?? ''}'.trim(),
      packs: parsed,
    );
  }

  String displayTitle(bool hi) => (hi && titleHi.isNotEmpty) ? titleHi : title;
}

class CartLine {
  final int productId;
  final String title;
  final String packLabel;
  final double mult;
  final double unitPrice;
  final double taxPercent;
  final String imageUrl;
  int qty;

  CartLine({
    required this.productId,
    required this.title,
    required this.packLabel,
    required this.mult,
    required this.unitPrice,
    required this.taxPercent,
    required this.imageUrl,
    required this.qty,
  });

  String get key => '${productId}__$packLabel';
  double get lineSubtotal => unitPrice * qty;

  Map<String, dynamic> toJson() => {
        'id': productId, 'title': title, 'pack_label': packLabel, 'mult': mult,
        'unit_price': unitPrice, 'tax_percent': taxPercent, 'image_url': imageUrl, 'qty': qty,
      };

  factory CartLine.fromJson(Map<String, dynamic> j) => CartLine(
        productId: int.tryParse('${j['id'] ?? 0}') ?? 0,
        title: '${j['title'] ?? ''}',
        packLabel: '${j['pack_label'] ?? '1 kg'}',
        mult: double.tryParse('${j['mult'] ?? 1}') ?? 1.0,
        unitPrice: double.tryParse('${j['unit_price'] ?? 0}') ?? 0.0,
        taxPercent: double.tryParse('${j['tax_percent'] ?? 0}') ?? 0.0,
        imageUrl: '${j['image_url'] ?? ''}',
        qty: int.tryParse('${j['qty'] ?? 1}') ?? 1,
      );
}

class AppSettings {
  final String brandName;
  final String brandTagline;
  final String brandLogoPath;
  final bool negotiationEnabled;
  final double referralRewardAmount;
  final double referralFriendAmount;
  final String supportPhone;
  final String whatsappNumber;
  final String supportEmail;
  final String supportTitle;
  final String supportIntro;
  final String supportHours;
  final String supportPolicy;
  final String storeAddress;
  final String activeGateway;
  final String qrImagePath;
  final String upiId;
  final double defaultTaxPercent;
  final String otpMode;
  final String nextDayDate;

  const AppSettings({
    this.brandName = 'Rasoi Tokri',
    this.brandTagline = 'Fresh • Local • Daily · Cheap and Best',
    this.brandLogoPath = 'assets/logo.png',
    this.negotiationEnabled = true,
    this.referralRewardAmount = 100.0,
    this.referralFriendAmount = 100.0,
    this.supportPhone = '',
    this.whatsappNumber = '',
    this.supportEmail = '',
    this.supportTitle = 'Rasoi Tokri Support',
    this.supportIntro = '',
    this.supportHours = '',
    this.supportPolicy = '',
    this.storeAddress = '',
    this.activeGateway = 'razorpay',
    this.qrImagePath = '',
    this.upiId = '',
    this.defaultTaxPercent = 0.0,
    this.otpMode = 'default_1122',
    this.nextDayDate = '',
  });

  bool get isLiveOtp => otpMode == 'live_sms';

  factory AppSettings.fromBootstrap(Map<String, dynamic> root) {
    final s = (root['settings'] as Map<String, dynamic>?) ?? {};
    return AppSettings(
      brandName: '${s['brand_name'] ?? 'Rasoi Tokri'}'.trim(),
      brandTagline: '${s['brand_tagline'] ?? 'Fresh • Local • Daily · Cheap and Best'}'.trim(),
      brandLogoPath: '${s['brand_logo_path'] ?? 'assets/logo.png'}'.trim(),
      negotiationEnabled: s['negotiation_enabled'] == true || '${s['negotiation_enabled']}' == '1',
      referralRewardAmount: double.tryParse('${s['referral_reward_amount'] ?? 100}') ?? 100.0,
      referralFriendAmount: double.tryParse('${s['referral_friend_amount'] ?? s['referral_reward_amount'] ?? 100}') ?? 100.0,
      supportPhone: '${s['support_phone'] ?? ''}'.trim(),
      whatsappNumber: '${s['whatsapp_number'] ?? ''}'.replaceAll(RegExp(r'\D+'), ''),
      supportEmail: '${s['support_email'] ?? ''}'.trim(),
      supportTitle: '${s['support_title'] ?? 'Rasoi Tokri Support'}'.trim(),
      supportIntro: '${s['support_intro'] ?? ''}'.trim(),
      supportHours: '${s['support_hours'] ?? ''}'.trim(),
      supportPolicy: '${s['support_policy'] ?? ''}'.trim(),
      storeAddress: '${s['store_address'] ?? ''}'.trim(),
      activeGateway: '${s['active_gateway'] ?? 'razorpay'}'.trim(),
      qrImagePath: '${s['qr_image_path'] ?? ''}'.trim(),
      upiId: '${s['upi_id'] ?? ''}'.trim(),
      defaultTaxPercent: double.tryParse('${s['default_tax_percent'] ?? 0}') ?? 0.0,
      otpMode: '${root['otp_mode'] ?? 'default_1122'}',
      nextDayDate: '${root['next_day_date'] ?? ''}',
    );
  }
}

class OrderRecord {
  final String orderCode;
  final String status;
  final String paymentMethod;
  final String paymentStatus;
  final double grandTotal;
  final double taxAmount;
  final double walletUsed;
  final String slotDate;
  final String slotWindow;
  final String deliveryArea;
  final String deliveryAddress;
  final String lat;
  final String lng;
  final String customerName;
  final String customerPhone;
  final String deliveryBoyName;
  final String deliveryBoyPhone;
  final String cancelRemark;

  const OrderRecord({
    required this.orderCode,
    required this.status,
    required this.paymentMethod,
    required this.paymentStatus,
    required this.grandTotal,
    required this.taxAmount,
    required this.walletUsed,
    required this.slotDate,
    required this.slotWindow,
    required this.deliveryArea,
    required this.deliveryAddress,
    required this.lat,
    required this.lng,
    required this.customerName,
    required this.customerPhone,
    required this.deliveryBoyName,
    required this.deliveryBoyPhone,
    required this.cancelRemark,
  });

  bool get canCancel => status != 'delivered' && status != 'cancelled';

  factory OrderRecord.fromJson(Map<String, dynamic> j) => OrderRecord(
        orderCode: '${j['order_code'] ?? ''}',
        status: '${j['status'] ?? 'placed'}',
        paymentMethod: '${j['payment_method'] ?? 'cod'}',
        paymentStatus: '${j['payment_status'] ?? 'pending'}',
        grandTotal: double.tryParse('${j['grand_total'] ?? 0}') ?? 0.0,
        taxAmount: double.tryParse('${j['tax_amount'] ?? 0}') ?? 0.0,
        walletUsed: double.tryParse('${j['wallet_used'] ?? 0}') ?? 0.0,
        slotDate: '${j['slot_date'] ?? ''}',
        slotWindow: '${j['slot_window'] ?? ''}',
        deliveryArea: '${j['delivery_area'] ?? ''}',
        deliveryAddress: '${j['delivery_address'] ?? ''}',
        lat: '${j['lat'] ?? ''}',
        lng: '${j['lng'] ?? ''}',
        customerName: '${j['name'] ?? ''}',
        customerPhone: '${j['phone'] ?? ''}',
        deliveryBoyName: '${j['delivery_boy_name'] ?? ''}',
        deliveryBoyPhone: '${j['delivery_boy_phone'] ?? ''}',
        cancelRemark: '${j['cancel_remark'] ?? ''}',
      );
}

class SupportTicket {
  final String subject;
  final String orderCode;
  final String message;
  final String adminReply;
  final String status;

  const SupportTicket({required this.subject, required this.orderCode, required this.message, required this.adminReply, required this.status});

  factory SupportTicket.fromJson(Map<String, dynamic> j) => SupportTicket(
        subject: '${j['subject'] ?? 'Support'}',
        orderCode: '${j['order_code'] ?? ''}',
        message: '${j['message'] ?? ''}',
        adminReply: '${j['admin_reply'] ?? ''}',
        status: '${j['status'] ?? 'open'}',
      );
}

class AppNotification {
  final String title;
  final String message;
  const AppNotification({required this.title, required this.message});
  factory AppNotification.fromJson(Map<String, dynamic> j) => AppNotification(title: '${j['title'] ?? ''}', message: '${j['message'] ?? ''}');
}
