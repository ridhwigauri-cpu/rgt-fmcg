double _d(dynamic v) => v == null ? 0 : (v is num ? v.toDouble() : double.tryParse('$v') ?? 0);
int _i(dynamic v) => v == null ? 0 : (v is num ? v.toInt() : int.tryParse('$v') ?? 0);
String _s(dynamic v) => v == null ? '' : '$v';
bool _b(dynamic v) => v == true || v == 1 || v == '1';

Map<String, dynamic> asMap(dynamic v) =>
    v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
List<Map<String, dynamic>> asList(dynamic v) =>
    v is List ? v.map((e) => Map<String, dynamic>.from(e as Map)).toList() : <Map<String, dynamic>>[];

class Product {
  Product(this.raw);
  final Map<String, dynamic> raw;

  int get id => _i(raw['id']);
  String get sku => _s(raw['sku']);
  String get name => _s(raw['name']);
  String get category => _s(raw['category']);
  String get unit => _s(raw['unit']);
  double get mrp => _d(raw['mrp']);
  double get price => _d(raw['price']);
  double get purchaseRate => _d(raw['purchase_rate']);
  double get stockQty => _d(raw['stock_qty']);
  double get lowStock => _d(raw['low_stock']);
  double get reserved => _d(raw['reserved']);
  double get available => _d(raw['available']);
  bool get active => _b(raw['active']);
  bool get lowStockFlag => stockQty <= lowStock;
  String get hsn => _s(raw['hsn']);

  /// Product photo (base64 data URL ya http link).
  String get imageUrl => _s(raw['image_url']);
  double get gstRate => _d(raw['gst_rate']);
}

class OrderItem {
  OrderItem(this.raw);
  final Map<String, dynamic> raw;

  String get name => _s(raw['name']);
  String get unit => _s(raw['unit']);
  double get price => _d(raw['price']);
  double get qty => _d(raw['qty']);
  double get lineTotal => _d(raw['line_total']);
  double get taxable => _d(raw['taxable']);
  double get tax => _d(raw['tax']);
  double get gstRate => _d(raw['gst_rate']);
  String get hsn => _s(raw['hsn']);
  double get net => taxable + tax;
}

class Order {
  Order(this.raw);
  final Map<String, dynamic> raw;

  int get id => _i(raw['id']);
  String get orderNo => _s(raw['order_no']);
  int get customerId => _i(raw['customer_id']);
  String get customerName => _s(raw['customer_name']);
  String get shopName => _s(raw['shop_name']);
  String get phone => _s(raw['phone']);
  String get area => _s(raw['area']);
  String get route => _s(raw['route']);
  String get executiveName => _s(raw['executive_name']);
  String get status => _s(raw['status']);
  String get statusLabel => _s(raw['status_label']);
  double get subtotal => _d(raw['subtotal']);
  double get offerDiscount => _d(raw['offer_discount']);
  double get manualDiscount => _d(raw['manual_discount']);
  double get total => _d(raw['total']);
  double get taxableValue => _d(raw['taxable_value']);
  double get cgst => _d(raw['cgst']);
  double get sgst => _d(raw['sgst']);
  double get igst => _d(raw['igst']);
  double get taxTotal => _d(raw['tax_total']);
  String get invoiceNo => _s(raw['invoice_no']);
  String get invoiceDate => _s(raw['invoice_date']);
  String get placeOfSupply => _s(raw['place_of_supply']);
  String get createdAt => _s(raw['created_at']);
  String get confirmedAt => _s(raw['confirmed_at']);
  String get readyAt => _s(raw['ready_at']);
  String get loadedAt => _s(raw['loaded_at']);
  String get deliveredAt => _s(raw['delivered_at']);
  String get cancelReason => _s(raw['cancel_reason']);
  String get notes => _s(raw['notes']);
  String get address => _s(raw['address']);
  double get paid => _d(raw['paid']);
  double get due => _d(raw['due']);
  int get itemCount => _i(raw['item_count']);
  List<String> get nextAllowed =>
      (raw['next_allowed'] as List?)?.map((e) => '$e').toList() ?? <String>[];
  List<OrderItem> get items => (raw['items'] as List?)
          ?.map((e) => OrderItem(Map<String, dynamic>.from(e as Map)))
          .toList() ??
      <OrderItem>[];
  List<Map<String, dynamic>> get offers => asList(raw['offers']);
}

class Customer {
  Customer(this.raw);
  final Map<String, dynamic> raw;

