import 'dart:async';

import 'package:flutter/material.dart';

import '../../../data/preferencias/preferencias.dart';
import '../../../data/repositories/reporte_repository.dart';
import '../../../data/services/camara_service.dart';
import '../../../data/services/conectividad_service.dart';
import '../../../data/services/geocodificacion_service.dart';
import '../../../data/services/notificaciones_service.dart';
import '../../../data/services/push_service.dart';
import '../../../data/services/tareas_service.dart';
import '../../../data/services/ubicacion_service.dart';
import '../../../domain/eventos.dart';
import '../../../domain/models/mensaje_de_push.dart';
import '../../../domain/models/reporte.dart';
import '../../../domain/politica_de_avisos.dart';
import '../../ajustes/widgets/ajustes_screen.dart';
import '../../conectividad/view_models/conectividad_viewmodel.dart';
import '../../core/dialogos.dart';
import '../../core/medidas.dart';
import '../../core/tema.dart';
import '../../detalle/widgets/detalle_screen.dart';
import '../../mapa/view_models/mapa_viewmodel.dart';
import '../../mapa/widgets/mapa_screen.dart';
import '../../reportes/view_models/reportes_viewmodel.dart';
import '../../reportes/widgets/reportes_screen.dart';

/// Las tres pestañas.
///
/// Acá se crean los ViewModels, una sola vez, y se los pasa a las
/// pantallas que los usan. Viven exactamente lo que vive esta pantalla:
/// por eso se los descarta en dispose.
///
/// Y acá se escucha el ciclo de vida de la APP —no el del widget— para
/// refrescar los datos cuando el vecino vuelve.
///
/// La navegación cambia de forma según el ancho de la ventana: barra
/// abajo en una ventana angosta, riel al costado en una ancha.
class PrincipalScreen extends StatefulWidget {
  const PrincipalScreen({
    super.key,
    required this.repositorio,
    required this.notificaciones,
    required this.push,
    required this.tareas,
    required this.conectividad,
    required this.camara,
    required this.geocodificacion,
    required this.ubicacion,
    required this.bus,
    required this.preferencias,
  });

  final ReporteRepository repositorio;
  final ServicioDeNotificaciones notificaciones;
  final ServicioDePush push;
  final ServicioDeTareas tareas;
  final ServicioDeConectividad conectividad;
  final ServicioDeCamara camara;
  final ServicioDeGeocodificacion geocodificacion;
  final ServicioDeUbicacion ubicacion;
  final BusDeEventos bus;

  /// Los valores sueltos que la app recuerda entre sesiones.
  ///
  /// Funciona en todas las plataformas, incluida la web: la que no
  /// existe en el navegador es la base de datos, no las preferencias.
  final Preferencias preferencias;

  @override
  State<PrincipalScreen> createState() => _PrincipalScreenState();
}

class _PrincipalScreenState extends State<PrincipalScreen> {
  // Qué pestaña se ve es estado de interfaz puro: va con setState.
  //
  // Vive acá arriba, y no dentro de cada forma de navegación, para que al
  // cruzar el breakpoint no se pierda la pestaña elegida.
  int _pestana = 0;

  late final MapaViewModel _mapaViewModel = MapaViewModel(
    repositorio: widget.repositorio,
    bus: widget.bus,
  );

  late final ReportesViewModel _reportesViewModel = ReportesViewModel(
    repositorio: widget.repositorio,
    notificaciones: widget.notificaciones,
    preferencias: widget.preferencias,
    tareas: widget.tareas,
    bus: widget.bus,
    conectividad: widget.conectividad,
  );

  late final ConectividadViewModel _conectividadViewModel =
      ConectividadViewModel(servicio: widget.conectividad);

  late final AppLifecycleListener _cicloDeVida;

  /// Para poder dejar de escuchar los toques de las notificaciones.
  StreamSubscription<String>? _toques;

  /// Lo mismo para los push: los que llegan con la app abierta y los que
  /// el vecino tocó.
  StreamSubscription<MensajeDePush>? _pushRecibidos;
  StreamSubscription<MensajeDePush>? _pushAbiertos;

