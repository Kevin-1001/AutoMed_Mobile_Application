import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_background/flutter_background.dart';


import '../screens/login.dart';
import '../screens/profile_page.dart';
import '../screens/feedback.dart';
import '../screens/control_screen.dart';
import '../screens/wifi_setup_screen.dart';

final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
FlutterLocalNotificationsPlugin();

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  void enableBackgroundMode() async {
    final androidConfig = FlutterBackgroundAndroidConfig(
      notificationTitle: "Robot Feedback",
      notificationText: "Listening for robot feedback...",
      notificationImportance: AndroidNotificationImportance.normal, // ✅ Valid in this version
      notificationIcon: AndroidResource(name: 'ic_launcher', defType: 'mipmap'),
    );

    final success = await FlutterBackground.initialize(androidConfig: androidConfig);
    if (success) {
      await FlutterBackground.enableBackgroundExecution();
    }
  }


  int _selectedIndex = 0;
  bool _isSidebarExpanded = false;

  late WebSocketChannel _channel;
  String latestStatusMessage = 'No feedback yet.';

  @override
  void initState() {
    super.initState();

    // ✅ Enable background mode first
    enableBackgroundMode();

    // ✅ Then connect to WebSocket
    _channel = WebSocketChannel.connect(
      Uri.parse('ws://192.168.1.56:8080'),
    );
    _channel.stream.listen((message) {
      try {
        final decoded = jsonDecode(message.toString());

        // If it's a command we sent (e.g., has a "command" field), skip both notification & UI
        if (decoded is Map && decoded.containsKey('command')) {
          return;
        }
      } catch (e) {
        // If it's not JSON, treat as feedback (text-only response)
      }

      // ✅ Update feedback field and show notification only for real feedback
      setState(() {
        latestStatusMessage = message.toString();
      });
      try {
        final decoded = jsonDecode(message.toString());

        // If it's a command we sent (e.g., has a "command" field), skip it
        if (decoded is Map && decoded.containsKey('command')) {
          return;
        }
      } catch (e) {
        // not JSON, or actual feedback – go ahead and show
      }
      showFeedbackNotification(message.toString());
    });
  }


  @override
  void dispose() {
    _channel.sink.close();
    super.dispose();
  }

  void showFeedbackNotification(String message) async {
    const AndroidNotificationDetails androidDetails = AndroidNotificationDetails(
      'feedback_channel_id',
      'Robot Feedback Notifications',
      channelDescription: 'Notifies when feedback is received from robot',
      importance: Importance.max,
      priority: Priority.high,
    );

    const NotificationDetails notificationDetails =
    NotificationDetails(android: androidDetails);

    await flutterLocalNotificationsPlugin.show(
      0,
      'Robot Feedback',
      message,
      notificationDetails,
    );
  }

  void _onBottomNavTap(int index) {
    if (index == 2) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => const ControlScreen(
            mjpegUrl: 'http://192.168.1.56:5000/video_feed',
            websocketUrl: 'ws://192.168.1.56:8080',
          ),
        ),
      );
    } else if (index == 1) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => const WifiSetupScreen()),
      );
    } else {
      setState(() {
        _selectedIndex = index;
      });
    }
  }

  Future<void> _logout() async {
    await FirebaseAuth.instance.signOut();
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (context) => const LoginPage()),
    );
  }

  void _toggleSidebar() {
    setState(() {
      _isSidebarExpanded = !_isSidebarExpanded;
    });
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.blue[800],
        title: const Text('Home', style: TextStyle(color: Colors.white)),
        leading: Builder(
          builder: (context) => IconButton(
            icon: const Icon(Icons.menu, color: Colors.white),
            onPressed: () => Scaffold.of(context).openDrawer(),
          ),
        ),
      ),
      drawer: Drawer(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            DrawerHeader(
              decoration: BoxDecoration(color: Colors.blue.shade700),
              child: const Text(
                'Menu',
                style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.person),
              title: const Text('Profile'),
              onTap: () {
                if (user != null) {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => ProfilePage(email: user.email ?? ''),
                    ),
                  );
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('No user is logged in.')),
                  );
                }
              },
            ),
            ListTile(
              leading: const Icon(Icons.feedback),
              title: const Text('Feedback'),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const FeedbackPage()),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.logout),
              title: const Text('Logout'),
              onTap: _logout,
            ),
          ],
        ),
      ),
      body: Stack(
        children: [
          AnimatedOpacity(
            duration: const Duration(milliseconds: 300),
            opacity: _isSidebarExpanded ? 0.3 : 1.0,
            child: Column(
              children: [
                Container(
                  width: double.infinity,
                  color: Colors.blue[50],
                  padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      const Text(
                        'FEEDBACK',
                        style: TextStyle(
                          color: Colors.blue,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Center(
                        child: Text(
                          latestStatusMessage,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.black,
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Container(
                    color: Colors.white,
                    child: const Center(
                      child: Text(
                        "Welcome to the Home Page!",
                        style: TextStyle(fontSize: 18, color: Colors.blueGrey),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          AnimatedPositioned(
            duration: const Duration(milliseconds: 300),
            right: 0,
            top: 50,
            bottom: 4,
            width: _isSidebarExpanded ? 150 : 50,
            child: GestureDetector(
              onTap: _toggleSidebar,
              child: Container(
                decoration: BoxDecoration(
                  color: _isSidebarExpanded ? Colors.blue[50] : Colors.blue[800],
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(12),
                    bottomLeft: Radius.circular(12),
                  ),
                ),
                child: Center(
                  child: RotatedBox(
                    quarterTurns: _isSidebarExpanded ? 0 : 1,
                    child: Text(
                      _isSidebarExpanded ? 'SIDEBAR' : 'SELECT DESTINATION',
                      style: TextStyle(
                        color: _isSidebarExpanded ? Colors.blue[800] : Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: BottomNavigationBar(
        backgroundColor: Colors.blue[50],
        currentIndex: _selectedIndex,
        onTap: _onBottomNavTap,
        selectedItemColor: Colors.blue[800],
        unselectedItemColor: Colors.blueGrey[400],
        items: [
          BottomNavigationBarItem(
            icon: Image.asset('assets/images/map.png', width: 40, height: 40),
            label: '',
          ),
          BottomNavigationBarItem(
            icon: Image.asset('assets/images/wifi.png', width: 40, height: 40),
            label: '',
          ),
          BottomNavigationBarItem(
            icon: Image.asset('assets/images/manual.png', width: 40, height: 40),
            label: '',
          ),
        ],
      ),
    );
  }
}
