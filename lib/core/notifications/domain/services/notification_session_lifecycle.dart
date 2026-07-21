/// Owns notification data that must never cross authenticated user sessions.
abstract interface class NotificationSessionLifecycle {
  /// Activates notification storage for [userId].
  ///
  /// Implementations must remove data belonging to a different (or unknown)
  /// user before this future completes.
  Future<void> activateUser(String userId);

  /// Removes persisted, in-memory, and displayed notification session data.
  Future<void> clearSessionData();
}
