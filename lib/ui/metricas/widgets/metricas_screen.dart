import 'package:flutter/material.dart';

import '../../../domain/models/metricas.dart';
import '../../core/formato.dart';
import '../../core/medidas.dart';
import '../../core/tema.dart';
import '../../reportes/view_models/reportes_viewmodel.dart';

/// El panel de métricas que pidió el municipio.
///
/// Es StatefulWidget y se suscribe al ViewModel a mano, en vez de usar
/// ListenableBuilder, porque guarda el resultado del cálculo: así las
/// métricas se recalculan cuando cambian los reportes y no en cada build
/// (al rotar, al abrirse el teclado, al cambiar el tema).
///
/// Por eso también necesita didUpdateWidget: si el padre le pasa otro
/// ViewModel, hay que dejar de escuchar al viejo y escuchar al nuevo.
class MetricasScreen extends StatefulWidget {
  const MetricasScreen({super.key, required this.viewModel});

  final ReportesViewModel viewModel;

  @override
  State<MetricasScreen> createState() => _MetricasScreenState();
}

class _MetricasScreenState extends State<MetricasScreen> {
  late Metricas _metricas;

  @override
  void initState() {
    super.initState();
    widget.viewModel.addListener(_alAvisarElViewModel);
    // Acá se asigna directo y no con setState: initState corre dentro
    // del build del padre y todavía no hay nada dibujado que avisar.
    _recalcular();
  }

  @override
  void didUpdateWidget(MetricasScreen anterior) {
    super.didUpdateWidget(anterior);
    if (anterior.viewModel == widget.viewModel) return;

    anterior.viewModel.removeListener(_alAvisarElViewModel);
    widget.viewModel.addListener(_alAvisarElViewModel);
    _recalcular(); // después de didUpdateWidget siempre viene un build
  }

  @override
  void dispose() {
    // Si no se saca el listener, el ViewModel sigue avisándole a una
    // pantalla que ya no existe.
    widget.viewModel.removeListener(_alAvisarElViewModel);
    super.dispose();
  }

  void _recalcular() {
    _metricas = Metricas.de(widget.viewModel.reportes);
  }

  void _alAvisarElViewModel() => setState(_recalcular);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Métricas')),
      body: SafeArea(
        // En una ventana ancha el contenido no se estira de punta a
        // punta: queda centrado con un ancho máximo.
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: anchoMaximoDeContenido),
            child: _cuerpo(),
          ),
        ),
      ),
    );
  }

  Widget _cuerpo() {
    if (!_metricas.hayDatos) return const _SinDatos();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _Tarjetas(metricas: _metricas),
        const SizedBox(height: 8),
        _Seccion(
          titulo: 'Reportes por mes',
          filas: [
            for (final MapEntry<String, int> par in _metricas.porMes.entries)
              _Fila(nombre: mesTexto(par.key), valor: '${par.value}'),
          ],
        ),
        _Seccion(
          titulo: 'Reportes por zona',
          filas: [
            for (final MapEntry<String, int> par in _metricas.porZona.entries)
              _Fila(nombre: par.key, valor: '${par.value}'),
          ],
        ),
        _Seccion(
          titulo: 'Tiempo promedio por tipo',
          vacio: 'Todavía no se resolvió ninguno.',
          filas: [
            for (final MapEntry<String, double> par
                in _metricas.promedioPorCategoria.entries)
              _Fila(nombre: par.key, valor: diasTexto(par.value)),
          ],
        ),
        const Padding(
          padding: EdgeInsets.only(top: 8),
          child: Text(
            'Se calculan sobre los reportes que ves en la app. El '
            'municipio todavía no fijó una meta: eso queda para después '
            'del piloto.',
            style: estiloSecundario,
          ),
        ),
      ],
    );
  }
}

/// Las cuatro métricas de arriba, en una grilla.
///
/// Es GridView y no una Row porque así la cantidad de columnas la decide
/// el ancho de la ventana: le damos el ancho máximo de cada tarjeta y
/// Flutter calcula cuántas entran.
class _Tarjetas extends StatelessWidget {
  const _Tarjetas({required this.metricas});

  final Metricas metricas;

  @override
  Widget build(BuildContext context) {
    // En una variable local para poder preguntar si es null y usarla.
    final double? promedio = metricas.promedioDeDias;

    final List<_Tarjeta> tarjetas = [
      _Tarjeta(titulo: 'Reportes', valor: '${metricas.total}'),
      _Tarjeta(
        titulo: 'Resueltos',
        valor: porcentajeTexto(metricas.porcentajeResuelto),
        detalle: '${metricas.resueltos} de ${metricas.total}',
        color: verde,
      ),
      _Tarjeta(
        titulo: 'Sin resolver',
        valor: '${metricas.sinResolver}',
        color: naranja,
      ),
      _Tarjeta(
        titulo: 'Demora promedio',
        valor: promedio == null ? 'Sin datos' : diasTexto(promedio),
        detalle: promedio == null ? 'Falta resolver alguno' : null,
      ),
    ];

    // shrinkWrap y physics: la grilla no scrollea sola, va adentro del
    // ListView de la pantalla y se deja medir por su contenido.
    return GridView.builder(
      shrinkWrap: true,
      primary: false,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: tarjetas.length,
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: anchoMaximoDeTarjeta,
        childAspectRatio: 1.4,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
      ),
      itemBuilder: (context, i) => tarjetas[i],
    );
  }
}

class _Tarjeta extends StatelessWidget {
  const _Tarjeta({
    required this.titulo,
    required this.valor,
    this.detalle,
    this.color = textoOscuro,
  });

  final String titulo;
  final String valor;
  final String? detalle;
  final Color color;

  @override
  Widget build(BuildContext context) {
    // Copia local: así se puede preguntar si es null y después usarla.
    final String? detalleOpcional = detalle;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: borde),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(titulo, style: estiloSecundario),
          const SizedBox(height: 6),
          // FittedBox encoge el número si la tarjeta queda angosta, en
          // vez de cortarlo con tres puntitos.
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              valor,
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ),
          if (detalleOpcional != null)
            Text(
              detalleOpcional,
              style: const TextStyle(fontSize: 11, color: gris),
            ),
        ],
      ),
    );
  }
}

class _Seccion extends StatelessWidget {
  const _Seccion({required this.titulo, required this.filas, this.vacio});

  final String titulo;
  final List<_Fila> filas;

  /// Qué decir cuando no hay ninguna fila.
  final String? vacio;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            titulo,
            style: const TextStyle(
              color: verdeBoton,
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 4),
          if (filas.isEmpty)
            Text(vacio ?? 'Sin datos', style: estiloSecundario)
          else
            ...filas,
        ],
      ),
    );
  }
}

class _Fila extends StatelessWidget {
  const _Fila({required this.nombre, required this.valor});

  final String nombre;
  final String valor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          // Expanded evita que un nombre largo empuje al valor afuera.
          Expanded(child: Text(nombre)),
          Text(valor, style: const TextStyle(fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}

class _SinDatos extends StatelessWidget {
  const _SinDatos();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.insights_outlined, size: 56, color: gris),
            SizedBox(height: 16),
            Text('Todavía no hay nada que medir', style: estiloTitulo),
            SizedBox(height: 8),
            Text(
              'Las métricas se calculan sobre tus reportes. Cargá el '
              'primero desde el mapa.',
              style: estiloSecundario,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
