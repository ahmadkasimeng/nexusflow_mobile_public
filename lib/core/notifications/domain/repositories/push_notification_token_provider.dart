abstract interface class PushNotificationTokenProvider {
  Future<String?> getToken();
}
