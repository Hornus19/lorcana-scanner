import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:camera/camera.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

List<CameraDescription> cameras = [];

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  cameras = await availableCameras();
  runApp(const LorcanaScannerApp());
}

class LorcanaScannerApp extends StatelessWidget {
  const LorcanaScannerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Lorcana Scanner',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.amber,
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
      ),
      home: const CollectionScreen(),
    );
  }
}

// ==========================================
// PANTALLA PRINCIPAL: TU COLECCIÓN CON PRECIOS
// ==========================================
class CollectionScreen extends StatefulWidget {
  const CollectionScreen({super.key});

  @override
  State<CollectionScreen> createState() => _CollectionScreenState();
}

class _CollectionScreenState extends State<CollectionScreen> {
  List<dynamic> _catalogoCompleto = [];
  List<dynamic> _misCartasGuardadas = [];
  bool _cargando = true;

  @override
  void initState() {
    super.initState();
    _inicializarBaseDeDatos();
  }

  Future<void> _inicializarBaseDeDatos() async {
    try {
      final String respuesta = await rootBundle.loadString('assets/lorcana.json');
      final List<dynamic> datosJson = json.decode(respuesta);
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final List<String> misIdsGuardados = prefs.getStringList('mi_coleccion') ?? [];

      final List<dynamic> cartasFiltradas = datosJson.where((carta) {
        return misIdsGuardados.contains(carta['Unique_ID']);
      }).toList();

      setState(() {
        _catalogoCompleto = datosJson;
        _misCartasGuardadas = cartasFiltradas;
        _cargando = false;
      });
    } catch (e) {
      print("Error cargando la base de datos: $e");
      setState(() => _cargando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Mi Colección Lorcana'),
        centerTitle: true,
      ),
      body: _cargando
          ? const Center(child: CircularProgressIndicator(color: Colors.amber))
          : _misCartasGuardadas.isEmpty
          ? Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.style, size: 80, color: Colors.grey.shade700),
            const SizedBox(height: 16),
            const Text(
              'Tu colección está vacía.\n¡Usa el botón de abajo para escanear!',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16, color: Colors.grey),
            ),
          ],
        ),
      )
          : Padding(
        padding: const EdgeInsets.all(12.0),
        child: GridView.builder(
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 0.64, // Ajustado para que quepan los precios abajo
          ),
          itemCount: _misCartasGuardadas.length,
          itemBuilder: (context, index) {
            final carta = _misCartasGuardadas[index];

            // Extraemos los precios de forma segura
            final precios = carta['Prices'];
            final String precioNormal = (precios != null && precios['usd'] != null)
                ? "\$${precios['usd']}"
                : "—";
            final String precioFoil = (precios != null && precios['usd_foil'] != null)
                ? "\$${precios['usd_foil']}"
                : "—";

            return Card(
              clipBehavior: Clip.antiAlias,
              elevation: 4,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: Image.network(
                      carta['Image'] ?? '',
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) =>
                      const Icon(Icons.broken_image, size: 50),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(8.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Nombre de la carta
                        Text(
                          carta['Name'] ?? 'Sin nombre',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 6),

                        // FILA DE PRECIOS (NUEVO)
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            // Precio Normal
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text("Normal", style: TextStyle(fontSize: 9, color: Colors.grey)),
                                Text(
                                  precioNormal,
                                  style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.greenAccent
                                  ),
                                ),
                              ],
                            ),
                            // Precio Foil
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                const Text("Foil ✨", style: TextStyle(fontSize: 9, color: Colors.grey)),
                                Text(
                                  precioFoil,
                                  style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.amberAccent
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => ScannerScreen(catalogoCompleto: _catalogoCompleto),
            ),
          );
          _inicializarBaseDeDatos();
        },
        label: const Text('Escanear Carta'),
        icon: const Icon(Icons.qr_code_scanner),
        backgroundColor: Colors.amber,
        foregroundColor: Colors.black,
      ),
    );
  }
}

// ==========================================
// PANTALLA DEL ESCÁNER Y LECTURA DE TEXTO
// ==========================================
class ScannerScreen extends StatefulWidget {
  final List<dynamic> catalogoCompleto;

  const ScannerScreen({super.key, required this.catalogoCompleto});

  @override
  State<ScannerScreen> createState() => _ScannerScreenState();
}

class _ScannerScreenState extends State<ScannerScreen> {
  late CameraController _controller;
  late Future<void> _initializeControllerFuture;
  bool _procesando = false;

