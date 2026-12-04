import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'api.dart';
import 'models.dart';

/// Chhota local store - token, server URL aur cart bacha kar rakhta hai.
/// (Production me ise flutter_secure_storage se badal sakte hain.)
class LocalStore {
  static File? _cached;

  static Future<File?> _file() async {
    if (_cached != null) return _cached;
    final candidates = <String>[];
    final home = Platform.environment['HOME'];
    if (home != null && home.trim().isNotEmpty) candidates.add(home);
    candidates.add(Directory.systemTemp.path);
    for (final base in candidates) {
      try {
        final dir = Directory(base);
        if (!await dir.exists()) continue;
        final f = File('${base.replaceAll(RegExp(r'/+$'), '')}/rgt_smart_choice.json');
        if (!await f.exists()) await f.writeAsString('{}');
        _cached = f;
        return f;
      } catch (_) {
        continue;
      }
    }
    return null;
  }

  static Future<Map<String, dynamic>> read() async {
    try {
      final f = await _file();
      if (f == null) return {};
      final text = await f.readAsString();
      if (text.trim().isEmpty) return {};
      final data = jsonDecode(text);
      return data is Map ? Map<String, dynamic>.from(data) : {};
    } catch (_) {
      return {};
    }
  }

  static Future<void> write(Map<String, dynamic> data) async {
    try {
      final f = await _file();
      if (f == null) return;
      await f.writeAsString(jsonEncode(data));
    } catch (_) {
      // ignore - memory me hi chalega
    }
  }
}

/// App ka global state: login session + cart.
class AppSession extends ChangeNotifier {
  AppSession();

  static final AppSession instance = AppSession();

  String baseUrl = kDefaultBaseUrl;
  String? token;
  Map<String, dynamic>? user;
  final Map<int, int> cart = <int, int>{};
  bool booted = false;

  Api get api => Api(baseUrl, token: token);

  bool get loggedIn => token != null && user != null;
  String get role => user == null ? '' : '${user!['role']}';
  bool get isCustomer => role == 'customer';
  bool get isExecutive => role == 'executive';
  bool get isAdmin => role == 'admin';
  String get displayName => user == null ? '' : '${user!['name'] ?? ''}';
  int get customerId => user == null ? 0 : (user!['customer_id'] is num
      ? (user!['customer_id'] as num).toInt()
      : int.tryParse('${user!['customer_id']}') ?? 0);

  Future<void> boot() async {
    final data = await LocalStore.read();
    baseUrl = (data['baseUrl'] as String?)?.trim().isNotEmpty == true
        ? data['baseUrl'] as String
        : kDefaultBaseUrl;
    final savedToken = data['token'] as String?;
    final cartData = data['cart'];
    if (cartData is Map) {
      cartData.forEach((k, v) {
        final id = int.tryParse('$k');
        final qty = int.tryParse('$v');
        if (id != null && qty != null && qty > 0) cart[id] = qty;
      });
    }
    if (savedToken != null && savedToken.isNotEmpty) {
      token = savedToken;
      try {
        user = await api.me();
      } catch (_) {
        token = null;
        user = null;
      }
    }
    booted = true;
    notifyListeners();
  }

  /// Profile photo upload karke user ko refresh karo.
  Future<void> updatePhoto(String dataUrl) async {
    await api.updateMyPhoto(dataUrl);
    final fresh = await api.me();
    user = Map<String, dynamic>.from(fresh);
    await _persist();
    notifyListeners();
  }

  Future<void> _persist() => LocalStore.write({
        'baseUrl': baseUrl,
        'token': token,
        'cart': cart.map((k, v) => MapEntry('$k', v)),
      });

  Future<void> setBaseUrl(String url) async {
    baseUrl = url.trim();
    await _persist();
    notifyListeners();
  }

  Future<void> loginWithPassword(String role, String username, String password) async {
    final res = await api.login(role, username, password);
    token = '${res['token']}';
    user = asMap(res['user']);
    await _persist();
    notifyListeners();
  }

  Future<String?> requestOtp(String phone) async {
    final res = await api.requestOtp(phone);
    return res['demo_otp'] as String?;
  }

  Future<void> verifyOtp(String phone, String code) async {
    final res = await api.verifyOtp(phone, code);
    token = '${res['token']}';
    user = asMap(res['user']);
    await _persist();
    notifyListeners();
  }

  Future<void> refreshMe() async {
    if (token == null) return;
    try {
      user = await api.me();
      notifyListeners();
    } catch (_) {}
  }

  /// Local session turant clear (UI foran login screen), server call background me.
  Future<void> logout() async {
    final oldApi = token != null ? api : null;
    token = null;
    user = null;
    cart.clear();
    await _persist();
    notifyListeners();
    if (oldApi != null) {
      try {
        await oldApi.logout();
      } catch (_) {}
    }
  }

  // ---------------- cart ----------------
  int get cartCount => cart.values.fold(0, (a, b) => a + b);

  void addToCart(int productId) {
    cart[productId] = (cart[productId] ?? 0) + 1;
    _persist();
    notifyListeners();
  }

  void setQty(int productId, int qty) {
    if (qty <= 0) {
      cart.remove(productId);
    } else {
      cart[productId] = qty;
    }
    _persist();
    notifyListeners();
  }

  void clearCart() {
    cart.clear();
    _persist();
    notifyListeners();
  }
}
