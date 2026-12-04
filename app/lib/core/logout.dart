import 'package:flutter/material.dart';

import 'session.dart';

/// Safe logout: pehle pushed screens band, phir session clear.
/// Session clear hote hi RootGate login screen dikha deta hai.
Future<void> performLogout(BuildContext context) async {
  final navigator = Navigator.of(context);
  if (navigator.canPop()) {
    navigator.popUntil((route) => route.isFirst);
  }
  await AppSession.instance.logout();
}