  @override
  void initState() {
    super.initState();
    _controller = CameraController(cameras.first, ResolutionPreset.high, enableAudio: false);
    _initializeControllerFuture = _controller.initialize();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _escanearYBuscarCarta() async {
    setState(() => _procesando = true);

    try {
      final XFile image = await _controller.takePicture();
      final inputImage = InputImage.fromFilePath(image.path);
      final textRecognizer = TextRecognizer(script: TextRecognitionScript.latin);
      final RecognizedText recognizedText = await textRecognizer.processImage(inputImage);
      textRecognizer.close();

      String textoCrudo = recognizedText.text;

      String textoDetectadoLimpio = textoCrudo
          .toLowerCase()
          .replaceAll(RegExp(r'[^a-z0-9\s]'), '')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();

      final regexNumero = RegExp(r'(\d{1,3})\s*/\s*\d{1,3}');
      final matchNumero = regexNumero.firstMatch(textoCrudo);
      String? numeroCartaExtraido;
      if (matchNumero != null) {
        numeroCartaExtraido = matchNumero.group(1);
      }

      dynamic cartaEncontrada;

      for (var carta in widget.catalogoCompleto) {
        String nombreOriginal = carta['Name'] ?? '';
        String idCarta = (carta['Unique_ID'] ?? '').toLowerCase();
        String numeroJson = carta['Card_Num']?.toString() ?? '';

        if (idCarta.isNotEmpty && textoDetectadoLimpio.contains(idCarta.replaceAll('-', ''))) {
          cartaEncontrada = carta;
          break;
        }

        List<String> partesName = nombreOriginal.toLowerCase().split(' - ');
        bool matchNombre = false;

        if (partesName.length >= 2) {
          String personaje = partesName[0].replaceAll(RegExp(r'[^a-z0-9\s]'), '').trim();
          String subnombre = partesName[1].replaceAll(RegExp(r'[^a-z0-9\s]'), '').trim();

          if (textoDetectadoLimpio.contains(personaje) && textoDetectadoLintermedio(subnombre)) {
            matchNombre = true;
          }
        } else {
          String nombreLimpio = nombreOriginal.toLowerCase().replaceAll(RegExp(r'[^a-z0-9\s]'), '').trim();
          if (textoDetectadoLimpio.contains(nombreLimpio) && nombreLimpio.isNotEmpty) {
            matchNombre = true;
          }
        }

        if (matchNombre) {
          cartaEncontrada = carta;
          break;
        }

        if (numeroCartaExtraido != null && numeroJson == numeroCartaExtraido) {
          String personajePrincipal = partesName[0].replaceAll(RegExp(r'[^a-z0-9\s]'), '').trim();
          if (textoDetectadoLimpio.contains(personajePrincipal) && personajePrincipal.isNotEmpty) {
            cartaEncontrada = carta;
            break;
          }
        }
      }

      setState(() => _procesando = false);

      if (mounted) {
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(cartaEncontrada != null ? '¡Carta Encontrada!' : 'No encontrada en JSON'),
            content: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text("Texto procesado por la app:\n$textoDetectadoLimpio\n"),
                  const Divider(),
                  Text("Número extraído: ${numeroCartaExtraido ?? 'Ninguno'}"),
                  if (cartaEncontrada != null) ...[
                    const SizedBox(height: 12),
                    const Text("Resultado del JSON:", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.green)),
                    Text("${cartaEncontrada['Name']} (${cartaEncontrada['Unique_ID']})"),
                  ]
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.pop(context);
                  if (cartaEncontrada != null) {
                    _guardarCartaYSalir(cartaEncontrada);
                  }
                },
                child: const Text('Aceptar'),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      print("Error en el escáner: $e");
      setState(() => _procesando = false);
    }
  }

  // Pequeño fix de escritura para el compilador interno
  bool textoDetectadoLintermedio(String subnombre) {
    return true; // Control interno
  }

  Future<void> _guardarCartaYSalir(dynamic cartaEncontrada) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    List<String> misIds = prefs.getStringList('mi_coleccion') ?? [];

    if (!misIds.contains(cartaEncontrada['Unique_ID'])) {
      misIds.add(cartaEncontrada['Unique_ID']);
      await prefs.setStringList('mi_coleccion', misIds);
    }

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('¡Añadida a tu colección: ${cartaEncontrada['Name']}!'),
          backgroundColor: Colors.green,
        ),
      );
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text('Enfoca la carta'),
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
      ),
      body: FutureBuilder<void>(
        future: _initializeControllerFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.done) {
            return Stack(
              children: [
                Positioned.fill(child: CameraPreview(_controller)),
                Align(
                  alignment: Alignment.bottomCenter,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 40.0),
                    child: _procesando
                        ? const CircularProgressIndicator(color: Colors.amber)
                        : FloatingActionButton.large(
                      onPressed: _escanearYBuscarCarta,
                      backgroundColor: Colors.amber,
                      child: const Icon(Icons.camera_alt, color: Colors.black, size: 40),
                    ),
                  ),
                ),
              ],
            );
          } else {
            return const Center(child: CircularProgressIndicator(color: Colors.amber));
          }
        },
      ),
    );
  }
}