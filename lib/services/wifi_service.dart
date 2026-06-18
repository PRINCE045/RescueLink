import 'package:wifi_scan/wifi_scan.dart';

class WifiService {
  Future<List<WiFiAccessPoint>> scanWifi() async {
    return await WiFiScan.instance.getScannedResults();
  }
}
