import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

List<CameraDescription> cameras = [];

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    cameras = await availableCameras();
  } catch (e) {
    print("카메라 로딩 실패 오빠 ㅜㅜ: $e");
  }
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      debugShowCheckedModeBanner: false,
      home: CarNumberScanner(),
    );
  }
}

class CarNumberScanner extends StatefulWidget {
  const CarNumberScanner({super.key});

  @override
  State<CarNumberScanner> createState() => _CarNumberScannerState();
}

class _CarNumberScannerState extends State<CarNumberScanner> {
  CameraController? _cameraController;
  final TextRecognizer _textRecognizer = TextRecognizer(
    script: TextRecognitionScript.korean,
  );

  String _recognizedText = "차량 번호판을 촬영해 주세요.";
  bool _isProcessing = false;

  @override
  void initState() {
    super.initState();
    if (cameras.isNotEmpty) {
      _cameraController = CameraController(
        cameras[0],
        ResolutionPreset.high,
        enableAudio: false,
      );

      _cameraController!.initialize().then((_) {
        if (!mounted) return;
        setState(() {});
      });
    }
  }

  @override
  void dispose() {
    _cameraController?.dispose();
    _textRecognizer.close();
    super.dispose();
  }

  // 📡 n8n 웹훅으로 데이터 날리는 함수
  Future<void> _sendToWebhook(String carNumber) async {
    const String webhookUrl = 'https://your-n8n-webhook-url.com/car-scan';

    try {
      final response = await http.post(
        Uri.parse(webhookUrl),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'car_number': carNumber,
          'scanned_at': DateTime.now().toIso8601String(),
          'device': 'Galaxy S10 5G',
        }),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        setState(() {
          _recognizedText += "\n📡 [n8n 웹훅 전송 완료!]";
        });
      } else {
        setState(() {
          _recognizedText += "\n⚠️ [웹훅 전송 실패 (${response.statusCode})]";
        });
      }
    } catch (e) {
      setState(() {
        _recognizedText += "\n⚠️ [네트워크 연결 에러]";
      });
    }
  }

  // 📸 사진 찍고 번호판 분석하는 함수
  Future<void> _takePictureAndScan() async {
    if (_cameraController == null || !_cameraController!.value.isInitialized)
      return;
    if (_isProcessing) return;

    setState(() {
      _isProcessing = true;
      _recognizedText = "사진 분석 중... 잠시만 기다려줘 오빠! 🔍";
    });

    try {
      final XFile picture = await _cameraController!.takePicture();
      final inputImage = InputImage.fromFilePath(picture.path);
      final RecognizedText recognizedText = await _textRecognizer.processImage(
        inputImage,
      );

      String textResult = recognizedText.text;
      String cleanedText = textResult.replaceAll(' ', '').replaceAll('\n', '');

      RegExp carRegex = RegExp(r'\d{2,3}[가-힣]\d{4}');
      RegExp digitOnlyRegex = RegExp(r'\d{6,7}');

      Match? match = carRegex.firstMatch(cleanedText);
      Match? digitMatch = digitOnlyRegex.firstMatch(cleanedText);

      if (match != null) {
        String finalCarNumber = match.group(0)!;
        setState(() {
          _recognizedText =
              "🎉 차량번호 인식 성공!\n👉 $finalCarNumber\n\n(글자를 꾹 누르면 드래그 복사 가능!)";
        });
        await _sendToWebhook(finalCarNumber);
      } else if (digitMatch != null) {
        String numStr = digitMatch.group(0)!;
        String front = numStr.substring(0, numStr.length - 4);
        String back = numStr.substring(numStr.length - 4);

        String finalCarNumber = "$front[조]$back";
        setState(() {
          _recognizedText =
              "🎉 차량번호 자동 보정!\n👉 $finalCarNumber\n(한글 인식이 흐렸어 오빠!)\n\n(글자를 꾹 누르면 드래그 복사 가능!)";
        });
        await _sendToWebhook(finalCarNumber);
      } else {
        setState(() {
          _recognizedText = "차량 번호 형식을 찾지 못했어 오빠 ㅜㅜ\n(인식된 글자: $textResult)";
        });
      }
    } catch (e) {
      setState(() {
        _recognizedText = "에러 났어 잉..: $e";
      });
    } finally {
      setState(() {
        _isProcessing = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_cameraController == null || !_cameraController!.value.isInitialized) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('스마트 주차 웹훅 시스템 🚗'),
        backgroundColor: Colors.teal,
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          Expanded(child: CameraPreview(_cameraController!)),

          // 하단 결과 영역
          Container(
            padding: const EdgeInsets.fromLTRB(20, 15, 20, 20),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(20),
                topRight: Radius.circular(20),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black12,
                  blurRadius: 10,
                  spreadRadius: 5,
                ),
              ],
            ),
            width: double.infinity,
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.35,
            ),
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(height: 5),

                  // 📋 [오빠 주목!] 드래그 복사가 가능한 회색 박스 영역
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(15),
                    decoration: BoxDecoration(
                      color: Colors.grey[100],
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.grey[200]!),
                    ),
                    // 🌟 기존 Text 대신 SelectableText를 써서 드래그가 가능해졌어!
                    child: SelectableText(
                      _recognizedText,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                      cursorColor: Colors.teal, // 드래그 바 커서 색상도 이쁘게 세팅!
                      showCursor: true,
                    ),
                  ),
                  const SizedBox(height: 15),

                  // 촬영 및 n8n 전송 버튼
                  ElevatedButton.icon(
                    onPressed: _isProcessing ? null : _takePictureAndScan,
                    icon: _isProcessing
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.send_and_archive, size: 24),
                    label: Text(
                      _isProcessing ? "서버 전송 중..." : "번호판 촬영 및 n8n 전송",
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.teal,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(double.infinity, 55),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      textStyle: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// import 'package:flutter/material.dart';
// import 'package:flutter/services.dart';
// import 'package:camera/camera.dart';
// import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
// import 'package:http/http.dart' as http;
// import 'dart:convert';

// List<CameraDescription> cameras = [];

// void main() async {
//   WidgetsFlutterBinding.ensureInitialized();
//   try {
//     cameras = await availableCameras();
//   } catch (e) {
//     print("카메라 로딩 실패 오빠 ㅜㅜ: $e");
//   }
//   runApp(const MyApp());
// }

// class MyApp extends StatelessWidget {
//   const MyApp({super.key});

//   @override
//   Widget build(BuildContext context) {
//     return const MaterialApp(
//       debugShowCheckedModeBanner: false,
//       home: CarNumberScanner(),
//     );
//   }
// }

// class CarNumberScanner extends StatefulWidget {
//   const CarNumberScanner({super.key});

//   @override
//   State<CarNumberScanner> createState() => _CarNumberScannerState();
// }

// class _CarNumberScannerState extends State<CarNumberScanner> {
//   CameraController? _cameraController;
//   final TextRecognizer _textRecognizer = TextRecognizer(
//     script: TextRecognitionScript.korean,
//   );

//   String _recognizedText = "차량 번호판을 촬영해 주세요.";
//   String _rawCarNumber = "";
//   bool _isProcessing = false;

//   @override
//   void initState() {
//     super.initState();
//     if (cameras.isNotEmpty) {
//       _cameraController = CameraController(
//         cameras[0],
//         ResolutionPreset.high,
//         enableAudio: false,
//       );

//       _cameraController!.initialize().then((_) {
//         if (!mounted) return;
//         setState(() {});
//       });
//     }
//   }

//   @override
//   void dispose() {
//     _cameraController?.dispose();
//     _textRecognizer.close();
//     super.dispose();
//   }

//   // 📡 n8n 웹훅으로 데이터 날리는 함수
//   Future<void> _sendToWebhook(String carNumber) async {
//     const String webhookUrl = 'https://your-n8n-webhook-url.com/car-scan';

//     try {
//       final response = await http.post(
//         Uri.parse(webhookUrl),
//         headers: {'Content-Type': 'application/json'},
//         body: jsonEncode({
//           'car_number': carNumber,
//           'scanned_at': DateTime.now().toIso8601String(),
//           'device': 'Galaxy S10 5G',
//         }),
//       );

//       if (response.statusCode == 200 || response.statusCode == 201) {
//         setState(() {
//           _recognizedText += "\n📡 [n8n 웹훅 전송 완료!]";
//         });
//       } else {
//         setState(() {
//           _recognizedText += "\n⚠️ [웹훅 전송 실패 (${response.statusCode})]";
//         });
//       }
//     } catch (e) {
//       setState(() {
//         _recognizedText += "\n⚠️ [네트워크 연결 에러]";
//       });
//     }
//   }

//   // 📸 사진 찍고 번호판 분석하는 함수
//   Future<void> _takePictureAndScan() async {
//     if (_cameraController == null || !_cameraController!.value.isInitialized)
//       return;
//     if (_isProcessing) return;

//     setState(() {
//       _isProcessing = true;
//       _recognizedText = "사진 분석 중... 잠시만 기다려줘 오빠! 🔍";
//       _rawCarNumber = "";
//     });

//     try {
//       final XFile picture = await _cameraController!.takePicture();
//       final inputImage = InputImage.fromFilePath(picture.path);
//       final RecognizedText recognizedText = await _textRecognizer.processImage(
//         inputImage,
//       );

//       String textResult = recognizedText.text;
//       String cleanedText = textResult.replaceAll(' ', '').replaceAll('\n', '');

//       RegExp carRegex = RegExp(r'\d{2,3}[가-힣]\d{4}');
//       RegExp digitOnlyRegex = RegExp(r'\d{6,7}');

//       Match? match = carRegex.firstMatch(cleanedText);
//       Match? digitMatch = digitOnlyRegex.firstMatch(cleanedText);

//       if (match != null) {
//         _rawCarNumber = match.group(0)!;
//         setState(() {
//           _recognizedText = "🎉 차량번호 인식 성공!\n👉 $_rawCarNumber";
//         });
//         await _sendToWebhook(_rawCarNumber);
//       } else if (digitMatch != null) {
//         String numStr = digitMatch.group(0)!;
//         String front = numStr.substring(0, numStr.length - 4);
//         String back = numStr.substring(numStr.length - 4);

//         _rawCarNumber = "$front[조]$back";
//         setState(() {
//           _recognizedText =
//               "🎉 차량번호 자동 보정!\n👉 $_rawCarNumber\n(한글 인식이 흐려서 보정했어!)";
//         });
//         await _sendToWebhook(_rawCarNumber);
//       } else {
//         setState(() {
//           _recognizedText = "차량 번호 형식을 찾지 못했어 오빠 ㅜㅜ\n(인식된 글자: $textResult)";
//         });
//       }
//     } catch (e) {
//       setState(() {
//         _recognizedText = "에러 났어 잉..: $e";
//       });
//     } finally {
//       setState(() {
//         _isProcessing = false;
//       });
//     }
//   }

//   @override
//   Widget build(BuildContext context) {
//     if (_cameraController == null || !_cameraController!.value.isInitialized) {
//       return const Scaffold(body: Center(child: CircularProgressIndicator()));
//     }

//     return Scaffold(
//       appBar: AppBar(
//         title: const Text('스마트 주차 웹훅 시스템 🚗'),
//         backgroundColor: Colors.teal,
//         foregroundColor: Colors.white,
//       ),
//       body: Column(
//         children: [
//           Expanded(child: CameraPreview(_cameraController!)),

//           // 하단 결과 영역
//           Container(
//             padding: const EdgeInsets.fromLTRB(20, 15, 20, 20),
//             decoration: const BoxDecoration(
//               color: Colors.white,
//               borderRadius: BorderRadius.only(
//                 topLeft: Radius.circular(20),
//                 topRight: Radius.circular(20),
//               ),
//               boxShadow: [
//                 BoxShadow(
//                   color: Colors.black12,
//                   blurRadius: 10,
//                   spreadRadius: 5,
//                 ),
//               ],
//             ),
//             width: double.infinity,
//             constraints: BoxConstraints(
//               maxHeight: MediaQuery.of(context).size.height * 0.38,
//             ),
//             child: SingleChildScrollView(
//               physics: const AlwaysScrollableScrollPhysics(),
//               child: Column(
//                 mainAxisSize: MainAxisSize.min,
//                 children: [
//                   const SizedBox(height: 5),

//                   // 📋 결과 텍스트창 영역
//                   Container(
//                     width: double.infinity,
//                     padding: const EdgeInsets.all(15),
//                     decoration: BoxDecoration(
//                       color: Colors.grey[100],
//                       borderRadius: BorderRadius.circular(10),
//                       border: Border.all(color: Colors.grey[200]!),
//                     ),
//                     child: Text(
//                       _recognizedText,
//                       textAlign: TextAlign.center,
//                       style: const TextStyle(
//                         fontSize: 16,
//                         fontWeight: FontWeight.bold,
//                         color: Colors.black87,
//                       ),
//                     ),
//                   ),
//                   const SizedBox(height: 10),

//                   // 🔥 [오빠 주목!] 터치 씹힘 완벽 방지용 전용 복사 버튼 배치!
//                   if (_rawCarNumber.isNotEmpty)
//                     TextButton.icon(
//                       onPressed: () {
//                         Clipboard.setData(ClipboardData(text: _rawCarNumber));
//                         ScaffoldMessenger.of(context).showSnackBar(
//                           SnackBar(
//                             content: Text("📋 '$_rawCarNumber' 클립보드 복사 완료!"),
//                             duration: const Duration(seconds: 2),
//                             backgroundColor: Colors.teal,
//                           ),
//                         );
//                       },
//                       icon: const Icon(
//                         Icons.copy,
//                         color: Colors.teal,
//                         size: 20,
//                       ),
//                       label: const Text(
//                         "인식된 번호 복사하기",
//                         style: TextStyle(
//                           color: Colors.teal,
//                           fontWeight: FontWeight.bold,
//                           fontSize: 15,
//                         ),
//                       ),
//                       style: TextButton.styleFrom(
//                         padding: const EdgeInsets.symmetric(
//                           vertical: 10,
//                           horizontal: 20,
//                         ),
//                         backgroundColor: Colors.teal.withOpacity(0.1),
//                         shape: RoundedRectangleBorder(
//                           borderRadius: BorderRadius.circular(8),
//                         ),
//                       ),
//                     ),

//                   const SizedBox(height: 15),

//                   // 촬영 및 n8n 전송 버튼
//                   ElevatedButton.icon(
//                     onPressed: _isProcessing ? null : _takePictureAndScan,
//                     icon: _isProcessing
//                         ? const SizedBox(
//                             width: 20,
//                             height: 20,
//                             child: CircularProgressIndicator(
//                               strokeWidth: 2,
//                               color: Colors.white,
//                             ),
//                           )
//                         : const Icon(Icons.send_and_archive, size: 24),
//                     label: Text(
//                       _isProcessing ? "서버 전송 중..." : "번호판 촬영 및 n8n 전송",
//                     ),
//                     style: ElevatedButton.styleFrom(
//                       backgroundColor: Colors.teal,
//                       foregroundColor: Colors.white,
//                       minimumSize: const Size(double.infinity, 55),
//                       shape: RoundedRectangleBorder(
//                         borderRadius: BorderRadius.circular(12),
//                       ),
//                       textStyle: const TextStyle(
//                         fontSize: 17,
//                         fontWeight: FontWeight.bold,
//                       ),
//                     ),
//                   ),
//                 ],
//               ),
//             ),
//           ),
//         ],
//       ),
//     );
//   }
// }
