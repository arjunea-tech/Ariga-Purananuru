import 'dart:async';

import 'package:material_ui/material_ui.dart';

/// In-memory study timer, as in the Ionic `StudyTimeService`: counts the
/// seconds the app is in the foreground during this session. Nothing is
/// stored; the server keeps the authoritative activity data.
class StudyTime {
  StudyTime._();

  static int _seconds = 0;
  static Timer? _timer;
  static AppLifecycleListener? _listener;
  static bool _visible = true;

  /// Starts counting. Call once after `runApp`'s binding is ready.
  static void start() {
    if (_timer != null) return;
    _listener = AppLifecycleListener(
      onShow: () => _visible = true,
      onHide: () => _visible = false,
    );
    _timer = Timer.periodic(const Duration(seconds: 10), (_) {
      if (_visible) _seconds += 10;
    });
  }

  static int get todayMinutes => _seconds ~/ 60;

  static void addSeconds(int seconds) => _seconds += seconds;

  static void stop() {
    _timer?.cancel();
    _timer = null;
    _listener?.dispose();
    _listener = null;
  }
}
