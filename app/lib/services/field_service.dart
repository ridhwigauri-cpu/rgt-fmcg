import 'dart:async';
import 'dart:convert';

import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';

import '../core/api.dart';
import '../core/session.dart';

/// GPS + camera helpers (executive field work ke liye).
class FieldService {
  FieldService._();
  static final FieldService instance = FieldService._();

  Timer? _timer;
  bool get isTracking => _timer != null;

  /// Location permission le kar current position.
  Future<Position> currentPosition() async {
    final serviceOn = await Geolocator.isLocationServiceEnabled();
    if (!serviceOn) {
      throw ApiException('Phone me Location (GPS) band hai — settings se chalu karein');
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      throw ApiException('Location permission nahi mili');
    }
    return Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 25),
      ),
    );
  }

  /// Ek ping backend ko bhejo (fail ho to chup-chaap ignore).
  Future<void> pingOnce() async {
    try {
      final p = await currentPosition();
      await AppSession.instance.api.pingLocation({
        'lat': p.latitude,
        'lng': p.longitude,
        'accuracy': p.accuracy,
        'speed': p.speed,
      });
    } catch (_) {
      // network / gps issue - agla ping try karega
    }
  }

  /// Duty ON: har 90 second par location bhejo.
  void startTracking() {
    _timer?.cancel();
    pingOnce();
    _timer = Timer.periodic(const Duration(seconds: 90), (_) => pingOnce());
  }

  void stopTracking() {
    _timer?.cancel();
    _timer = null;
  }

  /// Photo lo (camera ya gallery) aur compressed data URL return karo.
  Future<String?> pickPhoto({
    ImageSource source = ImageSource.camera,
    double maxWidth = 1000,
    int quality = 60,
  }) async {
    final picker = ImagePicker();
    final file = await picker.pickImage(
      source: source,
      maxWidth: maxWidth,
      imageQuality: quality,
    );
    if (file == null) return null;
    final bytes = await file.readAsBytes();
    // image_picker compressed JPEG deta hai
    return 'data:image/jpeg;base64,${base64Encode(bytes)}';
  }

  /// "28.6519, 77.1909" jaisa text - form me dikhane ke liye.
  static String coordsText(double lat, double lng) =>
      '${lat.toStringAsFixed(5)}, ${lng.toStringAsFixed(5)}';
}
