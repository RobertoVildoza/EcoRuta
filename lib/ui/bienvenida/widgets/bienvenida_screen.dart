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
import '../../core/tema.dart';
import '../../principal/widgets/principal_screen.dart';

/// La primera pantalla.
///
/// No tiene ViewModel porque no tiene estado ni datos: solo presenta la
/// app, deja pasar y anota que ya fue vista, para no repetirla cada vez
/// que el vecino abre EcoRuta.
class BienvenidaScreen extends StatelessWidget {
  const BienvenidaScreen({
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

  Future<void> _empezar(BuildContext context) async {
    await preferencias.marcarBienvenidaVista();

    // Después de un await, verificar que la pantalla siga en pie.
    if (!context.mounted) return;

    // pushReplacement: la flecha de atrás no vuelve a esta pantalla.
    await Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (context) => PrincipalScreen(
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
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Spacer(),
              // El logo ya trae el nombre adentro, así que reemplaza al
              // ícono y al título. El semanticLabel va porque una imagen
              // sin etiqueta el lector de pantalla la saltea.
              Image.asset(
                'assets/images/logo.png',
                height: 72,
                semanticLabel: 'EcoRuta',
              ),
              const SizedBox(height: 16),
              const Text(
                'Enterate de los cortes y obras antes de salir. Si ves un '
                'problema en la calle, avisale al municipio.',
                style: TextStyle(fontSize: 17, color: gris, height: 1.4),
              ),
              const Spacer(),
              const Row(
                children: [
                  Icon(Icons.directions_car_outlined, color: gris),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Si estás manejando, detenete antes de usarla.',
                      style: estiloSecundario,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () => unawaited(_empezar(context)),
                child: const Text('Empezar'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
