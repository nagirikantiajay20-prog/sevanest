import 'dart:async';
import 'dart:convert';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:sevanest_customer/features/notifications/domain/push_service.dart';

/// Foreground heads-up notification on the same channel the backend and the manifest use.
class LocalPushDisplay implements PushDisplay {
  final _plugin = FlutterLocalNotificationsPlugin();
  final _tap = StreamController<PushMessage>.broadcast();
  Future<bool>? _ready;
  var _seq = 0;

  Future<bool> _init() => _ready ??= () async {
    try {
      final ok = await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('ic_stat_notification'),
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
        ),
        onDidReceiveNotificationResponse: (r) {
          final m = decode(r.payload);
          if (m != null) _tap.add(m);
        },
      );
      await _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.createNotificationChannel(
            const AndroidNotificationChannel(
              'sevanest_high_importance',
              'SevaNest alerts',
              importance: Importance.max,
            ),
          );
      return ok ?? false;
    } on Object {
      return false;
    }
  }();

  /// The payload [show] attaches, back as a message; null when absent or unreadable.
  static PushMessage? decode(String? payload) {
    if (payload == null) return null;
    try {
      final j = jsonDecode(payload) as Map<String, dynamic>;
      return PushMessage(
        title: j['t'] as String?,
        body: j['b'] as String?,
        data: Map<String, dynamic>.from(j['d'] as Map),
      );
    } on Object {
      return null;
    }
  }

  @override
  Future<PushMessage?> launchMessage() async {
    if (!await _init()) return null;
    try {
      final d = await _plugin.getNotificationAppLaunchDetails();
      if (d == null || !d.didNotificationLaunchApp) return null;
      return decode(d.notificationResponse?.payload);
    } on Object {
      return null;
    }
  }

  @override
  Future<bool> show(PushMessage m) async {
    if (!await _init()) return false;
    try {
      await _plugin.show(
        id: ++_seq,
        title: m.title,
        body: m.body,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            'sevanest_high_importance',
            'SevaNest alerts',
            importance: Importance.max,
            priority: Priority.high,
            icon: 'ic_stat_notification',
            // Expanding the notification shows the whole message, not one line.
            styleInformation: m.body == null
                ? null
                : BigTextStyleInformation(m.body!),
          ),
          iOS: const DarwinNotificationDetails(
            presentAlert: true,
            presentSound: true,
          ),
        ),
        payload: jsonEncode({'t': m.title, 'b': m.body, 'd': m.data}),
      );
      return true;
    } on Object {
      return false;
    }
  }

  @override
  Stream<PushMessage> get onTap => _tap.stream;
}
