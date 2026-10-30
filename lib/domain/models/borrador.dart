// Lo que el vecino escribió en el formulario y todavía no envió.
//
// Dart puro, como el resto del dominio. Existe porque el borrador cruza
// dos capas —lo guarda la pantalla, lo persisten las preferencias— y
// pasar tres Strings sueltos por todos lados se presta a confundirlos.

class Borrador {
  const Borrador({this.tipo = '', this.direccion = '', this.comentario = ''});

  /// El tipo de incidente elegido, o vacío si no eligió ninguno.
  final String tipo;

  final String direccion;

  final String comentario;

  /// Un borrador vacío no vale la pena restaurarlo.
  bool get estaVacio => tipo.isEmpty && direccion.isEmpty && comentario.isEmpty;

  bool get tieneAlgo => !estaVacio;
}
