import 'package:flutter/material.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';
import 'package:esc_pos_utils_plus/esc_pos_utils_plus.dart';

void main() {
  runApp(const HomePage());
}

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'XP-Q804S Printer System',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
        useMaterial3: true,
      ),
      home: const PrinterHomePage(),
    );
  }
}

class PrinterHomePage extends StatefulWidget {
  const PrinterHomePage({super.key});

  @override
  State<PrinterHomePage> createState() => _PrinterHomePageState();
}

class _PrinterHomePageState extends State<PrinterHomePage> {
  List<BluetoothInfo> _devices = [];
  String? _connectedMac;
  bool _connected = false;
  bool _scanning = false;
  bool _printing = false;
  String _status = 'Not connected';

  @override
  void initState() {
    super.initState();
    _checkPermissionAndScan();
  }

  Future<void> _checkPermissionAndScan() async {
    // Required on Android 12+. No-op / always granted on iOS.
    final bool granted = await PrintBluetoothThermal.isPermissionBluetoothGranted;
    print(granted);

    if (!granted) {
      setState(() => _status = 'Bluetooth permission not granted');
      return;
    }
    await _scanDevices();
  }

  Future<void> _scanDevices() async {
    setState(() {
      _scanning = true;
      _status = 'Scanning for devices...';
    });

    try {
      final bool btOn = await PrintBluetoothThermal.bluetoothEnabled;
      print(btOn);

      if (!btOn) {
        setState(() {
          _status = 'Bluetooth is turned off. Please enable it.';
          _scanning = false;
        });
        return;
      }

      // Android: returns devices already paired in phone Settings.
      // iOS: returns nearby discoverable Bluetooth devices.
      final List<BluetoothInfo> devices = await PrintBluetoothThermal.pairedBluetooths;

      print(devices);

      setState(() {
        _devices = devices;
        _scanning = false;
        _status = devices.isEmpty
            ? 'No devices found. On Android, pair the printer in phone Settings first.'
            : 'Found ${devices.length} device(s)';
      });
    } catch (e) {
      setState(() {
        _scanning = false;
        _status = 'Scan error: $e';
      });
    }
  }

  Future<void> _connect(BluetoothInfo device) async {
    setState(() => _status = 'Connecting to ${device.name}...');

    try {
      final bool result = await PrintBluetoothThermal.connect(
        macPrinterAddress: device.macAdress,
      );

      setState(() {
        _connected = result;
        _connectedMac = result ? device.macAdress : null;
        _status = result
            ? 'Connected to ${device.name}'
            : 'Failed to connect to ${device.name}';
      });
    } catch (e) {
      setState(() {
        _connected = false;
        _status = 'Connection error: $e';
      });
    }
  }

  Future<void> _disconnect() async {
    await PrintBluetoothThermal.disconnect;
    setState(() {
      _connected = false;
      _connectedMac = null;
      _status = 'Disconnected';
    });
  }

  Future<List<int>> _buildTestReceipt() async {
    // CapabilityProfile.load() with no argument uses default profile.
    // For known Xprinter models you can pass a specific profile name
    // if needed, e.g. CapabilityProfile.load(name: 'XP-N160I').
    final profile = await CapabilityProfile.load();
    final generator = Generator(PaperSize.mm80, profile);
    List<int> bytes = [];

    bytes += generator.reset();

    bytes += generator.text(
      'GOOD VILLAGE LEKKI',
      styles: const PosStyles(
        align: PosAlign.center,
        height: PosTextSize.size2,
        width: PosTextSize.size2,
        bold: true,
      ),
    );

    bytes += generator.text(
      'Payment Receipt',
      styles: const PosStyles(align: PosAlign.center),
    );

    bytes += generator.hr();

    bytes += generator.row([
      PosColumn(text: 'Item', width: 6, styles: const PosStyles(bold: true)),
      PosColumn(
        text: 'Price',
        width: 6,
        styles: const PosStyles(bold: true, align: PosAlign.right),
      ),
    ]);

    bytes += generator.row([
      PosColumn(text: 'Wrap Combo (French fries)', width: 6),
      PosColumn(text: 'N6,800.00', width: 6, styles: const PosStyles(align: PosAlign.right)),
    ]);

    bytes += generator.row([
      PosColumn(text: 'Akara Sandwich', width: 6),
      PosColumn(text: 'N5,500.00', width: 6, styles: const PosStyles(align: PosAlign.right)),
    ]);

    bytes += generator.row([
      PosColumn(text: 'Pulled Goat Wrap', width: 6),
      PosColumn(text: 'N6,250.00', width: 6, styles: const PosStyles(align: PosAlign.right)),
    ]);

    bytes += generator.row([
      PosColumn(text: 'Zobo Slush', width: 6),
      PosColumn(text: 'N2,500.00', width: 6, styles: const PosStyles(align: PosAlign.right)),
    ]);

    bytes += generator.hr();

    bytes += generator.row([
      PosColumn(text: 'TOTAL', width: 6, styles: const PosStyles(bold: true)),
      PosColumn(
        text: 'N21,050.00',
        width: 6,
        styles: const PosStyles(bold: true, align: PosAlign.right),
      ),
    ]);

    bytes += generator.feed(1);

    bytes += generator.text(
      'Plot 33 Block 15, Admiralty way, Lekki phase 1, Lagos',
      styles: const PosStyles(align: PosAlign.center),
    );

    bytes += generator.text(
      'Call us: +234-8142-511-154',
      styles: const PosStyles(align: PosAlign.center),
    );

    bytes += generator.feed(2);
    bytes += generator.cut();

    return bytes;
  }

