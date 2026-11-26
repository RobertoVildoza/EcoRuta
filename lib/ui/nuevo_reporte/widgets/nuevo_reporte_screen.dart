import 'dart:async';

import 'package:flutter/material.dart';

import '../../../data/preferencias/preferencias.dart';
import '../../../data/services/camara_service.dart';
import '../../../data/services/geocodificacion_service.dart';
import '../../../data/services/ubicacion_service.dart';
import '../../../domain/eventos.dart';
import '../../../domain/models/borrador.dart';
import '../../../domain/models/reporte.dart';
import '../../core/dialogos.dart';
import '../../core/foto_no_disponible.dart';
import '../../core/tema.dart';
import '../view_models/nuevo_reporte_viewmodel.dart';

/// El formulario de nuevo reporte.
///
/// Es StatefulWidget por los dos controllers del texto, que son estado
/// de interfaz puro, y por el borrador: esta pantalla es la que se
/// entera de que la app deja de verse.
class NuevoReporteScreen extends StatefulWidget {
  const NuevoReporteScreen({
    super.key,
    required this.preferencias,
    required this.camara,
    required this.geocodificacion,
    required this.ubicacion,
    required this.bus,
  });

  final Preferencias preferencias;
  final ServicioDeCamara camara;
  final ServicioDeGeocodificacion geocodificacion;
  final ServicioDeUbicacion ubicacion;

  /// Para avisarle a Ajustes cuando el vecino autoriza algo acá.
  final BusDeEventos bus;

  @override
  State<NuevoReporteScreen> createState() => _NuevoReporteScreenState();
}

class _NuevoReporteScreenState extends State<NuevoReporteScreen> {
  final TextEditingController _direccion = TextEditingController();
  final TextEditingController _comentario = TextEditingController();

  late final NuevoReporteViewModel _viewModel = NuevoReporteViewModel(
    preferencias: widget.preferencias,
    camara: widget.camara,
    geocodificacion: widget.geocodificacion,
    ubicacion: widget.ubicacion,
    bus: widget.bus,
  );

