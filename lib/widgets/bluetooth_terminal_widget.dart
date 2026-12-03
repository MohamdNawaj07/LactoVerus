import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/bluetooth_serial_service.dart';

/// Bluetooth Serial Terminal Widget
/// Displays real-time serial data from connected Bluetooth device
class BluetoothTerminalWidget extends StatefulWidget {
  final BluetoothSerialService bluetoothService;
  final VoidCallback? onDataReceived;
  final bool autoScroll;

  const BluetoothTerminalWidget({
    Key? key,
    required this.bluetoothService,
    this.onDataReceived,
    this.autoScroll = true,
  }) : super(key: key);

  @override
  State<BluetoothTerminalWidget> createState() => _BluetoothTerminalWidgetState();
}

class _BluetoothTerminalWidgetState extends State<BluetoothTerminalWidget> {
  final ScrollController _scrollController = ScrollController();
  final List<String> _terminalLines = [];
  late Stream<String> _dataStream;

  @override
  void initState() {
    super.initState();
    _dataStream = widget.bluetoothService.serialDataStream;
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  /// Scroll to bottom of terminal
  void _scrollToBottom() {
    if (widget.autoScroll && _scrollController.hasClients) {
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
      );
    }
  }

  /// Clear terminal output
  void _clearTerminal() {
    setState(() {
      _terminalLines.clear();
    });
  }

  /// Copy terminal output to clipboard
  void _copyToClipboard() {
    final text = _terminalLines.join('\n');
    final data = ClipboardData(text: text);
    Clipboard.setData(data).then((_) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Terminal output copied to clipboard')),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Terminal header
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.grey[800],
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(12),
              topRight: Radius.circular(12),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Bluetooth Serial Terminal',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
              Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.copy, color: Colors.white, size: 18),
                    onPressed: _copyToClipboard,
                    tooltip: 'Copy output',
                    splashRadius: 20,
                  ),
                  IconButton(
                    icon: const Icon(Icons.clear, color: Colors.white, size: 18),
                    onPressed: _clearTerminal,
                    tooltip: 'Clear terminal',
                    splashRadius: 20,
                  ),
                ],
              ),
            ],
          ),
        ),

        // Terminal display
        Expanded(
          child: StreamBuilder<String>(
            stream: _dataStream,
            builder: (context, snapshot) {
              if (snapshot.hasData && snapshot.data!.isNotEmpty) {
                final newData = snapshot.data!;
                
                // Add new data to terminal
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  setState(() {
                    // Split by newlines and add each line
                    final lines = newData.split('\n');
                    for (final line in lines) {
                      if (line.isNotEmpty) {
                        _terminalLines.add(line);
                      }
                    }
                  });
                  _scrollToBottom();
                });
              }

              return Container(
                decoration: BoxDecoration(
                  color: Colors.black87,
                  borderRadius: const BorderRadius.only(
                    bottomLeft: Radius.circular(12),
                    bottomRight: Radius.circular(12),
                  ),
                  border: Border.all(color: Colors.grey[700]!),
                ),
                child: _terminalLines.isEmpty
                    ? Center(
                        child: Text(
                          widget.bluetoothService.isConnected
                              ? 'Waiting for data...'
                              : 'Not connected to device',
                          style: const TextStyle(
                            color: Colors.grey,
                            fontSize: 14,
                          ),
                        ),
                      )
                    : ListView.builder(
                        controller: _scrollController,
                        padding: const EdgeInsets.all(12),
                        itemCount: _terminalLines.length,
                        itemBuilder: (context, index) {
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 2),
                            child: Text(
                              _terminalLines[index],
                              style: const TextStyle(
                                color: Colors.greenAccent,
                                fontFamily: 'Courier',
                                fontSize: 12,
                              ),
                            ),
                          );
                        },
                      ),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// Bluetooth Device Selection Dialog
class BluetoothDeviceSelectionDialog extends StatefulWidget {
  const BluetoothDeviceSelectionDialog({Key? key}) : super(key: key);

  @override
  State<BluetoothDeviceSelectionDialog> createState() =>
      _BluetoothDeviceSelectionDialogState();
}

class _BluetoothDeviceSelectionDialogState
    extends State<BluetoothDeviceSelectionDialog> {
  late Future<List<String>> _devicesFuture;
  bool _isScanning = false;

  @override
  void initState() {
    super.initState();
    _loadPairedDevices();
  }

  void _loadPairedDevices() async {
    _devicesFuture = _getPairedDeviceNames();
  }

  Future<List<String>> _getPairedDeviceNames() async {
    try {
      final devices = await BluetoothSerialService.getPairedDevices();
      return devices.map((d) {
        String name = d.platformName;
        if (name.isEmpty) name = d.remoteId.toString();
        return name;
      }).toList();
    } catch (e) {
      return [];
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Select Bluetooth Device'),
      content: FutureBuilder<List<String>>(
        future: _devicesFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const SizedBox(
              height: 100,
              child: Center(child: CircularProgressIndicator()),
            );
          }

          if (snapshot.hasError || !snapshot.hasData || snapshot.data!.isEmpty) {
            return const Text('No paired devices found');
          }

          return SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: List.generate(
                snapshot.data!.length,
                (index) => ListTile(
                  title: Text(snapshot.data![index]),
                  onTap: () {
                    Navigator.pop(context, snapshot.data![index]);
                  },
                ),
              ),
            ),
          );
        },
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () async {
            setState(() => _isScanning = true);
            _loadPairedDevices();
            setState(() => _isScanning = false);
          },
          child: _isScanning
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Refresh'),
        ),
      ],
    );
  }
}
