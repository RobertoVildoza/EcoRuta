import 'package:ecoruta/domain/models/metricas.dart';
import 'package:ecoruta/domain/models/reporte.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

// Las métricas son Dart puro: se prueban sin pantalla y sin esperar.

Reporte reporteResuelto({
  required String id,
  String categoria = 'Semáforo roto',
  String zona = 'Microcentro',
  required DateTime alta,
  required DateTime resolucion,
}) {
  return reporteDePrueba(
    id: id,
    categoria: categoria,
    zona: zona,
    estado: EstadoReporte.resuelto,
    fechaAlta: alta,
    fechaResolucion: resolucion,
  );
}

void main() {
  test('con la lista vacía no divide por cero', () {
    final Metricas metricas = Metricas.de([]);

    expect(metricas.total, 0);
    expect(metricas.porcentajeResuelto, 0);
    expect(metricas.promedioDeDias, isNull);
    expect(metricas.hayDatos, isFalse);
    expect(metricas.hayPromedio, isFalse);
  });

  test('cuenta el total, los resueltos y el porcentaje', () {
    final Metricas metricas = Metricas.de([
      reporteResuelto(
        id: 'a',
        alta: DateTime(2026, 10, 1),
        resolucion: DateTime(2026, 10, 6),
      ),
      reporteDePrueba(id: 'b'),
    ]);

    expect(metricas.total, 2);
    expect(metricas.resueltos, 1);
    expect(metricas.sinResolver, 1);
    expect(metricas.porcentajeResuelto, 50);
  });

  test('promedia los días hasta resolver', () {
    final Metricas metricas = Metricas.de([
      reporteResuelto(
        id: 'a',
        alta: DateTime(2026, 10, 1),
        resolucion: DateTime(2026, 10, 3),
      ),
      reporteResuelto(
        id: 'b',
        alta: DateTime(2026, 10, 1),
        resolucion: DateTime(2026, 10, 6),
      ),
    ]);

    // 2 días y 5 días.
    expect(metricas.promedioDeDias, 3.5);
  });

  test('un reporte abierto no entra en el promedio', () {
    final Metricas metricas = Metricas.de([
      reporteResuelto(
        id: 'a',
        alta: DateTime(2026, 10, 1),
        resolucion: DateTime(2026, 10, 5),
      ),
      reporteDePrueba(id: 'b', fechaAlta: DateTime(2026, 10, 1)),
    ]);

    expect(metricas.promedioDeDias, 4);
  });

  test('separa el promedio por tipo de incidente', () {
    final Metricas metricas = Metricas.de([
      reporteResuelto(
        id: 'a',
        categoria: 'Semáforo roto',
        alta: DateTime(2026, 10, 1),
        resolucion: DateTime(2026, 10, 3),
      ),
      reporteResuelto(
        id: 'b',
        categoria: 'Pozo o bache',
        alta: DateTime(2026, 10, 1),
        resolucion: DateTime(2026, 10, 7),
      ),
    ]);

    expect(metricas.promedioPorCategoria['Semáforo roto'], 2);
    expect(metricas.promedioPorCategoria['Pozo o bache'], 6);
  });

  test('agrupa por mes con la clave "2026-10"', () {
    final Metricas metricas = Metricas.de([
      reporteDePrueba(id: 'a', fechaAlta: DateTime(2026, 9, 30)),
      reporteDePrueba(id: 'b', fechaAlta: DateTime(2026, 10, 1)),
      reporteDePrueba(id: 'c', fechaAlta: DateTime(2026, 10, 20)),
    ]);

    expect(metricas.porMes, {'2026-09': 1, '2026-10': 2});
  });

  test('agrupa por zona', () {
    final Metricas metricas = Metricas.de([
      reporteDePrueba(id: 'a', zona: 'Acceso Sur'),
      reporteDePrueba(id: 'b', zona: 'Acceso Sur'),
      reporteDePrueba(id: 'c', zona: 'Microcentro'),
    ]);

    expect(metricas.porZona, {'Acceso Sur': 2, 'Microcentro': 1});
  });

  test('los mapas que entrega no se pueden modificar', () {
    final Metricas metricas = Metricas.de([reporteDePrueba()]);

    expect(() => metricas.porMes.clear(), throwsUnsupportedError);
    expect(() => metricas.porZona.clear(), throwsUnsupportedError);
  });
}
