enum PushNotificationSeverity {
  critical,
  warning,
  info;

  static PushNotificationSeverity fromRaw(Object? value) {
    final normalized = value?.toString().trim().toLowerCase();
    return switch (normalized) {
      'critical' || 'danger' || 'high' => PushNotificationSeverity.critical,
      'warning' || 'warn' || 'medium' => PushNotificationSeverity.warning,
      _ => PushNotificationSeverity.info,
    };
  }

  String get rawValue => switch (this) {
    PushNotificationSeverity.critical => 'critical',
    PushNotificationSeverity.warning => 'warning',
    PushNotificationSeverity.info => 'info',
  };
}
