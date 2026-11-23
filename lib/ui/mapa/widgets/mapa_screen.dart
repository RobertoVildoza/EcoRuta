import 'package:flutter/material.dart';

import '../../../data/preferencias/preferencias.dart';
import '../../../data/services/camara_service.dart';
import '../../../data/services/geocodificacion_service.dart';
import '../../../data/services/ubicacion_service.dart';
import '../../../domain/deteccion_de_parecidos.dart';
import '../../../domain/eventos.dart';
import '../../../domain/models/punto.dart';
import '../../../domain/models/reporte.dart';
import '../../core/dialogos.dart';
import '../../core/estado_carga.dart';
import '../../core/estado_vacio.dart';
import '../../core/tema.dart';
import '../../nuevo_reporte/widgets/nuevo_reporte_screen.dart';
import '../../reportes/view_models/reportes_viewmodel.dart';
import '../view_models/mapa_viewmodel.dart';
import 'mapa_real.dart';

/// La pestaña del mapa.
///
/// Solo decide qué mostrar según el estado del ViewModel: no filtra, no
/// calcula antigüedades y no sabe de dónde vienen los puntos.
class MapaScreen extends StatelessWidget {
  const MapaScreen({
    super.key,
    required this.viewModel,
    required this.reportesViewModel,
    required this.onReporteCargado,
    required this.onActualizar,
    required this.preferencias,
    required this.camara,
    required this.geocodificacion,
    required this.ubicacion,
    required this.bus,
  });

  final MapaViewModel viewModel;
  final ReportesViewModel reportesViewModel;
  final VoidCallback onReporteCargado;

  /// Dónde guardar el borrador del formulario.
  ///
  /// Viaja hasta la pantalla de nuevo reporte, que es la que lo usa.
  final Preferencias preferencias;

  /// Viaja hasta la pantalla de nuevo reporte, que es la que la usa.
  final ServicioDeCamara camara;
  final ServicioDeGeocodificacion geocodificacion;
  final ServicioDeUbicacion ubicacion;

  /// Viaja hasta la pantalla de nuevo reporte, que publica en él.
  final BusDeEventos bus;

  /// Qué hacer cuando el vecino toca "Actualizar".
  ///
  /// La pantalla no sabe cómo se actualiza: avisa, y el que decide es
  /// quien tiene el repositorio y los dos ViewModels.
  final Future<void> Function() onActualizar;

  Future<void> _abrirNuevoReporte(BuildContext context) async {
    final Reporte? nuevo = await Navigator.push<Reporte>(
      context,
      MaterialPageRoute(
        builder: (context) => NuevoReporteScreen(
          preferencias: preferencias,
          camara: camara,
          geocodificacion: geocodificacion,
          ubicacion: ubicacion,
          bus: bus,
        ),
      ),
    );
    if (nuevo == null) return; // volvió sin cargar nada

    final Parecido? parecido = await reportesViewModel.buscarParecido(nuevo);

    // Después de un await, verificar que la pantalla siga abierta.
    if (!context.mounted) return;

    if (parecido != null && !await _preguntarPorElParecido(context, parecido)) {
      return; // el vecino decidió no cargarlo
    }
    if (!context.mounted) return;

    await reportesViewModel.agregar(nuevo);

    if (!context.mounted) return;
    avisar(context, 'Reporte guardado. Se envía cuando haya señal.');
    onReporteCargado();
  }

  /// Le avisa al vecino que ya hay algo parecido y le pregunta qué
  /// hacer. Devuelve `true` si quiere cargarlo igual.
  ///
  /// El `switch` cubre los dos casos y el compilador lo exige, porque
  /// [Parecido] es una clase `sealed`.
  Future<bool> _preguntarPorElParecido(
    BuildContext context,
    Parecido parecido,
  ) {
    switch (parecido) {
      case YaLoReportaste(:final reporte):
        return confirmar(
          context,
          'Ya reportaste esto',
          'Cargaste "${reporte.categoria}" en ${reporte.direccion} y todavía '
              'está sin resolver. Volver a mandarlo no lo apura: el municipio '
              'lo va a ver dos veces.',
          'Cargarlo igual',
        );

      case LoReportoOtroVecino(:final punto):
        return confirmar(
          context,
          'Otro vecino ya lo reportó',
          'Hay un reporte de "${punto.titulo}" en esa esquina. Si sumás el '
              'tuyo, el municipio ve que le pasa a más de uno y le da más '
              'prioridad.',
          'Sumar el mío',
        );
    }
  }

