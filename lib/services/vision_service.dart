// lib/services/vision_service.dart
// ─────────────────────────────────────────────────────────────
// SSD MobileNet V1 — COCO object detection
// Detects 80 real-world objects including people, chairs, etc.
// Output: 4 tensors — locations, classes, scores, count

import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/services.dart';
import 'package:tflite_flutter/tflite_flutter.dart';
import 'package:image/image.dart' as img;

class VisionService {
  static const int _inputSize       = 300; // SSD uses 300x300
  static const double _minConfidence = 0.4; // 40% confidence minimum

  Interpreter? _interpreter;
  List<String>  _labels = [];
  bool _isLoaded = false;

  bool get isLoaded => _isLoaded;

  Future<void> init() async {
    try {
      final options = InterpreterOptions()..threads = 2;
      _interpreter = await Interpreter.fromAsset(
        'assets/models/mobilenet_v1.tflite',
        options: options,
      );

      // Print all tensor shapes for debugging
      for (int i = 0; i < _interpreter!.getOutputTensors().length; i++) {
        print('[TFLite] Output[$i] shape: '
            '${_interpreter!.getOutputTensor(i).shape}');
      }

      final raw = await rootBundle.loadString('assets/models/labels.txt');
      _labels = raw.trim().split('\n').map((l) => l.trim()).toList();
      // Remove first entry if it's '???' or 'background'
      if (_labels.isNotEmpty &&
          (_labels[0] == '???' || _labels[0].toLowerCase() == 'background')) {
        _labels.removeAt(0);
      }
      print('[TFLite] Labels loaded: ${_labels.length}');
      _isLoaded = true;
    } catch (e) {
      print('[TFLite] Failed to load: $e');
      _isLoaded = false;
    }
  }

  Future<String> analyseImage(File imageFile) async {
    if (!_isLoaded || _interpreter == null) return 'Model not ready';

    try {
      final bytes = await imageFile.readAsBytes();
      final image = img.decodeImage(bytes);
      if (image == null) return 'Could not read image';

      // Resize to 300x300 for SSD MobileNet
      final resized = img.copyResize(
          image, width: _inputSize, height: _inputSize);

      // Build uint8 input [1, 300, 300, 3]
      final inputBuffer = Uint8List(_inputSize * _inputSize * 3);
      int idx = 0;
      for (int y = 0; y < _inputSize; y++) {
        for (int x = 0; x < _inputSize; x++) {
          final pixel = resized.getPixel(x, y);
          inputBuffer[idx++] = pixel.r.toInt();
          inputBuffer[idx++] = pixel.g.toInt();
          inputBuffer[idx++] = pixel.b.toInt();
        }
      }

      // SSD MobileNet has 4 output tensors:
      // [0] locations  — [1, 10, 4]   bounding boxes
      // [1] classes    — [1, 10]       class indices
      // [2] scores     — [1, 10]       confidence scores
      // [3] count      — [1]           number of detections
      final outputLocations = List.generate(
          1, (_) => List.generate(10, (_) => List.filled(4, 0.0)));
      final outputClasses  = List.generate(1, (_) => List.filled(10, 0.0));
      final outputScores   = List.generate(1, (_) => List.filled(10, 0.0));
      final outputCount    = List.filled(1, 0.0);

      final outputs = {
        0: outputLocations,
        1: outputClasses,
        2: outputScores,
        3: outputCount,
      };

      // Run inference with multiple outputs
      _interpreter!.runForMultipleInputs(
        [inputBuffer.reshape([1, _inputSize, _inputSize, 3])],
        outputs,
      );

      final scores  = outputScores[0];
      final classes = outputClasses[0];
      final count   = outputCount[0].toInt();

      print('[TFLite] Detections count: $count');

      // Find best detection above confidence threshold
      double bestScore = 0;
      int bestClassIdx = -1;

      for (int i = 0; i < count && i < 10; i++) {
        final score = scores[i];
        print('[TFLite] Detection $i: '
            'class=${classes[i].toInt()} '
            'score=${score.toStringAsFixed(2)} '
            'label=${classes[i].toInt() < _labels.length ? _labels[classes[i].toInt()] : "?"}');
        if (score > bestScore) {
          bestScore    = score;
          bestClassIdx = classes[i].toInt();
        }
      }

      if (bestScore < _minConfidence || bestClassIdx < 0) {
        return 'Nothing clearly detected';
      }

      final rawLabel = bestClassIdx < _labels.length
          ? _labels[bestClassIdx] : 'object';

      print('[TFLite] Best: $rawLabel (${(bestScore * 100).toStringAsFixed(0)}%)');
      return _toSpeech(rawLabel);

    } catch (e) {
      print('[TFLite] Error: $e');
      return 'Detection error: $e';
    }
  }

