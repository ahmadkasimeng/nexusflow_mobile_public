class FlowMetadata {
  final String id;
  final String name;
  final String userId;
  final bool isNotificationsEnabled;

  const FlowMetadata({
    required this.id,
    required this.name,
    required this.userId,
    this.isNotificationsEnabled = true,
  });
}
