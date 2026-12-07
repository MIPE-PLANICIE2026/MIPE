import 'offline_sync_service.dart';

class IcaCatalogosData {
  const IcaCatalogosData({
    required this.variedades,
    required this.observacionesPlagas,
    required this.accionesTomadas,
    required this.accionesPoscosecha,
  });

  final List<String> variedades;
  final List<String> observacionesPlagas;
  final List<String> accionesTomadas;
  final List<String> accionesPoscosecha;
}

class IcaCatalogosService {
  static const List<int> totalTallosOpciones = [20, 40, 60, 80];

  static const List<double> incidenciaOpciones = [
    0.0,
    1.2,
    2.5,
    3.7,
    5.0,
    6.2,
    7.5,
    8.7,
    10.0,
    11.2,
    12.5,
  ];

  static const List<String> variedadesPorDefecto = [
    'Caronte',
    'Bizet',
    'Chopin',
    'Zeppelin',
    'Capricho',
    'Caramel',
    'Selva',
    'Farida',
    'Prinz',
    'Metalica',
    'Nobbio Burgundy',
    'Nobbio Party',
    'Olympia',
    'Boheme',
    'Royal Damascus',
    'Nobbio Cherry',
    'Alicia',
    'Minerva',
    'Nobbio Violet',
    'Cheerio',
    'Komanchi',
    'Fiesta Komachi',
    'Zenit',
    'Megan',
    'Tangelo°',
    'Trueno',
    'Brut',
    'Novia',
    'Montoya',
    'Corvette',
    'Doncel',
    'K444',
    'Epic',
    'J087°',
    'Verona',
    'Golem',
    'Zafiro',
    '17ST036°',
    'Daniko',
    'Grand Slam',
    'PV13496°',
    'Virgilio',
    'Diamante',
    'I144°',
    'Miranda',
    'F136',
    'Moon Light',
    'Petra',
    'Diletta',
    'Gioele',
  ];

  static const List<String> observacionesPlagasPorDefecto = [
    'Ninguna',
    'Ácaros',
    'Áfidos',
    'Babosa',
    'Botrytis Basal',
    'Botrytis Flor',
    'Fusarium oxisporum',
    'Fusarium roseum',
    'Heterosporium',
    'Lepidoptera daño',
    'Moldeó velloso',
    'Bordes Quemados',
    'Thrips flor',
    'Thrips brote',
  ];

  static final List<String> accionesTomadasPorDefecto = [
    'N/A',
    for (int bloque = 401; bloque <= 445; bloque++)
      'Eliminar Vegetal Bloque $bloque',
  ];

  static const List<String> accionesPoscosechaPorDefecto = ['Ninguna'];

  static String formatIsoDate(DateTime d) {
    final y = d.year.toString().padLeft(4, '0');
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '$y-$m-$day';
  }

  static String formatTabDate(DateTime d) {
    final day = d.day.toString().padLeft(2, '0');
    final m = d.month.toString().padLeft(2, '0');
    final y = d.year.toString().padLeft(4, '0');
    return '$day-$m-$y';
  }

  static String formatExcelDate(DateTime d) {
    return '${d.day}/${d.month}/${d.year}';
  }

  static DateTime? parseFechaIso(dynamic raw) {
    if (raw == null) return null;
    final text = raw.toString().trim();
    if (text.isEmpty) return null;
    final soloFecha = text.length >= 10 ? text.substring(0, 10) : text;
    return DateTime.tryParse(soloFecha);
  }

  static String formatIncidencia(num value) {
    final d = value.toDouble();
    if (d == d.roundToDouble()) return d.toInt().toString();
    return d.toString();
  }

  static String formatIncidenciaComa(num value) {
    return formatIncidencia(value).replaceAll('.', ',');
  }

  static Future<IcaCatalogosData> cargar({
    required String supabaseUrl,
    required String apiKey,
    bool cacheFirst = true,
  }) async {
    final headers = <String, String>{
      'apikey': apiKey,
      'Authorization': 'Bearer $apiKey',
    };

    final results = await Future.wait([
      _cargarLista(
        tabla: 'ica_variedades',
        cacheKey: 'cache_ica_variedades',
        supabaseUrl: supabaseUrl,
        headers: headers,
        fallback: variedadesPorDefecto,
        cacheFirst: cacheFirst,
      ),
      _cargarLista(
        tabla: 'ica_observaciones_plagas',
        cacheKey: 'cache_ica_observaciones_plagas',
        supabaseUrl: supabaseUrl,
        headers: headers,
        fallback: observacionesPlagasPorDefecto,
        cacheFirst: cacheFirst,
        prioridadInicial: 'Ninguna',
      ),
      _cargarLista(
        tabla: 'ica_acciones_tomadas',
        cacheKey: 'cache_ica_acciones_tomadas',
        supabaseUrl: supabaseUrl,
        headers: headers,
        fallback: accionesTomadasPorDefecto,
        cacheFirst: cacheFirst,
        prioridadInicial: 'N/A',
      ),
      _cargarLista(
        tabla: 'ica_acciones_poscosecha',
        cacheKey: 'cache_ica_acciones_poscosecha',
        supabaseUrl: supabaseUrl,
        headers: headers,
        fallback: accionesPoscosechaPorDefecto,
        cacheFirst: cacheFirst,
        prioridadInicial: 'Ninguna',
      ),
    ]);

    return IcaCatalogosData(
      variedades: results[0],
      observacionesPlagas: results[1],
      accionesTomadas: results[2],
      accionesPoscosecha: results[3],
    );
  }

  static Future<List<String>> _cargarLista({
    required String tabla,
    required String cacheKey,
    required String supabaseUrl,
    required Map<String, String> headers,
    required List<String> fallback,
    required bool cacheFirst,
    String? prioridadInicial,
  }) async {
    try {
      final url = Uri.parse(
        '$supabaseUrl/rest/v1/$tabla?select=nombre&activo=eq.true&order=nombre.asc',
      );
      final rawList = await OfflineSyncService.fetchListWithCache(
        cacheKey: cacheKey,
        url: url,
        headers: headers,
        cacheFirst: cacheFirst,
      );

      final items =
          rawList
              .map((e) => (e is Map ? e['nombre'] : null)?.toString().trim() ?? '')
              .where((s) => s.isNotEmpty)
              .toSet()
              .toList();

      if (items.isEmpty) {
        return List<String>.from(fallback);
      }

      if (prioridadInicial != null) {
        final idx = items.indexWhere(
          (e) => e.toLowerCase() == prioridadInicial.toLowerCase(),
        );
        if (idx > 0) {
          final item = items.removeAt(idx);
          items.insert(0, item);
        }
      }
      return items;
    } catch (_) {
      return List<String>.from(fallback);
    }
  }
}
