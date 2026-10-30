import 'package:ecoruta/domain/distancia.dart';
import 'package:flutter_test/flutter_test.dart';

// La distancia es una función pura: entra números, sale un número.

void main() {
  test('el mismo punto está a cero metros', () {
    expect(
      distanciaEnMetros(
        latitud1: -32.89,
        longitud1: -68.84,
        latitud2: -32.89,
        longitud2: -68.84,
      ),
      0,
    );
  });

  test('un grado de latitud son unos 111 km', () {
    final double metros = distanciaEnMetros(
      latitud1: -32.00,
      longitud1: -68.84,
      latitud2: -33.00,
      longitud2: -68.84,
    );

    expect(metros, closeTo(111320, 1));
  });

  test('en Mendoza, un grado de longitud mide menos que uno de latitud', () {
    // Los meridianos se juntan hacia los polos. Sin esa corrección, un
    // punto al este parecería estar más lejos de lo que está.
    final double haciaElEste = distanciaEnMetros(
      latitud1: -32.89,
      longitud1: -68.00,
      latitud2: -32.89,
      longitud2: -69.00,
    );

    expect(haciaElEste, lessThan(111320));
    expect(haciaElEste, closeTo(93500, 500));
  });

  test('una cuadra da alrededor de cien metros', () {
    // Una cuadra de Mendoza son unos 0.0009 grados de latitud.
    final double metros = distanciaEnMetros(
      latitud1: -32.8900,
      longitud1: -68.8450,
      latitud2: -32.8909,
      longitud2: -68.8450,
    );

    expect(metros, closeTo(100, 5));
  });

  test('la distancia es la misma en los dos sentidos', () {
    final double ida = distanciaEnMetros(
      latitud1: -32.8900,
      longitud1: -68.8450,
      latitud2: -32.8920,
      longitud2: -68.8470,
    );
    final double vuelta = distanciaEnMetros(
      latitud1: -32.8920,
      longitud1: -68.8470,
      latitud2: -32.8900,
      longitud2: -68.8450,
    );

    // No es exactamente igual: la corrección de longitud usa la latitud
    // del primer punto. A estas distancias la diferencia es de
    // milímetros, y por eso va closeTo y no ==.
    expect(ida, closeTo(vuelta, 0.01));
  });
}
