// import 'package:flutter/material.dart';
// import 'camera_view.dart';
// import 'socket_service.dart';

// class TranslationPage extends StatefulWidget {
//   const TranslationPage({super.key});

//   @override
//   State<TranslationPage> createState() => _TranslationPageState();
// }

// class _TranslationPageState extends State<TranslationPage> {
//   late SocketService socketService;

//   @override
//   void initState() {
//     super.initState();
//     // Replace with your backend WebSocket endpoint
//     socketService = SocketService('ws://10.150.39.50:8000/ws/frames/');
//   }

//   @override
//   void dispose() {
//     socketService.dispose();
//     super.dispose();
//   }

//   @override
//   Widget build(BuildContext context) {
//     return Scaffold(
//       backgroundColor: Colors.black, // match camera background
//       body: SafeArea(
//         top: false,
//         bottom: false,
//         child: CameraView(socketService: socketService),
//       ),
//     );
//   }
// }

import 'package:flutter/material.dart';
import 'camera_view.dart';
import 'socket_service.dart';

class TranslationPage extends StatefulWidget {
  const TranslationPage({super.key});

  @override
  State<TranslationPage> createState() => _TranslationPageState();
}

class _TranslationPageState extends State<TranslationPage> {
  late SocketService socketService;

  @override
  void initState() {
    super.initState();
    socketService = SocketService('ws://10.10.11.210:8000/ws/frames/');
  }

  @override
  void dispose() {
    socketService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        top: false,
        bottom: false,
        child: CameraView(socketService: socketService),
      ),
    );
  }
}
