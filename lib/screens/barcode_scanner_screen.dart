import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

// 바코드를 읽어서 이전 화면(HomeScreen)으로 문자열 결과를 돌려주는 화면입니다.
class BarcodeScannerScreen extends StatefulWidget {
  const BarcodeScannerScreen({super.key});

  @override
  State<BarcodeScannerScreen> createState() => _BarcodeScannerScreenState();
}

class _BarcodeScannerScreenState extends State<BarcodeScannerScreen> {
  // 카메라 스캔 제어 객체입니다.
  final MobileScannerController _controller = MobileScannerController();

  // 한 번 인식한 뒤 여러 번 pop 되는 것을 막기 위한 안전장치입니다.
  bool _handled = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text('바코드 스캔'),
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
      ),
      body: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          MobileScanner(
            controller: _controller,
            onDetect: (BarcodeCapture capture) {
              if (_handled) {
                return;
              }

              // 첫 번째 인식 결과만 사용합니다.
              final barcode = capture.barcodes.firstOrNull;
              final code = barcode?.displayValue ?? barcode?.rawValue;
              if (code == null || code.isEmpty) {
                return;
              }

              _handled = true;

              // 이 화면을 닫으면서 바코드 값을 이전 화면으로 전달합니다.
              Navigator.of(context).pop(code);
            },
          ),
          Center(
            child: Container(
              width: 260,
              height: 160,
              decoration: BoxDecoration(
                border: Border.all(color: Colors.white, width: 3),
                borderRadius: BorderRadius.circular(24),
              ),
            ),
          ),
          const Positioned(
            left: 24,
            right: 24,
            bottom: 48,
            child: Text(
              '포장 바코드를 네모 안에 맞춰주세요.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white, fontSize: 16),
            ),
          ),
        ],
      ),
    );
  }
}
