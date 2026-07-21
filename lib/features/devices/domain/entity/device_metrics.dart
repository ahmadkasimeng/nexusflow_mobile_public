class DeviceMetrics {
  final double core0;
  final double core1;
  final int ramSize;
  final int ramFree;
  final String macAddress;

  DeviceMetrics({
    required this.core0,
    required this.core1,
    required this.ramSize,
    required this.ramFree,
    required this.macAddress,
  });

  // RAM usage percentage
  double get ramUsagePercent =>
      ramSize > 0 ? ((ramSize - ramFree) / ramSize * 100) : 0.0;

  // Average CPU usage
  double get avgCpu => (core0 + core1) / 2;
}
