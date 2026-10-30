/// Los tres estados por los que pasa cualquier pantalla que espera datos.
///
/// Un enum y no un `int` con 0, 1 y 2: si alguien escribe un valor que no
/// existe, el error lo marca el compilador.
enum EstadoCarga { cargando, exito, error }