  String _toSpeech(String rawLabel) {
    final clean = rawLabel
        .replaceAll('_', ' ')
        .split(',').first
        .trim()
        .toLowerCase();

    print('[TFLite] Clean label: "$clean"');

    // COCO 80-class labels mapped to natural speech
    const Map<String, String> speech = {
      'person':           'Person ahead',
      'bicycle':          'Bicycle ahead',
      'car':              'Car ahead, be careful',
      'motorcycle':       'Motorcycle ahead',
      'airplane':         'Airplane nearby',
      'bus':              'Bus ahead, be careful',
      'train':            'Train nearby, be careful',
      'truck':            'Truck ahead, be careful',
      'boat':             'Boat nearby',
      'traffic light':    'Traffic light ahead',
      'fire hydrant':     'Fire hydrant ahead',
      'stop sign':        'Stop sign ahead',
      'parking meter':    'Parking meter ahead',
      'bench':            'Bench ahead',
      'bird':             'Bird nearby',
      'cat':              'Cat nearby',
      'dog':              'Dog nearby',
      'horse':            'Horse nearby',
      'sheep':            'Sheep nearby',
      'cow':              'Cow nearby',
      'elephant':         'Elephant nearby, be careful',
      'bear':             'Bear nearby, be careful',
      'zebra':            'Zebra nearby',
      'giraffe':          'Giraffe nearby',
      'backpack':         'Backpack on floor',
      'umbrella':         'Umbrella nearby',
      'handbag':          'Bag nearby',
      'tie':              'Tie nearby',
      'suitcase':         'Suitcase on floor',
      'frisbee':          'Frisbee nearby',
      'skis':             'Skis nearby',
      'snowboard':        'Snowboard nearby',
      'sports ball':      'Ball nearby',
      'kite':             'Kite nearby',
      'baseball bat':     'Baseball bat nearby',
      'baseball glove':   'Baseball glove nearby',
      'skateboard':       'Skateboard on floor',
      'surfboard':        'Surfboard nearby',
      'tennis racket':    'Tennis racket nearby',
      'bottle':           'Bottle ahead',
      'wine glass':       'Glass nearby',
      'cup':              'Cup nearby',
      'fork':             'Fork nearby',
      'knife':            'Knife nearby',
      'spoon':            'Spoon nearby',
      'bowl':             'Bowl nearby',
      'banana':           'Banana nearby',
      'apple':            'Apple nearby',
      'sandwich':         'Sandwich nearby',
      'orange':           'Orange nearby',
      'broccoli':         'Broccoli nearby',
      'carrot':           'Carrot nearby',
      'hot dog':          'Hot dog nearby',
      'pizza':            'Pizza nearby',
      'donut':            'Donut nearby',
      'cake':             'Cake nearby',
      'chair':            'Chair ahead',
      'couch':            'Couch ahead',
      'potted plant':     'Plant nearby',
      'bed':              'Bed ahead',
      'dining table':     'Table ahead',
      'toilet':           'Toilet ahead',
      'tv':               'Television ahead',
      'laptop':           'Laptop nearby',
      'mouse':            'Mouse nearby',
      'remote':           'Remote nearby',
      'keyboard':         'Keyboard nearby',
      'cell phone':       'Phone nearby',
      'microwave':        'Microwave ahead',
      'oven':             'Oven ahead',
      'toaster':          'Toaster nearby',
      'sink':             'Sink ahead',
      'refrigerator':     'Refrigerator ahead',
      'book':             'Book nearby',
      'clock':            'Clock nearby',
      'vase':             'Vase nearby',
      'scissors':         'Scissors nearby',
      'teddy bear':       'Teddy bear nearby',
      'hair drier':       'Hair dryer nearby',
      'toothbrush':       'Toothbrush nearby',
    };

    if (speech.containsKey(clean)) return speech[clean]!;

    for (final entry in speech.entries) {
      if (clean.contains(entry.key)) return entry.value;
    }

    final cap = clean.isNotEmpty
        ? clean[0].toUpperCase() + clean.substring(1)
        : 'Object';
    return '$cap ahead';
  }

  void dispose() {
    _interpreter?.close();
  }
}