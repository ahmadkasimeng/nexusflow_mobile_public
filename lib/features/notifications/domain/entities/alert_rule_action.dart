class AlertRuleAction {
  const AlertRuleAction({required this.type, required this.payload});

  final String type;
  final Map<String, dynamic> payload;

  String? get title => _firstString(payload, const ['title']);
  String? get body => _firstString(payload, const ['body', 'message']);

  static String? _firstString(Map<String, dynamic> data, List<String> keys) {
    for (final key in keys) {
      final value = data[key];
      final text = value?.toString().trim();
      if (text != null && text.isNotEmpty) return text;
    }
    return null;
  }
}
