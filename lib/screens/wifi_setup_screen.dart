import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'dart:async';


class WifiSetupScreen extends StatefulWidget {
  const WifiSetupScreen({super.key});

  @override
  State<WifiSetupScreen> createState() => _WifiSetupScreenState();
}

class _WifiSetupScreenState extends State<WifiSetupScreen> {
  final TextEditingController _ssidController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  bool _isSending = false;
  String _statusMessage = "";

  Future<void> _sendWifiCredentials() async {
    if (_ssidController.text.isEmpty || _passwordController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("SSID and Password cannot be empty.")),
      );
      return;
    }

    setState(() {
      _isSending = true;
      _statusMessage = "Sending WiFi credentials...";
    });

    try {
      String wifiData = jsonEncode({
        "ssid": _ssidController.text,
        "password": _passwordController.text,
      });

      var url = Uri.parse("http://192.168.4.1/connect_wifi"); // Pi Hotspot IP
      var response = await http.post(url, body: wifiData, headers: {"Content-Type": "application/json"});

      if (response.statusCode == 200) {
        setState(() {
          _statusMessage = "WiFi credentials sent successfully!";
        });
      } else {
        setState(() {
          _statusMessage = "Failed to send credentials: ${response.body}";
        });
      }
    } catch (e) {
      setState(() {
        _statusMessage = "Error: $e";
      });
    }

    setState(() => _isSending = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.blue[800],
        title: const Text('WiFi Setup', style: TextStyle(color: Colors.white)),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const SizedBox(height: 20),
            const Text(
              "Enter WiFi Credentials",
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.blueGrey),
            ),
            const SizedBox(height: 20),
            TextField(
              controller: _ssidController,
              decoration: InputDecoration(labelText: "WiFi SSID", border: OutlineInputBorder()),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _passwordController,
              decoration: InputDecoration(labelText: "WiFi Password", border: OutlineInputBorder()),
              obscureText: true,
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blue[800],
                padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 24),
              ),
              onPressed: _isSending ? null : _sendWifiCredentials,
              child: _isSending
                  ? const CircularProgressIndicator(color: Colors.white)
                  : const Text("Send WiFi Credentials", style: TextStyle(color: Colors.white, fontSize: 16)),
            ),
            const SizedBox(height: 20),
            Text(_statusMessage, style: const TextStyle(color: Colors.blueGrey, fontSize: 16)),
          ],
        ),
      ),
    );
  }
}
