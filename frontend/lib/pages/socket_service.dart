// socket_service.dart
import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:typed_data';
import 'package:web_socket_channel/web_socket_channel.dart';

class SocketService {
  final String url;
  WebSocketChannel? _channel;

  void Function(Map<String, dynamic>)? onPrediction;
  void Function(String)? onStatus;

  final int maxQueue = 30;
  final Queue<_OutgoingFrame> _frameQueue = Queue<_OutgoingFrame>();
  bool _isSending = false;

  bool _manuallyClosed = false;
  bool _connected = false;

  SocketService(this.url) {
    _connect();
  }

  void _connect() {
    _manuallyClosed = false;
    try {
      _channel = WebSocketChannel.connect(Uri.parse(url));
      _connected = true;
      _channel!.stream.listen(
        _handleMessage,
        onDone: _onDisconnected,
        onError: (err) {
          _scheduleReconnect();
        },
      );
    } catch (e) {
      _scheduleReconnect();
    }
  }

  void _onDisconnected() {
    _connected = false;
    if (_manuallyClosed) return;
    _scheduleReconnect();
  }

  void _scheduleReconnect() {
    if (_manuallyClosed) return;
    Future.delayed(const Duration(seconds: 1), () {
      if (!_manuallyClosed) _connect();
    });
  }

  /// Primary public send method (CameraView uses this)
  void sendFrame(Uint8List jpeg) {
    // shorthand with no meta
    sendFrameWithMeta(jpeg, null, null);
  }

  /// Send with metadata (seq + timestamp). This method enqueues and returns immediately.
  void sendFrameWithMeta(Uint8List jpeg, int? seq, String? timestamp) {
    if (!_connected) return;

    // Drop oldest when queue full
    while (_frameQueue.length >= maxQueue) {
      _frameQueue.removeFirst();
    }

    _frameQueue
        .addLast(_OutgoingFrame(jpeg: jpeg, seq: seq, timestamp: timestamp));
    _processQueue();
  }

  Future<void> _processQueue() async {
    if (_isSending) return;
    if (_frameQueue.isEmpty) return;

    _isSending = true;
    while (_frameQueue.isNotEmpty && _connected) {
      final frame = _frameQueue.removeFirst();
      bool ok = await _sendFrameWithRetry(frame);
      if (!ok) {
        // drop if cannot send
      }
    }
    _isSending = false;
  }

  Future<bool> _sendFrameWithRetry(_OutgoingFrame frame) async {
    const retries = 4;
    int attempt = 0;
    while (attempt < retries) {
      try {
        if (!_connected || _channel == null) return false;

        // We send a small JSON header first containing seq/timestamp to make backend logging easier.
        if (frame.seq != null && frame.timestamp != null) {
          try {
            _channel!.sink.add(jsonEncode({
              "type": "frame_meta",
              "seq": frame.seq,
              "timestamp": frame.timestamp
            }));
          } catch (_) {}
        }

        // Send binary JPEG
        _channel!.sink.add(frame.jpeg);
        return true;
      } catch (e) {
        attempt++;
        await Future.delayed(Duration(milliseconds: 100 * attempt));
      }
    }
    return false;
  }

  void sendCommand(String cmd) {
    if (!_connected) return;
    try {
      _channel?.sink.add(jsonEncode({"command": cmd}));
    } catch (_) {}
  }

  void _handleMessage(dynamic data) {
    try {
      final msg = jsonDecode(data);
      if (msg["type"] == "prediction") {
        onPrediction?.call(msg);
      } else if (msg["type"] == "buffering") {
        // Pass buffering progress to prediction handler
        onPrediction?.call(msg);
      } else if (msg["type"] == "status") {
        onStatus?.call(msg["status"]);
      }
    } catch (_) {
      // could be binary or another message - ignore
    }
  }

  void dispose() {
    _manuallyClosed = true;
    _connected = false;
    _frameQueue.clear();
    try {
      _channel?.sink.close();
    } catch (_) {}
  }
}

class _OutgoingFrame {
  final Uint8List jpeg;
  final int? seq;
  final String? timestamp;
  _OutgoingFrame({required this.jpeg, this.seq, this.timestamp});
}
