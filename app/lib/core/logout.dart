import 'package:flutter/material.dart';

import 'session.dart';

/// Safe logout:
/// 1. pehle pushed screens band karo (context abhi valid hai)
/// 2. phir session clear karo - RootGate apne aap login screen dikha dega
/// 3. network call background me jata hai, isliye button turant kaam karta hai
Future<void> performLogout(BuildContext context) async {
  final navigator = Navigator.of(context);
  if (navigator.canPop()) {
    navigator.popUntil((route) => route.isFirst);
  }
  await AppSession.instance.logout();
}