  @override
  void initState() {
    super.initState();

    // onResume llega cuando la app vuelve al frente. Es el complemento
    // de las tareas de fondo: como el sistema no garantiza cuándo las
    // corre, refrescar al volver es lo único que asegura que el vecino
    // no esté mirando datos de hace dos horas.
    _cicloDeVida = AppLifecycleListener(onResume: _alVolverAlFrente);

    _toques = widget.notificaciones.toques.listen(
      _alTocarUnAviso,
      onError: (Object _) {},
    );
    _pushRecibidos = widget.push.recibidos.listen(
      _alRecibirUnPush,
      onError: (Object _) {},
    );
    _pushAbiertos = widget.push.abiertos.listen(
      _alTocarUnPush,
      onError: (Object _) {},
    );

    unawaited(_mapaViewModel.cargar());
    unawaited(_reportesViewModel.cargar());
    unawaited(_conectividadViewModel.cargar());
  }

  @override
  void dispose() {
    // Todo lo que se abrió, se cierra.
    _cicloDeVida.dispose();
    _toques?.cancel();
    _pushRecibidos?.cancel();
    _pushAbiertos?.cancel();
    _mapaViewModel.dispose();
    _reportesViewModel.dispose();
    _conectividadViewModel.dispose();
    super.dispose();
  }

  void _alVolverAlFrente() => unawaited(_actualizarTodo());

  /// El vecino tocó un aviso: lo llevamos al detalle de ese reporte.
  ///
  /// El payload tiene la forma `reporte:<id>`. Primero va a la pestaña,
  /// para que al volver atrás el vecino quede en su lista.
  void _alTocarUnAviso(String payload) {
    final String? id = const PoliticaDeAvisos().idDePayload(payload);
    if (id == null) return;
    _irAlReporte(id);
  }

  /// El vecino tocó un push. Si trae reporte, se abre; si no, la app ya
  /// está abierta y no hay nada más que hacer.
  void _alTocarUnPush(MensajeDePush mensaje) {
    final String? id = mensaje.idDeReporte;
    if (id == null || id.isEmpty) return;
    _irAlReporte(id);
  }

  void _irAlReporte(String id) {
    _irAMisReportes();
    unawaited(_abrirReporte(id));
  }

  /// Con la app abierta el sistema no muestra los push: se muestran con
  /// el mismo servicio y el mismo canal que los avisos locales.
  void _alRecibirUnPush(MensajeDePush mensaje) {
    const PoliticaDeAvisos politica = PoliticaDeAvisos();
    unawaited(
      widget.notificaciones
          .mostrar(
            id: politica.idDeAvisoDePush(mensaje),
            titulo: mensaje.titulo ?? 'EcoRuta',
            cuerpo: mensaje.cuerpo ?? '',
            payload: politica.payloadDePush(mensaje),
          )
          .catchError((Object _) {}),
    );
  }

