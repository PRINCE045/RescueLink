import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_compass/flutter_compass.dart';

class CompassService {
  StreamSubscription<CompassEvent>? _subscription;

  void startListening() {
    _subscription?.cancel();
    _subscription = FlutterCompass.events?.listen((event) {
      debugPrint('${event.heading}');
    });
  }

  Future<void> stopListening() async {
    await _subscription?.cancel();
    _subscription = null;
  }
}
