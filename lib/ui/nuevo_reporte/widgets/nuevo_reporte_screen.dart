import 'dart:async';

import 'package:flutter/material.dart';

import '../../../data/preferencias/preferencias.dart';
import '../../../domain/models/borrador.dart';
import '../../../domain/models/reporte.dart';
import '../../core/dialogos.dart';
import '../../core/tema.dart';
import '../view_models/nuevo_reporte_viewmodel.dart';

/// El formulario de nuevo reporte.
///
/// Es StatefulWidget por los dos controllers del texto, que son estado
/// de interfaz puro, y por el borrador: esta pantalla es la que se
/// entera de que la app deja de verse.
class NuevoReporteScreen extends StatefulWidget {
  const NuevoReporteScreen({super.key, required this.preferencias});

  final Preferencias preferencias;

  @override
  State<NuevoReporteScreen> createState() => _NuevoReporteScreenState();
}

class _NuevoReporteScreenState extends State<NuevoReporteScreen> {
  final TextEditingController _direccion = TextEditingController();
  final TextEditingController _comentario = TextEditingController();

  late final NuevoReporteViewModel _viewModel = NuevoReporteViewModel(
    preferencias: widget.preferencias,
  );

  /// Escucha el ciclo de vida de la app, no el del widget.
  late final AppLifecycleListener _cicloDeVida;

  @override
  void initState() {
    super.initState();

    // onHide: la app dejó de verse. Es el único momento que llega en
    // TODAS las plataformas —en la web y en escritorio la app nunca
    // llega a `paused`— y, sobre todo, llega ANTES de que el sistema
    // pueda cerrarla. No existe un aviso confiable de cierre: cuando el
    // vecino desliza la app fuera de recientes, no corre ni una línea.
    _cicloDeVida = AppLifecycleListener(onHide: _guardarBorrador);

    // initState no puede ser async, así que la lectura sale y avisa
    // cuando termina. `unawaited` lo deja dicho en el código.
    unawaited(_restaurarBorrador());
  }

  @override
  void dispose() {
    // El listener del ciclo de vida también es una suscripción.
    _cicloDeVida.dispose();
    _direccion.dispose();
    _comentario.dispose();
    _viewModel.dispose();
    super.dispose();
  }

  Future<void> _restaurarBorrador() async {
    final Borrador borrador = await _viewModel.recuperarBorrador();
    if (!mounted || borrador.estaVacio) return;

    _direccion.text = borrador.direccion;
    _comentario.text = borrador.comentario;
    avisar(context, 'Recuperamos lo que habías empezado a escribir.');
  }

  void _guardarBorrador() {
    // El callback del ciclo de vida no puede esperar, y el guardado no
    // tiene que frenar nada: por eso se dispara y no se espera.
    unawaited(
      _viewModel.guardarBorrador(
        direccion: _direccion.text,
        comentario: _comentario.text,
      ),
    );
  }

  void _elegir(String tipo) {
    _viewModel.elegirTipo(tipo);
    if (_viewModel.esAccidente) _avisarEmergencia();
  }

