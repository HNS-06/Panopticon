import 'dart:convert';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import 'package:http/http.dart' as http;

class Device {
  final String mac;
  final String ip;
  final String vendor;
  final String hostname;
  final String os;
  final String trustStatus; // 'trusted', 'unknown', 'stale'
  final String lastSeen;
  final String name; // Custom label
  final List<dynamic> cves; // surfaced CVEs

  Device({
    required this.mac,
    required this.ip,
    required this.vendor,
    required this.hostname,
    required this.os,
    required this.trustStatus,
    required this.lastSeen,
    required this.name,
    this.cves = const [],
  });

  factory Device.fromJson(Map<String, dynamic> json) {
    return Device(
      mac: json['mac'] ?? '',
      ip: json['ip'] ?? '',
      vendor: json['vendor'] ?? 'Unknown Vendor',
      hostname: json['hostname'] ?? 'Unknown Hostname',
      os: json['os'] ?? 'Generic OS',
      trustStatus: json['trust_status'] ?? 'unknown',
      lastSeen: json['last_seen'] ?? '',
      name: json['name'] ?? '',
      cves: json['cves'] ?? [],
    );
  }

  Device copyWith({String? trustStatus, List<dynamic>? cves, String? name}) {
    return Device(
      mac: mac,
      ip: ip,
      vendor: vendor,
      hostname: hostname,
      os: os,
      trustStatus: trustStatus ?? this.trustStatus,
      lastSeen: lastSeen,
      name: name ?? this.name,
      cves: cves ?? this.cves,
    );
  }
}

class ScanHistory {
  final int id;
  final String timestamp;
  final String summary;

  ScanHistory({
    required this.id,
    required this.timestamp,
    required this.summary,
  });

  factory ScanHistory.fromJson(Map<String, dynamic> json) {
    return ScanHistory(
      id: json['id'] ?? 0,
      timestamp: json['timestamp'] ?? '',
      summary: json['summary'] ?? '',
    );
  }
}

class CtfNote {
  final int id;
  final String targetName;
  final String dateAdded;
  final String category;
  final String title;
  final String notes;

  CtfNote({
    required this.id,
    required this.targetName,
    required this.dateAdded,
    required this.category,
    required this.title,
    required this.notes,
  });

  factory CtfNote.fromJson(Map<String, dynamic> json) {
    return CtfNote(
      id: json['id'] ?? 0,
      targetName: json['target_name'] ?? '',
      dateAdded: json['date_added'] ?? '',
      category: json['category'] ?? '',
      title: json['title'] ?? '',
      notes: json['notes'] ?? '',
    );
  }
}

class PanopticonState extends ChangeNotifier {
  WebSocketChannel? _channel;
  bool _isConnected = false;
  String _host = "";
  String _port = "";
  
  bool get isConnected => _isConnected;
  String get host => _host;
  String get port => _port;
  
  List<Device> _devices = [];
  List<ScanHistory> _history = [];
  final List<String> _logs = [];
  List<CtfNote> _ctfNotes = [];
  bool _isScanRunning = false;
  double _scanProgress = 0.0;
  String _scanPhase = "";

  List<Device> get devices => _devices;
  List<ScanHistory> get history => _history;
  List<String> get logs => _logs;
  List<CtfNote> get ctfNotes => _ctfNotes;
  bool get isScanRunning => _isScanRunning;
  double get scanProgress => _scanProgress;
  String get scanPhase => _scanPhase;

  // Theme settings (green, amber, blue)
  String _themeMode = 'green';
  String get themeMode => _themeMode;

  void setThemeMode(String mode) {
    _themeMode = mode;
    notifyListeners();
  }

  // Network latency check
  int _latencyMs = 0;
  int get latencyMs => _latencyMs;
  Timer? _latencyTimer;

  // Detail panel state
  Device? _selectedDevice;
  Device? get selectedDevice => _selectedDevice;

  void selectDevice(Device? device) {
    _selectedDevice = device;
    notifyListeners();
  }

  void addLog(String agentId, String message) {
    final timeStr = DateTime.now().toLocal().toString().split(' ')[1].substring(0, 8);
    _logs.add("[$timeStr] ${agentId.toUpperCase()}: $message");
    if (_logs.length > 200) {
      _logs.removeAt(0);
    }
    notifyListeners();
  }