  int get id => _i(raw['id']);
  String get name => _s(raw['name']);
  String get shopName => _s(raw['shop_name']);
  String get displayName => shopName.isNotEmpty ? shopName : name;
  String get phone => _s(raw['phone']);
  String get area => _s(raw['area']);
  String get route => _s(raw['route']);
  String get address => _s(raw['address']);
  String get gstin => _s(raw['gstin']);
  String get state => _s(raw['state']);
  String get photoUrl => _s(raw['photo_url']);
  double get lat => _d(raw['lat']);
  double get lng => _d(raw['lng']);
  String get geoAddress => _s(raw['geo_address']);
  String get capturedAt => _s(raw['captured_at']);
  String get mapsUrl =>
      (lat == 0 && lng == 0) ? '' : 'https://www.google.com/maps?q=$lat,$lng';
  double get creditLimit => _d(raw['credit_limit']);
  double get openingBalance => _d(raw['opening_balance']);
  bool get active => _b(raw['active']);
  int get orderCount => _i(raw['orders']);
  Map<String, dynamic> get balance => asMap(raw['balance']);
  double get outstanding => _d(balance['balance']);
  List<Map<String, dynamic>> get ledger => asList(raw['ledger']);
  List<Map<String, dynamic>> get recentOrders => asList(raw['orders'] is List ? raw['orders'] : null);
}

class LedgerEntry {
  LedgerEntry(this.raw);
  final Map<String, dynamic> raw;

  int get id => _i(raw['id']);
  String get type => _s(raw['type']);
  String get direction => _s(raw['direction']);
  double get amount => _d(raw['amount']);
  String get mode => _s(raw['mode']);
  String get note => _s(raw['note']);
  String get status => _s(raw['status']);
  String get createdAt => _s(raw['created_at']);
  String get orderNo => _s(raw['order_no']);
  String get customerName => _s(raw['customer_name']);
  String get shopName => _s(raw['shop_name']);
  bool get isDebit => direction == 'debit';
}

class Offer {
  Offer(this.raw);
  final Map<String, dynamic> raw;

  int get id => _i(raw['id']);
  String get title => _s(raw['title']);
  String get description => _s(raw['description']);
  String get type => _s(raw['type']);
  double get value => _d(raw['value']);
  double get minOrderValue => _d(raw['min_order_value']);
  String get category => _s(raw['category']);
  int get productId => _i(raw['product_id']);
  bool get active => _b(raw['active']);
  String get startDate => _s(raw['start_date']);
  String get endDate => _s(raw['end_date']);

  String get summary {
    switch (type) {
      case 'percent':
        return '${value.toStringAsFixed(0)}% order par';
      case 'flat':
        return '₹${value.toStringAsFixed(0)} off';
      case 'category_percent':
        return '${value.toStringAsFixed(0)}% $category par';
      case 'product_percent':
        return '${value.toStringAsFixed(0)}% product par';
      default:
        return type;
    }
  }
}

class AppUser {
  AppUser(this.raw);
  final Map<String, dynamic> raw;

  int get id => _i(raw['id']);
  String get role => _s(raw['role']);
  String get name => _s(raw['name']);
  String get username => _s(raw['username']);
  String get phone => _s(raw['phone']);
  int get customerId => _i(raw['customer_id']);
  bool get active => _b(raw['active']);
  Map<String, dynamic> get customer => asMap(raw['customer']);
  Map<String, dynamic> get balance => asMap(raw['balance']);
}

class Beat {
  Beat(this.raw);
  final Map<String, dynamic> raw;

  int get id => _i(raw['id']);
  String get name => _s(raw['name']);
  String get area => _s(raw['area']);
  String get route => _s(raw['route']);
  String get dayOfWeek => _s(raw['day_of_week']);
  String get note => _s(raw['note']);
  bool get active => _b(raw['active']);
  String get subtitle => [area, route.isEmpty ? '' : 'Route $route', dayOfWeek]
      .where((e) => e.isNotEmpty)
      .join(' · ');
}

class BeatVisit {
  BeatVisit(this.raw);
  final Map<String, dynamic> raw;

  int get id => _i(raw['id']);
  int get beatId => _i(raw['beat_id']);
  String get beatName => _s(raw['beat_name']);
  String get startedAt => _s(raw['started_at']);
  String get endedAt => _s(raw['ended_at']);
  String get status => _s(raw['status']);
}

class TrackingRow {
  TrackingRow(this.raw);
  final Map<String, dynamic> raw;

  int get executiveId => _i(raw['executive_id']);
  String get name => _s(raw['name']);
  String get phone => _s(raw['phone']);
  bool get onDuty => _b(raw['on_duty']);
  String get dutySince => _s(raw['duty_since']);
  String get beatName => _s(raw['beat_name']);
  String get lastSeen => _s(raw['last_seen']);
  double get kmToday => _d(raw['km_today']);
  int get pingCount => _i(raw['ping_count']);
  String get mapsUrl => _s(raw['maps_url']);
  bool get hasLocation => mapsUrl.isNotEmpty;
}
