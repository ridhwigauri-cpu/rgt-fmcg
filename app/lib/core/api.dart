import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// Backend base URL.
///
/// Build ke waqt badalne ke liye:
///   flutter build apk --dart-define=API_BASE_URL=https://xxxx.neon.tech
/// App ke login screen se bhi badla ja sakta hai ("Server URL badlein").
const String _envBaseUrl = String.fromEnvironment('API_BASE_URL');
const String kDefaultBaseUrl =
    _envBaseUrl == '' ? 'https://api.rgtsmartchoice.in' : _envBaseUrl;

class ApiException implements Exception {
  ApiException(this.message, {this.status});
  final String message;
  final int? status;
  @override
  String toString() => message;
}

/// Thin JSON client for the RGT backend (`/api/...`).
class Api {
  Api(this.baseUrl, {this.token});

  final String baseUrl;
  String? token;

  String get _root {
    var b = baseUrl.trim();
    if (b.endsWith('/')) b = b.substring(0, b.length - 1);
    return b;
  }

  Uri _uri(String path, [Map<String, String>? query]) {
    final uri = Uri.parse('$_root/api$path');
    if (query == null || query.isEmpty) return uri;
    final cleaned = <String, String>{};
    query.forEach((k, v) {
      if (v.isNotEmpty) cleaned[k] = v;
    });
    return uri.replace(queryParameters: cleaned.isEmpty ? null : cleaned);
  }

