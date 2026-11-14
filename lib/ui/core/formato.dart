// Funciones de formato que usan varias pantallas. Viven en ui/core/ para
// que nadie tenga que copiarlas.

/// Cuántos minutos tiene que tener un dato para dejar de ser "en vivo".
const int minutosEnVivo = 2;

/// Convierte una antigüedad en el texto que ve el vecino.
///
/// Hasta [minutosEnVivo] el dato se muestra como "En vivo"; después, con
/// los minutos que pasaron. Es la forma honesta de mostrarlo que pidió
/// la clienta: prefiere el "en vivo", pero sin mentir.
String antiguedadTexto(Duration desdeLaActualizacion) {
  final int minutos = desdeLaActualizacion.inMinutes;
  if (minutos < minutosEnVivo) return 'En vivo';
  return 'Actualizado hace $minutos min';
}

/// Una fecha como la escribiría una persona: 06/10/2026.
String fechaTexto(DateTime fecha) {
  final String dia = fecha.day.toString().padLeft(2, '0');
  final String mes = fecha.month.toString().padLeft(2, '0');
  return '$dia/$mes/${fecha.year}';
}

/// Fecha y hora: 06/10/2026 14:05.
String fechaConHora(DateTime fecha) {
  final String hora = fecha.hour.toString().padLeft(2, '0');
  final String minutos = fecha.minute.toString().padLeft(2, '0');
  return '${fechaTexto(fecha)} $hora:$minutos';
}

/// Cuántos días tardó en resolverse, para el detalle del reporte.
String demoraTexto(int dias) {
  if (dias == 0) return 'Resuelto el mismo día';
  if (dias == 1) return 'Resuelto en 1 día';
  return 'Resuelto en $dias días';
}

/// Un promedio de días con un decimal y coma: "3,5 días".
String diasTexto(double dias) {
  final String numero = dias.toStringAsFixed(1).replaceAll('.', ',');
  return '$numero días';
}

/// Un porcentaje sin decimales: "60%".
String porcentajeTexto(double porcentaje) => '${porcentaje.round()}%';

/// La clave "2026-10" como la lee una persona: "octubre 2026".
///
/// Si la clave no tiene la forma esperada se devuelve tal cual: es un
/// dato que viene del servidor y no vale romper la pantalla por eso.
String mesTexto(String clave) {
  final List<String> partes = clave.split('-');
  if (partes.length != 2) return clave;

  final int mes = int.tryParse(partes[1]) ?? 0;
  if (mes < 1 || mes > nombresDeMeses.length) return clave;

  return '${nombresDeMeses[mes - 1]} ${partes[0]}';
}

const List<String> nombresDeMeses = [
  'enero',
  'febrero',
  'marzo',
  'abril',
  'mayo',
  'junio',
  'julio',
  'agosto',
  'septiembre',
  'octubre',
  'noviembre',
  'diciembre',
];