  Future<void> _printTestReceipt() async {
    if (!_connected) {
      setState(() => _status = 'Connect to a printer first');
      return;
    }

    setState(() => _printing = true);

    try {
      final bool stillConnected = await PrintBluetoothThermal.connectionStatus;
      if (!stillConnected) {
        setState(() {
          _connected = false;
          _printing = false;
          _status = 'Printer disconnected, please reconnect';
        });
        return;
      }

      final List<int> bytes = await _buildTestReceipt();
      final bool result = await PrintBluetoothThermal.writeBytes(bytes);

      setState(() {
        _printing = false;
        _status = result ? 'Print sent successfully' : 'Print failed';
      });
    } catch (e) {
      setState(() {
        _printing = false;
        _status = 'Print error: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('XP-Q804S Printer System'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _scanning ? null : _scanDevices,
            tooltip: 'Rescan',
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              color: _connected
                  ? Colors.green.shade50
                  : Colors.grey.shade100,
              child: Padding(
                padding: const EdgeInsets.all(12.0),
                child: Row(
                  children: [
                    Icon(
                      _connected ? Icons.bluetooth_connected : Icons.bluetooth_disabled,
                      color: _connected ? Colors.green : Colors.grey,
                    ),
                    const SizedBox(width: 12),
                    Expanded(child: Text(_status)),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            if (_connected)
              ElevatedButton.icon(
                onPressed: _disconnect,
                icon: const Icon(Icons.link_off),
                label: const Text('Disconnect'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red.shade400,
                  foregroundColor: Colors.white,
                ),
              ),
            const SizedBox(height: 8),
            ElevatedButton.icon(
              onPressed: (_connected && !_printing) ? _printTestReceipt : null,
              icon: _printing
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.print),
              label: Text(_printing ? 'Printing...' : 'Print Test Receipt'),
            ),
            const SizedBox(height: 24),
            const Text(
              'Available Devices Hello',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 8),
            if (_scanning) const LinearProgressIndicator(),
            Expanded(
              child: _devices.isEmpty
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.all(16.0),
                        child: Text(
                          'No devices yet. On Android, make sure you\'ve '
                          'paired the printer in Bluetooth Settings first, '
                          'then tap refresh.',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    )
                  : ListView.builder(
                      itemCount: _devices.length,
                      itemBuilder: (context, index) {
                        final device = _devices[index];
                        final isThisConnected = _connectedMac == device.macAdress;
                        return Card(
                          child: ListTile(
                            leading: Icon(
                              isThisConnected
                                  ? Icons.bluetooth_connected
                                  : Icons.print,
                            ),
                            title: Text(device.name.isEmpty ? '(Unnamed device)' : device.name),
                            subtitle: Text(device.macAdress),
                            trailing: isThisConnected
                                ? const Icon(Icons.check_circle, color: Colors.green)
                                : const Icon(Icons.chevron_right),
                            onTap: () => _connect(device),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
