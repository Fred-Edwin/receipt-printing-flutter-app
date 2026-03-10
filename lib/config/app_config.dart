class AppConfig {
  static const int pollIntervalSeconds = 3;
  static const int heartbeatIntervalSeconds = 30;
  static const int reconnectIntervalSeconds = 15;
  static const int maxReconnectAttempts = 10;
  static const int jobMaxAgeHours = 24;
  static const int requestTimeoutSeconds = 10;
  static const int maxPrintLogEntries = 20;
  static const int scanTimeoutSeconds = 10;

  static const String prefApiUrl = 'api_url';
  static const String prefStationToken = 'station_token';
  static const String prefPrinterMac = 'printer_mac';
  static const String prefPrinterName = 'printer_name';
  static const String prefBatteryDialogShown = 'battery_dialog_shown';

  static const int lineWidth32 = 32;
  static const int lineWidth48 = 48;
}