  void _verPunto(BuildContext context, Punto punto) {
    final Color color = colorTipo[punto.tipo]!;

    showModalBottomSheet<void>(
      context: context,
      // La hoja no respeta la barra de navegación por sí sola.
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(iconoTipo[punto.tipo], color: color, size: 18),
                  const SizedBox(width: 6),
                  Text(
                    nombreTipo[punto.tipo]!,
                    style: TextStyle(color: color, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(punto.titulo, style: estiloTitulo),
              const SizedBox(height: 4),
              Text(punto.detalle, style: estiloSecundario),
              if (punto.programado) ...[
                const SizedBox(height: 12),
                const Text(
                  'Programado: todavía no está vigente.',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, _) {
        return Scaffold(
          appBar: AppBar(
            title: const Text('EcoRuta'),
            actions: [
              IconButton(
                icon: const Icon(Icons.refresh),
                tooltip: 'Actualizar',
                onPressed: onActualizar,
              ),
            ],
            // LinearProgressIndicator: la barra fina que avisa que se
            // está actualizando sin tapar el mapa que ya se ve.
            bottom: viewModel.estado == EstadoCarga.cargando
                ? const PreferredSize(
                    preferredSize: Size.fromHeight(4),
                    child: LinearProgressIndicator(minHeight: 4),
                  )
                : null,
          ),
          // SafeArea envuelve el body y no el Scaffold: el mapa no tiene
          // que quedar tapado por el notch ni por la barra de abajo.
          body: SafeArea(child: _cuerpo(context)),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => _abrirNuevoReporte(context),
            icon: const Icon(Icons.photo_camera_outlined),
            label: const Text('Reportar'),
          ),
        );
      },
    );
  }

  Widget _cuerpo(BuildContext context) {
    if (viewModel.estado == EstadoCarga.error) {
      // Reintentar es lo mismo que actualizar: pedir todo de nuevo.
      return _VistaError(onReintentar: onActualizar);
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: _Filtros(viewModel: viewModel),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: _Antiguedad(viewModel: viewModel),
        ),
        Expanded(
          // Sin NINGÚN punto, no con el filtro vacío: un filtro que no
          // devuelve nada es normal y los chips ya lo explican. Un mapa
          // sin puntos y uno roto se ven igual si no se dice nada.
          child: viewModel.hayPuntos
              ? MapaReal(
                  puntos: viewModel.puntosVisibles,
                  onTapPunto: (punto) => _verPunto(context, punto),
                )
              : const EstadoVacio(
                  icono: Icons.map_outlined,
                  titulo: 'No hay cortes, obras ni reportes informados',
                  texto:
                      'Cuando el municipio informe un corte o una obra, o '
                      'cuando vos cargues un reporte, lo vas a ver acá.',
                ),
        ),
      ],
    );
  }
}

// Los tres widgets que siguen son privados: son partes de esta pantalla,
// no piezas reutilizables.

class _Filtros extends StatelessWidget {
  const _Filtros({required this.viewModel});

  final MapaViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        // SegmentedButton: vigentes y programados son opciones
        // excluyentes, y así se ve que lo son.
        SegmentedButton<FiltroMapa>(
          segments: const [
            ButtonSegment(
              value: FiltroMapa.vigentes,
              label: Text('Vigentes hoy'),
              icon: Icon(Icons.warning_amber_outlined),
            ),
            ButtonSegment(
              value: FiltroMapa.programados,
              label: Text('Programados'),
              icon: Icon(Icons.event_outlined),
            ),
          ],
          selected: {viewModel.filtro},
          onSelectionChanged: (seleccion) =>
              viewModel.cambiarFiltro(seleccion.first),
        ),
        FilterChip(
          label: const Text('Reportes de vecinos'),
          selected: viewModel.verVecinos,
          onSelected: viewModel.alternarVecinos,
        ),
      ],
    );
  }
}

class _Antiguedad extends StatelessWidget {
  const _Antiguedad({required this.viewModel});

  final MapaViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(Icons.circle, size: 8, color: viewModel.enVivo ? verde : gris),
        const SizedBox(width: 6),
        Text(
          '${viewModel.antiguedad} · datos de Firestore',
          style: const TextStyle(fontSize: 12, color: gris),
        ),
      ],
    );
  }
}

class _VistaError extends StatelessWidget {
  const _VistaError({required this.onReintentar});

  final VoidCallback onReintentar;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off_outlined, size: 48, color: gris),
            const SizedBox(height: 16),
            const Text('No pudimos cargar el mapa', style: estiloTitulo),
            const SizedBox(height: 8),
            const Text(
              'Revisá tu conexión y volvé a intentar.',
              style: estiloSecundario,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: onReintentar,
              child: const Text('Reintentar'),
            ),
          ],
        ),
      ),
    );
  }
}