  Future<dynamic> _send(String method, String path,
      {Map<String, String>? query, Object? body}) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 25);
    try {
      final req = await client.openUrl(method, _uri(path, query));
      req.headers.set(HttpHeaders.contentTypeHeader, 'application/json');
      if (token != null && token!.isNotEmpty) {
        req.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
      }
      if (body != null) req.add(utf8.encode(jsonEncode(body)));
      final res = await req.close().timeout(const Duration(seconds: 40));
      final text = await res.transform(utf8.decoder).join();
      dynamic data;
      if (text.isNotEmpty) {
        try {
          data = jsonDecode(text);
        } catch (_) {
          data = text;
        }
      }
      if (res.statusCode >= 400) {
        var msg = 'Kuch galat ho gaya (${res.statusCode})';
        if (data is Map && data['detail'] != null) {
          final d = data['detail'];
          msg = d is String ? d : jsonEncode(d);
        }
        throw ApiException(msg, status: res.statusCode);
      }
      return data;
    } on ApiException {
      rethrow;
    } on SocketException {
      throw ApiException('Server se connect nahi ho paya. Internet aur Server URL check karein.');
    } on HandshakeException {
      throw ApiException('Server ka security certificate valid nahi hai.');
    } on TimeoutException {
      throw ApiException('Server ne jawab nahi diya (timeout). Dobara koshish karein.');
    } catch (e) {
      throw ApiException('Network problem: $e');
    } finally {
      client.close(force: true);
    }
  }

  Future<dynamic> get(String path, {Map<String, String>? query}) =>
      _send('GET', path, query: query);
  Future<dynamic> post(String path, [Object? body]) => _send('POST', path, body: body ?? {});
  Future<dynamic> patch(String path, [Object? body]) => _send('PATCH', path, body: body ?? {});
  Future<dynamic> delete(String path) => _send('DELETE', path);

  // ---------------- auth ----------------
  Future<Map<String, dynamic>> login(String role, String username, String password) async =>
      Map<String, dynamic>.from(await post('/auth/login',
          {'role': role, 'username': username, 'password': password}));

  Future<Map<String, dynamic>> requestOtp(String phone) async =>
      Map<String, dynamic>.from(await post('/auth/otp/request', {'phone': phone}));

  Future<Map<String, dynamic>> verifyOtp(String phone, String code) async =>
      Map<String, dynamic>.from(await post('/auth/otp/verify', {'phone': phone, 'code': code}));

  Future<Map<String, dynamic>> me() async => Map<String, dynamic>.from(await get('/me'));
  Future<void> logout() => post('/auth/logout');

  // ---------------- catalogue ----------------
  Future<List<dynamic>> products({String q = '', String category = '', bool includeInactive = false}) async =>
      (await get('/products', query: {'q': q, 'category': category, 'include_inactive': includeInactive ? '1' : ''})) as List<dynamic>;

  Future<List<dynamic>> categories() async => (await get('/categories')) as List<dynamic>;

  Future<Map<String, dynamic>> createProduct(Map<String, dynamic> body) async =>
      Map<String, dynamic>.from(await post('/products', body));

  Future<Map<String, dynamic>> updateProduct(int id, Map<String, dynamic> body) async =>
      Map<String, dynamic>.from(await patch('/products/$id', body));

  Future<Map<String, dynamic>> stockEntry(int id, double qtyChange,
          {String reason = 'purchase', String note = ''}) async =>
      Map<String, dynamic>.from(
          await post('/products/$id/stock', {'qty_change': qtyChange, 'reason': reason, 'note': note}));

  // ---------------- offers ----------------
  Future<List<dynamic>> offers({bool all = false}) async =>
      (await get('/offers', query: {'all': all ? '1' : ''})) as List<dynamic>;

  Future<Map<String, dynamic>> createOffer(Map<String, dynamic> body) async =>
      Map<String, dynamic>.from(await post('/offers', body));

  Future<Map<String, dynamic>> updateOffer(int id, Map<String, dynamic> body) async =>
      Map<String, dynamic>.from(await patch('/offers/$id', body));

  Future<void> deleteOffer(int id) => delete('/offers/$id');

  Future<Map<String, dynamic>> previewOffers(List<Map<String, dynamic>> items) async =>
      Map<String, dynamic>.from(await post('/offers/preview', {'items': items}));

  // ---------------- orders ----------------
  Future<List<dynamic>> orders({String status = '', int customerId = 0, bool mine = false}) async =>
      (await get('/orders', query: {
        'status': status,
        'customer_id': customerId == 0 ? '' : '$customerId',
        'mine': mine ? '1' : '',
      })) as List<dynamic>;

  Future<Map<String, dynamic>> createOrder(List<Map<String, dynamic>> items,
          {String notes = '', String address = '', int? customerId, double manualDiscount = 0}) async =>
      Map<String, dynamic>.from(await post('/orders', {
        'items': items,
        'notes': notes,
        'address': address,
        'customer_id': customerId,
        'manual_discount': manualDiscount,
      }));

  Future<Map<String, dynamic>> order(int id) async =>
      Map<String, dynamic>.from(await get('/orders/$id'));

  Future<Map<String, dynamic>> changeStatus(int id, String status, {String note = ''}) async =>
      Map<String, dynamic>.from(await post('/orders/$id/status', {'status': status, 'note': note}));

  Future<Map<String, dynamic>> collectPayment(int id, double amount,
          {String mode = 'cash', String note = ''}) async =>
      Map<String, dynamic>.from(
          await post('/orders/$id/payment', {'amount': amount, 'mode': mode, 'note': note}));

  Future<Map<String, dynamic>> invoice(int id) async =>
      Map<String, dynamic>.from(await get('/orders/$id/invoice'));

  Future<Map<String, dynamic>> notifyCustomer(int id, String template) async =>
      Map<String, dynamic>.from(await post('/orders/$id/notify', {'template': template}));

  Future<List<dynamic>> notifications({int orderId = 0}) async =>
      (await get('/notifications', query: {'order_id': orderId == 0 ? '' : '$orderId', 'limit': '30'})) as List<dynamic>;

  // ---------------- customers / khata ----------------
  Future<List<dynamic>> customers({String q = ''}) async =>
      (await get('/customers', query: {'q': q})) as List<dynamic>;

  Future<Map<String, dynamic>> customer(int id) async =>
      Map<String, dynamic>.from(await get('/customers/$id'));

  Future<Map<String, dynamic>> createCustomer(Map<String, dynamic> body) async =>
      Map<String, dynamic>.from(await post('/customers', body));

  Future<Map<String, dynamic>> updateCustomer(int id, Map<String, dynamic> body) async =>
      Map<String, dynamic>.from(await patch('/customers/$id', body));

  Future<Map<String, dynamic>> ledger(int id) async =>
      Map<String, dynamic>.from(await get('/customers/$id/ledger'));

  Future<Map<String, dynamic>> addLedger(int id, Map<String, dynamic> body) async =>
      Map<String, dynamic>.from(await post('/customers/$id/ledger', body));

  // ---------------- payments ----------------
  Future<List<dynamic>> payments({String status = 'pending'}) async =>
      (await get('/payments', query: {'status': status})) as List<dynamic>;

  Future<void> approvePayment(int id) => post('/payments/$id/approve');
  Future<void> rejectPayment(int id, {String reason = ''}) =>
      post('/payments/$id/reject', {'reason': reason});

  // ---------------- reports ----------------
  Future<Map<String, dynamic>> dashboard() async =>
      Map<String, dynamic>.from(await get('/dashboard'));

  Future<Map<String, dynamic>> dailyReport(String date) async =>
      Map<String, dynamic>.from(await get('/reports/daily', query: {'date': date}));

  Future<Map<String, dynamic>> saleRegister(String from, String to) async =>
      Map<String, dynamic>.from(
          await get('/reports/sale-register', query: {'from_date': from, 'to_date': to}));

  Future<Map<String, dynamic>> stockReport() async =>
      Map<String, dynamic>.from(await get('/reports/stock'));

  Future<Map<String, dynamic>> stockVerify(int productId, double counted, {String note = ''}) async =>
      Map<String, dynamic>.from(await post('/reports/stock-verify',
          {'product_id': productId, 'counted_qty': counted, 'note': note}));

  Future<Map<String, dynamic>> targets(String date) async =>
      Map<String, dynamic>.from(await get('/reports/targets', query: {'date': date}));

  Future<void> setTarget(String date, double amount, {int? executiveId}) =>
      post('/reports/targets',
          {'target_date': date, 'target_amount': amount, 'executive_id': executiveId});

  Future<Map<String, dynamic>> loadingSheet({String date = '', String route = ''}) async =>
      Map<String, dynamic>.from(
          await get('/reports/loading-sheet', query: {'date': date, 'route': route}));

  // ---------------- field ops (duty, GPS, beats) ----------------

  Future<Map<String, dynamic>> dutyStatus({int executiveId = 0}) async =>
      Map<String, dynamic>.from(await get('/exec/duty',
          query: {'executive_id': executiveId == 0 ? '' : '$executiveId'}));

  Future<Map<String, dynamic>> setDuty(String action) async =>
      Map<String, dynamic>.from(await post('/exec/duty', {'action': action}));

  Future<Map<String, dynamic>> pingLocation(Map<String, dynamic> body) async =>
      Map<String, dynamic>.from(await post('/exec/location', body));

  Future<List<dynamic>> tracking() async => (await get('/exec/tracking')) as List<dynamic>;

  Future<List<dynamic>> locations({int executiveId = 0, String date = ''}) async =>
      (await get('/exec/locations', query: {
        'executive_id': executiveId == 0 ? '' : '$executiveId',
        'date': date,
      })) as List<dynamic>;

  Future<List<dynamic>> beats({bool activeOnly = false}) async =>
      (await get('/beats', query: {'active': activeOnly ? '1' : ''})) as List<dynamic>;

  Future<Map<String, dynamic>> createBeat(Map<String, dynamic> body) async =>
      Map<String, dynamic>.from(await post('/beats', body));

  Future<Map<String, dynamic>> updateBeat(int id, Map<String, dynamic> body) async =>
      Map<String, dynamic>.from(await patch('/beats/$id', body));

  Future<void> deleteBeat(int id) => delete('/beats/$id');

  Future<List<dynamic>> beatCustomers(int beatId) async =>
      (await get('/beats/$beatId/customers')) as List<dynamic>;

  Future<Map<String, dynamic>> currentBeat() async =>
      Map<String, dynamic>.from(await get('/exec/beat'));

  Future<Map<String, dynamic>> selectBeat(int beatId) async =>
      Map<String, dynamic>.from(await post('/exec/beat', {'beat_id': beatId}));

  Future<void> closeBeat() => post('/exec/beat/close');

  Future<List<dynamic>> beatVisits() async => (await get('/reports/beat-visits')) as List<dynamic>;

  // ---------------- users / settings ----------------
  Future<List<dynamic>> users() async => (await get('/users')) as List<dynamic>;

  // ---------------- delete / archive / restore ----------------

  Future<List<dynamic>> deletionRequests({String status = ''}) async =>
      (await get('/deletion-requests', query: {'status': status})) as List<dynamic>;

  Future<Map<String, dynamic>> raiseDeletionRequest({
    required String entityType,
    required int entityId,
    String reason = '',
  }) async =>
      Map<String, dynamic>.from(await post('/deletion-requests',
          {'entity_type': entityType, 'entity_id': entityId, 'reason': reason}));

  Future<void> approveDeletionRequest(int id, {String note = ''}) =>
      post('/deletion-requests/$id/approve', {'note': note});

  Future<void> rejectDeletionRequest(int id, {String note = ''}) =>
      post('/deletion-requests/$id/reject', {'note': note});

  Future<Map<String, dynamic>> deleteProduct(int id) async =>
      Map<String, dynamic>.from(await delete('/products/$id'));

  Future<List<dynamic>> productRequests({String status = ''}) async =>
      (await get('/product-requests', query: {'status': status})) as List<dynamic>;

  Future<void> approveProductRequest(int id, {String note = ''}) =>
      post('/product-requests/$id/approve', {'note': note});

  Future<void> rejectProductRequest(int id, {String note = ''}) =>
      post('/product-requests/$id/reject', {'note': note});

  Future<List<dynamic>> archiveProducts() async =>
      (await get('/archive/products')) as List<dynamic>;

  Future<void> restoreProduct(int id) => post('/products/$id/restore', {});

  Future<void> deleteCustomer(int id) => delete('/customers/$id');
  Future<void> deleteUser(int id) => delete('/users/$id');
  Future<void> restoreCustomer(int id) => post('/customers/$id/restore', {});
  Future<void> restoreUser(int id, String password) =>
      post('/users/$id/restore', {'password': password});
  Future<List<dynamic>> archiveCustomers() async =>
      (await get('/archive/customers')) as List<dynamic>;
  Future<List<dynamic>> archiveUsers() async => (await get('/archive/users')) as List<dynamic>;

  /// Apni profile photo (customer / executive / admin - sabhi).
  Future<void> updateMyPhoto(String dataUrl) =>
      post('/me/photo', {'photo_url': dataUrl});

  Future<void> createUser(Map<String, dynamic> body) => post('/users', body);
  Future<void> updateUser(int id, Map<String, dynamic> body) => patch('/users/$id', body);

  Future<Map<String, dynamic>> settings() async =>
      Map<String, dynamic>.from(await get('/settings'));

  Future<Map<String, dynamic>> saveSettings(Map<String, dynamic> body) async =>
      Map<String, dynamic>.from(await patch('/settings', body));
}
