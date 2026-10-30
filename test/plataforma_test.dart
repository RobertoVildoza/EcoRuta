import 'package:ecoruta/plataforma/capacidades.dart';
import 'package:ecoruta/plataforma/politicas.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

// Capacidades mira la plataforma, así que para probarla hay que cambiar
// la plataforma: `debugDefaultTargetPlatformOverride` hace creer a
// Flutter que estamos en otra.
//
// Con `addTearDown` queda como estaba al terminar cada prueba, incluso
// si la prueba falla. Si no se devolviera a null, las que vienen después
// heredarían la plataforma simulada.

void main() {
  void comoSiFuera(TargetPlatform plataforma) {
    debugDefaultTargetPlatformOverride = plataforma;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
  }

  group('Capacidades', () {
    test('en Android se puede llamar y se pide permiso', () {
      comoSiFuera(TargetPlatform.android);

      const Capacidades capacidades = Capacidades();
      expect(capacidades.puedeLlamar, isTrue);
      expect(capacidades.requiereDialogoDePermiso, isTrue);
    });

    test('en iOS se puede llamar y se pide permiso', () {
      comoSiFuera(TargetPlatform.iOS);

      const Capacidades capacidades = Capacidades();
      expect(capacidades.puedeLlamar, isTrue);
      expect(capacidades.requiereDialogoDePermiso, isTrue);
    });

    test('en escritorio no hay discador ni diálogo de permiso', () {
      comoSiFuera(TargetPlatform.windows);

      const Capacidades capacidades = Capacidades();
      expect(capacidades.puedeLlamar, isFalse);
      expect(capacidades.requiereDialogoDePermiso, isFalse);
    });
  });

  group('Politicas', () {
    test('el número de emergencias es el de Argentina', () {
      // No depende de la plataforma: es una decisión del municipio.
      expect(const Politicas().numeroDeEmergencias, '911');
    });

    test('el aviso de que no es una emergencia no está vacío', () {
      expect(const Politicas().avisoDeNoEmergencia, isNotEmpty);
    });
  });
}
