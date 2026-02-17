import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:pdf/pdf.dart';
import 'package:path_provider/path_provider.dart';
import 'package:open_file/open_file.dart';
import 'package:share_plus/share_plus.dart';

void main() {
  runApp(CViewApp());
}

class CViewApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'CView',
      theme: ThemeData(
        primarySwatch: Colors.blue,
        scaffoldBackgroundColor: Colors.grey[100],
      ),
      home: WelcomeScreen(),
      debugShowCheckedModeBanner: false,
    );
  }
}

class WelcomeScreen extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        title: Text('Bienvenido a CView'),
        backgroundColor: Colors.blue[800],
      ),
      body: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("¿Qué es CView?", style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
            SizedBox(height: 12),
            Text(
              "CView es una aplicación diseñada para ayudarte a generar hojas de vida desde una foto o tu voz. "
                  "Usa inteligencia artificial (OCR y reconocimiento de voz) para extraer tus datos y crear un PDF profesional.",
              style: TextStyle(fontSize: 16),
            ),
            SizedBox(height: 32),
            Center(
              child: ElevatedButton(
                onPressed: () {
                  Navigator.push(context, MaterialPageRoute(builder: (_) => HomeScreen()));
                },
                child: Text("Comenzar"),
              ),
            )
          ],
        ),
      ),
    );
  }
}

class HomeScreen extends StatefulWidget {
  @override
  _HomeScreenState createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final ImagePicker _picker = ImagePicker();
  final SpeechToText _speech = SpeechToText();
  String _recognizedText = '';
  bool _isListening = false;
  String? name, age, email, phone, education, experience, languages;
  File? lastPdfFile;

  @override
  void initState() {
    super.initState();
    _speech.initialize();
  }

  void _startListening() async {
    setState(() {
      _recognizedText = '';
      _isListening = true;
    });
    await _speech.listen(
        listenMode: ListenMode.dictation, //
        onResult: (result) {
          setState(() {
            _recognizedText = result.recognizedWords;
          });
        });
  }

  void _stopListening() async {
    await _speech.stop();
    setState(() {
      _isListening = false;
    });
    if (_recognizedText.isNotEmpty) {
      _extractFields(_recognizedText);
      await _generatePdf();
    }
  }

  Future<void> _scanDocument() async {
    final XFile? pickedFile = await _picker.pickImage(source: ImageSource.camera);
    if (pickedFile == null) return;
    final inputImage = InputImage.fromFilePath(pickedFile.path);
    final textRecognizer = TextRecognizer(script: TextRecognitionScript.latin);
    final RecognizedText recognizedText = await textRecognizer.processImage(inputImage);
    await textRecognizer.close();
    setState(() {
      _recognizedText = recognizedText.text;
    });
    if (_recognizedText.isNotEmpty) {
      _extractFields(_recognizedText);
      await _generatePdf();
    }
  }

  void _extractFields(String text) {
    final lines = text.split(RegExp(r'\r?\n'));
    name = age = email = phone = education = experience = languages = null;
    for (int i = 0; i < lines.length; i++) {
      String line = lines[i].trim().toLowerCase();
      if (line.startsWith('nombre')) name = lines[i].split(':').last.trim();
      else if (line.startsWith('edad')) age = lines[i].split(':').last.trim();
      else if (line.contains('@') && email == null) email = lines[i].trim();
      else if (line.contains(RegExp(r'[0-9]{7,}')) && phone == null) phone = lines[i].trim();
      else if (line.contains('educación') || line.contains('formación')) education = lines[i];
      else if (line.contains('experiencia')) experience = lines[i];
      else if (line.contains('idiomas') || line.contains('idioma')) languages = lines[i];
    }
  }

  Future<void> _generatePdf() async {
    final pdf = pw.Document();
    final baseStyle = pw.TextStyle(fontSize: 12);
    pdf.addPage(
      pw.MultiPage(
        build: (pw.Context context) => [
          pw.Text('Hoja de Vida', style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold, color: PdfColors.blue800)),
          pw.SizedBox(height: 10),
          if (name != null) pw.Text('Nombre: $name', style: baseStyle),
          if (age != null) pw.Text('Edad: $age', style: baseStyle),
          if (email != null) pw.Text('Correo: $email', style: baseStyle),
          if (phone != null) pw.Text('Teléfono: $phone', style: baseStyle),
          if (languages != null) pw.Text('Idiomas: $languages', style: baseStyle),
          if (experience != null) ...[
            pw.SizedBox(height: 10),
            pw.Text('Experiencia Laboral:', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 14)),
            pw.Text(experience!, style: baseStyle),
          ],
          if (education != null) ...[
            pw.SizedBox(height: 10),
            pw.Text('Educación:', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 14)),
            pw.Text(education!, style: baseStyle),
          ]
        ],
      ),
    );

    final output = await getApplicationDocumentsDirectory();
    final file = File("${output.path}/CV_generado.pdf");
    await file.writeAsBytes(await pdf.save());
    setState(() {
      lastPdfFile = file;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('PDF generado en: ${file.path}')),
    );
  }

  void _openPdf() {
    if (lastPdfFile != null) {
      OpenFile.open(lastPdfFile!.path);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Primero debes generar un PDF.')),
      );
    }
  }

  void _sharePdf() {
    if (lastPdfFile != null) {
      Share.shareXFiles([XFile(lastPdfFile!.path)], text: 'Aquí tienes mi hoja de vida generada con CView');
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Primero debes generar un PDF.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Generador de CV - CView'),
        backgroundColor: Colors.blue[800],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            ElevatedButton.icon(
              icon: Icon(Icons.camera_alt),
              label: Text('Escanear documento'),
              onPressed: _scanDocument,
            ),
            SizedBox(height: 16),
            ElevatedButton.icon(
              icon: Icon(_isListening ? Icons.stop : Icons.mic),
              label: Text(_isListening ? 'Detener grabación' : 'Grabar por voz'),
              onPressed: _isListening ? _stopListening : _startListening,
            ),
            SizedBox(height: 16),
            ElevatedButton.icon(
              icon: Icon(Icons.picture_as_pdf),
              label: Text('Abrir PDF generado'),
              onPressed: _openPdf,
            ),
            SizedBox(height: 16),
            ElevatedButton.icon(
              icon: Icon(Icons.share),
              label: Text('Compartir PDF'),
              onPressed: _sharePdf,
            ),
            SizedBox(height: 32),
            Expanded(
              child: Container(
                padding: EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  border: Border.all(color: Colors.blueGrey),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: SingleChildScrollView(
                  child: Text(
                    _recognizedText.isNotEmpty
                        ? _recognizedText
                        : 'Aquí aparecerá el texto reconocido...',
                    style: TextStyle(fontSize: 16),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

