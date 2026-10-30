// POLÍTICAS: lo que la app DEBE hacer.
//
// Acá viven las reglas que no dependen del dispositivo sino de alguien
// que las decide: el municipio, el área de Legal, la ley. Conviene tener
// esta clase desde el principio, aunque arranque con dos reglas: cuando
// aparezcan más, ya tienen dónde ir.
//
// Las dos de abajo las propuso el equipo y están elevadas al municipio
// para su revisión. Viven en un solo lugar justamente por eso: cuando
// vuelvan confirmadas o corregidas, se cambia acá y en ningún otro lado.

class Politicas {
  const Politicas();

  /// El número de emergencias que corresponde mostrar.
  ///
  /// Es una política y no una constante suelta porque depende del país:
  /// si la app se usara fuera de Argentina, cambia.
  String get numeroDeEmergencias => '911';

  /// El aviso de que un reporte no reemplaza a una llamada al 911.
  ///
  /// Texto propuesto por el equipo, pendiente de revisión del municipio:
  /// por eso no se reescribe en cada pantalla.
  String get avisoDeNoEmergencia =>
      'Este reporte no es un canal de emergencias: el municipio lo '
      'revisa, pero no responde en el momento.';
}
