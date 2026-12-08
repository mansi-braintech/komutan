import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:komutan/utils/app_colors.dart';

/// Full-screen pad where the customer draws their signature with a finger.
/// Pops with the saved PNG file path (String) or null if cancelled.
class SignaturePadScreen extends StatefulWidget {
  const SignaturePadScreen({super.key});

  @override
  State<SignaturePadScreen> createState() => _SignaturePadScreenState();
}

class _SignaturePadScreenState extends State<SignaturePadScreen> {
  final List<List<Offset>> _strokes = [];
  Size _canvasSize = Size.zero;
  bool _saving = false;

  bool get _isEmpty => _strokes.isEmpty;

  void _onPanStart(DragStartDetails d) {
    setState(() => _strokes.add([d.localPosition]));
  }

  void _onPanUpdate(DragUpdateDetails d) {
    setState(() => _strokes.last.add(d.localPosition));
  }

  void _clear() => setState(() => _strokes.clear());

  Future<void> _save() async {
    if (_isEmpty) {
      Get.snackbar('Signature Required', 'Please sign in the box first.', snackPosition: SnackPosition.TOP);
      return;
    }
    setState(() => _saving = true);
    try {
      const scale = 2.0;
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.scale(scale);
      // White background so the PNG is readable everywhere (not transparent).
      canvas.drawRect(Offset.zero & _canvasSize, Paint()..color = Colors.white);
      _SignaturePainter(_strokes).paint(canvas, _canvasSize);

      final image = await recorder.endRecording().toImage((_canvasSize.width * scale).round(), (_canvasSize.height * scale).round());
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      if (bytes == null) throw Exception('Could not encode signature');

      final file = File('${Directory.systemTemp.path}/signature_${DateTime.now().millisecondsSinceEpoch}.png');
      await file.writeAsBytes(bytes.buffer.asUint8List(), flush: true);

      Get.back(result: file.path);
    } catch (e) {
      Get.snackbar('Error', 'Failed to save signature: $e', snackPosition: SnackPosition.TOP);
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.white,
        leading: IconButton(icon: const Icon(Icons.close), onPressed: () => Get.back()),
        title: const Text('Customer Signature'),
        actions: [TextButton(onPressed: _isEmpty || _saving ? null : _clear, child: const Text('Clear'))],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              const Text('Ask the customer to sign inside the box', style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
              const SizedBox(height: 12),
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.divider),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        _canvasSize = Size(constraints.maxWidth, constraints.maxHeight);
                        return GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onPanStart: _onPanStart,
                          onPanUpdate: _onPanUpdate,
                          child: CustomPaint(
                            size: Size.infinite,
                            painter: _SignaturePainter(_strokes),
                            child: _isEmpty
                                ? const Center(
                                    child: Text('Sign here', style: TextStyle(color: AppColors.textSecondary, fontSize: 16)),
                                  )
                                : null,
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: _saving ? null : _save,
                  child: _saving
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Text('Save Signature'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SignaturePainter extends CustomPainter {
  final List<List<Offset>> strokes;
  _SignaturePainter(this.strokes);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.black
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    for (final stroke in strokes) {
      if (stroke.length == 1) {
        // A tap — draw a dot
        canvas.drawCircle(stroke.first, 1.5, paint..style = PaintingStyle.fill);
        paint.style = PaintingStyle.stroke;
        continue;
      }
      final path = Path()..moveTo(stroke.first.dx, stroke.first.dy);
      for (var i = 1; i < stroke.length; i++) {
        final mid = Offset((stroke[i - 1].dx + stroke[i].dx) / 2, (stroke[i - 1].dy + stroke[i].dy) / 2);
        path.quadraticBezierTo(stroke[i - 1].dx, stroke[i - 1].dy, mid.dx, mid.dy);
      }
      path.lineTo(stroke.last.dx, stroke.last.dy);
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _SignaturePainter oldDelegate) => true;
}
