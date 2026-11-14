import 'package:flutter/material.dart';

import '../../../domain/models/reporte.dart';
import '../../core/dialogos.dart';
import '../../core/estado_carga.dart';
import '../../core/medidas.dart';
import '../../core/tema.dart';
import '../../detalle/widgets/detalle_screen.dart';
import '../../metricas/widgets/metricas_screen.dart';
import '../view_models/reportes_viewmodel.dart';
import 'reporte_fila.dart';
import 'reporte_item.dart';

/// La pestaña "Mis reportes".
///
/// Es StatefulWidget solo por el conjunto de categorías abiertas, que es
/// estado de interfaz puro: no le importa a nadie fuera de la pantalla.
class ReportesScreen extends StatefulWidget {
  const ReportesScreen({super.key, required this.viewModel});

  final ReportesViewModel viewModel;

  @override
  State<ReportesScreen> createState() => _ReportesScreenState();
}

class _ReportesScreenState extends State<ReportesScreen> {
  final Set<String> _abiertas = {};

  void _alExpandir(String categoria, bool abierta) {
    setState(() {
      if (abierta) {
        _abiertas.add(categoria);
      } else {
        _abiertas.remove(categoria);
      }
    });
  }

  /// La fila avisa qué eligió el usuario; el que decide es esta pantalla.
  void _alElegirAccion(Reporte reporte, AccionDeReporte accion) {
    switch (accion) {
      case AccionDeReporte.verDetalle:
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => DetalleScreen(
              idDelReporte: reporte.id,
              viewModel: widget.viewModel,
            ),
          ),
        );
      case AccionDeReporte.destacar:
        widget.viewModel.alternarDestacado(reporte.id);
        final bool marcado = widget.viewModel.estaDestacado(reporte);
        avisar(context, marcado ? 'Marcado: ${reporte.titulo}' : 'Desmarcado');
    }
  }

  void _verMetricas() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => MetricasScreen(viewModel: widget.viewModel),
      ),
    );
  }

  void _verPendientes() {
    final int pendientes = widget.viewModel.pendientes;
    avisar(
      context,
      pendientes == 0
          ? 'No tenés reportes pendientes.'
          : 'Tenés $pendientes reportes sin resolver. Te avisamos cuando '
                'el municipio los actualice.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final ReportesViewModel viewModel = widget.viewModel;

    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, _) {
        return Scaffold(
          appBar: AppBar(
            title: const Text('Mis reportes'),
            actions: [
              IconButton(
                icon: const Icon(Icons.insights_outlined),
                tooltip: 'Métricas',
                onPressed: _verMetricas,
              ),
              Padding(
                padding: const EdgeInsets.only(right: 8),
                // Badge solo dibuja el número; el que responde al toque
                // es el IconButton.
                child: Badge(
                  label: Text('${viewModel.pendientes}'),
                  child: IconButton(
                    icon: const Icon(Icons.notifications_outlined),
                    tooltip: 'Reportes sin resolver',
                    onPressed: _verPendientes,
                  ),
                ),
              ),
            ],
          ),
          // SafeArea envuelve el body del Scaffold, y el ancho máximo
          // evita que en una ventana grande cada fila se estire de punta
          // a punta y el ojo pierda el renglón.
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: anchoMaximoDeContenido,
                ),
                child: _cuerpo(viewModel),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _cuerpo(ReportesViewModel viewModel) {
    switch (viewModel.estado) {
      case EstadoCarga.cargando:
        return const Center(child: CircularProgressIndicator());

      case EstadoCarga.error:
        return _VistaError(onReintentar: viewModel.cargar);

      case EstadoCarga.exito:
        if (!viewModel.hayReportes) return const _SinReportes();

        final List<String> categorias = viewModel.categorias;

        // .builder y no ListView(children:): construye solo las
        // categorías que se ven, que es lo que conviene cuando la lista
        // puede crecer sin límite.
        return ListView.builder(
          padding: const EdgeInsets.symmetric(vertical: 8),
          itemCount: categorias.length,
          itemBuilder: (context, i) {
            final String categoria = categorias[i];
            return ReporteItem(
              categoria: categoria,
              reportes: viewModel.deCategoria(categoria),
              abierta: _abiertas.contains(categoria),
              idDestacado: viewModel.idDestacado,
              onExpansionChanged: _alExpandir,
              onAccion: _alElegirAccion,
            );
          },
        );
    }
  }
}

/// Una lista vacía sin explicación parece un error.
class _SinReportes extends StatelessWidget {
  const _SinReportes();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.assignment_outlined, size: 56, color: gris),
            SizedBox(height: 16),
            Text('Todavía no reportaste nada', style: estiloTitulo),
            SizedBox(height: 8),
            Text(
              'Cuando veas un semáforo roto o un pozo, avisanos desde el '
              'botón Reportar del mapa.',
              style: estiloSecundario,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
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
            const Text('No pudimos cargar tus reportes', style: estiloTitulo),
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
