import 'package:ecoruta/data/preferencias/preferencias.dart';
import 'package:ecoruta/domain/models/borrador.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

// Pruebas de las preferencias, con un almacenamiento en memoria en lugar
// del del teléfono. Funciona porque `Preferencias` recibe la instancia
// por constructor.

void main() {
  test('una clave que nunca se guardó usa el valor por defecto', () async {
    final preferencias = preferenciasEnMemoria();

    // getBool devuelve null cuando la clave no existe: el valor por
    // defecto lo decide nuestro código, en un solo lugar.
    //
    // Los avisos arrancan apagados: mostrarlos encendidos sin haberle
    // pedido el permiso al sistema sería mentirle al vecino.
    expect(await preferencias.avisosActivados(), isFalse);
    expect(await preferencias.bienvenidaVista(), isFalse);
  });

  test('lo guardado sobrevive a "cerrar y abrir" la app', () async {
    final preferencias = preferenciasEnMemoria();
    await preferencias.guardarAvisos(false);

    // Una instancia nueva sobre el mismo almacenamiento es como volver a
    // abrir la app. Si ve lo que guardó la primera, persiste.
    final segundaVez = Preferencias(SharedPreferencesAsync());

    expect(await segundaVez.avisosActivados(), isFalse);
  });

  test('el borrador se guarda y se recupera entero', () async {
    final preferencias = preferenciasEnMemoria();

    await preferencias.guardarBorrador(
      const Borrador(
        tipo: 'Pozo o bache',
        direccion: 'Mitre 450',
        comentario: 'ocupa medio carril',
      ),
    );
    final leido = await preferencias.leerBorrador();

    expect(leido.tipo, 'Pozo o bache');
    expect(leido.direccion, 'Mitre 450');
    expect(leido.comentario, 'ocupa medio carril');
    expect(leido.tieneAlgo, isTrue);
  });

  test('sin nada guardado, el borrador viene vacío', () async {
    final preferencias = preferenciasEnMemoria();

    expect((await preferencias.leerBorrador()).estaVacio, isTrue);
  });

  test('borrar el borrador no toca las otras preferencias', () async {
    final preferencias = preferenciasEnMemoria();
    await preferencias.guardarAvisos(true);
    await preferencias.guardarBorrador(const Borrador(direccion: 'Mitre 450'));

    await preferencias.borrarBorrador();

    expect((await preferencias.leerBorrador()).estaVacio, isTrue);
    // Guardamos `true` justamente porque el valor por defecto es
    // `false`: si borrarBorrador tocara esta clave, la prueba lo vería.
    expect(await preferencias.avisosActivados(), isTrue);
  });

  test('borrarTodo deja la app como recién instalada', () async {
    final preferencias = preferenciasEnMemoria();
    await preferencias.guardarAvisos(true);
    await preferencias.marcarBienvenidaVista();

    await preferencias.borrarTodo();

    // Vuelven los valores por defecto: apagado y bienvenida sin ver.
    expect(await preferencias.avisosActivados(), isFalse);
    expect(await preferencias.bienvenidaVista(), isFalse);
  });
}
