import 'dart:async';

import 'package:flutter/material.dart';

import '../../../data/preferencias/preferencias.dart';
import '../../../data/services/notificaciones_service.dart';
import '../../../data/services/push_service.dart';
import '../../../data/services/tareas_service.dart';
import '../../../domain/eventos.dart';
import '../../core/dialogos.dart';
import '../../core/formato.dart';
import '../../core/tema.dart';
import '../../core/version.dart';
import '../../reportes/view_models/reportes_viewmodel.dart';
import '../view_models/ajustes_viewmodel.dart';

/// La pestaña de ajustes.
///
/// Es StatefulWidget porque arma y descarta su propio ViewModel, que es
/// el que guarda la preferencia de avisos y pide el permiso.
class AjustesScreen extends StatefulWidget {
  const AjustesScreen({
    super.key,
    required this.viewModel,
    required this.onBorrado,
    required this.preferencias,
    required this.notificaciones,
    required this.push,
    required this.tareas,
    required this.bus,
  });

  final ReportesViewModel viewModel;
  final VoidCallback onBorrado;
  final Preferencias preferencias;
  final ServicioDeNotificaciones notificaciones;
  final ServicioDePush push;
  final ServicioDeTareas tareas;
  final BusDeEventos bus;

  @override
  State<AjustesScreen> createState() => _AjustesScreenState();
}

class _AjustesScreenState extends State<AjustesScreen> {
  late final AjustesViewModel _ajustes = AjustesViewModel(
    preferencias: widget.preferencias,
    notificaciones: widget.notificaciones,
    push: widget.push,
    tareas: widget.tareas,
    bus: widget.bus,
  );

  late final AppLifecycleListener _cicloDeVida;

  @override
  void initState() {
    super.initState();
    unawaited(_ajustes.cargar());
    // La tarea en segundo plano corre con la app cerrada: al volver hay
    // que releer la marca, que esta pantalla lee una sola vez.
    _cicloDeVida = AppLifecycleListener(
      onResume: () => unawaited(_ajustes.cargar()),
    );
  }

  @override
  void dispose() {
    _cicloDeVida.dispose();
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
                // Si están apagados, el formulario pregunta antes de usar
                // la cámara o la ubicación.
                SwitchListTile(
                  secondary: const Icon(Icons.photo_camera_outlined),
                  title: const Text('Usar la cámara'),
                  subtitle: Text(
                    _ajustes.camaraActivada
                        ? 'Para sacar la foto del incidente. La foto es '
                              'opcional'
                        : 'Apagada: te preguntamos antes de usarla',
                  ),
                  value: _ajustes.camaraActivada,
                  onChanged: _ajustes.cambiarCamara,
                ),
                SwitchListTile(
                  secondary: const Icon(Icons.my_location),
                  title: const Text('Usar la ubicación'),
                  subtitle: Text(
                    _ajustes.ubicacionActivada
                        ? 'Para marcar dónde está el problema. No la '
                              'guardamos al cerrar la app'
                        : 'Apagada: te preguntamos antes de usarla',
                  ),
                  value: _ajustes.ubicacionActivada,
                  onChanged: _ajustes.cambiarUbicacion,
                ),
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
                    'EcoRuta · versión $versionDeLaApp\n'
                    'Reportes reales, en un proyecto de Firebase de prueba',
                    style: TextStyle(fontSize: 12, color: gris),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: Text(
                    _ajustes.ultimaTarea == null
                        ? 'Última tarea en segundo plano: todavía no corrió'
                        : 'Última tarea en segundo plano: '
                              '${fechaConHora(_ajustes.ultimaTarea!)}',
                    style: const TextStyle(fontSize: 12, color: gris),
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