  /// Lo último que escribió esta pantalla en el campo de dirección (la
  /// coordenada, y después la calle), o null si el campo es del vecino.
  /// Mientras el campo siga igual a esto, nadie lo tocó y se puede
  /// reemplazar sin pisar nada.
  String? _textoPropio;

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
    unawaited(_viewModel.cargarAutorizaciones());
    _viewModel.addListener(_alLlegarLaCalle);
  }

  @override
  void dispose() {
    // El listener del ciclo de vida también es una suscripción.
    _cicloDeVida.dispose();
    _viewModel.removeListener(_alLlegarLaCalle);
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
              Navigator.pop(context);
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

  /// Busca la ubicación y, si la encuentra, completa el campo vacío con
  /// la coordenada, en el acto. La calle la reemplaza después, si llega
  /// (ver [_alLlegarLaCalle]).
  ///
  /// Si el vecino ya había escrito algo, no se lo pisamos: lo que él sabe
  /// del lugar vale más que un par de números.
  Future<void> _ubicarme() async {
    final bool puede = await _autorizado(
      yaActivada: _viewModel.ubicacionActivada,
      titulo: '¿Permitir que EcoRuta use tu ubicación?',
      texto:
          'La usamos para marcar dónde está el problema. No se guarda '
          'cuando cerrás la app, y lo podés cambiar en Ajustes.',
      habilitar: _viewModel.habilitarUbicacion,
    );
    if (!puede) return;

    await _viewModel.ubicarme();

    // Después de un await, verificar que la pantalla siga abierta.
    if (!mounted) return;

    final String? coordenada = _viewModel.ubicacionComoTexto;
    if (coordenada != null && _direccion.text.trim().isEmpty) {
      _escribirPropio(coordenada);
    }
  }

  void _escribirPropio(String texto) {
    _direccion.text = texto;
    _textoPropio = texto;
  }

  /// Cuando llega la calle, reemplaza a la coordenada, pero solo si el
  /// campo sigue como lo dejamos nosotros. Si el vecino escribió algo en
  /// el medio, o lo borró, el campo es suyo.
  void _alLlegarLaCalle() {
    final String? calle = _viewModel.calle;
    if (calle == null || _textoPropio == null) return;
    if (_direccion.text != _textoPropio || calle == _textoPropio) return;
    _escribirPropio(calle);
  }

  /// Tira la ubicación y, si el campo tenía lo que pusimos nosotros (la
  /// coordenada o la calle), también lo saca. Lo que haya escrito el
  /// vecino se queda.
  void _quitarUbicacion() {
    if (_textoPropio != null && _direccion.text == _textoPropio) {
      _direccion.clear();
    }
    _textoPropio = null;
    _viewModel.olvidarUbicacion();
  }

  /// Pregunta si se puede usar la cámara o la ubicación, en el momento de
  /// usarla. Devuelve `true` si ya estaba autorizada o si el vecino acaba
  /// de aceptar; en ese caso la preferencia queda guardada.
  ///
  /// La pregunta vive acá y no en el ViewModel porque necesita un
  /// BuildContext.
  Future<bool> _autorizado({
    required bool yaActivada,
    required String titulo,
    required String texto,
    required Future<void> Function() habilitar,
  }) async {
    if (yaActivada) return true;

    final bool acepto = await confirmar(
      context,
      titulo,
      texto,
      'Permitir',
      rechazo: 'Ahora no',
    );
    if (!acepto || !mounted) return false;

    await habilitar();
    return mounted;
  }

  Future<void> _sacarFoto() async {
    final bool puede = await _autorizado(
      yaActivada: _viewModel.camaraActivada,
      titulo: '¿Permitir que EcoRuta use la cámara?',
      texto:
          'La foto ayuda al área municipal a entender qué pasa. Es '
          'opcional, y lo podés cambiar en Ajustes.',
      habilitar: _viewModel.habilitarCamara,
    );
    if (!puede) return;

    await _viewModel.sacarFoto();
  }

  void _abrirAjustes() {
    unawaited(_viewModel.abrirAjustesDeUbicacion());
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
      // SafeArea envuelve el body y no el Scaffold: sin él, la barra de
      // navegación del sistema tapa el botón de enviar, que es lo último.
      body: SafeArea(
        child: ListenableBuilder(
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
                      helperText: 'Escribila, o tomala del GPS acá abajo',
                    ),
                  ),
                  const SizedBox(height: 10),
                  _BloqueDeUbicacion(
                    viewModel: _viewModel,
                    // El ViewModel avisa al empezar y al terminar, así que
                    // la pantalla se redibuja sola: no hay nada que
                    // esperar acá, y `unawaited` lo deja escrito.
                    onUbicarme: () => unawaited(_ubicarme()),
                    onQuitar: _quitarUbicacion,
                    onAbrirAjustes: _abrirAjustes,
                  ),
                  const SizedBox(height: 16),
                  _BloqueDeFoto(
                    viewModel: _viewModel,
                    // Igual que con la ubicación: el ViewModel avisa al
                    // empezar y al terminar, no hay nada que esperar acá.
                    onSacarFoto: () => unawaited(_sacarFoto()),
                    onQuitar: _viewModel.olvidarFoto,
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

/// El botón de la foto y lo que haya pasado con ella.
///
/// Tres estados y uno solo visible a la vez: sacando, con la foto ya
/// tomada (vista previa y opción de sacarla de nuevo), o sin ella. Si
/// falla, el mensaje sale del ViewModel y se suma al estado que haya.
class _BloqueDeFoto extends StatelessWidget {
  const _BloqueDeFoto({
    required this.viewModel,
    required this.onSacarFoto,
    required this.onQuitar,
  });

  final NuevoReporteViewModel viewModel;
  final VoidCallback onSacarFoto;
  final VoidCallback onQuitar;

  @override
  Widget build(BuildContext context) {
    final bool sacando = viewModel.sacandoFoto;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (viewModel.hayFoto) ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.memory(
              viewModel.foto!,
              height: 200,
              width: double.infinity,
              fit: BoxFit.cover,
              semanticLabel: 'Foto del problema',
              // prepararFoto devuelve los bytes sin tocar si no los puede
              // decodificar: sin esto, unos bytes corruptos rompen la
              // vista previa. Es el mismo criterio que el detalle.
              errorBuilder: (context, error, stackTrace) => const SizedBox(
                height: 200,
                width: double.infinity,
                child: FotoNoDisponible(
                  mensaje: 'No pudimos leer esa foto.\nSacala de nuevo.',
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
        ],
        // Wrap y no Row: en una pantalla angosta o con la letra grande,
        // los dos botones no entran en una línea.
        Wrap(
          spacing: 8,
          children: [
            OutlinedButton.icon(
              // Deshabilitado mientras espera: abrir la cámara dos veces no
              // la apura.
              onPressed: sacando ? null : onSacarFoto,
              icon: sacando
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.photo_camera_outlined),
              label: Text(
                sacando
                    ? 'Esperando la foto…'
                    : viewModel.hayFoto
                    ? 'Sacar otra foto'
                    : 'Sacar una foto (opcional)',
              ),
            ),
            if (viewModel.hayFoto)
              OutlinedButton.icon(
                // Deshabilitado mientras espera: la foto que está por
                // llegar volvería a aparecer.
                onPressed: sacando ? null : onQuitar,
                icon: const Icon(Icons.delete_outline),
                label: const Text('Quitar foto'),
              ),
          ],
        ),
        if (viewModel.mensajeDeFoto != null) ...[
          const SizedBox(height: 6),
          Text(
            viewModel.mensajeDeFoto!,
            style: const TextStyle(fontSize: 12, color: rojo),
          ),
        ],
      ],
    );
  }
}

/// El botón de ubicación y lo que haya pasado con ella.
///
/// Tres estados y uno solo visible a la vez: buscando, con la ubicación
/// ya tomada, o sin ella. El texto del mensaje lo arma el ViewModel y
/// esta pantalla solo lo muestra: decidir qué decirle al vecino cuando
/// algo sale mal es una regla, y las reglas no viven en la vista.
class _BloqueDeUbicacion extends StatelessWidget {
  const _BloqueDeUbicacion({
    required this.viewModel,
    required this.onUbicarme,
    required this.onQuitar,
    required this.onAbrirAjustes,
  });

  final NuevoReporteViewModel viewModel;
  final VoidCallback onUbicarme;
  final VoidCallback onQuitar;
  final VoidCallback onAbrirAjustes;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (viewModel.hayUbicacion)
          Row(
            children: [
              const Icon(Icons.my_location, size: 18, color: verde),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Tomamos tu ubicación',
                      style: TextStyle(
                        color: verde,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    // La coordenada, siempre a la vista, aunque el campo
                    // de dirección muestre la calle o lo que escribió el
                    // vecino: es el respaldo de lo que tomamos.
                    Text(
                      viewModel.ubicacionComoTexto ?? '',
                      style: const TextStyle(fontSize: 12, color: gris),
                    ),
                  ],
                ),
              ),
              // Que se pueda quitar importa: el vecino puede estar
              // cargando desde su casa algo que vio en otro lado.
              TextButton(onPressed: onQuitar, child: const Text('Quitar')),
            ],
          )
        else
          OutlinedButton.icon(
            // Deshabilitado mientras busca: tocarlo dos veces no lo
            // apura, solo pide dos ubicaciones.
            onPressed: viewModel.buscandoUbicacion ? null : onUbicarme,
            icon: viewModel.buscandoUbicacion
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.my_location),
            label: Text(
              viewModel.buscandoUbicacion
                  ? 'Buscando dónde estás…'
                  : 'Usar mi ubicación',
            ),
          ),
        if (viewModel.mensajeDeUbicacion != null) ...[
          const SizedBox(height: 6),
          Text(
            viewModel.mensajeDeUbicacion!,
            style: TextStyle(
              fontSize: 12,
              color: viewModel.hayUbicacion ? gris : rojo,
            ),
          ),
        ],
        // Solo con el permiso negado para siempre (ver el ViewModel).
        if (viewModel.necesitaAjustes) ...[
          const SizedBox(height: 4),
          TextButton.icon(
            onPressed: onAbrirAjustes,
            icon: const Icon(Icons.settings_outlined, size: 16),
            label: const Text('Abrir los ajustes del teléfono'),
          ),
        ],
      ],
    );
  }
}
