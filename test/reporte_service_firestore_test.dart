import 'package:ecoruta/data/services/reporte_service_firestore.dart';
import 'package:ecoruta/domain/models/reporte.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

// Solo las dos funciones puras que arman lo que se escribe y lo que se
// lee. El resto del servicio habla con Firestore y no se prueba acá.

void main() {
  group('lo que escribe el vecino', () {
    test('no manda lo que decide el municipio', () {
      final datos = ReporteServiceFirestore.datosDelVecino(
        reporteDePrueba(
          estado: EstadoReporte.pendiente,
          numero: '1042',
          fechaResolucion: DateTime(2026, 10, 30),
        ).aJson(),
      );

      // Con `merge`, lo que se manda se pisa: reenviar un reporte que el
      // municipio ya movió le devolvería el estado.
      expect(datos.containsKey('estado'), isFalse);
      expect(datos.containsKey('numero'), isFalse);
      expect(datos.containsKey('fecha_resolucion'), isFalse);
    });

    test('sí manda los campos del vecino', () {
      final datos = ReporteServiceFirestore.datosDelVecino(
        reporteDePrueba(id: 'r9').aJson(),
      );

      expect(datos['id'], 'r9');
      expect(datos['titulo'], 'Un problema');
      expect(datos['zona'], 'Microcentro');
    });
  });

  group('lo que se lee de un documento', () {
    test('uno recién creado, sin estado ni número, queda recibido', () {
      final datos = ReporteServiceFirestore.conLosDatosDelMunicipio(
        reporteDePrueba().aJson()
          ..remove('estado')
          ..remove('numero'),
        'r1',
      );

      final reporte = Reporte.desdeJson(datos);

      expect(reporte.estado, EstadoReporte.recibido);
      expect(reporte.numero, sinNumero);
    });

    test('lo que puso el municipio no se pisa con los valores por '
        'defecto', () {
      final datos = ReporteServiceFirestore.conLosDatosDelMunicipio(
        reporteDePrueba(estado: EstadoReporte.derivado, numero: '1042').aJson(),
        'r1',
      );

      final reporte = Reporte.desdeJson(datos);

      expect(reporte.estado, EstadoReporte.derivado);
      expect(reporte.numero, '1042');
    });

    test('el id del documento manda sobre el del contenido', () {
      final datos = ReporteServiceFirestore.conLosDatosDelMunicipio(
        reporteDePrueba(id: 'otro').aJson(),
        'r1',
      );

      expect(datos['id'], 'r1');
    });
  });
}