  Future<void> connect(String host, String port) async {
    _host = host;
    _port = port;
    final wsUrl = "ws://$host:$port/ws/panopticon";
    
    addLog("system", "Connecting to daemon at $wsUrl...");
    
    try {
      _channel = WebSocketChannel.connect(Uri.parse(wsUrl));
      _isConnected = true;
      notifyListeners();
      
      _channel!.stream.listen(
        (data) {
          _handleWsMessage(data);
        },
        onError: (err) {
          addLog("system", "WebSocket Connection Error: $err");
          _handleDisconnect();
        },
        onDone: () {
          addLog("system", "WebSocket Connection Closed.");
          _handleDisconnect();
        },
      );
      
      // Fetch initial data
      fetchCtfNotes();
      _startLatencyCheck();
    } catch (e) {
      addLog("system", "Failed to connect: $e");
      _handleDisconnect();
    }
  }

  void _startLatencyCheck() {
    _latencyTimer?.cancel();
    _latencyTimer = Timer.periodic(const Duration(seconds: 5), (timer) async {
      if (!_isConnected) {
        timer.cancel();
        return;
      }
      final stopwatch = Stopwatch()..start();
      try {
        final res = await http.get(Uri.parse("http://$_host:$_port/api/scans")).timeout(const Duration(seconds: 3));
        if (res.statusCode == 200) {
          _latencyMs = stopwatch.elapsedMilliseconds;
          notifyListeners();
        }
      } catch (e) {
        // Ignored
      }
    });
  }

  void _handleDisconnect() {
    _isConnected = false;
    _isScanRunning = false;
    _channel = null;
    _latencyTimer?.cancel();
    notifyListeners();
  }

  void disconnect() {
    _channel?.sink.close();
    _handleDisconnect();
  }

  void _handleWsMessage(dynamic rawMessage) {
    try {
      final data = jsonDecode(rawMessage);
      final agentId = data['agent_id'] ?? 'unknown';
      final eventType = data['event_type'] ?? 'info';
      final message = data['message'] ?? '';
      final payload = data['payload'];

      addLog(agentId, message);

      if (eventType == 'handshake' && payload != null) {
        if (payload['devices'] != null) {
          _devices = (payload['devices'] as List)
              .map((d) => Device.fromJson(d))
              .toList();
        }
        if (payload['history'] != null) {
          _history = (payload['history'] as List)
              .map((h) => ScanHistory.fromJson(h))
              .toList();
        }
        _isScanRunning = payload['scan_active'] ?? false;
      } 
      else if (eventType == 'scan_state' && payload != null) {
        _isScanRunning = (payload['status'] == 'running');
        if (_isScanRunning) {
          _scanProgress = 0.0;
          _scanPhase = 'init';
        } else {
          _scanProgress = 100.0;
          _scanPhase = 'complete';
        }
      }
      else if (eventType == 'scan_progress' && payload != null) {
        final phase = payload['phase'] ?? '';
        final progress = payload['progress'];
        _scanPhase = phase is String ? phase : _scanPhase;
        if (progress is num) {
          _scanProgress = progress.toDouble();
        }
      }
      else if (eventType == 'topography' && payload != null) {
        final List<dynamic> list = payload;
        for (var d in list) {
          final newDev = Device.fromJson(d);
          final existingIdx = _devices.indexWhere((x) => x.mac == newDev.mac);
          if (existingIdx != -1) {
            _devices[existingIdx] = _devices[existingIdx].copyWith(
              trustStatus: newDev.trustStatus,
              name: newDev.name.isNotEmpty ? newDev.name : null,
            );
          } else {
            _devices.add(newDev);
          }
        }
      }
      else if (eventType == 'baseline_report' && payload != null) {
        fetchDevicesRest();
        fetchScansRest();
      }
      else if (eventType == 'trust_update' && payload != null) {
        final mac = payload['mac'];
        final status = payload['status'];
        final idx = _devices.indexWhere((d) => d.mac == mac);
        if (idx != -1) {
          _devices[idx] = _devices[idx].copyWith(trustStatus: status);
          if (_selectedDevice?.mac == mac) {
            _selectedDevice = _devices[idx];
          }
        }
      }
      else if (eventType == 'name_update' && payload != null) {
        final mac = payload['mac'];
        final name = payload['name'];
        final idx = _devices.indexWhere((d) => d.mac == mac);
        if (idx != -1) {
          _devices[idx] = _devices[idx].copyWith(name: name);
          if (_selectedDevice?.mac == mac) {
            _selectedDevice = _devices[idx];
          }
        }
      }
      else if (eventType == 'advisories' && payload != null) {
        final mac = payload['mac'];
        final cves = payload['cves'] as List<dynamic>;
        final idx = _devices.indexWhere((d) => d.mac == mac);
        if (idx != -1) {
          _devices[idx] = _devices[idx].copyWith(cves: cves);
          if (_selectedDevice?.mac == mac) {
            _selectedDevice = _devices[idx];
          }
        }
      }

      notifyListeners();
    } catch (e) {
      addLog("error", "Error parsing WebSocket data: $e");
    }
  }

