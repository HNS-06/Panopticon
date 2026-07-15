import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../panopticon_state.dart';

class TelemetryTerminal extends StatefulWidget {
  const TelemetryTerminal({Key? key}) : super(key: key);

  @override
  State<TelemetryTerminal> createState() => _TelemetryTerminalState();
}

class _TelemetryTerminalState extends State<TelemetryTerminal> {
  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = Provider.of<PanopticonState>(context);
    
    // Auto-scroll when logs change
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());

    return Container(
      color: const Color(0xFF030303),
      padding: const EdgeInsets.all(12.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header Console Prompt
          Row(
            children: [
              const Icon(Icons.keyboard_arrow_right, color: Color(0xFF39FF14), size: 18),
              const SizedBox(width: 4),
              const Text(
                "TELEMETRY_LOGS",
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF39FF14),
                ),
              ),
              const Spacer(),
              Text(
                "TOTAL: ${state.logs.length}",
                style: const TextStyle(fontFamily: 'monospace', fontSize: 10, color: Colors.grey),
              )
            ],
          ),
          const Divider(color: Color(0xFF1E1E1E), height: 16, thickness: 1),
          
          // Terminal scrolling logs list
          Expanded(
            child: ListView.builder(
              controller: _scrollController,
              itemCount: state.logs.length,
              physics: const ClampingScrollPhysics(),
              itemBuilder: (context, index) {
                final logLine = state.logs[index];
                
                // Color codes
                Color textColor = Colors.white70;
                if (logLine.contains("ORCHESTRATOR:")) {
                  textColor = const Color(0xFF39FF14); // Neon Green
                } else if (logLine.contains("DISCOVERY_AGENT:")) {
                  textColor = Colors.cyanAccent;
                } else if (logLine.contains("BASELINE_AGENT:")) {
                  textColor = Colors.amberAccent;
                } else if (logLine.contains("ADVISORY_AGENT:")) {
                  textColor = const Color(0xFFFFB300); // Amber/Orange
                } else if (logLine.contains("FINGERPRINT_AGENT:")) {
                  textColor = Colors.pinkAccent;
                } else if (logLine.contains("ERROR:")) {
                  textColor = Colors.redAccent;
                } else if (logLine.contains("USER:")) {
                  textColor = Colors.white;
                }

                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2.0),
                  child: Text(
                    logLine,
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 12,
                      color: textColor,
                      height: 1.3,
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
