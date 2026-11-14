import 'package:flutter/material.dart';

import '../../../domain/models/reporte.dart';
import '../../core/formato.dart';
import '../../core/foto_no_disponible.dart';
import '../../core/tema.dart';
import '../../reportes/view_models/reportes_viewmodel.dart';
import '../../reportes/widgets/chip_estado.dart';

/// El detalle de un reporte, con su línea de seguimiento.
///
/// Recibe el id y el ViewModel, y no un `Reporte`: un Reporte por
/// constructor es una copia congelada, y la versión que cambia cuando el
/// municipio mueve el caso vive en el ViewModel.
class DetalleScreen extends StatelessWidget {
  const DetalleScreen({
    super.key,
    required this.idDelReporte,
    required this.viewModel,
  });

  final String idDelReporte;
  final ReportesViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, _) {
        final Reporte? reporte = viewModel.reporteActual(idDelReporte);

        // El reporte puede salir de la lista con el detalle abierto, por
        // ejemplo al vaciar los reportes desde Ajustes.
        if (reporte == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Reporte')),
            body: const Center(child: Text('Este reporte ya no está.')),
          );
        }
        return _Detalle(reporte: reporte);
      },
    );
  }
}

class _Detalle extends StatelessWidget {
  const _Detalle({required this.reporte});

  final Reporte reporte;

  String get _titulo =>
      reporte.numero == sinNumero ? 'Reporte' : 'Reporte N.° ${reporte.numero}';

  @override
  Widget build(BuildContext context) {
    final int? dias = reporte.diasHastaResolver;

    return Scaffold(
      appBar: AppBar(title: Text(_titulo)),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Encabezado(reporte: reporte),
              if (reporte.dadoDeBaja) _AvisoDeBaja(motivo: reporte.motivoBaja),
              if (reporte.descripcion.isNotEmpty) ...[
                const SizedBox(height: 18),
                Text(
                  '"${reporte.descripcion}"',
                  style: const TextStyle(fontSize: 15, height: 1.4),
                ),
              ],
              const SizedBox(height: 18),
              _Fechas(reporte: reporte, dias: dias),
              const SizedBox(height: 20),
              const Divider(color: borde),
              const SizedBox(height: 12),
              const Text(
                'Seguimiento',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 12),
              // .index es la posición en el enum: así se sabe qué pasos ya
              // ocurrieron y cuáles faltan.
              for (final EstadoReporte estado in EstadoReporte.values)
                _PasoSeguimiento(
                  estado: estado,
                  cumplido: estado.index <= reporte.estado.index,
                  actual: estado == reporte.estado,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Encabezado extends StatelessWidget {
  const _Encabezado({required this.reporte});

  final Reporte reporte;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Stack(
        children: [
          SizedBox(
            height: 190,
            width: double.infinity,
            child: reporte.foto == null
                ? const FotoNoDisponible(mensaje: 'Sin foto')
                : Image.memory(
                    reporte.foto!,
                    fit: BoxFit.cover,
                    // Si los bytes no se pueden decodificar, se ve lo mismo
                    // que sin foto y no un ícono de imagen rota.
                    errorBuilder: (context, error, stackTrace) =>
                        const FotoNoDisponible(mensaje: 'Sin foto'),
                  ),
          ),
          // Degradado para que el texto blanco se lea sobre cualquier foto.
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 90,
            child: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.transparent, Colors.black87],
                ),
              ),
            ),
          ),
          Positioned(
            top: 12,
            right: 12,
            child: ChipEstado(reporte: reporte, sobreFoto: true),
          ),
          Positioned(
            left: 16,
            right: 16,
            bottom: 14,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  reporte.titulo,
                  style: estiloTitulo.copyWith(color: Colors.white),
                ),
                Text(
                  reporte.direccion,
                  style: const TextStyle(color: Colors.white70),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AvisoDeBaja extends StatelessWidget {
  const _AvisoDeBaja({required this.motivo});

  final String motivo;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: rojoSuave,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        'El municipio dio de baja este reporte.\nMotivo: $motivo',
        style: const TextStyle(color: rojo, height: 1.4),
      ),
    );
  }
}

/// Las fechas que el municipio necesita para sus métricas, mostradas
/// también al vecino: cuándo lo cargó y cuánto tardó en resolverse.
class _Fechas extends StatelessWidget {
  const _Fechas({required this.reporte, required this.dias});

  final Reporte reporte;
  final int? dias;

  @override
  Widget build(BuildContext context) {
    final int? diasHastaResolver = dias;

    // Mientras sigue abierto se muestra la zona; cuando se resolvió, el
    // dato que importa es cuánto tardó.
    final String alta = 'Reportado el ${fechaTexto(reporte.fechaAlta)}';
    final String cierre = diasHastaResolver == null
        ? 'zona ${reporte.zona}'
        : demoraTexto(diasHastaResolver);

    return Row(
      children: [
        const Icon(Icons.schedule, size: 16, color: gris),
        const SizedBox(width: 6),
        Expanded(child: Text('$alta · $cierre', style: estiloSecundario)),
      ],
    );
  }
}

/// Un paso del seguimiento: punto, línea hacia el siguiente y texto.
class _PasoSeguimiento extends StatelessWidget {
  const _PasoSeguimiento({
    required this.estado,
    required this.cumplido,
    required this.actual,
  });

  final EstadoReporte estado;
  final bool cumplido;
  final bool actual;

  @override
  Widget build(BuildContext context) {
    final Color color = cumplido ? colorEstado[estado]! : borde;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Column(
          children: [
            Container(
              width: 16,
              height: 16,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: cumplido && !actual ? color : Colors.transparent,
                border: Border.all(color: color, width: 2),
              ),
            ),
            if (estado != EstadoReporte.resuelto)
              Container(width: 2, height: 34, color: color),
          ],
        ),
        const SizedBox(width: 12),
        // Expanded evita que un texto largo se salga de la pantalla.
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  nombreEstado[estado]!,
                  style: TextStyle(
                    fontWeight: actual ? FontWeight.w700 : FontWeight.w500,
                    color: cumplido ? textoOscuro : gris,
                  ),
                ),
                Text(
                  cumplido ? detalleEstado[estado]! : 'pendiente',
                  style: const TextStyle(fontSize: 13, color: gris),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
