import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../panopticon_state.dart';
import '../widgets/telemetry_terminal.dart';
import '../widgets/topography_canvas.dart';
import '../widgets/ctf_notes.dart';
import 'connect_screen.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({Key? key}) : super(key: key);

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  int _activeTab = 0; // 0 = Map, 1 = CTF/Lab Notes
  final TextEditingController _commandController = TextEditingController();

  @override
  void dispose() {
    _commandController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = Provider.of<PanopticonState>(context);
    final theme = Theme.of(context);
    final primaryColor = theme.colorScheme.primary;
    final isMobile = MediaQuery.of(context).size.width < 720;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF0A0A0A),
        elevation: 0,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: state.isConnected ? primaryColor : Colors.red,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              isMobile ? "PANOPTICON" : "PANOPTICON CONSOLE",
              style: const TextStyle(
                fontFamily: 'monospace',
                fontSize: 13,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.0,
              ),
            ),
          ],
        ),
        actions: isMobile
            ? [
                // Compact Theme Selector for Mobile
                PopupMenuButton<String>(
                  icon: Icon(Icons.palette, color: primaryColor, size: 20),
                  tooltip: "SELECT THEME",
                  onSelected: (mode) => state.setThemeMode(mode),
                  itemBuilder: (context) => [
                    const PopupMenuItem(
                      value: 'green',
                      child: Row(
                        children: [
                          Icon(Icons.circle, color: Color(0xFF39FF14), size: 12),
                          SizedBox(width: 8),
                          Text("GREEN PHOSPHOR", style: TextStyle(fontFamily: 'monospace', fontSize: 11)),
                        ],
                      ),
                    ),
                    const PopupMenuItem(
                      value: 'amber',
                      child: Row(
                        children: [
                          Icon(Icons.circle, color: Color(0xFFFFB300), size: 12),
                          SizedBox(width: 8),
                          Text("AMBER ALERT", style: TextStyle(fontFamily: 'monospace', fontSize: 11)),
                        ],
                      ),
                    ),
                    const PopupMenuItem(
                      value: 'blue',
                      child: Row(
                        children: [
                          Icon(Icons.circle, color: Color(0xFF00E5FF), size: 12),
                          SizedBox(width: 8),
                          Text("TACTICAL BLUE", style: TextStyle(fontFamily: 'monospace', fontSize: 11)),
                        ],
                      ),
                    ),
                  ],
                ),
                IconButton(
                  icon: Icon(
                    Icons.map,
                    color: _activeTab == 0 ? primaryColor : Colors.grey,
                    size: 20,
                  ),
                  tooltip: "TOPOGRAPHY",
                  onPressed: () {
                    setState(() {
                      _activeTab = 0;
                    });
                  },
                ),
                IconButton(
                  icon: Icon(
                    Icons.terminal,
                    color: _activeTab == 1 ? primaryColor : Colors.grey,
                    size: 20,
                  ),
                  tooltip: "CTF NOTES",
                  onPressed: () {
                    setState(() {
                      _activeTab = 1;
                    });
                  },
                ),
                IconButton(
                  icon: const Icon(Icons.power_settings_new, color: Colors.red, size: 20),
                  tooltip: "DISCONNECT",
                  onPressed: () {
                    state.disconnect();
                    Navigator.of(context).pushReplacement(
                      MaterialPageRoute(builder: (_) => const ConnectScreen()),
                    );
                  },
                ),
              ]
            : [
                // Full Desktop Actions
                // Theme toggles
                IconButton(
                  icon: const Icon(Icons.circle, color: Color(0xFF39FF14), size: 12),
                  tooltip: "GREEN PHOSPHOR",
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  onPressed: () => state.setThemeMode('green'),
                ),
                const SizedBox(width: 6),
                IconButton(
                  icon: const Icon(Icons.circle, color: Color(0xFFFFB300), size: 12),
                  tooltip: "AMBER ALERT",
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  onPressed: () => state.setThemeMode('amber'),
                ),
                const SizedBox(width: 6),
                IconButton(
                  icon: const Icon(Icons.circle, color: Color(0xFF00E5FF), size: 12),
                  tooltip: "TACTICAL BLUE",
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  onPressed: () => state.setThemeMode('blue'),
                ),
                const SizedBox(width: 8),
                const VerticalDivider(color: Colors.grey, width: 12, thickness: 0.5),
                
                // Tab selection buttons
                TextButton.icon(
                  onPressed: () {
                    setState(() {
                      _activeTab = 0;
                    });
                  },
                  icon: Icon(
                    Icons.map,
                    color: _activeTab == 0 ? primaryColor : Colors.grey,
                    size: 16,
                  ),
                  label: Text(
                    "TOPOGRAPHY",
                    style: TextStyle(
                      fontFamily: 'monospace',
                      color: _activeTab == 0 ? primaryColor : Colors.grey,
                      fontSize: 10,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: () {
                    setState(() {
                      _activeTab = 1;
                    });
                  },
                  icon: Icon(
                    Icons.terminal,
                    color: _activeTab == 1 ? primaryColor : Colors.grey,
                    size: 16,
                  ),
                  label: Text(
                    "CTF NOTES",
                    style: TextStyle(
                      fontFamily: 'monospace',
                      color: _activeTab == 1 ? primaryColor : Colors.grey,
                      fontSize: 10,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.power_settings_new, color: Colors.red, size: 20),
                  tooltip: "DISCONNECT",
                  onPressed: () {
                    state.disconnect();
                    Navigator.of(context).pushReplacement(
                      MaterialPageRoute(builder: (_) => const ConnectScreen()),
                    );
                  },
                ),
              ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1.5),
          child: Container(
            color: primaryColor,
            height: 1.5,
          ),
        ),
      ),
      body: SafeArea(
        child: _activeTab == 0
            ? _buildTopographyDashboard(context, state, primaryColor)
            : const CtfNotesTab(),
      ),
    );
  }

  Widget _buildTopographyDashboard(BuildContext context, PanopticonState state, Color primaryColor) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isMobile = constraints.maxWidth < 720;
        
        return Column(
          children: [
            // Real-time Gauges
            _buildMetrologyBar(context, state, primaryColor),

            // Main split content
            Expanded(
              child: isMobile
                  ? Column(
                      children: [
                        // Top: Topography Canvas
                        Expanded(
                          flex: 6,
                          child: Stack(
                            children: [
                              const TopographyCanvas(),
                              if (state.selectedDevice != null)
                                _buildDetailPanel(context, state, primaryColor, isMobile: true),
                            ],
                          ),
                        ),
                        
                        // Horizontal divider
                        Container(
                          height: 1.5,
                          color: primaryColor,
                        ),
                        
                        // Bottom: Telemetry Terminal
                        const Expanded(
                          flex: 4,
                          child: TelemetryTerminal(),
                        ),
                      ],
                    )
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Left 40% Telemetry Terminal
                        const Expanded(
                          flex: 4,
                          child: TelemetryTerminal(),
                        ),
                        
                        // Vertical Divider
                        Container(
                          width: 1.5,
                          color: primaryColor,
                        ),
                        
                        // Right 60% Topography Canvas
                        Expanded(
                          flex: 6,
                          child: Stack(
                            children: [
                              const TopographyCanvas(),
                              if (state.selectedDevice != null)
                                _buildDetailPanel(context, state, primaryColor, isMobile: false),
                            ],
                          ),
                        ),
                      ],
                    ),
            ),
            
            // Bottom Ribbon Divider
            Container(
              height: 1.5,
              color: primaryColor,
            ),
            
            // Bottom Control Ribbon
            _buildBottomControlRibbon(context, state, primaryColor, isMobile),
          ],
        );
      },
    );
  }

  Widget _buildMetrologyBar(BuildContext context, PanopticonState state, Color primaryColor) {
    final total = state.devices.length;
    final trusted = state.devices.where((d) => d.trustStatus == 'trusted').length;
    final unknown = state.devices.where((d) => d.trustStatus == 'unknown').length;
    final ratio = total == 0 ? 100 : (trusted / total * 100).round();
    final secondaryColor = Theme.of(context).colorScheme.secondary;

    final phaseLabel = {
      'discovery': 'DISCOVERY SWEEP',
      'fingerprint': 'FINGERPRINTING',
      'baseline': 'BASELINE ANALYSIS',
      'advisory': 'ADVISORY CORRELATION',
      'init': 'INITIALIZING',
      'complete': 'COMPLETE',
    };

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF080808),
        border: Border(bottom: BorderSide(color: primaryColor.withOpacity(0.3), width: 1.0)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildGaugeItem("TRUST_INDEX", "$ratio%", ratio > 70 ? primaryColor : secondaryColor),
              _buildGaugeItem("C2_LATENCY", "${state.latencyMs}ms", Colors.cyanAccent),
              _buildGaugeItem("ACTIVE_ALERTS", "$unknown", unknown > 0 ? secondaryColor : primaryColor),
            ],
          ),
          if (state.isScanRunning) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                SizedBox(
                  width: 90,
                  child: Text(
                    phaseLabel[state.scanPhase] ?? 'SCANNING',
                    style: const TextStyle(fontFamily: 'monospace', fontSize: 9, color: Colors.grey, letterSpacing: 1.0),
                  ),
                ),
                Expanded(
                  child: LinearProgressIndicator(
                    value: state.scanProgress / 100.0,
                    backgroundColor: Colors.grey.shade900,
                    valueColor: AlwaysStoppedAnimation<Color>(primaryColor),
                    minHeight: 6,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  "${state.scanProgress.toInt()}%",
                  style: TextStyle(fontFamily: 'monospace', fontSize: 10, color: primaryColor, fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildGaugeItem(String label, String value, Color color) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: const TextStyle(fontFamily: 'monospace', fontSize: 10, color: Colors.grey, letterSpacing: 1.0),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(fontFamily: 'monospace', fontSize: 15, color: color, fontWeight: FontWeight.bold),
        ),
      ],
    );
  }

  Widget _buildDetailPanel(BuildContext context, PanopticonState state, Color primaryColor, {required bool isMobile}) {
    final dev = state.selectedDevice!;
    final isTrusted = dev.trustStatus == 'trusted';
    final isStale = dev.trustStatus == 'stale';
    final secondaryColor = Theme.of(context).colorScheme.secondary;

    Color trustColor = secondaryColor; // Unknown
    if (isTrusted) trustColor = primaryColor;
    if (isStale) trustColor = Colors.grey;

    final TextEditingController nameController = TextEditingController(text: dev.name);

    return Positioned(
      right: 0,
      top: 0,
      bottom: 0,
      width: isMobile ? MediaQuery.of(context).size.width * 0.85 : 320,
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFF080808),
          border: Border(
            left: BorderSide(color: primaryColor, width: 1.5),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.8),
              blurRadius: 10,
              spreadRadius: 2,
            )
          ]
        ),
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Detail Header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  "DEVICE DETAILS",
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, color: Colors.grey, size: 20),
                  onPressed: () => state.selectDevice(null),
                )
              ],
            ),
            Divider(color: primaryColor, thickness: 1.0, height: 16),
            
            // Meta Fields
            Expanded(
              child: ListView(
                physics: const ClampingScrollPhysics(),
                children: [
                  // Friendly Name input field
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16.0),
                    child: TextField(
                      controller: nameController,
                      style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
                      decoration: const InputDecoration(
                        labelText: "ASSIGN FRIENDLY NAME",
                        hintText: "e.g., Living Room TV",
                        contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      ),
                      onSubmitted: (val) {
                        state.renameDevice(dev.mac, val.trim());
                      },
                    ),
                  ),
                  _buildMetaRow("IP ADDRESS", dev.ip),
                  _buildMetaRow("MAC ADDRESS", dev.mac),
                  _buildMetaRow("OUI VENDOR", dev.vendor),
                  _buildMetaRow("HOSTNAME", dev.hostname),
                  _buildMetaRow("DETECTED OS", dev.os),
                  _buildMetaRow("TRUST STATE", dev.trustStatus.toUpperCase(), valueColor: trustColor),
                  _buildMetaRow("LAST SEEN", dev.lastSeen.replaceRange(19, null, "").replaceFirst("T", " ")),
                  
                  const SizedBox(height: 12),
                  
                  // Trust Actions
                  ElevatedButton(
                    onPressed: () {
                      state.toggleDeviceTrust(dev.mac, dev.trustStatus);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF030303),
                      foregroundColor: isTrusted ? secondaryColor : primaryColor,
                      side: BorderSide(color: isTrusted ? secondaryColor : primaryColor),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(2.0)),
                    ),
                    child: Text(
                      isTrusted ? "UNTRUST DEVICE" : "TRUST DEVICE",
                      style: const TextStyle(fontFamily: 'monospace', fontSize: 11, fontWeight: FontWeight.bold),
                    ),
                  ),
                  
                  const SizedBox(height: 24),
                  
                  // Safety Advisories Header
                  Text(
                    "SAFETY ADVISORIES (READ-ONLY)",
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: secondaryColor,
                    ),
                  ),
                  const SizedBox(height: 8),
                  
                  if (dev.cves.isEmpty)
                    const Text(
                      "No vulnerabilities cataloged for this asset profile.",
                      style: TextStyle(fontFamily: 'monospace', fontSize: 11, color: Colors.grey),
                    )
                  else
                    ...dev.cves.map((cve) => _buildCveCard(cve)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMetaRow(String label, String value, {Color? valueColor}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(fontFamily: 'monospace', fontSize: 10, color: Colors.grey),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: 12,
              color: valueColor ?? Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCveCard(dynamic cve) {
    Color sevColor = Colors.orange;
    if (cve['severity'] == 'Critical') sevColor = Colors.red;
    if (cve['severity'] == 'High') sevColor = Colors.deepOrange;
    if (cve['severity'] == 'Medium') sevColor = Colors.orange;
    if (cve['severity'] == 'Low') sevColor = Colors.yellow;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFF0F0F0F),
        border: Border.all(color: sevColor, width: 1.0),
        borderRadius: BorderRadius.circular(2.0),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                cve['id'] ?? 'CVE',
                style: TextStyle(fontFamily: 'monospace', fontSize: 11, color: sevColor, fontWeight: FontWeight.bold),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                color: sevColor,
                child: Text(
                  cve['severity'] ?? 'UNKNOWN',
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 9, color: Colors.black, fontWeight: FontWeight.bold),
                ),
              )
            ],
          ),
          const SizedBox(height: 6),
          Text(
            cve['summary'] ?? '',
            style: const TextStyle(fontFamily: 'monospace', fontSize: 10, color: Colors.white70),
          ),
          const SizedBox(height: 6),
          Text(
            "Reference Link:\n${cve['link'] ?? ''}",
            style: const TextStyle(fontFamily: 'monospace', fontSize: 8, color: Colors.blueAccent),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomControlRibbon(BuildContext context, PanopticonState state, Color primaryColor, bool isMobile) {
    if (isMobile) {
      return Container(
        color: const Color(0xFF0A0A0A),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // CLI Autocompleter Scroll Chips
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              child: Row(
                children: [
                  _buildHelperChip("scan", () => _commandController.text = "scan"),
                  _buildHelperChip("trust [mac]", () => _commandController.text = "trust "),
                  _buildHelperChip("untrust [mac]", () => _commandController.text = "untrust "),
                  _buildHelperChip("rename [mac] [name]", () => _commandController.text = "rename "),
                ],
              ),
            ),
            const SizedBox(height: 6),
            
            // CLI Input Bar
            SizedBox(
              height: 42,
              child: TextField(
                controller: _commandController,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12, color: Colors.white),
                decoration: const InputDecoration(
                  hintText: "Enter Command...",
                  contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                ),
                onSubmitted: (val) => _handleCliSubmit(val, state),
              ),
            ),
            const SizedBox(height: 6),
            
            // Action button sweeps
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: state.isScanRunning ? null : () => state.triggerScan(),
                    icon: const Icon(Icons.search, size: 14),
                    label: const Text(
                      "SCAN",
                      style: TextStyle(fontFamily: 'monospace', fontWeight: FontWeight.bold, fontSize: 10),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF030303),
                      foregroundColor: primaryColor,
                      side: BorderSide(color: primaryColor, width: 1.0),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(2.0)),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: state.isScanRunning ? () => state.stopScan() : null,
                    icon: const Icon(Icons.stop_circle, size: 14),
                    label: const Text(
                      "HALT",
                      style: TextStyle(fontFamily: 'monospace', fontWeight: FontWeight.bold, fontSize: 10),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFFF2E2E),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(2.0)),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }

    return Container(
      color: const Color(0xFF0A0A0A),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // CLI autocomplete helper chips row
          Row(
            children: [
              _buildHelperChip("scan", () => _commandController.text = "scan"),
              _buildHelperChip("trust [mac]", () => _commandController.text = "trust "),
              _buildHelperChip("untrust [mac]", () => _commandController.text = "untrust "),
              _buildHelperChip("rename [mac] [name]", () => _commandController.text = "rename "),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              // Command Bar Input
              Expanded(
                child: SizedBox(
                  height: 48,
                  child: TextField(
                    controller: _commandController,
                    style: const TextStyle(fontFamily: 'monospace', fontSize: 13, color: Colors.white),
                    decoration: const InputDecoration(
                      hintText: "Enter CLI Command (e.g. 'scan', 'trust CC:C0:79')",
                      contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    ),
                    onSubmitted: (val) => _handleCliSubmit(val, state),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              
              // SCAN/TRIGGER Action Button
              ElevatedButton.icon(
                onPressed: state.isScanRunning ? null : () => state.triggerScan(),
                icon: const Icon(Icons.search, size: 16),
                label: const Text(
                  "SCAN NOW",
                  style: TextStyle(fontFamily: 'monospace', fontWeight: FontWeight.bold, fontSize: 11),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF030303),
                  foregroundColor: primaryColor,
                  side: BorderSide(color: primaryColor, width: 1.0),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(2.0)),
                ),
              ),
              const SizedBox(width: 12),
              
              // Red KILL SWITCH button
              ElevatedButton.icon(
                onPressed: state.isScanRunning ? () => state.stopScan() : null,
                icon: const Icon(Icons.stop_circle, size: 18),
                label: const Text(
                  "STOP ALL SCANS",
                  style: TextStyle(fontFamily: 'monospace', fontWeight: FontWeight.bold, fontSize: 11),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFFF2E2E),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(2.0)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _handleCliSubmit(String val, PanopticonState state) {
    final text = val.trim();
    if (text.isEmpty) return;
    
    if (text == 'scan') {
      state.triggerScan();
    } else if (text.startsWith('trust ')) {
      final mac = text.substring(6).trim().toUpperCase();
      state.toggleDeviceTrust(mac, 'unknown');
    } else if (text.startsWith('untrust ')) {
      final mac = text.substring(8).trim().toUpperCase();
      state.toggleDeviceTrust(mac, 'trusted');
    } else if (text.startsWith('rename ')) {
      final parts = text.substring(7).trim().split(' ');
      if (parts.length >= 2) {
        final mac = parts[0].toUpperCase();
        final name = parts.sublist(1).join(' ');
        state.renameDevice(mac, name);
      } else {
        state.addLog("terminal", "Error: Rename requires both MAC and Name.");
      }
    } else {
      state.addLog("terminal", "CLI command '$text' not recognized.");
    }
    _commandController.clear();
  }

  Widget _buildHelperChip(String command, VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.only(right: 8.0),
      child: ActionChip(
        onPressed: onTap,
        backgroundColor: const Color(0xFF111111),
        shape: RoundedRectangleBorder(
          side: const BorderSide(color: Colors.grey, width: 0.5),
          borderRadius: BorderRadius.circular(2.0),
        ),
        label: Text(
          command,
          style: const TextStyle(fontFamily: 'monospace', fontSize: 10, color: Colors.grey),
        ),
      ),
    );
  }
}