  /// El diálogo que aparece apenas se elige "Accidente o siniestro".
  ///
  /// El botón de llamar va solo si el dispositivo puede llamar: en la web
  /// y en escritorio queda el aviso con el número y nada más.
  void _avisarEmergencia() {
    final String numero = _viewModel.numeroDeEmergencias;

    informar(
      context,
      '¿Hay heridos?',
      'Si hay personas heridas o peligro inmediato, llamá al $numero '
          'ahora.\n\n${_viewModel.avisoDeNoEmergencia}',
      icono: const Icon(Icons.warning_amber_rounded, color: rojo, size: 36),
      accionesExtra: [
        if (_viewModel.puedeLlamar)
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: rojo),
            onPressed: () {
              Navigator.pop(context); // cierra el diálogo y después llama
              _llamar();
            },
            icon: const Icon(Icons.phone),
            label: Text('Llamar al $numero'),
          ),
      ],
    );
  }

  Future<void> _llamar() async {
    final bool abrio = await _viewModel.llamarAEmergencias();

    // Después de un await, verificar que la pantalla siga abierta.
    if (!mounted || abrio) return;

    avisar(
      context,
      'No pudimos abrir el teléfono. Marcá el '
      '${_viewModel.numeroDeEmergencias} a mano.',
    );
  }

  Future<void> _enviar() async {
    final String? error = _viewModel.validar(_direccion.text);
    if (error != null) {
      avisar(context, error);
      return;
    }

    final bool ok = await confirmar(
      context,
      '¿Enviar el reporte?',
      '"${_viewModel.tipo}" en ${_direccion.text.trim()}.',
      'Enviar',
    );
    if (!ok || !mounted) return;

    final Reporte nuevo = _viewModel.crearReporte(
      direccion: _direccion.text,
      comentario: _comentario.text,
    );

    // El reporte se va: ya no hay nada que recordar.
    await _viewModel.descartarBorrador();
    if (!mounted) return;

    Navigator.pop(context, nuevo);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Nuevo reporte')),
      body: ListenableBuilder(
        listenable: _viewModel,
        builder: (context, _) {
          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('¿Qué tipo de problema es?', style: estiloTitulo),
                const SizedBox(height: 6),
                const Text(
                  'Solo el tipo y la ubicación son obligatorios.',
                  style: estiloSecundario,
                ),
                const SizedBox(height: 16),
                // Wrap baja de renglón los chips que no entran.
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    for (final String tipo in tiposDeIncidente)
                      ChoiceChip(
                        label: Text(tipo),
                        selected: _viewModel.tipo == tipo,
                        onSelected: (_) => _elegir(tipo),
                      ),
                  ],
                ),
                if (_viewModel.esAccidente)
                  _AvisoEmergencia(
                    numero: _viewModel.numeroDeEmergencias,
                    puedeLlamar: _viewModel.puedeLlamar,
                    onLlamar: _llamar,
                  ),
                const SizedBox(height: 20),
                TextField(
                  controller: _direccion,
                  decoration: const InputDecoration(
                    labelText: 'Ubicación (calle y altura)',
                    hintText: 'Ej.: Av. San Martín 1240',
                    helperText: 'Con el GPS se va a completar sola',
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _comentario,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Comentario (opcional)',
                    hintText: 'Ej.: el pozo ocupa medio carril',
                  ),
                ),
                const SizedBox(height: 24),
                ElevatedButton.icon(
                  onPressed: _enviar,
                  icon: const Icon(Icons.send),
                  label: const Text('Enviar reporte'),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// El cartel rojo que queda fijo mientras el tipo sea un siniestro.
///
/// Tiene el botón que pidió la cátedra: con un toque se abre el teléfono
/// con el número ya cargado, y al vecino solo le queda apretar llamar.
/// Donde no hay discador, el botón se reemplaza por el número grande.
class _AvisoEmergencia extends StatelessWidget {
  const _AvisoEmergencia({
    required this.numero,
    required this.puedeLlamar,
    required this.onLlamar,
  });

  final String numero;
  final bool puedeLlamar;
  final VoidCallback onLlamar;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: rojoSuave,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Row(
            children: [
              Icon(Icons.phone_in_talk_outlined, color: rojo),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Si hay heridos, llamá al 911. Este reporte no es un '
                  'canal de emergencias.',
                  style: TextStyle(color: rojo),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (puedeLlamar)
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: rojo,
                minimumSize: const Size.fromHeight(48),
              ),
              onPressed: onLlamar,
              icon: const Icon(Icons.phone),
              label: Text('Llamar al $numero'),
            )
          else
            Text(
              'Marcá el $numero desde tu teléfono: este dispositivo no '
              'puede hacer llamadas.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: rojo,
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
        ],
      ),
    );
  }
}
