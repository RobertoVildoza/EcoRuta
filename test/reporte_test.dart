import 'dart:typed_data';

import 'package:ecoruta/domain/models/reporte.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

// El modelo es Dart puro, así que se prueba sin levantar ninguna
// pantalla y sin esperar a nadie.

void main() {
  group('Reporte', () {
    test('un reporte resuelto no cuenta como pendiente', () {
      final reporte = reporteDePrueba(estado: EstadoReporte.resuelto);

      expect(reporte.estaResuelto, isTrue);
      expect(reporte.estaPendiente, isFalse);
    });

    test('un reporte dado de baja no cuenta como pendiente', () {
      final reporte = reporteDePrueba(motivoBaja: 'duplicado');

      expect(reporte.dadoDeBaja, isTrue);
      expect(reporte.estaPendiente, isFalse);
    });

    test('mientras sigue abierto no hay días hasta resolver', () {
      expect(reporteDePrueba().diasHastaResolver, isNull);
    });

    test('calcula los días entre el alta y la resolución', () {
      final reporte = reporteDePrueba(
        fechaAlta: DateTime(2026, 10, 1),
        fechaResolucion: DateTime(2026, 10, 8),
      );

      expect(reporte.diasHastaResolver, 7);
    });

    test('copiarCon conserva lo que no se le pasa', () {
      final original = reporteDePrueba(zona: 'Acceso Sur');
      final copia = original.copiarCon(estado: EstadoReporte.resuelto);

      expect(copia.estado, EstadoReporte.resuelto);
      expect(copia.zona, 'Acceso Sur');
      expect(copia.fechaAlta, original.fechaAlta);
      expect(copia.id, original.id);
    });

    test('desdeJson arma el reporte con sus fechas', () {
      final reporte = Reporte.desdeJson(const {
        'id': 'r9',
        'titulo': 'Pozo',
        'direccion': 'Mitre 100',
        'categoria': 'Pozo o bache',
        'estado': 'resuelto',
        'numero': '1234',
        'fecha_alta': '2026-09-01T10:00:00',
        'fecha_resolucion': '2026-09-11T10:00:00',
        'zona': 'Acceso Este',
      });

      expect(reporte.estado, EstadoReporte.resuelto);
      expect(reporte.zona, 'Acceso Este');
      expect(reporte.diasHastaResolver, 10);
      expect(reporte.descripcion, '');
      expect(reporte.dadoDeBaja, isFalse);
    });

    test('aJson es la inversa de desdeJson', () {
      final original = reporteDePrueba(
        estado: EstadoReporte.resuelto,
        fechaResolucion: DateTime(2026, 10, 11, 9, 30),
        latitud: -32.89,
        longitud: -68.84,
        motivoBaja: 'Duplicado',
      );

      final vuelta = Reporte.desdeJson(original.aJson());

      expect(vuelta.id, original.id);
      expect(vuelta.estado, original.estado);
      expect(vuelta.fechaAlta, original.fechaAlta);
      expect(vuelta.fechaResolucion, original.fechaResolucion);
      expect(vuelta.latitud, original.latitud);
      expect(vuelta.longitud, original.longitud);
      expect(vuelta.motivoBaja, original.motivoBaja);
      expect(vuelta.zona, original.zona);
    });

    test('aJson no incluye la foto', () {
      final reporte = reporteDePrueba(foto: Uint8List.fromList([1, 2, 3]));

      expect(reporte.aJson().containsKey('foto'), isFalse);
    });

    test('desdeJson acepta que no haya fecha de resolución', () {
      final reporte = Reporte.desdeJson(const {
        'id': 'r9',
        'titulo': 'Pozo',
        'direccion': 'Mitre 100',
        'categoria': 'Pozo o bache',
        'estado': 'pendiente',
        'numero': sinNumero,
        'fecha_alta': '2026-10-06T20:05:00',
        'fecha_resolucion': null,
        'zona': 'Microcentro',
      });

      expect(reporte.fechaResolucion, isNull);
      expect(reporte.diasHastaResolver, isNull);
    });
  });

  group('ubicación', () {
    test('sin coordenadas, tieneUbicacion es falso', () {
      // Es el caso de hoy: sin GPS la dirección se escribe a mano.
      expect(reporteDePrueba().tieneUbicacion, isFalse);
    });

    test('con las dos coordenadas, tieneUbicacion es verdadero', () {
      final reporte = reporteDePrueba(latitud: -32.89, longitud: -68.84);

      expect(reporte.tieneUbicacion, isTrue);
    });

    test('la ubicación sobrevive a copiarCon', () {
      final reporte = reporteDePrueba(latitud: -32.89, longitud: -68.84);

      final resuelto = reporte.copiarCon(estado: EstadoReporte.resuelto);

      expect(resuelto.latitud, -32.89);
      expect(resuelto.longitud, -68.84);
    });

    test('el servidor puede mandar un reporte sin coordenadas', () {
      final reporte = Reporte.desdeJson(const {
        'id': 'r1',
        'titulo': 'Pozo',
        'direccion': 'Mitre 100',
        'categoria': 'Pozo o bache',
        'estado': 'recibido',
        'numero': '1000',
        'fecha_alta': '2026-10-01T10:00:00',
        'zona': 'Microcentro',
      });

      expect(reporte.latitud, isNull);
      expect(reporte.tieneUbicacion, isFalse);
    });
  });
}
