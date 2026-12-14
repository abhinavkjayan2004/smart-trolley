import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:google_mlkit_barcode_scanning/google_mlkit_barcode_scanning.dart';

class BarcodeStreamService {
  final String streamUrl;
  final void Function(String code, Uint8List frameBytes) onBarcodeDetected;
  final Duration processInterval;

  StreamSubscription<List<int>>? _subscription;
  http.Client? _client;
  final BarcodeScanner _scanner = BarcodeScanner(
    formats: [BarcodeFormat.ean13],
  );

  List<int> _buffer = [];
  bool _processing = false;
  DateTime _lastProcessed = DateTime.fromMillisecondsSinceEpoch(0);

  BarcodeStreamService({
    required this.streamUrl,
    required this.onBarcodeDetected,
    this.processInterval = const Duration(milliseconds: 500),
  });

  Future<void> start() async {
    _client = http.Client();
    final request = http.Request('GET', Uri.parse(streamUrl));
    final response = await _client!.send(request);

    _subscription = response.stream.listen(
      _onData,
      onError: (e) => print('Stream error: $e'),
      onDone: () => print('Stream closed'),
      cancelOnError: false,
    );
  }

  void _onData(List<int> chunk) {
    _buffer.addAll(chunk);

    while (true) {
      final start = _indexOfMarker(_buffer, 0xFF, 0xD8);
      if (start == -1) {
        if (_buffer.length > 300000) _buffer.clear();
        break;
      }
      final end = _indexOfMarker(_buffer, 0xFF, 0xD9, start + 2);
      if (end == -1) {
        if (start > 0) _buffer = _buffer.sublist(start);
        break;
      }
      final frame = _buffer.sublist(start, end + 2);
      _buffer = _buffer.sublist(end + 2);
      _maybeProcessFrame(Uint8List.fromList(frame));
    }
  }

  int _indexOfMarker(List<int> data, int b1, int b2, [int start = 0]) {
    for (int i = start; i < data.length - 1; i++) {
      if (data[i] == b1 && data[i + 1] == b2) return i;
    }
    return -1;
  }

  Future<void> _maybeProcessFrame(Uint8List jpegBytes) async {
    final now = DateTime.now();
    if (_processing || now.difference(_lastProcessed) < processInterval) return;
    _processing = true;
    _lastProcessed = now;

    try {
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/trolley_frame.jpg');
      await file.writeAsBytes(jpegBytes, flush: true);

      final inputImage = InputImage.fromFilePath(file.path);
      final barcodes = await _scanner.processImage(inputImage);

      for (final barcode in barcodes) {
        final value = barcode.rawValue;
        if (value != null && value.isNotEmpty) {
          onBarcodeDetected(value, jpegBytes);
          break;
        }
      }
    } catch (e) {
      print('Barcode decode error: $e');
    } finally {
      _processing = false;
    }
  }

  Future<void> stop() async {
    await _subscription?.cancel();
    _client?.close();
    await _scanner.close();
  }
}
