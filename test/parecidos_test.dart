import 'package:ecoruta/domain/deteccion_de_parecidos.dart';
import 'package:ecoruta/domain/models/punto.dart';
import 'package:ecoruta/domain/models/reporte.dart';
import 'package:ecoruta/ui/reportes/view_models/reportes_viewmodel.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

// El detector es Dart puro: recibe las listas y contesta. Por eso se
// prueba sin base, sin red y sin pantalla.

void main() {
  const detector = DetectorDeParecidos();
  final DateTime ahora = DateTime(2026, 11, 1, 18);

  /// Un reporte en una esquina del microcentro.
  Reporte enLaEsquina({
    String id = 'nuevo',
    String categoria = 'Pozo o bache',
    double latitud = -32.8900,
    double longitud = -68.8450,
    DateTime? fechaAlta,
    EstadoReporte estado = EstadoReporte.pendiente,
  }) {
    return reporteDePrueba(
      id: id,
      categoria: categoria,
      estado: estado,
      latitud: latitud,
      longitud: longitud,
      fechaAlta: fechaAlta ?? ahora,
    );
  }

  group('lo que ya reportó el propio vecino', () {
    test('el mismo tipo, en la misma esquina y recién, es parecido', () {
      final parecido = detector.buscar(
        nuevo: enLaEsquina(),
        propios: [
          enLaEsquina(
            id: 'viejo',
            fechaAlta: ahora.subtract(const Duration(hours: 2)),
          ),
        ],
        puntos: const [],
        ahora: ahora,
      );

      expect(parecido, isA<YaLoReportaste>());
      expect((parecido! as YaLoReportaste).reporte.id, 'viejo');
    });

    test('pasado el enfriamiento, vuelve a tener sentido reportarlo', () {
      final parecido = detector.buscar(
        nuevo: enLaEsquina(),
        propios: [
          enLaEsquina(
            id: 'viejo',
            fechaAlta: ahora.subtract(const Duration(hours: 20)),
          ),
        ],
        puntos: const [],
        ahora: ahora,
      );

      expect(parecido, isNull);
    });

    test('otro tipo de problema en la misma esquina no es parecido', () {
      // Que haya un pozo no impide avisar que además el semáforo no anda.
      final parecido = detector.buscar(
        nuevo: enLaEsquina(categoria: 'Semáforo roto'),
        propios: [enLaEsquina(id: 'viejo')],
        puntos: const [],
        ahora: ahora,
      );

      expect(parecido, isNull);
    });

    test('el mismo tipo a diez cuadras no es parecido', () {
      final parecido = detector.buscar(
        nuevo: enLaEsquina(),
        propios: [enLaEsquina(id: 'viejo', latitud: -32.8990)],
        puntos: const [],
        ahora: ahora,
      );

      expect(parecido, isNull);
    });

    test('un reporte ya resuelto no bloquea uno nuevo', () {
      // Si el pozo volvió a aparecer, el vecino tiene que poder avisar.
      final parecido = detector.buscar(
        nuevo: enLaEsquina(),
        propios: [enLaEsquina(id: 'viejo', estado: EstadoReporte.resuelto)],
        puntos: const [],
        ahora: ahora,
      );

      expect(parecido, isNull);
    });

    test('sin ubicación no se compara nada', () {
      // Dos direcciones escritas a mano no se pueden comparar en serio.
      // Mientras no haya GPS, la app no molesta con avisos que no puede
      // sostener.
      final parecido = detector.buscar(
        nuevo: reporteDePrueba(id: 'nuevo', categoria: 'Pozo o bache'),
        propios: [enLaEsquina(id: 'viejo')],
        puntos: const [],
        ahora: ahora,
      );

      expect(parecido, isNull);
    });
  });

  group('lo que reportó otro vecino', () {
    const Punto puntoDeVecino = Punto(
      tipo: TipoPunto.vecino,
      titulo: 'Pozo o bache',
      detalle: 'hace 1 h',
      latitud: -32.8902,
      longitud: -68.8451,
    );

    test('un punto de vecino cerca y del mismo tipo es parecido', () {
      final parecido = detector.buscar(
        nuevo: enLaEsquina(),
        propios: const [],
        puntos: const [puntoDeVecino],
        ahora: ahora,
      );

      expect(parecido, isA<LoReportoOtroVecino>());
    });

    test('un corte del municipio no es un duplicado de nada', () {
      final parecido = detector.buscar(
        nuevo: enLaEsquina(),
        propios: const [],
        puntos: const [
          Punto(
            tipo: TipoPunto.corte,
            titulo: 'Pozo o bache',
            detalle: '',
            latitud: -32.8900,
            longitud: -68.8450,
          ),
        ],
        ahora: ahora,
      );

      expect(parecido, isNull);
    });

    test('lo propio gana: es la respuesta más específica', () {
      final parecido = detector.buscar(
        nuevo: enLaEsquina(),
        propios: [enLaEsquina(id: 'viejo')],
        puntos: const [puntoDeVecino],
        ahora: ahora,
      );

      expect(parecido, isA<YaLoReportaste>());
    });
  });

  group('desde el ViewModel', () {
    test('avisa cuando el vecino repite su propio reporte', () async {
      final vm = ReportesViewModel(
        repositorio: RepositorioFalso(
          reportes: [
            reporteDePrueba(
              id: 'viejo',
              categoria: 'Pozo o bache',
              estado: EstadoReporte.recibido,
              latitud: -32.8900,
              longitud: -68.8450,
              fechaAlta: DateTime(2026, 11, 1, 17),
            ),
          ],
        ),
        reloj: RelojFijo(DateTime(2026, 11, 1, 18)),
      );
      await vm.cargar();

      final parecido = await vm.buscarParecido(
        reporteDePrueba(
          id: 'nuevo',
          categoria: 'Pozo o bache',
          latitud: -32.8900,
          longitud: -68.8450,
          fechaAlta: DateTime(2026, 11, 1, 18),
        ),
      );

      expect(parecido, isA<YaLoReportaste>());

      vm.dispose();
    });

    test('si no hay nada parecido, deja cargar', () async {
      final vm = ReportesViewModel(
        repositorio: RepositorioFalso(reportes: []),
        reloj: RelojFijo(DateTime(2026, 11, 1, 18)),
      );
      await vm.cargar();

      final parecido = await vm.buscarParecido(
        reporteDePrueba(id: 'nuevo', latitud: -32.8900, longitud: -68.8450),
      );

      expect(parecido, isNull);

      vm.dispose();
    });

    test('si el repositorio falla, no frena la carga', () async {
      // Sin los puntos del mapa igual se revisan los reportes propios, y
      // una falla de red no es razón para no dejar reportar.
      final vm = ReportesViewModel(
        repositorio: RepositorioFalso(falla: true),
        reloj: RelojFijo(DateTime(2026, 11, 1, 18)),
      );

      final parecido = await vm.buscarParecido(
        reporteDePrueba(id: 'nuevo', latitud: -32.8900, longitud: -68.8450),
      );

      expect(parecido, isNull);

      vm.dispose();
    });
  });
}
