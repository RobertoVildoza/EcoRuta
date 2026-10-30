// LA HORA TAMBIÉN ES UNA DEPENDENCIA.
//
// Si un ViewModel llamara directo a `DateTime.now()`, una prueba como
// "el reporte resuelto guarda la fecha de resolución" daría distinto
// según la hora en que se corra. Con un reloj inyectado, la prueba fija
// la hora y el resultado es siempre el mismo.

abstract class Reloj {
  DateTime ahora();
}

/// El reloj de verdad.
class RelojDelSistema implements Reloj {
  const RelojDelSistema();

  @override
  DateTime ahora() => DateTime.now();
}