  Future<void> _abrirReporte(String id) async {
    final Reporte? reporte = await _reportesViewModel.reportePorId(id);
    if (!mounted) return;
    if (reporte == null) {
      avisar(context, 'No encontramos ese reporte.');
      return;
    }
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => DetalleScreen(
          idDelReporte: reporte.id,
          viewModel: _reportesViewModel,
        ),
      ),
    );
  }

  void _irAMisReportes() => _irA(1);

  void _irA(int pestana) => setState(() => _pestana = pestana);

  /// Tira lo que el repositorio tenía guardado y recarga las dos
  /// pantallas.
  ///
  /// Vive acá y no en el mapa porque es el único lugar que tiene el
  /// repositorio y los dos ViewModels. Las dos recargas salen juntas con
  /// `Future.wait`: las dos devuelven `Future<void>`, así que alcanza con
  /// la lista. Ninguna lanza —cada ViewModel atrapa su propio error—, así
  /// que acá no hace falta try/catch.
  Future<void> _actualizarTodo() async {
    await widget.repositorio.refrescar();
    await Future.wait([_mapaViewModel.cargar(), _reportesViewModel.cargar()]);
  }

  @override
  Widget build(BuildContext context) {
    // sizeOf y no MediaQuery.of: solo reconstruye si cambia el tamaño, no
    // el teclado ni el brillo.
    final double ancho = MediaQuery.sizeOf(context).width;

    // IndexedStack muestra una pestaña pero no destruye las otras.
    final Widget pestanas = IndexedStack(
      index: _pestana,
      children: [
        MapaScreen(
          viewModel: _mapaViewModel,
          reportesViewModel: _reportesViewModel,
          onReporteCargado: _irAMisReportes,
          onActualizar: _actualizarTodo,
          preferencias: widget.preferencias,
          camara: widget.camara,
          geocodificacion: widget.geocodificacion,
          ubicacion: widget.ubicacion,
          bus: widget.bus,
        ),
        ReportesScreen(viewModel: _reportesViewModel),
        AjustesScreen(
          viewModel: _reportesViewModel,
          onBorrado: _irAMisReportes,
          preferencias: widget.preferencias,
          notificaciones: widget.notificaciones,
          push: widget.push,
          tareas: widget.tareas,
          bus: widget.bus,
        ),
      ],
    );

    // La franja va arriba de las pestañas y no adentro de cada una: le
    // interesa a toda la app.
    final Widget cuerpo = Column(
      children: [
        _FranjaSinConexion(viewModel: _conectividadViewModel),
        Expanded(child: pestanas),
      ],
    );

    if (ancho < anchoDeRiel) {
      return Scaffold(
        body: cuerpo,
        bottomNavigationBar: NavigationBar(
          selectedIndex: _pestana,
          onDestinationSelected: _irA,
          destinations: [
            for (final _Destino destino in _destinos)
              NavigationDestination(
                icon: Icon(destino.icono),
                selectedIcon: Icon(destino.iconoElegido),
                label: destino.etiqueta,
              ),
          ],
        ),
      );
    }

    return Scaffold(
      body: Row(
        children: [
          // El riel va dentro de SafeArea: en horizontal, el notch puede
          // caer justo sobre el borde izquierdo.
          SafeArea(
            child: NavigationRail(
              selectedIndex: _pestana,
              onDestinationSelected: _irA,
              labelType: NavigationRailLabelType.all,
              destinations: [
                for (final _Destino destino in _destinos)
                  NavigationRailDestination(
                    icon: Icon(destino.icono),
                    selectedIcon: Icon(destino.iconoElegido),
                    label: Text(destino.etiqueta),
                  ),
              ],
            ),
          ),
          const VerticalDivider(width: 1),
          Expanded(child: cuerpo),
        ],
      ),
    );
  }
}

/// La franja que aparece cuando el dispositivo se queda sin red.
///
/// El texto es deliberadamente prudente: el plugin informa que hay o no
/// hay RED, no si esa red llega a internet. Decir "sin internet" sería
/// afirmar algo que no sabemos.
class _FranjaSinConexion extends StatelessWidget {
  const _FranjaSinConexion({required this.viewModel});

  final ConectividadViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, _) {
        if (!viewModel.mostrarFranja) return const SizedBox.shrink();

        return const Material(
          color: rojoSuave,
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                children: [
                  Icon(Icons.wifi_off, size: 18, color: rojo),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Sin conexión. Lo que reportes se guarda y se envía '
                      'cuando vuelva la señal.',
                      style: TextStyle(color: rojo, fontSize: 13),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Un destino de la navegación.
///
/// La barra y el riel piden tipos distintos de destino pero necesitan la
/// misma información, así que la lista se escribe una sola vez y cada
/// uno la convierte a lo que le sirve.
class _Destino {
  const _Destino({
    required this.icono,
    required this.iconoElegido,
    required this.etiqueta,
  });

  final IconData icono;
  final IconData iconoElegido;
  final String etiqueta;
}

const List<_Destino> _destinos = [
  _Destino(
    icono: Icons.map_outlined,
    iconoElegido: Icons.map,
    etiqueta: 'Mapa',
  ),
  _Destino(
    icono: Icons.list_alt_outlined,
    iconoElegido: Icons.list_alt,
    etiqueta: 'Mis reportes',
  ),
  _Destino(
    icono: Icons.settings_outlined,
    iconoElegido: Icons.settings,
    etiqueta: 'Ajustes',
  ),
];
