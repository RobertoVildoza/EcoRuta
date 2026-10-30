import 'package:ecoruta/ui/core/area_mapa.dart';
import 'package:flutter_test/flutter_test.dart';

// La proyección es matemática pura: no toca Flutter ni la pantalla, así
// que se prueba como cualquier función.

void main() {
  // Un área cuadrada y redonda, para que las cuentas se lean solas.
  const area = AreaDelMapa(
    norte: -32.80,
    sur: -32.90,
    oeste: -68.90,
    este: -68.80,
  );

  /// Cuánto error de redondeo se acepta.
  ///
  /// Una división entre dos restas de números como -68.85 y -68.90 no da
  /// exactamente 0.5 en punto flotante: da 0.500000000000071. Comparar
  /// doubles con `==` es el error que vimos en Refactoring con el caso
  /// del centavo. Acá además no cambia nada: la diferencia es de
  /// millonésimas de píxel.
  const double tolerancia = 0.000001;

  test('el centro del área cae en el medio', () {
    expect(area.proporcionX(-68.85), closeTo(0.5, tolerancia));
    expect(area.proporcionY(-32.85), closeTo(0.5, tolerancia));
  });

  test('el oeste es 0 y el este es 1', () {
    // Estos dos sí son exactos: 0 dividido algo da 0, y algo dividido
    // por sí mismo da 1, sin importar el redondeo.
    expect(area.proporcionX(-68.90), 0.0);
    expect(area.proporcionX(-68.80), 1.0);
  });

  test('el norte es 0 y el sur es 1, porque en pantalla 0 es arriba', () {
    expect(area.proporcionY(-32.80), 0.0);
    expect(area.proporcionY(-32.90), 1.0);
  });

  test('un cuarto del área cae en el primer cuarto', () {
    expect(area.proporcionX(-68.875), closeTo(0.25, tolerancia));
    expect(area.proporcionY(-32.875), closeTo(0.75, tolerancia));
  });

  test('lo que queda afuera se pega al borde', () {
    // Sin esto, un punto fuera del área se dibujaría fuera de la
    // pantalla y el vecino no lo vería nunca.
    expect(area.proporcionX(-70.0), 0.0);
    expect(area.proporcionX(-60.0), 1.0);
    expect(area.proporcionY(-30.0), 0.0);
    expect(area.proporcionY(-40.0), 1.0);
  });

  test('contiene dice si la coordenada está adentro', () {
    expect(area.contiene(latitud: -32.85, longitud: -68.85), isTrue);
    expect(area.contiene(latitud: -32.95, longitud: -68.85), isFalse);
    expect(area.contiene(latitud: -32.85, longitud: -68.70), isFalse);
  });

  test('los puntos de demostración caen dentro del microcentro', () {
    // Si alguien cambia una coordenada y la manda a otra provincia, esta
    // prueba lo marca antes de que se vea en la pantalla.
    expect(
      areaDeMendoza.contiene(
        latitud: latitudCentroMendoza,
        longitud: longitudCentroMendoza,
      ),
      isTrue,
    );
  });
}
