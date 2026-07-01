import 'dart:convert';
import 'dart:io';

void main() {
  print('Cargando archivos...');

  // 1. Leer los archivos JSON originales
  final lorcanaFile = File('lorcana.json');
  final preciosFile = File('preciosSet1.json');

  if (!lorcanaFile.existsSync() || !preciosFile.existsSync()) {
    print('Error: Asegúrate de que lorcana.json y preciosSet1.json están en la carpeta.');
    return;
  }

  List<dynamic> lorcanaData = jsonDecode(lorcanaFile.readAsStringSync());
  List<dynamic> preciosData = jsonDecode(preciosFile.readAsStringSync());

  // 2. Crear un \"Diccionario\" de precios para buscar súper rápido
  // La clave será "Set_Numero" (Ejemplo: "1_45")
  Map<String, dynamic> mapaDePrecios = {};

  for (var precioObj in preciosData) {
    String setCode = precioObj['set']['code'].toString();
    String cardNum = precioObj['collector_number'].toString();

    // Guardamos el bloque de "prices" (usd, usd_foil) bajo su clave única
    mapaDePrecios["${setCode}_${cardNum}"] = precioObj['prices'];
  }

  // 3. Recorrer el catálogo de Lorcana y añadir los precios
  int cartasActualizadas = 0;

  for (var carta in lorcanaData) {
    String setNum = carta['Set_Num'].toString();
    String cardNum = carta['Card_Num'].toString();
    String claveBusqueda = "${setNum}_${cardNum}";

    // Si encontramos el precio de ese Set y ese Número, se lo inyectamos a la carta
    if (mapaDePrecios.containsKey(claveBusqueda)) {
      carta['Prices'] = mapaDePrecios[claveBusqueda];
      cartasActualizadas++;
    } else {
      // Si la carta es de otro set o no tiene precio, lo dejamos vacío para que no dé error
      carta['Prices'] = {"usd": null, "usd_foil": null};
    }
  }

  // 4. Guardar el resultado en un nuevo archivo
  final outputFile = File('lorcana_actualizado.json');

  // Usamos JsonEncoder.withIndent para que el archivo quede bonito y legible
  outputFile.writeAsStringSync(JsonEncoder.withIndent('  ').convert(lorcanaData));

  print('¡Éxito! Se han actualizado los precios de $cartasActualizadas cartas.');
  print('Se ha creado el archivo "lorcana_actualizado.json".');
}