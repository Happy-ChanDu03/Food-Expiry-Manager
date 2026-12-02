import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

enum _CropDragMode {
  move,
  create,
  topLeft,
  topRight,
  bottomLeft,
  bottomRight,
}

class ReceiptCropScreen extends StatefulWidget {
  const ReceiptCropScreen({
    super.key,
    required this.imagePath,
  });

  final String imagePath;

  @override
  State<ReceiptCropScreen> createState() => _ReceiptCropScreenState();
}

class _ReceiptCropScreenState extends State<ReceiptCropScreen> {
  static const double _handleRadius = 14;
  static const double _minimumSelectionSize = 0.14;

  late final Future<_LoadedReceiptImage> _loadedImageFuture = _loadImage();

  Rect _selection = const Rect.fromLTWH(0.08, 0.14, 0.84, 0.52);
  _CropDragMode? _dragMode;
  Rect? _selectionAtDragStart;
  Offset? _dragStartNormalized;
  bool _isSaving = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF6F1E8),
      appBar: AppBar(
        centerTitle: true,
        title: const Text('인식 영역 선택'),
      ),
      body: FutureBuilder<_LoadedReceiptImage>(
        future: _loadedImageFuture,
        builder: (BuildContext context, AsyncSnapshot<_LoadedReceiptImage> snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError || !snapshot.hasData) {
            return _buildLoadError(context);
          }

          final loadedImage = snapshot.data!;
          return Column(
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(28),
                    boxShadow: const <BoxShadow>[
                      BoxShadow(
                        color: Color(0x14000000),
                        blurRadius: 20,
                        offset: Offset(0, 12),
                      ),
                    ],
                  ),
                  child: const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        '품목이 적힌 부분만 지정해 주세요',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      SizedBox(height: 8),
                      Text(
                        '사각형 안쪽만 OCR로 읽습니다. 영역 안을 드래그하면 이동하고, 모서리를 끌면 크기를 조절할 수 있어요.',
                        style: TextStyle(
                          color: Color(0xFF667085),
                          height: 1.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFF0F172A),
                      borderRadius: BorderRadius.circular(32),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: LayoutBuilder(
                      builder: (BuildContext context, BoxConstraints constraints) {
                        final imageRect = _computeImageRect(
                          Size(constraints.maxWidth, constraints.maxHeight),
                          loadedImage.pixelSize,
                        );

                        return GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onPanStart: (DragStartDetails details) {
                            _startDrag(details.localPosition, imageRect);
                          },
                          onPanUpdate: (DragUpdateDetails details) {
                            _updateDrag(details.localPosition, imageRect);
                          },
                          onPanEnd: (_) => _finishDrag(),
                          onPanCancel: _finishDrag,
                          child: Stack(
                            fit: StackFit.expand,
                            children: <Widget>[
                              Positioned.fromRect(
                                rect: imageRect,
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(28),
                                    image: DecorationImage(
                                      image: MemoryImage(loadedImage.bytes),
                                      fit: BoxFit.cover,
                                    ),
                                  ),
                                ),
                              ),
                              CustomPaint(
                                painter: _ReceiptCropOverlayPainter(
                                  imageRect: imageRect,
                                  selection: _selection,
                                  tint: const Color(0xB0000000),
                                  borderColor: const Color(0xFFFFC857),
                                ),
                              ),
                              ..._buildHandles(imageRect),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _isSaving
                            ? null
                            : () {
                                setState(() {
                                  _selection = const Rect.fromLTWH(0.08, 0.14, 0.84, 0.52);
                                });
                              },
                        icon: const Icon(Icons.refresh_rounded),
                        label: const Text('다시 맞추기'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _isSaving
                            ? null
                            : () => Navigator.of(context).pop(widget.imagePath),
                        icon: const Icon(Icons.fullscreen_rounded),
                        label: const Text('전체 사용'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: _isSaving ? null : () => _confirmSelection(loadedImage),
                        icon: _isSaving
                            ? const SizedBox.square(
                                dimension: 16,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.check_circle_outline_rounded),
                        label: const Text('이 부분 인식'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildLoadError(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Icon(Icons.broken_image_outlined, size: 52, color: Color(0xFFD92D20)),
            const SizedBox(height: 16),
            Text(
              '이미지를 불러오지 못했어요',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
            ),
            const SizedBox(height: 8),
            const Text(
              '다시 촬영하거나 다른 사진을 선택해 주세요.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('닫기'),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildHandles(Rect imageRect) {
    final selectionRect = _selectionInRect(imageRect);
    final handleCenters = <({Offset center, _CropDragMode mode})>[
      (center: selectionRect.topLeft, mode: _CropDragMode.topLeft),
      (center: selectionRect.topRight, mode: _CropDragMode.topRight),
      (center: selectionRect.bottomLeft, mode: _CropDragMode.bottomLeft),
      (center: selectionRect.bottomRight, mode: _CropDragMode.bottomRight),
    ];

    return handleCenters
        .map(
          (handle) => Positioned(
            left: handle.center.dx - _handleRadius,
            top: handle.center.dy - _handleRadius,
            child: IgnorePointer(
              child: Container(
                width: _handleRadius * 2,
                height: _handleRadius * 2,
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: const Color(0xFFFFC857),
                    width: 3,
                  ),
                  boxShadow: const <BoxShadow>[
                    BoxShadow(
                      color: Color(0x33000000),
                      blurRadius: 10,
                      offset: Offset(0, 6),
                    ),
                  ],
                ),
              ),
            ),
          ),
        )
        .toList();
  }

  Future<_LoadedReceiptImage> _loadImage() async {
    final bytes = await File(widget.imagePath).readAsBytes();
    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    return _LoadedReceiptImage(
      bytes: bytes,
      pixelSize: Size(
        frame.image.width.toDouble(),
        frame.image.height.toDouble(),
      ),
    );
  }

  Size _scaledSize(Size source, Size destination) {
    final widthScale = destination.width / source.width;
    final heightScale = destination.height / source.height;
    final scale = widthScale < heightScale ? widthScale : heightScale;
    return Size(source.width * scale, source.height * scale);
  }

  Rect _computeImageRect(Size available, Size imageSize) {
    final fittedSize = _scaledSize(imageSize, available);
    final left = (available.width - fittedSize.width) / 2;
    final top = (available.height - fittedSize.height) / 2;
    return Rect.fromLTWH(left, top, fittedSize.width, fittedSize.height);
  }

  Rect _selectionInRect(Rect imageRect) {
    return Rect.fromLTWH(
      imageRect.left + (_selection.left * imageRect.width),
      imageRect.top + (_selection.top * imageRect.height),
      _selection.width * imageRect.width,
      _selection.height * imageRect.height,
    );
  }

  Offset _toNormalized(Offset localPosition, Rect imageRect) {
    final dx = ((localPosition.dx - imageRect.left) / imageRect.width).clamp(0.0, 1.0);
    final dy = ((localPosition.dy - imageRect.top) / imageRect.height).clamp(0.0, 1.0);
    return Offset(dx, dy);
  }

  void _startDrag(Offset localPosition, Rect imageRect) {
    if (!imageRect.inflate(12).contains(localPosition)) {
      return;
    }

    final normalizedPoint = _toNormalized(localPosition, imageRect);
    final selectionRect = _selectionInRect(imageRect);
    final mode = _resolveDragMode(localPosition, selectionRect);

    setState(() {
      _dragMode = mode;
      _selectionAtDragStart = _selection;
      _dragStartNormalized = normalizedPoint;
      if (mode == _CropDragMode.create) {
        _selection = Rect.fromLTWH(
          normalizedPoint.dx,
          normalizedPoint.dy,
          _minimumSelectionSize,
          _minimumSelectionSize,
        );
      }
    });
  }

  _CropDragMode _resolveDragMode(Offset localPosition, Rect selectionRect) {
    if ((localPosition - selectionRect.topLeft).distance <= _handleRadius * 1.8) {
      return _CropDragMode.topLeft;
    }
    if ((localPosition - selectionRect.topRight).distance <= _handleRadius * 1.8) {
      return _CropDragMode.topRight;
    }
    if ((localPosition - selectionRect.bottomLeft).distance <= _handleRadius * 1.8) {
      return _CropDragMode.bottomLeft;
    }
    if ((localPosition - selectionRect.bottomRight).distance <= _handleRadius * 1.8) {
      return _CropDragMode.bottomRight;
    }
    if (selectionRect.contains(localPosition)) {
      return _CropDragMode.move;
    }
    return _CropDragMode.create;
  }

  void _updateDrag(Offset localPosition, Rect imageRect) {
    if (_dragMode == null || _selectionAtDragStart == null || _dragStartNormalized == null) {
      return;
    }

    final current = _toNormalized(localPosition, imageRect);
    final start = _dragStartNormalized!;
    final initial = _selectionAtDragStart!;
    Rect nextSelection;

    switch (_dragMode!) {
      case _CropDragMode.move:
        final delta = current - start;
        nextSelection = _moveRect(initial, delta);
      case _CropDragMode.create:
        nextSelection = _createRect(start, current);
      case _CropDragMode.topLeft:
        nextSelection = _resizeRect(
          left: current.dx,
          top: current.dy,
          right: initial.right,
          bottom: initial.bottom,
        );
      case _CropDragMode.topRight:
        nextSelection = _resizeRect(
          left: initial.left,
          top: current.dy,
          right: current.dx,
          bottom: initial.bottom,
        );
      case _CropDragMode.bottomLeft:
        nextSelection = _resizeRect(
          left: current.dx,
          top: initial.top,
          right: initial.right,
          bottom: current.dy,
        );
      case _CropDragMode.bottomRight:
        nextSelection = _resizeRect(
          left: initial.left,
          top: initial.top,
          right: current.dx,
          bottom: current.dy,
        );
    }

    setState(() {
      _selection = nextSelection;
    });
  }

  Rect _moveRect(Rect rect, Offset delta) {
    final maxLeft = 1.0 - rect.width;
    final maxTop = 1.0 - rect.height;
    final nextLeft = (rect.left + delta.dx).clamp(0.0, maxLeft);
    final nextTop = (rect.top + delta.dy).clamp(0.0, maxTop);
    return Rect.fromLTWH(nextLeft, nextTop, rect.width, rect.height);
  }

  Rect _createRect(Offset start, Offset current) {
    return _resizeRect(
      left: start.dx < current.dx ? start.dx : current.dx,
      top: start.dy < current.dy ? start.dy : current.dy,
      right: start.dx > current.dx ? start.dx : current.dx,
      bottom: start.dy > current.dy ? start.dy : current.dy,
    );
  }

  Rect _resizeRect({
    required double left,
    required double top,
    required double right,
    required double bottom,
  }) {
    final clampedLeft = left.clamp(0.0, 1.0);
    final clampedTop = top.clamp(0.0, 1.0);
    final clampedRight = right.clamp(0.0, 1.0);
    final clampedBottom = bottom.clamp(0.0, 1.0);

    final normalizedLeft = clampedLeft < clampedRight ? clampedLeft : clampedRight;
    final normalizedTop = clampedTop < clampedBottom ? clampedTop : clampedBottom;
    var normalizedRight = clampedRight > clampedLeft ? clampedRight : clampedLeft;
    var normalizedBottom = clampedBottom > clampedTop ? clampedBottom : clampedTop;

    if (normalizedRight - normalizedLeft < _minimumSelectionSize) {
      normalizedRight = (normalizedLeft + _minimumSelectionSize).clamp(0.0, 1.0);
    }
    if (normalizedBottom - normalizedTop < _minimumSelectionSize) {
      normalizedBottom = (normalizedTop + _minimumSelectionSize).clamp(0.0, 1.0);
    }

    final adjustedLeft = (normalizedRight - normalizedLeft) < _minimumSelectionSize
        ? (normalizedRight - _minimumSelectionSize).clamp(0.0, 1.0)
        : normalizedLeft;
    final adjustedTop = (normalizedBottom - normalizedTop) < _minimumSelectionSize
        ? (normalizedBottom - _minimumSelectionSize).clamp(0.0, 1.0)
        : normalizedTop;

    return Rect.fromLTRB(adjustedLeft, adjustedTop, normalizedRight, normalizedBottom);
  }

  void _finishDrag() {
    _dragMode = null;
    _selectionAtDragStart = null;
    _dragStartNormalized = null;
  }

  Future<void> _confirmSelection(_LoadedReceiptImage loadedImage) async {
    setState(() {
      _isSaving = true;
    });

    try {
      final croppedPath = await _cropImage(loadedImage);
      if (!mounted) {
        return;
      }
      Navigator.of(context).pop(croppedPath);
    } catch (_) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('선택한 영역을 저장하지 못했어요. 다시 시도해 주세요.')),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  Future<String> _cropImage(_LoadedReceiptImage loadedImage) async {
    final codec = await ui.instantiateImageCodec(loadedImage.bytes);
    final frame = await codec.getNextFrame();
    final sourceImage = frame.image;

    final sourceRect = Rect.fromLTWH(
      sourceImage.width * _selection.left,
      sourceImage.height * _selection.top,
      sourceImage.width * _selection.width,
      sourceImage.height * _selection.height,
    );

    final targetWidth = sourceRect.width.round().clamp(1, sourceImage.width);
    final targetHeight = sourceRect.height.round().clamp(1, sourceImage.height);

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawImageRect(
      sourceImage,
      sourceRect,
      Rect.fromLTWH(0, 0, targetWidth.toDouble(), targetHeight.toDouble()),
      Paint(),
    );

    final picture = recorder.endRecording();
    final croppedImage = await picture.toImage(targetWidth, targetHeight);
    final byteData = await croppedImage.toByteData(format: ui.ImageByteFormat.png);
    if (byteData == null) {
      throw Exception('Failed to encode cropped image');
    }

    final file = File(
      '${Directory.systemTemp.path}\\fridge_guard_receipt_crop_${DateTime.now().microsecondsSinceEpoch}.png',
    );
    await file.writeAsBytes(byteData.buffer.asUint8List(), flush: true);
    return file.path;
  }
}

class _LoadedReceiptImage {
  const _LoadedReceiptImage({
    required this.bytes,
    required this.pixelSize,
  });

  final Uint8List bytes;
  final Size pixelSize;
}

class _ReceiptCropOverlayPainter extends CustomPainter {
  const _ReceiptCropOverlayPainter({
    required this.imageRect,
    required this.selection,
    required this.tint,
    required this.borderColor,
  });

  final Rect imageRect;
  final Rect selection;
  final Color tint;
  final Color borderColor;

  @override
  void paint(Canvas canvas, Size size) {
    final selectionRect = Rect.fromLTWH(
      imageRect.left + (selection.left * imageRect.width),
      imageRect.top + (selection.top * imageRect.height),
      selection.width * imageRect.width,
      selection.height * imageRect.height,
    );

    final overlay = Path()
      ..addRect(imageRect)
      ..addRRect(
        RRect.fromRectAndRadius(
          selectionRect,
          const Radius.circular(24),
        ),
      )
      ..fillType = PathFillType.evenOdd;

    canvas.drawPath(
      overlay,
      Paint()..color = tint,
    );

    canvas.drawRRect(
      RRect.fromRectAndRadius(selectionRect, const Radius.circular(24)),
      Paint()
        ..color = borderColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
  }

  @override
  bool shouldRepaint(covariant _ReceiptCropOverlayPainter oldDelegate) {
    return oldDelegate.imageRect != imageRect ||
        oldDelegate.selection != selection ||
        oldDelegate.tint != tint ||
        oldDelegate.borderColor != borderColor;
  }
}
