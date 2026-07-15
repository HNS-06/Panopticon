import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../panopticon_state.dart';
import 'dashboard_screen.dart';

class ConnectScreen extends StatefulWidget {
  const ConnectScreen({Key? key}) : super(key: key);

  @override
  State<ConnectScreen> createState() => _ConnectScreenState();
}

class _ConnectScreenState extends State<ConnectScreen> {
  final TextEditingController _hostController = TextEditingController(text: "127.0.0.1");
  final TextEditingController _portController = TextEditingController(text: "8000");
  bool _isConnecting = false;

  void _attemptConnection(BuildContext context) async {
    final state = Provider.of<PanopticonState>(context, listen: false);
    setState(() {
      _isConnecting = true;
    });

    final host = _hostController.text.trim();
    final port = _portController.text.trim();

    if (host.isEmpty || port.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Error: IP and Port cannot be empty.")),
      );
      setState(() {
        _isConnecting = false;
      });
      return;
    }

    await state.connect(host, port);
    
    // Check connection status
    if (state.isConnected) {
      if (mounted) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const DashboardScreen()),
        );
      }
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Connection Failed. Verify Panopticon Daemon is running.")),
        );
      }
    }

    if (mounted) {
      setState(() {
        _isConnecting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          child: Container(
            constraints: const BoxConstraints(maxWidth: 420),
            padding: const EdgeInsets.all(24.0),
            decoration: BoxDecoration(
              color: const Color(0xFF0A0A0A),
              border: Border.all(color: const Color(0xFF39FF14), width: 1.5),
              borderRadius: BorderRadius.circular(4.0),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF39FF14).withOpacity(0.15),
                  blurRadius: 10,
                  spreadRadius: 2,
                )
              ]
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Top Header Graphic
                Row(
                  children: [
                    const Icon(Icons.security, color: Color(0xFF39FF14), size: 28),
                    const SizedBox(width: 12),
                    Text(
                      "PANOPTICON v1.0",
                      style: Theme.of(context).textTheme.displayLarge?.copyWith(
                        fontSize: 20,
                        letterSpacing: 2.0,
                      ),
                    ),
                  ],
                ),
                const Divider(color: Color(0xFF39FF14), height: 32, thickness: 1.5),
                
                Text(
                  "ESTABLISH C2 LINK",
                  style: TextStyle(
                    fontFamily: 'monospace',
                    color: Theme.of(context).colorScheme.secondary,
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 16),
                
                TextField(
                  controller: _hostController,
                  decoration: const InputDecoration(
                    labelText: "TARGET HOST IP",
                    hintText: "e.g., 192.168.1.50",
                    prefixIcon: Icon(Icons.lan, color: Colors.grey),
                  ),
                  style: const TextStyle(fontFamily: 'monospace'),
                ),
                const SizedBox(height: 16),
                
                TextField(
                  controller: _portController,
                  decoration: const InputDecoration(
                    labelText: "DAEMON PORT",
                    hintText: "e.g., 8000",
                    prefixIcon: Icon(Icons.settings_ethernet, color: Colors.grey),
                  ),
                  style: const TextStyle(fontFamily: 'monospace'),
                  keyboardType: TextInputType.number,
                ),
                const SizedBox(height: 24),
                
                ElevatedButton(
                  onPressed: _isConnecting ? null : () => _attemptConnection(context),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF030303),
                    foregroundColor: const Color(0xFF39FF14),
                    side: const BorderSide(color: Color(0xFF39FF14), width: 1.5),
                    padding: const EdgeInsets.symmetric(vertical: 18),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(2.0)),
                  ),
                  child: _isConnecting
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.0,
                            color: Color(0xFF39FF14),
                          ),
                        )
                      : const Text(
                          "ESTABLISH LINK",
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                            letterSpacing: 1.5,
                          ),
                        ),
                ),
                const SizedBox(height: 16),
                const Text(
                  "NOTE: Legacy system socket checks bypass TLS Handshake to run locally on old Android 7.0 devices.",
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 9,
                    color: Colors.grey,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
