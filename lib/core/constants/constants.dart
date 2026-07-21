class Constants {
  static const String textNotSet = "TEXT NOT SET";
  static const String nexusFlowIconAsset = "assets/branding/nexusflow_icon.png";
}

class ServerConfigStorageKeys {
  static const String customBaseUrl = 'custom_base_url';
  static const String localMode = 'local_server_mode';
}

const int kDefaultPageSize = 10;

class AppRoutes {
  static const String splash = '/splash';
  static const String login = '/login';
  static const String register = '/register';
  static const String resetPassword = '/reset-password';

  // Dashboard shell and tabs
  static const String dashboard = '/dashboard';
  static const String flows = '/dashboard/flows';
  static const String flowDetailPattern = '/dashboard/flows/:flowId';
  static const String devices = '/dashboard/devices';
  static const String devicesProvision = '/dashboard/devices/provision';
  static const String devicesManualRegistration =
      '/dashboard/devices/manual-registration';
  static const String home = '/dashboard/home';
  static const String notifications = '/dashboard/notifications';
  static const String settings = '/dashboard/settings';
  static const String alertPolicies = '/dashboard/settings/alert-policies';

  static String flowDetail(String flowId) => '/dashboard/flows/$flowId';

  static const account = '/dashboard/settings/account';
  static const otp = '/dashboard/settings/account/otp';
}
