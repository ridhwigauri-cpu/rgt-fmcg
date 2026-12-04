import 'package:flutter/material.dart';

import '../core/brand.dart';
import '../core/session.dart';
import '../core/theme.dart';
import '../core/widgets.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _session = AppSession.instance;
  String _role = 'customer';
  final _phone = TextEditingController();
  final _otp = TextEditingController();
  final _username = TextEditingController();
  final _password = TextEditingController();
  final _server = TextEditingController();
  bool _otpSent = false;
  bool _busy = false;
  bool _showServer = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _server.text = _session.baseUrl;
  }

  @override
  void dispose() {
    _phone.dispose();
    _otp.dispose();
    _username.dispose();
    _password.dispose();
    _server.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
      // Login hone par RootGate khud HomeShell dikhata hai.
    } catch (e) {
      setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _sendOtp() async {
    final phone = _phone.text.trim();
    if (phone.replaceAll(RegExp(r'\D'), '').length < 10) {
      setState(() => _error = 'Sahi 10 digit mobile number daalein');
      return;
    }
    await _run(() async {
      final demo = await _session.requestOtp(phone);
      setState(() {
        _otpSent = true;
        if (demo != null) _otp.text = demo;
      });
      if (demo != null && mounted) {
        showSnack(context, 'Demo OTP: $demo (auto bhara gaya)');
      }
    });
  }

  Future<void> _verifyOtp() async {
    await _run(() => _session.verifyOtp(_phone.text.trim(), _otp.text.trim()));
  }

  Future<void> _passwordLogin() async {
    await _run(() => _session.loginWithPassword(
        _role, _username.text.trim(), _password.text));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Rgt.primary,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 430),
              child: Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const BrandLogo(markOnly: true, height: 48),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('RGT The Smart Choice',
                                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
                              Text('RGT CONSUMER PRODUCTS (OPC) PVT LTD',
                                  style: TextStyle(
                                      fontSize: 9.5, letterSpacing: 1, color: Rgt.muted)),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                          color: const Color(0xFFEEF2EE), borderRadius: BorderRadius.circular(12)),
                      child: Row(
                        children: [
                          _roleTab('customer', 'Customer'),
                          _roleTab('executive', 'Executive'),
                          _roleTab('admin', 'Admin'),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    if (_role == 'customer') ..._customerFields() else ..._staffFields(),
                    if (_error != null) ...[
                      const SizedBox(height: 12),
                      Text(_error!, style: const TextStyle(color: Rgt.red, fontSize: 13)),
                    ],
                    const SizedBox(height: 14),
                    TextButton(
                      onPressed: () => setState(() => _showServer = !_showServer),
                      child: Text(_showServer ? 'Server setting band karein' : 'Server URL badlein',
                          style: const TextStyle(fontSize: 12.5)),
                    ),
                    if (_showServer) ...[
                      TextField(
                        controller: _server,
                        decoration: const InputDecoration(
                            labelText: 'Server URL', hintText: 'https://api.example.com'),
                      ),
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerRight,
                        child: OutlinedButton(
                          onPressed: () async {
                            await _session.setBaseUrl(_server.text);
                            if (mounted) showSnack(context, 'Server URL save ho gaya');
                          },
                          child: const Text('Save'),
                        ),
                      ),
                    ],
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Rgt.accentSoft,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFE6C987)),
                      ),
                      child: const Text(
                        'Demo login\nAdmin: admin / admin@123\nExecutive: ravi / exec@123\nCustomer: 9810012345 (OTP screen par dikhega)',
                        style: TextStyle(fontSize: 11.5, color: Color(0xFF6B4D10), height: 1.5),
                      ),
                    ),
                    const SizedBox(height: 14),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: const BrandFooter(),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _roleTab(String key, String label) {
    final on = _role == key;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() {
          _role = key;
          _error = null;
          _otpSent = false;
        }),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            color: on ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
          ),
          alignment: Alignment.center,
          child: Text(label,
              style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: on ? Rgt.primary : Rgt.muted)),
        ),
      ),
    );
  }

  List<Widget> _customerFields() => [
        TextField(
          controller: _phone,
          keyboardType: TextInputType.phone,
          maxLength: 10,
          decoration: const InputDecoration(
              labelText: 'Registered mobile number', counterText: '', hintText: '10 digit'),
        ),
        if (_otpSent) ...[
          const SizedBox(height: 12),
          TextField(
            controller: _otp,
            keyboardType: TextInputType.number,
            maxLength: 6,
            decoration: const InputDecoration(labelText: 'OTP', counterText: ''),
          ),
          const SizedBox(height: 14),
          FilledButton(
            onPressed: _busy ? null : _verifyOtp,
            child: _busy
                ? const SizedBox(
                    height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('Verify & Login'),
          ),
          const SizedBox(height: 8),
          TextButton(onPressed: _busy ? null : _sendOtp, child: const Text('OTP dobara bhejein')),
        ] else ...[
          const SizedBox(height: 14),
          FilledButton(
            onPressed: _busy ? null : _sendOtp,
            child: _busy
                ? const SizedBox(
                    height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('OTP bhejein'),
          ),
        ],
      ];

  List<Widget> _staffFields() => [
        TextField(
          controller: _username,
          decoration: InputDecoration(
              labelText: 'Username', hintText: _role == 'admin' ? 'admin' : 'ravi'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _password,
          obscureText: true,
          decoration: const InputDecoration(labelText: 'Password'),
        ),
        const SizedBox(height: 14),
        FilledButton(
          onPressed: _busy ? null : _passwordLogin,
          child: _busy
              ? const SizedBox(
                  height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('Login'),
        ),
      ];
}
