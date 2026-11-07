import 'dart:async';

import 'package:flutter/material.dart';

import '../../../data/preferencias/preferencias.dart';
import '../../../data/services/notificaciones_service.dart';
import '../../../data/services/tareas_service.dart';
import '../../../plataforma/capacidades.dart';
import '../../core/dialogos.dart';
import '../../core/tema.dart';
import '../../reportes/view_models/reportes_viewmodel.dart';
import '../view_models/ajustes_viewmodel.dart';

/// La pestaña de ajustes.
///
/// Es StatefulWidget porque arma y descarta su propio ViewModel, que es
/// el que guarda la preferencia de avisos y pide el permiso.
///
/// Recibe las capacidades por constructor para no preguntar nunca por la
/// plataforma: lo único que necesita saber es si el sistema va a mostrar
/// un diálogo de permiso o no.
class AjustesScreen extends StatefulWidget {
  const AjustesScreen({
    super.key,
    required this.viewModel,
    required this.onBorrado,
    required this.preferencias,
    required this.notificaciones,
    required this.tareas,
    this.capacidades = const Capacidades(),
  });

  final ReportesViewModel viewModel;
  final VoidCallback onBorrado;
  final Preferencias preferencias;
  final ServicioDeNotificaciones notificaciones;
  final ServicioDeTareas tareas;
  final Capacidades capacidades;

  @override
  State<AjustesScreen> createState() => _AjustesScreenState();
}

class _AjustesScreenState extends State<AjustesScreen> {
  late final AjustesViewModel _ajustes = AjustesViewModel(
    preferencias: widget.preferencias,
    notificaciones: widget.notificaciones,
    tareas: widget.tareas,
  );

  @override
  void initState() {
    super.initState();
    unawaited(_ajustes.cargar());
  }

  @override
  void dispose() {
    _ajustes.dispose();
    super.dispose();
  }

  Future<void> _vaciarLista() async {
    final bool ok = await confirmar(
      context,
      '¿Vaciar la lista?',
      'Se borran de este teléfono los reportes que estás viendo. Los que '
          'ya enviaste siguen en el municipio, y al actualizar la lista se '
          'arma de nuevo desde el servidor.',
      'Vaciar',
    );
    if (!ok) return;

    await widget.viewModel.borrarTodo();

    // Después de un await, verificar que la pantalla siga abierta.
    if (!mounted) return;
    avisar(context, 'Listo: la lista quedó vacía.');
    widget.onBorrado();
  }

  Future<void> _borrarPreferencias() async {
    final bool ok = await confirmar(
      context,
      '¿Restablecer la app?',
      'Se borran tus preferencias y el borrador que tengas sin enviar. '
          'Tus reportes no se tocan.',
      'Restablecer',
    );
    if (!ok) return;

    await _ajustes.borrarDatosLocales();

    if (!mounted) return;
    avisar(context, 'La app quedó como recién instalada.');
  }

  Future<void> _cambiarAvisos(bool valor) async {
    await _ajustes.cambiarAvisos(valor);

    if (!mounted) return;
    if (!valor) {
      avisar(context, 'No te vamos a avisar.');
      return;
    }
    avisar(
      context,
      _ajustes.hayPermiso
          ? 'Listo: te avisamos cuando cambie un reporte.'
          : 'El sistema no nos dio permiso para mostrar avisos.',
    );
  }

