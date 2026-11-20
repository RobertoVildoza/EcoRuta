// Hook PostToolUse: corre `dart format` sobre el .dart que Claude acaba de
// editar o escribir. Nada más: analyze y las pruebas tardan, y un hook lento
// se termina desactivando.
//
// Está en Dart y no en Python porque el proyecto ya necesita Dart: así no
// suma una dependencia que, si falta, hace que el hook no haga nada sin
// avisar. Usa dart:io porque es una herramienta de desarrollo, no código de
// lib/, donde esa regla sí rige.
//
// Termina siempre en 0: un fallo de formato no debe frenar la edición. Lo
// que falle se cuenta por stderr.
import 'dart:convert';
import 'dart:io';

Future<void> main() async {
  try {
    final entrada = await stdin.transform(utf8.decoder).join();
    final datos = jsonDecode(entrada) as Map<String, dynamic>;
    final herramienta = datos['tool_input'] as Map<String, dynamic>?;
    final ruta = herramienta?['file_path'] as String? ?? '';
    if (!ruta.endsWith('.dart')) return;

    final resultado = await Process.run('dart', [
      'format',
      ruta,
    ], runInShell: true);
    if (resultado.exitCode != 0) {
      stderr.writeln(
        'formatear_dart: dart format falló en $ruta\n${resultado.stderr}',
      );
    }
  } catch (error) {
    stderr.writeln('formatear_dart: no se pudo formatear ($error)');
  }
}
