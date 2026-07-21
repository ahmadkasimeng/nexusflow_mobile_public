class ModuleAlertReading {
  const ModuleAlertReading({
    required this.moduleId,
    required this.readingKey,
    required this.label,
    required this.valueKind,
  });

  final String moduleId;
  final String readingKey;
  final String label;
  final AlertReadingValueKind valueKind;

  List<String> get supportedOperators => switch (valueKind) {
    AlertReadingValueKind.binary => const ['='],
    AlertReadingValueKind.continuous => const [
      '>',
      '<',
      '>=',
      '<=',
      '=',
      'between',
      'outside',
    ],
  };
}

enum AlertReadingValueKind { binary, continuous }

class ModuleAlertCapabilities {
  const ModuleAlertCapabilities._();

  static const Map<String, List<ModuleAlertReading>> _readingsByModuleId = {
    'MQ2-Sensor': [
      ModuleAlertReading(
        moduleId: 'MQ2-Sensor',
        readingKey: 'analog',
        label: 'MQ2 Gas Analog',
        valueKind: AlertReadingValueKind.continuous,
      ),
      ModuleAlertReading(
        moduleId: 'MQ2-Sensor',
        readingKey: 'digital',
        label: 'MQ2 Gas Digital',
        valueKind: AlertReadingValueKind.binary,
      ),
    ],
    'DHT-Sensor-11': [
      ModuleAlertReading(
        moduleId: 'DHT-Sensor-11',
        readingKey: 'temperature',
        label: 'Temperature',
        valueKind: AlertReadingValueKind.continuous,
      ),
      ModuleAlertReading(
        moduleId: 'DHT-Sensor-11',
        readingKey: 'humidity',
        label: 'Humidity',
        valueKind: AlertReadingValueKind.continuous,
      ),
    ],
    'DHT-Sensor-22': [
      ModuleAlertReading(
        moduleId: 'DHT-Sensor-22',
        readingKey: 'temperature',
        label: 'Temperature',
        valueKind: AlertReadingValueKind.continuous,
      ),
      ModuleAlertReading(
        moduleId: 'DHT-Sensor-22',
        readingKey: 'humidity',
        label: 'Humidity',
        valueKind: AlertReadingValueKind.continuous,
      ),
    ],
    'PIR-Sensor': [
      ModuleAlertReading(
        moduleId: 'PIR-Sensor',
        readingKey: 'motion',
        label: 'Motion',
        valueKind: AlertReadingValueKind.binary,
      ),
    ],
    'Rain-Sensor': [
      ModuleAlertReading(
        moduleId: 'Rain-Sensor',
        readingKey: 'analog',
        label: 'Rain Analog',
        valueKind: AlertReadingValueKind.continuous,
      ),
      ModuleAlertReading(
        moduleId: 'Rain-Sensor',
        readingKey: 'digital',
        label: 'Rain Digital',
        valueKind: AlertReadingValueKind.binary,
      ),
    ],
    'Soil-Sensor': [
      ModuleAlertReading(
        moduleId: 'Soil-Sensor',
        readingKey: 'analog',
        label: 'Soil Moisture Analog',
        valueKind: AlertReadingValueKind.continuous,
      ),
      ModuleAlertReading(
        moduleId: 'Soil-Sensor',
        readingKey: 'digital',
        label: 'Soil Moisture Digital',
        valueKind: AlertReadingValueKind.binary,
      ),
    ],
    'Ultrasonic-Sensor': [
      ModuleAlertReading(
        moduleId: 'Ultrasonic-Sensor',
        readingKey: 'distance_cm',
        label: 'Distance',
        valueKind: AlertReadingValueKind.continuous,
      ),
    ],
    'ESP32-gpio-input': [
      ModuleAlertReading(
        moduleId: 'ESP32-gpio-input',
        readingKey: 'result',
        label: 'Digital Input Result',
        valueKind: AlertReadingValueKind.binary,
      ),
    ],
    'ESP32-gpio-input-pullup': [
      ModuleAlertReading(
        moduleId: 'ESP32-gpio-input-pullup',
        readingKey: 'result',
        label: 'Pull-up Input Result',
        valueKind: AlertReadingValueKind.binary,
      ),
    ],
    'ESP32-gpio-input-analog': [
      ModuleAlertReading(
        moduleId: 'ESP32-gpio-input-analog',
        readingKey: 'raw',
        label: 'Analog Input Raw',
        valueKind: AlertReadingValueKind.continuous,
      ),
      ModuleAlertReading(
        moduleId: 'ESP32-gpio-input-analog',
        readingKey: 'result',
        label: 'Analog Input Result',
        valueKind: AlertReadingValueKind.continuous,
      ),
    ],
  };

  static bool supportsModuleId(String moduleId) =>
      readingsForModule(moduleId).isNotEmpty;

  static List<String> get supportedModuleIds =>
      _readingsByModuleId.keys.toList(growable: false);

  static List<ModuleAlertReading> readingsForModule(String moduleId) =>
      _readingsByModuleId[moduleId] ?? const <ModuleAlertReading>[];

  static ModuleAlertReading? readingFor({
    required String moduleId,
    required String readingKey,
  }) {
    for (final reading in readingsForModule(moduleId)) {
      if (reading.readingKey == readingKey) return reading;
    }
    return null;
  }
}