  @override
  Widget build(BuildContext context) {
    // Decir "se pide al usar" donde el sistema no pide nada sería
    // mentira: el texto sale de las capacidades, no de la plataforma.
    final Widget avisoDePermiso = Text(
      widget.capacidades.requiereDialogoDePermiso
          ? 'Se pide al usar'
          : 'No se pide acá',
      style: const TextStyle(color: gris, fontSize: 12),
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Ajustes')),
      // SafeArea envuelve el body, no el Scaffold: así el contenido no
      // queda tapado por el notch ni por la barra de estado.
      body: SafeArea(
        child: ListenableBuilder(
          listenable: _ajustes,
          builder: (context, _) {
            return ListView(
              children: [
                const _TituloSeccion('Permisos'),
                ListTile(
                  leading: const Icon(Icons.location_on_outlined),
                  title: const Text('Ubicación'),
                  subtitle: const Text(
                    'Se usa solo mientras cargás un reporte',
                  ),
                  trailing: avisoDePermiso,
                  onTap: () => informar(
                    context,
                    'Permiso de ubicación',
                    'Lo usamos para marcar dónde está el problema que '
                        'reportás. Se pide la primera vez que cargás un '
                        'reporte y no se guarda tu ubicación cuando cerrás '
                        'la app.\n\nSi no lo das, podés escribir la calle y '
                        'la altura a mano.',
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.photo_camera_outlined),
                  title: const Text('Cámara'),
                  subtitle: const Text(
                    'Se usa solo para la foto del incidente',
                  ),
                  trailing: avisoDePermiso,
                  onTap: () => informar(
                    context,
                    'Permiso de cámara',
                    'La foto ayuda al área municipal a entender qué pasa y '
                        'a resolverlo más rápido.\n\nEs opcional: el permiso '
                        'se pide recién cuando elegís sacar una.',
                  ),
                ),
                const _TituloSeccion('Avisos'),
                SwitchListTile(
                  secondary: const Icon(Icons.notifications_outlined),
                  title: const Text('Notificaciones'),
                  subtitle: Text(
                    _ajustes.avisosActivados
                        ? 'Te avisamos cuando el municipio derive o resuelva '
                              'un reporte tuyo'
                        : 'No vas a recibir avisos',
                  ),
                  value: _ajustes.avisosActivados,
                  // El permiso se pide ACÁ, cuando el vecino acaba de
                  // leer para qué sirve, y no al abrir la app.
                  onChanged: _cambiarAvisos,
                ),
                // Si el sistema no da el permiso, la app tiene que
                // seguir siendo útil: lo decimos y seguimos.
                if (_ajustes.faltaElPermiso)
                  const Padding(
                    padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: Text(
                      'El sistema tiene bloqueados los avisos de EcoRuta. '
                      'Podés habilitarlos desde los ajustes del teléfono; '
                      'mientras tanto, el estado de tus reportes se sigue '
                      'viendo en "Mis reportes".',
                      style: TextStyle(color: rojo, fontSize: 12),
                    ),
                  ),
                const _TituloSeccion('Privacidad y datos'),
                ListTile(
                  leading: const Icon(Icons.privacy_tip_outlined),
                  title: const Text('Aviso de privacidad'),
                  subtitle: const Text('Qué se publica y qué no'),
                  trailing: const Icon(Icons.chevron_right, color: gris),
                  onTap: () => informar(
                    context,
                    'Aviso de privacidad',
                    'Tu reporte se ve en el mapa para los demás vecinos: el '
                        'tipo de problema, la ubicación y el estado. El '
                        'municipio puede moderarlo o darlo de baja si '
                        'corresponde.\n\nTu foto no se publica: la ve '
                        'únicamente el personal municipal que gestiona el '
                        'reclamo. Evitá igual que se vean caras o patentes: '
                        'las imágenes de la vía pública están alcanzadas por '
                        'la Ley 25.326 de Protección de Datos '
                        'Personales.\n\nNo hace falta registrarse para '
                        'reportar.',
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.delete_outline, color: rojo),
                  title: const Text(
                    'Vaciar la lista de reportes',
                    style: TextStyle(color: rojo),
                  ),
                  subtitle: const Text(
                    'Borra de este teléfono los reportes guardados',
                  ),
                  onTap: _vaciarLista,
                ),
                ListTile(
                  leading: const Icon(Icons.restart_alt, color: rojo),
                  title: const Text(
                    'Restablecer la app',
                    style: TextStyle(color: rojo),
                  ),
                  subtitle: const Text(
                    'Borra tus preferencias y el borrador sin enviar',
                  ),
                  onTap: _borrarPreferencias,
                ),
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                    'EcoRuta · versión 4.0\nDatos de demostración',
                    style: TextStyle(fontSize: 12, color: gris),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _TituloSeccion extends StatelessWidget {
  const _TituloSeccion(this.titulo);

  final String titulo;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
      child: Text(
        titulo,
        style: const TextStyle(
          color: verdeBoton,
          fontWeight: FontWeight.w700,
          fontSize: 13,
        ),
      ),
    );
  }
}
