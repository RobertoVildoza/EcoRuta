import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

import 'data/db/base_ecoruta.dart';
import 'data/db/punto_dao.dart';
import 'data/db/reporte_dao.dart';
import 'data/preferencias/preferencias.dart';
import 'data/repositories/reporte_repository.dart';
import 'data/repositories/reporte_repository_remoto.dart';
import 'data/services/camara_service.dart';
import 'data/services/conectividad_service.dart';
import 'data/services/geocodificacion_service.dart';
import 'data/services/notificaciones_service.dart';
import 'data/services/push_service.dart';
import 'data/services/reporte_service.dart';
import 'data/services/reporte_service_firestore.dart';
import 'data/services/tareas_service.dart';
import 'data/services/ubicacion_service.dart';
import 'domain/eventos.dart';
import 'firebase_options.dart';
import 'plataforma/capacidades.dart';
import 'tarea_de_fondo.dart';
import 'ui/bienvenida/widgets/bienvenida_screen.dart';
import 'ui/core/tema.dart';
import 'ui/core/version.dart';
import 'ui/principal/widgets/principal_screen.dart';

// El lugar donde se arma la app cuando el vecino la abre. El otro punto
// de armado es `tarea_de_fondo.dart`: la tarea en segundo plano corre en
// otro isolate, que no comparte nada con esto, y se arma sola.
//
// Las piezas se crean de abajo hacia arriba y se le pasan a la
// siguiente: base de datos → DAO → servicio → repositorio → pantalla.
// Los ViewModels se crean en PrincipalScreen, que es la pantalla que los
// usa y la que los descarta cuando se cierra.
//
// Si mañana los avisos pasan a ser los de verdad, o los reportes salen
// de otra API, se cambia una línea de acá y ninguna pantalla se entera.

Future<void> main() async {
  // Los plugins hablan con la plataforma por un canal que se prepara con
  // el binding. Si leemos preferencias o abrimos la base antes de
  // runApp, hay que inicializarlo a mano.
  WidgetsFlutterBinding.ensureInitialized();

  // Firebase tiene que estar listo antes de usar cualquiera de sus
  // servicios, y también habla con la plataforma por un canal: va después
  // del binding. Las opciones son las de la plataforma donde corre la app
  // (Android o web, las dos que generó flutterfire configure).
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  const Capacidades capacidades = Capacidades();

  // Preferencias: funciona en todas las plataformas.
  //
  // SharedPreferencesAsync y no la API con caché: una tarea en segundo
  // plano corre en otro isolate, cada isolate tendría su propia caché y
  // la app no se enteraría de lo que escribió la tarea.
  final Preferencias preferencias = Preferencias(SharedPreferencesAsync());

  // Base de datos: solo donde hay sqflite. En la web no existe, así que
  // los DAO quedan en null y el repositorio funciona sin guardar nada.
  // Es una capacidad de la plataforma, y por eso la respuesta sale de
  // `Capacidades` y no de un `if (kIsWeb)` suelto acá.
  ReporteDao? reporteDao;
  PuntoDao? puntoDao;
  if (capacidades.puedeGuardarEnBase) {
    final Database base = await abrirBaseEcoRuta(
      databaseFactory,
      await rutaDeLaBase(databaseFactory),
    );
    reporteDao = ReporteDao(base);
    puntoDao = PuntoDao(base);
  }

  // Los reportes viven en Firestore. El simulado (`ReporteServiceSimulado`,
  // con su `probabilidadDeFallo` para ver el estado de error) queda para
  // probar sin red: cambiar esta línea alcanza.
  final ReporteService service = ReporteServiceFirestore();

  // La conectividad se crea antes que el repositorio: este la consulta
  // antes de enviar un reporte, y la pantalla reutiliza la misma.
  final ServicioDeConectividad conectividad = ConectividadConPlus();

  final ReporteRepository repositorio = ReporteRepositoryRemoto(
    service,
    conectividad: conectividad,
    reporteDao: reporteDao,
    puntoDao: puntoDao,
  );

  final ServicioDeNotificaciones notificaciones =
      await NotificacionesConPlugin.crear();
  // Los push de Firebase. `PushSimulado` queda para probar sin red.
  final ServicioDePush push = PushConFirebase(FirebaseMessaging.instance);
  // Sin await: el arranque no espera a la red. Si falla, se reintenta en
  // el próximo arranque.
  unawaited(reconciliarPush(preferencias, push));
  final ServicioDeTareas tareas = await TareasConWorkmanager.crear(
    callbackDispatcher,
  );

  final ServicioDeCamara camara = CamaraConImagePicker();

  // Nominatim de OpenStreetMap: solo mejora lo que ya se ve (la calle en
  // lugar de la coordenada); si falla, el formulario sigue igual.
  final ServicioDeGeocodificacion geocodificacion = GeocodificacionConNominatim(
    identificacion: identificacionDeLaApp,
  );

  // El GPS real. Se crea acá, como todo lo demás: ninguna pantalla se
  // arma su propio servicio.
  const ServicioDeUbicacion ubicacion = UbicacionConGeolocator();

  // Un solo bus para toda la app, creado acá e inyectado donde haga
  // falta. Es un Stream broadcast: lo escuchan varias pantallas.
  final BusDeEventos bus = BusDeEventos();

  final bool bienvenidaVista = await preferencias.bienvenidaVista();

  runApp(
    EcoRutaApp(
      repositorio: repositorio,
      preferencias: preferencias,
      notificaciones: notificaciones,
      push: push,
      tareas: tareas,
      conectividad: conectividad,
      camara: camara,
      geocodificacion: geocodificacion,
      ubicacion: ubicacion,
      bus: bus,
      empezarEnElMapa: bienvenidaVista,
    ),
  );
}

class EcoRutaApp extends StatelessWidget {
  const EcoRutaApp({
    super.key,
    required this.repositorio,
    required this.preferencias,
    required this.notificaciones,
    required this.push,
    required this.tareas,
    required this.conectividad,
    required this.camara,
    required this.geocodificacion,
    required this.ubicacion,
    required this.bus,
    this.empezarEnElMapa = false,
  });

  final ReporteRepository repositorio;
  final Preferencias preferencias;
  final ServicioDeNotificaciones notificaciones;
  final ServicioDePush push;
  final ServicioDeTareas tareas;
  final ServicioDeConectividad conectividad;
  final ServicioDeCamara camara;
  final ServicioDeGeocodificacion geocodificacion;
  final ServicioDeUbicacion ubicacion;
  final BusDeEventos bus;

  /// Si hay que saltear la bienvenida porque el vecino ya la vio.
  final bool empezarEnElMapa;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'EcoRuta',
      debugShowCheckedModeBanner: false,
      theme: temaEcoRuta(),
      home: empezarEnElMapa
          ? PrincipalScreen(
              repositorio: repositorio,
              preferencias: preferencias,
              notificaciones: notificaciones,
              push: push,
              tareas: tareas,
              conectividad: conectividad,
              camara: camara,
              geocodificacion: geocodificacion,
              ubicacion: ubicacion,
              bus: bus,
            )
          : BienvenidaScreen(
              repositorio: repositorio,
              preferencias: preferencias,
              notificaciones: notificaciones,
              push: push,
              tareas: tareas,
              conectividad: conectividad,
              camara: camara,
              geocodificacion: geocodificacion,
              ubicacion: ubicacion,
              bus: bus,
            ),
    );
  }
}
