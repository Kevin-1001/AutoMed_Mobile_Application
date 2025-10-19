import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

class ControlScreen extends StatefulWidget {
  final String mjpegUrl;
  final String websocketUrl;

  const ControlScreen({
    super.key,
    required this.mjpegUrl,
    required this.websocketUrl,
  });

  @override
  _ControlScreenState createState() => _ControlScreenState();
}

class _ControlScreenState extends State<ControlScreen> {
  late WebViewController _webViewController;
  String? _pressedButton;
  Timer? _commandTimer;
  bool _webViewError = false;
  bool _isWebSocketConnected = false;
  late WebSocketChannel _webSocketChannel;

  @override
  void initState() {
    super.initState();
    _initializeWebView();
    _connectWebSocket();
  }

  void _connectWebSocket() {
    try {
      _webSocketChannel = WebSocketChannel.connect(Uri.parse(widget.websocketUrl));
      setState(() => _isWebSocketConnected = true);
    } catch (e) {
      debugPrint("❌ WebSocket Connection Failed: $e");
      setState(() => _isWebSocketConnected = false);
    }
  }

  void _initializeWebView() {
    _webViewController = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.black)
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (progress) => debugPrint("WebView loading: $progress%"),
          onPageStarted: (_) => setState(() => _webViewError = false),
          onPageFinished: (_) => debugPrint("WebView page finished loading."),
          onWebResourceError: (error) {
            debugPrint("❌ WebView Error: ${error.description}");
            setState(() => _webViewError = true);
          },
        ),
      )
      ..loadRequest(Uri.parse(widget.mjpegUrl));
  }

  void _sendWebSocketCommand(String command) {
    if (_isWebSocketConnected) {
      try {
        _webSocketChannel.sink.add(jsonEncode({"command": command}));
        debugPrint("📤 Sent command: $command");
      } catch (e) {
        debugPrint("❌ WebSocket Send Error: $e");
        setState(() => _isWebSocketConnected = false);
      }
    }
  }

  void _startSendingCommand(String command) {
    if (!_isWebSocketConnected) return;

    setState(() => _pressedButton = command);
    _sendWebSocketCommand(command);

    _commandTimer = Timer.periodic(
      const Duration(milliseconds: 200),
          (_) => _sendWebSocketCommand(command),
    );
  }

  void _stopSendingCommand() {
    _commandTimer?.cancel();
    if (_isWebSocketConnected) {
      _sendWebSocketCommand('K'); // Stop command
    }
    setState(() => _pressedButton = null);
  }

  Widget _buildControlButton({
    required String command,
    required IconData icon,
  }) {
    bool isPressed = _pressedButton == command;

    return GestureDetector(
      onTapDown: (_) => _startSendingCommand(command),
      onTapUp: (_) => _stopSendingCommand(),
      onTapCancel: _stopSendingCommand,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        margin: EdgeInsets.all(8.r),
        decoration: BoxDecoration(
          color: _isWebSocketConnected
              ? (isPressed ? Colors.green : Colors.blue)
              : Colors.grey,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: isPressed && _isWebSocketConnected
                  ? Colors.greenAccent.withOpacity(0.5)
                  : Colors.blueAccent.withOpacity(0.5),
              blurRadius: 10,
              spreadRadius: 2,
            ),
          ],
        ),
        padding: EdgeInsets.all(28.r),
        child: Icon(icon, size: 40.sp, color: Colors.white),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ScreenUtilInit(
      designSize: const Size(393, 852),
      builder: (context, child) {
        return Scaffold(
          backgroundColor: Colors.white,
          appBar: AppBar(
            backgroundColor: Colors.blue[800],
            title: const Text('Manual Control', style: TextStyle(color: Colors.white)),
            iconTheme: const IconThemeData(color: Colors.white),
          ),
          body: SafeArea(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: Padding(
                padding: EdgeInsets.only(bottom: 20.h),
                child: Column(
                  children: [
                    AspectRatio(
                      aspectRatio: 1,
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.black,
                          border: Border.all(color: Colors.blueAccent, width: 3.w),
                          borderRadius: BorderRadius.circular(12.r),
                        ),
                        child: _webViewError
                            ? Center(
                          child: ElevatedButton(
                            onPressed: () {
                              setState(() => _webViewError = false);
                              _initializeWebView();
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.blue[800],
                              padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 10.h),
                            ),
                            child: Text("Retry", style: TextStyle(fontSize: 16.sp, color: Colors.white)),
                          ),
                        )
                            : ClipRRect(
                          borderRadius: BorderRadius.circular(10.r),
                          child: WebViewWidget(controller: _webViewController),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _buildControlButton(command: 'P', icon: Icons.arrow_upward),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            _buildControlButton(command: 'R', icon: Icons.arrow_back),
                            SizedBox(width: 60.w),
                            _buildControlButton(command: 'S', icon: Icons.arrow_forward),
                          ],
                        ),
                        _buildControlButton(command: 'Q', icon: Icons.arrow_downward),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  void dispose() {
    _commandTimer?.cancel();
    _webSocketChannel.sink.close();
    super.dispose();
  }
}
