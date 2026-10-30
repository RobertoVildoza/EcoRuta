import 'package:flutter/material.dart';

import '../../domain/models/punto.dart';
import '../../domain/models/reporte.dart';

// Todo lo visual compartido: colores, estilos y el tema de la app.
//
// Los colores y los íconos de cada estado viven acá y no en el modelo,
// porque Color e IconData son de Flutter. Así el modelo queda como Dart
// puro y se puede probar sin levantar una pantalla.
//
// Paleta provisoria: la definitiva llega con el manual de identidad de
// la Secretaría de Comunicación.

const Color verde = Color(0xFF2E7D32);
const Color verdeBoton = Color(0xFF1B6B3A);
const Color verdeClaro = Color(0xFFA8F0BF);
const Color fondo = Color(0xFFFBFDF7);
const Color borde = Color(0xFFC1C9BE);
const Color textoOscuro = Color(0xFF1A1C19);
const Color gris = Color(0xFF414942);
const Color grisFoto = Color(0xFFE6EBE2);

/// Fondo de un reporte marcado. Se llama "fondo" para no chocar con el
/// parámetro `destacado` de las filas.
const Color destacadoFondo = Color(0xFFFFF3CD);
const Color rojo = Color(0xFFBA1A1A);
const Color rojoSuave = Color(0xFFFFDAD6);
const Color azul = Color(0xFF1565C0);
const Color naranja = Color(0xFFE65100);
const Color ocre = Color(0xFFB26A00);
const Color violeta = Color(0xFF54157B);

/// Estilos de texto que se repiten en varias pantallas.
const TextStyle estiloTitulo = TextStyle(
  fontSize: 22,
  fontWeight: FontWeight.w600,
  color: textoOscuro,
);

const TextStyle estiloSecundario = TextStyle(
  fontSize: 14,
  color: gris,
  height: 1.4,
);

// ---------------------------------------------------------------------
// Cómo se ve cada estado de un reporte
// ---------------------------------------------------------------------

const Map<EstadoReporte, String> nombreEstado = {
  EstadoReporte.pendiente: 'Pendiente de envío',
  EstadoReporte.recibido: 'Recibido',
  EstadoReporte.enRevision: 'En revisión',
  EstadoReporte.derivado: 'Derivado al área',
  EstadoReporte.resuelto: 'Resuelto',
};

const Map<EstadoReporte, Color> colorEstado = {
  EstadoReporte.pendiente: gris,
  EstadoReporte.recibido: azul,
  EstadoReporte.enRevision: naranja,
  EstadoReporte.derivado: ocre,
  EstadoReporte.resuelto: verde,
};

const Map<EstadoReporte, IconData> iconoEstado = {
  EstadoReporte.pendiente: Icons.cloud_upload_outlined,
  EstadoReporte.recibido: Icons.inbox_outlined,
  EstadoReporte.enRevision: Icons.search,
  EstadoReporte.derivado: Icons.forward_to_inbox,
  EstadoReporte.resuelto: Icons.check_circle_outline,
};

const Map<EstadoReporte, String> detalleEstado = {
  EstadoReporte.pendiente: 'Está en la cola de envío, esperando señal',
  EstadoReporte.recibido: 'El municipio lo recibió y le asignó un número',
  EstadoReporte.enRevision: 'Están verificando el reporte',
  EstadoReporte.derivado: 'Lo pasaron al área que lo resuelve',
  EstadoReporte.resuelto: 'El municipio lo dio por resuelto',
};

// ---------------------------------------------------------------------
// Cómo se ve cada punto del mapa
// ---------------------------------------------------------------------

const Map<TipoPunto, String> nombreTipo = {
  TipoPunto.corte: 'Corte',
  TipoPunto.obra: 'Obra',
  TipoPunto.vecino: 'Reporte de vecino',
};

const Map<TipoPunto, Color> colorTipo = {
  TipoPunto.corte: violeta,
  TipoPunto.obra: naranja,
  TipoPunto.vecino: azul,
};

const Map<TipoPunto, IconData> iconoTipo = {
  TipoPunto.corte: Icons.block,
  TipoPunto.obra: Icons.construction,
  TipoPunto.vecino: Icons.campaign_outlined,
};

/// El tema de toda la app. Se define una vez y lo heredan las pantallas.
ThemeData temaEcoRuta() {
  return ThemeData(
    useMaterial3: true,
    colorSchemeSeed: verde,
    scaffoldBackgroundColor: fondo,
    appBarTheme: const AppBarTheme(
      backgroundColor: fondo,
      foregroundColor: textoOscuro,
      elevation: 0,
    ),
    // Botones altos: el vecino usa la app con una mano, en la calle.
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: verdeBoton,
        foregroundColor: Colors.white,
        minimumSize: const Size.fromHeight(52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
      ),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: verdeBoton,
      foregroundColor: Colors.white,
    ),
    chipTheme: const ChipThemeData(
      backgroundColor: Colors.white,
      selectedColor: verdeClaro,
      side: BorderSide(color: borde),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
    ),
    navigationBarTheme: const NavigationBarThemeData(
      backgroundColor: fondo,
      indicatorColor: verdeClaro,
    ),
  );
}
