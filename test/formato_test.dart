import 'package:ecoruta/ui/core/formato.dart';
import 'package:flutter_test/flutter_test.dart';

// Las funciones de formato son Dart puro: entra un dato, sale un texto.

void main() {
  group('antiguedadTexto', () {
    test('hasta los dos minutos el dato está en vivo', () {
      expect(antiguedadTexto(const Duration(seconds: 30)), 'En vivo');
      expect(antiguedadTexto(const Duration(minutes: 1)), 'En vivo');
    });

    test('después dice cuántos minutos pasaron', () {
      expect(
        antiguedadTexto(const Duration(minutes: 7)),
        'Actualizado hace 7 min',
      );
    });
  });

  group('fechaTexto', () {
    test('completa el día y el mes con un cero', () {
      expect(fechaTexto(DateTime(2026, 10, 6)), '06/10/2026');
      expect(fechaTexto(DateTime(2026, 1, 1)), '01/01/2026');
    });
  });

  group('demoraTexto', () {
    test('el mismo día y un solo día se dicen distinto', () {
      expect(demoraTexto(0), 'Resuelto el mismo día');
      expect(demoraTexto(1), 'Resuelto en 1 día');
      expect(demoraTexto(4), 'Resuelto en 4 días');
    });
  });

  group('diasTexto', () {
    test('un decimal y con coma', () {
      expect(diasTexto(3.5), '3,5 días');
      expect(diasTexto(2), '2,0 días');
    });
  });

  group('porcentajeTexto', () {
    test('redondea y no muestra decimales', () {
      expect(porcentajeTexto(66.6), '67%');
      expect(porcentajeTexto(0), '0%');
    });
  });

  group('mesTexto', () {
    test('traduce la clave del mes', () {
      expect(mesTexto('2026-10'), 'octubre 2026');
      expect(mesTexto('2026-01'), 'enero 2026');
    });

    test('una clave rara se devuelve tal cual, sin romper nada', () {
      expect(mesTexto('sin fecha'), 'sin fecha');
      expect(mesTexto('2026-13'), '2026-13');
    });
  });
}