  // Action methods
  void triggerScan() {
    if (!_isConnected) return;
    addLog("user", "Sent Command: START SCAN");
    _channel?.sink.add(jsonEncode({"action": "scan_now"}));
  }

  void stopScan() {
    if (!_isConnected) return;
    addLog("user", "Sent Command: STOP SCAN (KILL SWITCH)");
    _channel?.sink.add(jsonEncode({"action": "stop_scan"}));
  }

  void toggleDeviceTrust(String mac, String currentTrust) {
    if (!_isConnected) return;
    final newTrust = currentTrust == 'trusted' ? 'unknown' : 'trusted';
    addLog("user", "Sent Command: SET TRUST FOR $mac TO $newTrust");
    _channel?.sink.add(jsonEncode({
      "action": "set_trust",
      "mac": mac,
      "status": newTrust
    }));
  }

  void renameDevice(String mac, String name) {
    if (!_isConnected) return;
    addLog("user", "Sent Command: RENAME DEVICE $mac TO '$name'");
    _channel?.sink.add(jsonEncode({
      "action": "set_name",
      "mac": mac,
      "name": name
    }));
  }

  // REST integrations
  Future<void> fetchDevicesRest() async {
    try {
      final res = await http.get(Uri.parse("http://$_host:$_port/api/devices"));
      if (res.statusCode == 200) {
        final List<dynamic> list = jsonDecode(res.body);
        _devices = list.map((d) => Device.fromJson(d)).toList();
        notifyListeners();
      }
    } catch (e) {
      addLog("system", "Failed to fetch device baseline via API: $e");
    }
  }

  Future<void> fetchScansRest() async {
    try {
      final res = await http.get(Uri.parse("http://$_host:$_port/api/scans"));
      if (res.statusCode == 200) {
        final List<dynamic> list = jsonDecode(res.body);
        _history = list.map((h) => ScanHistory.fromJson(h)).toList();
        notifyListeners();
      }
    } catch (e) {
      // Ignore
    }
  }

  Future<void> fetchCtfNotes() async {
    try {
      final res = await http.get(Uri.parse("http://$_host:$_port/api/ctf/notes"));
      if (res.statusCode == 200) {
        final List<dynamic> list = jsonDecode(res.body);
        _ctfNotes = list.map((n) => CtfNote.fromJson(n)).toList();
        notifyListeners();
      }
    } catch (e) {
      addLog("system", "Failed to fetch CTF notes: $e");
    }
  }

  Future<void> addCtfNote(String targetName, String category, String title, String notes) async {
    try {
      final res = await http.post(
        Uri.parse("http://$_host:$_port/api/ctf/notes"),
        headers: {"Content-Type": "application/json"},
        body: jsonEncode({
          "target_name": targetName,
          "category": category,
          "title": title,
          "notes": notes,
        }),
      );
      if (res.statusCode == 200) {
        fetchCtfNotes();
        addLog("system", "CTF note recorded successfully.");
      }
    } catch (e) {
      addLog("system", "Failed to add CTF note: $e");
    }
  }
}
