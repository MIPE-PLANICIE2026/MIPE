import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'firma_captura_dialog.dart';
import 'firma_digital_service.dart';
import 'ica_catalogos.dart';
import 'ica_excel_service.dart';
import 'login_controller.dart';
import 'offline_sync_service.dart';

class _IcaSheetRow {
  _IcaSheetRow({
    this.id,
    this.variedad,
    this.totalTallos,
    this.presenciaTrips,
    this.porcentajeIncidencia,
    this.observacionPlaga,
    this.accionTomada,
    this.materialesNoPermitidos,
    this.accionPoscosecha,
    this.monitor,
    this.asistenteTecnico,
    this.cuadroManual,
    this.firmaMonitorBase64,
    this.firmaJefeMipeBase64,
    this.pendienteSync = false,
    this.dirty = false,
  });

  dynamic id;
  String? variedad;
  int? totalTallos;
  bool? presenciaTrips;
  double? porcentajeIncidencia;
  String? observacionPlaga;
  String? accionTomada;
  bool? materialesNoPermitidos;
  String? accionPoscosecha;
  String? monitor;
  String? asistenteTecnico;
  String? cuadroManual;
  String? firmaMonitorBase64;
  String? firmaJefeMipeBase64;
  bool pendienteSync;
  bool dirty;

  bool get tieneAlgunDato =>
      (variedad != null && variedad!.trim().isNotEmpty) ||
      totalTallos != null ||
      presenciaTrips != null ||
      porcentajeIncidencia != null ||
      (observacionPlaga != null && observacionPlaga!.trim().isNotEmpty) ||
      (accionTomada != null && accionTomada!.trim().isNotEmpty) ||
      materialesNoPermitidos != null ||
      (accionPoscosecha != null && accionPoscosecha!.trim().isNotEmpty);

  void limpiar() {
    variedad = null;
    totalTallos = null;
    presenciaTrips = null;
    porcentajeIncidencia = null;
    observacionPlaga = null;
    accionTomada = null;
    materialesNoPermitidos = null;
    accionPoscosecha = null;
    dirty = false;
  }

  Map<String, dynamic> toDraftMap({int? rowIndex}) {
    return {
      if (rowIndex != null) 'row_index': rowIndex,
      'variedad': variedad,
      'Total_Tallos': totalTallos,
      'presencia_trips': presenciaTrips,
      'porcentaje_incidencia': porcentajeIncidencia,
      'observacion_plaga': observacionPlaga,
      'accion_tomada': accionTomada,
      'materiales_no_permitidos': materialesNoPermitidos,
      'accion_poscosecha': accionPoscosecha,
    };
  }

  void aplicarBorrador(Map<String, dynamic> map) {
    variedad = map['variedad']?.toString();
    totalTallos =
        map['Total_Tallos'] is int
            ? map['Total_Tallos'] as int
            : int.tryParse((map['Total_Tallos'] ?? '').toString());
    presenciaTrips = map['presencia_trips'] is bool
        ? map['presencia_trips'] as bool
        : null;
    final incRaw = map['porcentaje_incidencia'];
    porcentajeIncidencia =
        incRaw is num
            ? incRaw.toDouble()
            : double.tryParse((incRaw ?? '').toString().replaceAll(',', '.'));
    observacionPlaga = map['observacion_plaga']?.toString();
    accionTomada = map['accion_tomada']?.toString();
    materialesNoPermitidos = map['materiales_no_permitidos'] is bool
        ? map['materiales_no_permitidos'] as bool
        : null;
    accionPoscosecha = map['accion_poscosecha']?.toString();
    dirty = true;
  }

  Map<String, dynamic> toMap({
    required DateTime fecha,
    required String monitorFallback,
    required String asistenteFallback,
    String cuadroManualFallback = '',
    String? firmaMonitorFallback,
    String? firmaJefeMipeFallback,
    String? identificacionRegistra,
  }) {
    final cuadro =
        cuadroManualFallback.trim().isNotEmpty
            ? cuadroManualFallback.trim()
            : (cuadroManual ?? '').trim();
    final firmaMonitor =
        (firmaMonitorFallback ?? '').trim().isNotEmpty
            ? firmaMonitorFallback!.trim()
            : (firmaMonitorBase64 ?? '').trim();
    final firma =
        (firmaJefeMipeFallback ?? '').trim().isNotEmpty
            ? firmaJefeMipeFallback!.trim()
            : (firmaJefeMipeBase64 ?? '').trim();
    return {
      if (id != null) 'id': id,
      'fecha': IcaCatalogosService.formatIsoDate(fecha),
      'monitor': monitorFallback,
      'asistente_tecnico': asistenteFallback,
      'variedad': (variedad ?? '').trim(),
      'total_tallos': totalTallos,
      'presencia_trips': presenciaTrips,
      'porcentaje_incidencia': porcentajeIncidencia,
      'observacion_plaga':
          (observacionPlaga == null || observacionPlaga!.trim().isEmpty)
              ? null
              : observacionPlaga!.trim(),
      'accion_tomada':
          (accionTomada == null || accionTomada!.trim().isEmpty)
              ? null
              : accionTomada!.trim(),
      'materiales_no_permitidos': materialesNoPermitidos,
      'accion_poscosecha':
          (accionPoscosecha == null || accionPoscosecha!.trim().isEmpty)
              ? null
              : accionPoscosecha!.trim(),
      if (cuadro.isNotEmpty) 'cuadro_manual': cuadro,
      if (firmaMonitor.isNotEmpty) 'firma_monitor_base64': firmaMonitor,
      if (firma.isNotEmpty) 'firma_jefe_mipe_base64': firma,
      if (identificacionRegistra != null)
        'identificacion_registra': identificacionRegistra,
    };
  }

  factory _IcaSheetRow.fromMap(Map<String, dynamic> map) {
    bool? parseBoolNullable(dynamic v) {
      if (v == null) return null;
      if (v is bool) return v;
      final s = v.toString().trim().toLowerCase();
      if (s == 'true' || s == '1' || s == 'si' || s == 'sí' || s == 's') {
        return true;
      }
      if (s == 'false' || s == '0' || s == 'no' || s == 'n') {
        return false;
      }
      return null;
    }

    return _IcaSheetRow(
      id: map['id'],
      variedad: (map['variedad'] ?? '').toString().trim().isEmpty
          ? null
          : map['variedad'].toString().trim(),
      totalTallos: int.tryParse(
        (map['total_tallos'] ?? map['Total_Tallos'] ?? '').toString(),
      ),
      presenciaTrips: parseBoolNullable(
        map['presencia_trips'] ?? map['presencia_THRITS'],
      ),
      porcentajeIncidencia: double.tryParse(
        (map['porcentaje_incidencia'] ?? '').toString().replaceAll(',', '.'),
      ),
      observacionPlaga:
          (map['observacion_plaga'] ?? '').toString().trim().isEmpty
              ? null
              : map['observacion_plaga'].toString().trim(),
      accionTomada:
          (map['accion_tomada'] ?? '').toString().trim().isEmpty
              ? null
              : map['accion_tomada'].toString().trim(),
      materialesNoPermitidos: parseBoolNullable(
        map['materiales_no_permitidos'],
      ),
      accionPoscosecha:
          (map['accion_poscosecha'] ?? '').toString().trim().isEmpty
              ? null
              : map['accion_poscosecha'].toString().trim(),
      monitor: map['monitor']?.toString().trim(),
      asistenteTecnico: map['asistente_tecnico']?.toString().trim(),
      cuadroManual: map['cuadro_manual']?.toString().trim(),
      firmaMonitorBase64: map['firma_monitor_base64']?.toString().trim(),
      firmaJefeMipeBase64: map['firma_jefe_mipe_base64']?.toString().trim(),
      pendienteSync: map['_pendiente_sync'] == true,
      dirty: false,
    );
  }
}

class HistorialIcaPage extends StatefulWidget {
  const HistorialIcaPage({super.key});

  @override
  State<HistorialIcaPage> createState() => _HistorialIcaPageState();
}

class _HistorialIcaPageState extends State<HistorialIcaPage> {
  static const Color _teal = Color(0xFF00897B);
  static const Color _darkTeal = Color(0xFF005B4F);
  static const Color _excelHeaderBg = Color(0xFFEBF1DE);
  static const double _sheetWidth = 1412.0;
  static const int _totalFilasHoja = 500;

  static const String _prefMonitorKey = 'ica_ultimo_monitor';
  static const String _prefAsistenteKey = 'ica_ultimo_asistente';
  static const String _prefBorradoresKey = 'ica_borradores_planilla_v1';

  final LoginController _login = Get.find<LoginController>();
  final TextEditingController _monitorController = TextEditingController();
  final TextEditingController _asistenteController = TextEditingController();
  final TextEditingController _cuadroManualController = TextEditingController();
  final ScrollController _tabsScrollController = ScrollController();
  final ScrollController _verticalScrollController = ScrollController();
  final ScrollController _horizontalScrollController = ScrollController();
  final ValueNotifier<({int dirty, bool hayCambios})> _estadoCambiosNotifier =
      ValueNotifier((dirty: 0, hayCambios: false));

  DateTime _fechaSeleccionada = DateTime(
    DateTime.now().year,
    DateTime.now().month,
    DateTime.now().day,
  );

  IcaCatalogosData _catalogos = IcaCatalogosData(
    variedades: IcaCatalogosService.variedadesPorDefecto,
    observacionesPlagas: IcaCatalogosService.observacionesPlagasPorDefecto,
    accionesTomadas: IcaCatalogosService.accionesTomadasPorDefecto,
    accionesPoscosecha: IcaCatalogosService.accionesPoscosechaPorDefecto,
  );

  List<Map<String, dynamic>> _registrosMes = [];
  List<_IcaSheetRow> _filasDia = [];
  Map<String, Map<String, dynamic>> _borradoresPorFecha = {};
  Map<int, int> _conteoPorDiaDelMes = const {};
  String? _ultimoSnapshotMes;

  bool _cargando = true;
  bool _guardando = false;
  bool _exportando = false;
  bool _encabezadoModificado = false;
  bool _programandoTexto = false;
  String _monitorDefecto = 'Daniela Barrera';
  String _asistenteDefecto = 'Cristian Mauricio Araque Serrano';
  String _modoFirma = 'predeterminada';
  String? _firmaMonitoraPredeterminada;
  String? _firmaMonitoraCapturada;
  String? _firmaJefeMipeCapturada;
  Timer? _refreshTimer;

  String? get _firmaMonitoraVisible {
    if ((_firmaMonitoraCapturada ?? '').trim().isNotEmpty) {
      return _firmaMonitoraCapturada!.trim();
    }
    if (_modoFirma == 'predeterminada' &&
        (_firmaMonitoraPredeterminada ?? '').trim().isNotEmpty) {
      return _firmaMonitoraPredeterminada!.trim();
    }
    return null;
  }

  String? get _firmaJefeMipeVisible {
    if ((_firmaJefeMipeCapturada ?? '').trim().isNotEmpty) {
      return _firmaJefeMipeCapturada!.trim();
    }
    return null;
  }

  bool get _puedeExportar {
    if (_login.esVisitante) {
      return _login.loggedInUser.value?['puede_exportar'] == true;
    }
    final user = _login.loggedInUser.value;
    final permisos =
        (user?['lectura']?.toString() ?? '')
            .toLowerCase()
            .split(',')
            .map((e) => e.trim())
            .toSet();
    return user?['admin']?.toString().trim().toUpperCase() == 'S' ||
        permisos.contains('exportar_excel') ||
        permisos.contains('ica');
  }

  bool get _puedeEditar => _login.visitantePuedeInsertar;

  @override
  void initState() {
    super.initState();
    _inicializar();
    _refreshTimer = Timer.periodic(const Duration(seconds: 30), (_) async {
      if (!mounted || _guardando) return;
      final pendientes = await OfflineSyncService.pendingCount();
      if (pendientes > 0) {
        await OfflineSyncService.syncPending(
          supabaseUrl: _login.supabaseUrl,
          apiKey: _login.apiKey,
        );
      }
      if (mounted && !_guardando) {
        await _cargarDatosMes(showLoading: false);
      }
    });
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    _monitorController.dispose();
    _asistenteController.dispose();
    _cuadroManualController.dispose();
    _tabsScrollController.dispose();
    _verticalScrollController.dispose();
    _horizontalScrollController.dispose();
    _estadoCambiosNotifier.dispose();
    super.dispose();
  }

  void _notificarEstadoCambios() {
    int dirty = 0;
    bool tieneGuardada = false;
    for (final f in _filasDia) {
      if (f.dirty && f.tieneAlgunDato) dirty++;
      if (f.id != null && !f.pendienteSync) tieneGuardada = true;
    }
    final hayCambios = dirty > 0 || (_encabezadoModificado && tieneGuardada);
    final actual = _estadoCambiosNotifier.value;
    if (actual.dirty != dirty || actual.hayCambios != hayCambios) {
      _estadoCambiosNotifier.value = (dirty: dirty, hayCambios: hayCambios);
    }
  }

  void _recalcularConteoMes() {
    final map = <int, int>{};
    for (final r in _registrosMes) {
      final f = IcaCatalogosService.parseFechaIso(r['fecha']);
      if (f != null &&
          f.year == _fechaSeleccionada.year &&
          f.month == _fechaSeleccionada.month) {
        map[f.day] = (map[f.day] ?? 0) + 1;
      }
    }
    for (final entry in _borradoresPorFecha.entries) {
      final f = IcaCatalogosService.parseFechaIso(entry.key);
      if (f != null &&
          f.year == _fechaSeleccionada.year &&
          f.month == _fechaSeleccionada.month) {
        final nuevas = entry.value['nuevas'];
        if (nuevas is List && nuevas.isNotEmpty) {
          map[f.day] = (map[f.day] ?? 0) + nuevas.length;
        }
      }
    }
    _conteoPorDiaDelMes = map;
  }

  Future<void> _inicializar() async {
    await Future.wait([
      _cargarEncabezadoPorDefecto(),
      _cargarBorradoresLocales(),
      _cargarFirmas(),
    ]);
    await Future.wait([_cargarCatalogos(), _cargarDatosMes()]);
  }

  Future<void> _cargarFirmas() async {
    try {
      final identificacion =
          (_login.loggedInUser.value?['identificacion'] ?? '')
              .toString()
              .trim();
      if (identificacion.isEmpty || _login.esVisitante) return;
      final password = _login.passwordEnMemoria;
      final firmas =
          password == null || password.isEmpty
              ? await FirmaDigitalService.leerCache(identificacion)
              : await FirmaDigitalService.obtenerFirmas(
                supabaseUrl: _login.supabaseUrl,
                apiKey: _login.apiKey,
                identificacion: identificacion,
                password: password,
              );
      if (!mounted) return;
      String? firmaPredeterminada;
      String modo = 'predeterminada';
      for (final f in firmas) {
        final id = f['identificacion']?.toString() ?? '';
        if (id == identificacion) {
          final img = f['firma_png_base64']?.toString().trim() ?? '';
          if (img.isNotEmpty) firmaPredeterminada = img;
          if (f['usar_firma_predeterminada'] == false) {
            modo = 'por_registro';
          }
          break;
        }
      }
      setState(() {
        _firmaMonitoraPredeterminada = firmaPredeterminada;
        _modoFirma = modo;
      });
    } catch (_) {}
  }

  Future<void> _cargarEncabezadoPorDefecto() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    final ultimoAsistente = (prefs.getString(_prefAsistenteKey) ?? '').trim();

    _monitorDefecto = 'Daniela Barrera';
    if (ultimoAsistente.isNotEmpty) {
      _asistenteDefecto = ultimoAsistente;
    }
    _sincronizarEncabezadoDia();
  }

  Future<void> _cargarBorradoresLocales() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefBorradoresKey);
    if (raw == null || raw.isEmpty) return;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        final parsed = <String, Map<String, dynamic>>{};
        decoded.forEach((key, value) {
          if (value is Map) {
            parsed[key.toString()] = Map<String, dynamic>.from(value);
          }
        });
        _borradoresPorFecha = parsed;
      }
    } catch (_) {}
  }

  Future<void> _persistirBorradores() async {
    final prefs = await SharedPreferences.getInstance();
    if (_borradoresPorFecha.isEmpty) {
      await prefs.remove(_prefBorradoresKey);
    } else {
      await prefs.setString(_prefBorradoresKey, jsonEncode(_borradoresPorFecha));
    }
  }

  Future<void> _guardarBorradorDiaActual() async {
    final iso = IcaCatalogosService.formatIsoDate(_fechaSeleccionada);
    final nuevas = <Map<String, dynamic>>[];
    final editadas = <String, Map<String, dynamic>>{};

    for (int i = 0; i < _filasDia.length; i++) {
      final f = _filasDia[i];
      if (f.pendienteSync) continue;
      if (f.id == null) {
        if (f.tieneAlgunDato) {
          nuevas.add(f.toDraftMap(rowIndex: i));
        }
      } else if (f.dirty) {
        editadas[f.id.toString()] = f.toDraftMap();
      }
    }

    if (nuevas.isEmpty && editadas.isEmpty && !_encabezadoModificado) {
      if (_borradoresPorFecha.remove(iso) != null) {
        _recalcularConteoMes();
        await _persistirBorradores();
      }
      return;
    }

    _borradoresPorFecha[iso] = {
      if (nuevas.isNotEmpty) 'nuevas': nuevas,
      if (editadas.isNotEmpty) 'editadas': editadas,
      if (_encabezadoModificado) ...{
        'encabezado_modificado': true,
        'monitor': _monitorController.text,
        'asistente': _asistenteController.text,
        'cuadro_manual': _cuadroManualController.text,
        if (_firmaMonitoraCapturada != null)
          'firma_monitor_base64': _firmaMonitoraCapturada,
        if (_firmaJefeMipeCapturada != null)
          'firma_jefe_mipe_base64': _firmaJefeMipeCapturada,
      },
    };
    _recalcularConteoMes();
    await _persistirBorradores();
  }

  Future<void> _cargarCatalogos() async {
    final data = await IcaCatalogosService.cargar(
      supabaseUrl: _login.supabaseUrl,
      apiKey: _login.apiKey,
    );
    if (mounted) {
      setState(() => _catalogos = data);
    }
  }

  List<Map<String, dynamic>> _construirRegistrosCombinados({
    required List<dynamic> remotos,
    required List<Map<String, dynamic>> pendientes,
    required Map<String, Map<String, dynamic>> patches,
    required Set<String> deletes,
    required int anio,
    required int mes,
  }) {
    final combinados = <Map<String, dynamic>>[];

    for (final r in remotos) {
      if (r is! Map) continue;
      final item = Map<String, dynamic>.from(r);
      final idStr = item['id']?.toString();
      if (idStr != null && deletes.contains(idStr)) {
        continue;
      }
      final f = IcaCatalogosService.parseFechaIso(item['fecha']);
      if (f == null || f.year != anio || f.month != mes) continue;

      if (idStr != null && patches.containsKey(idStr)) {
        item.addAll(patches[idStr]!);
        item['_pendiente_sync'] = true;
      }
      combinados.add(item);
    }

    // pendingRecords() devuelve lo más reciente primero; lo invertimos para
    // mantener el orden cronológico de llenado en la planilla.
    for (final p in pendientes.reversed) {
      final f = IcaCatalogosService.parseFechaIso(p['fecha']);
      if (f != null && f.year == anio && f.month == mes) {
        combinados.add(p);
      }
    }

    return combinados;
  }

  Future<void> _refrescarDesdeLocal({bool rebuildSnapshot = true}) async {
    final anio = _fechaSeleccionada.year;
    final mes = _fechaSeleccionada.month;
    final cacheKey = 'cache_ica_monitoreo_${anio}_$mes';

    final results = await Future.wait<dynamic>([
      OfflineSyncService.readCachedList(cacheKey),
      OfflineSyncService.pendingRecords('monitoreo_trips_poscosecha'),
      OfflineSyncService.pendingPatches('monitoreo_trips_poscosecha'),
      OfflineSyncService.pendingDeletes('monitoreo_trips_poscosecha'),
    ]);

    final combinados = _construirRegistrosCombinados(
      remotos: results[0] as List<dynamic>,
      pendientes: results[1] as List<Map<String, dynamic>>,
      patches: results[2] as Map<String, Map<String, dynamic>>,
      deletes: results[3] as Set<String>,
      anio: anio,
      mes: mes,
    );

    if (!mounted) return;
    setState(() {
      if (rebuildSnapshot) {
        _ultimoSnapshotMes = jsonEncode(combinados);
      }
      _registrosMes = combinados;
      _recalcularConteoMes();
      _reconstruirFilasDelDia();
      _cargando = false;
    });
  }

  Future<void> _cargarDatosMes({bool showLoading = true}) async {
    final anio = _fechaSeleccionada.year;
    final mes = _fechaSeleccionada.month;
    final cacheKey = 'cache_ica_monitoreo_${anio}_$mes';

    if (showLoading) {
      await _refrescarDesdeLocal(rebuildSnapshot: false);
    }

    try {
      final primerDia = IcaCatalogosService.formatIsoDate(DateTime(anio, mes, 1));
      final ultimoDia = IcaCatalogosService.formatIsoDate(
        DateTime(anio, mes + 1, 0),
      );

      final url = Uri.parse(
        '${_login.supabaseUrl}/rest/v1/monitoreo_trips_poscosecha'
        '?select=*&fecha=gte.$primerDia&fecha=lte.$ultimoDia'
        '&order=fecha.asc,id.asc',
      );

      final results = await Future.wait<dynamic>([
        OfflineSyncService.fetchListWithCache(
          cacheKey: cacheKey,
          url: url,
          headers: {
            'apikey': _login.apiKey,
            'Authorization': 'Bearer ${_login.apiKey}',
          },
        ),
        OfflineSyncService.pendingRecords('monitoreo_trips_poscosecha'),
        OfflineSyncService.pendingPatches('monitoreo_trips_poscosecha'),
        OfflineSyncService.pendingDeletes('monitoreo_trips_poscosecha'),
      ]);

      final combinados = _construirRegistrosCombinados(
        remotos: results[0] as List<dynamic>,
        pendientes: results[1] as List<Map<String, dynamic>>,
        patches: results[2] as Map<String, Map<String, dynamic>>,
        deletes: results[3] as Set<String>,
        anio: anio,
        mes: mes,
      );

      final snapshot = jsonEncode(combinados);
      if (snapshot == _ultimoSnapshotMes && _filasDia.isNotEmpty) {
        if (mounted && _cargando) setState(() => _cargando = false);
        return;
      }

      if (mounted) {
        setState(() {
          _ultimoSnapshotMes = snapshot;
          _registrosMes = combinados;
          _recalcularConteoMes();
          _reconstruirFilasDelDia();
          _cargando = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          if (_filasDia.isEmpty) _reconstruirFilasDelDia();
          _cargando = false;
        });
      }
    }
  }

  void _reconstruirFilasDelDia() {
    final iso = IcaCatalogosService.formatIsoDate(_fechaSeleccionada);
    final delDia =
        _registrosMes.where((r) {
          final f = IcaCatalogosService.parseFechaIso(r['fecha']);
          return f != null && IcaCatalogosService.formatIsoDate(f) == iso;
        }).toList();

    final filas = delDia.map(_IcaSheetRow.fromMap).toList();
    final savedCount = filas.length;

    final borrador = _borradoresPorFecha[iso];
    if (borrador != null) {
      final editadas = borrador['editadas'];
      if (editadas is Map) {
        for (final f in filas) {
          final idStr = f.id?.toString();
          if (idStr != null && !f.pendienteSync && editadas[idStr] is Map) {
            f.aplicarBorrador(Map<String, dynamic>.from(editadas[idStr] as Map));
          }
        }
      }

      while (filas.length < _totalFilasHoja) {
        filas.add(_IcaSheetRow());
      }

      final nuevas = borrador['nuevas'];
      if (nuevas is List) {
        int nextFree = savedCount;
        for (final raw in nuevas) {
          if (raw is! Map) continue;
          final draft = Map<String, dynamic>.from(raw);
          final desiredIdx =
              draft['row_index'] is int
                  ? draft['row_index'] as int
                  : int.tryParse((draft['row_index'] ?? '').toString());
          int targetIdx;
          if (desiredIdx != null &&
              desiredIdx >= savedCount &&
              desiredIdx < filas.length &&
              !filas[desiredIdx].tieneAlgunDato) {
            targetIdx = desiredIdx;
          } else {
            while (nextFree < filas.length && filas[nextFree].tieneAlgunDato) {
              nextFree++;
            }
            if (nextFree >= filas.length) {
              filas.add(_IcaSheetRow());
            }
            targetIdx = nextFree++;
          }
          filas[targetIdx].aplicarBorrador(draft);
        }
      }
    }

    while (filas.length < _totalFilasHoja) {
      filas.add(_IcaSheetRow());
    }

    _filasDia = filas;
    _encabezadoModificado = borrador?['encabezado_modificado'] == true;
    _sincronizarEncabezadoDia();
    if (borrador != null && borrador['encabezado_modificado'] == true) {
      _programandoTexto = true;
      _monitorController.text =
          (borrador['monitor'] ?? _monitorController.text).toString();
      _asistenteController.text =
          (borrador['asistente'] ?? _asistenteController.text).toString();
      _cuadroManualController.text =
          (borrador['cuadro_manual'] ?? _cuadroManualController.text)
              .toString();
      _programandoTexto = false;
      final firmaMonitorDraft =
          borrador['firma_monitor_base64']?.toString().trim();
      if (firmaMonitorDraft != null && firmaMonitorDraft.isNotEmpty) {
        _firmaMonitoraCapturada = firmaMonitorDraft;
      }
      final firmaDraft =
          borrador['firma_jefe_mipe_base64']?.toString().trim();
      if (firmaDraft != null && firmaDraft.isNotEmpty) {
        _firmaJefeMipeCapturada = firmaDraft;
      }
    }
    _notificarEstadoCambios();
  }

  void _sincronizarEncabezadoDia() {
    String monitor = _monitorDefecto;
    String asistente = _asistenteDefecto;
    String cuadroManual = '';
    String? firmaMonitorDia;
    String? firmaDia;
    for (final f in _filasDia) {
      if ((f.monitor ?? '').trim().isNotEmpty) {
        monitor = f.monitor!.trim();
        break;
      }
    }
    for (final f in _filasDia) {
      if ((f.asistenteTecnico ?? '').trim().isNotEmpty) {
        asistente = f.asistenteTecnico!.trim();
        break;
      }
    }
    for (final f in _filasDia) {
      if ((f.cuadroManual ?? '').trim().isNotEmpty) {
        cuadroManual = f.cuadroManual!.trim();
        break;
      }
    }
    for (final f in _filasDia) {
      if ((f.firmaMonitorBase64 ?? '').trim().isNotEmpty) {
        firmaMonitorDia = f.firmaMonitorBase64!.trim();
        break;
      }
    }
    for (final f in _filasDia) {
      if ((f.firmaJefeMipeBase64 ?? '').trim().isNotEmpty) {
        firmaDia = f.firmaJefeMipeBase64!.trim();
        break;
      }
    }
    _programandoTexto = true;
    _monitorController.text = monitor;
    _asistenteController.text = asistente;
    _cuadroManualController.text = cuadroManual;
    _programandoTexto = false;
    _firmaMonitoraCapturada = firmaMonitorDia;
    _firmaJefeMipeCapturada = firmaDia;
  }

  void _onFilaEditada(int index) {
    _notificarEstadoCambios();
    unawaited(_guardarBorradorDiaActual());
    if (_puedeEditar &&
        index == _filasDia.length - 1 &&
        _filasDia.last.tieneAlgunDato) {
      setState(() => _filasDia.add(_IcaSheetRow()));
    }
  }

  Future<void> _cambiarFecha(DateTime nuevaFecha) async {
    final norm = DateTime(nuevaFecha.year, nuevaFecha.month, nuevaFecha.day);
    if (norm == _fechaSeleccionada) return;

    await _guardarBorradorDiaActual();
    if (!mounted) return;

    final cambioMes =
        norm.year != _fechaSeleccionada.year ||
        norm.month != _fechaSeleccionada.month;

    setState(() {
      _fechaSeleccionada = norm;
      if (!cambioMes) _reconstruirFilasDelDia();
    });

    if (_verticalScrollController.hasClients) {
      _verticalScrollController.jumpTo(0);
    }

    if (cambioMes) {
      _ultimoSnapshotMes = null;
      await _cargarDatosMes();
    }
  }

  Future<void> _elegirFechaDialogo() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _fechaSeleccionada,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
      locale: const Locale('es', 'ES'),
    );
    if (picked != null && mounted) {
      await _cambiarFecha(picked);
    }
  }

  void _alTerminarSubida(int subidos) {
    if (subidos > 0) {
      if (mounted && !_guardando) {
        unawaited(_cargarDatosMes(showLoading: false));
      }
      Get.snackbar(
        'Planilla subida',
        'Se sincronizaron $subidos cambio(s) con la nube.',
        backgroundColor: const Color(0xFF16794A),
        colorText: Colors.white,
        snackPosition: SnackPosition.BOTTOM,
        duration: const Duration(seconds: 2),
      );
      return;
    }
    final error = OfflineSyncService.ultimoErrorServidor;
    if (error == null) return;
    Get.snackbar(
      'El servidor no aceptó un registro',
      error,
      backgroundColor: Colors.red.shade700,
      colorText: Colors.white,
      snackPosition: SnackPosition.BOTTOM,
      duration: const Duration(seconds: 6),
    );
  }

  Future<bool> _guardarCambios() async {
    if (_guardando) return false;
    final monitor = _monitorController.text.trim();
    final asistente = _asistenteController.text.trim();

    if (monitor.isEmpty) {
      Get.snackbar(
        'Falta Monitor',
        'Escribe el nombre del Monitor en el encabezado de la planilla.',
        backgroundColor: Colors.orange.shade800,
        colorText: Colors.white,
        snackPosition: SnackPosition.BOTTOM,
      );
      return false;
    }

    if (!_filasDia.any((f) => f.tieneAlgunDato)) {
      Get.snackbar(
        'Sin registros',
        'Agrega al menos un registro antes de guardar.',
        backgroundColor: Colors.orange.shade800,
        colorText: Colors.white,
        snackPosition: SnackPosition.BOTTOM,
      );
      return false;
    }

    for (int i = 0; i < _filasDia.length; i++) {
      final fila = _filasDia[i];
      if (fila.tieneAlgunDato &&
          (fila.variedad == null || fila.variedad!.trim().isEmpty)) {
        Get.snackbar(
          'Falta Variedad',
          'Selecciona la variedad en la fila ${i + 1} antes de guardar.',
          backgroundColor: Colors.orange.shade800,
          colorText: Colors.white,
          snackPosition: SnackPosition.BOTTOM,
        );
        return false;
      }
    }

    final filasParaActualizar =
        _filasDia.where((f) {
          if (f.id == null || f.pendienteSync) return false;
          return f.dirty || _encabezadoModificado;
        }).toList();

    final filasNuevas =
        _filasDia.where((f) => f.id == null && f.tieneAlgunDato).toList();

    if (filasParaActualizar.isEmpty && filasNuevas.isEmpty) {
      final iso = IcaCatalogosService.formatIsoDate(_fechaSeleccionada);
      _encabezadoModificado = false;
      _borradoresPorFecha.remove(iso);
      await _persistirBorradores();
      _notificarEstadoCambios();
      return true;
    }

    setState(() => _guardando = true);

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefMonitorKey, monitor);
      await prefs.setString(_prefAsistenteKey, asistente);
      _monitorDefecto = monitor;
      _asistenteDefecto = asistente;

      final identificacion =
          _login.loggedInUser.value?['identificacion']?.toString();
      final cuadroManual = _cuadroManualController.text.trim();
      final firmaMonitor = _firmaMonitoraVisible;
      final firmaJefeMipe = _firmaJefeMipeVisible;

      for (final fila in filasParaActualizar) {
        final payload = fila.toMap(
          fecha: _fechaSeleccionada,
          monitorFallback: monitor,
          asistenteFallback: asistente,
          cuadroManualFallback: cuadroManual,
          firmaMonitorFallback: firmaMonitor,
          firmaJefeMipeFallback: firmaJefeMipe,
          identificacionRegistra: identificacion,
        )..remove('id');

        await OfflineSyncService.enqueue(
          'monitoreo_trips_poscosecha',
          payload,
          method: 'PATCH',
          query: 'id=eq.${fila.id}',
          recordId: '${fila.id}',
        );
        fila.dirty = false;
        fila.pendienteSync = true;
        fila.monitor = monitor;
        fila.asistenteTecnico = asistente;
        fila.cuadroManual = cuadroManual;
        fila.firmaMonitorBase64 = firmaMonitor;
        fila.firmaJefeMipeBase64 = firmaJefeMipe;
      }

      for (final fila in filasNuevas) {
        final payload = fila.toMap(
          fecha: _fechaSeleccionada,
          monitorFallback: monitor,
          asistenteFallback: asistente,
          cuadroManualFallback: cuadroManual,
          firmaMonitorFallback: firmaMonitor,
          firmaJefeMipeFallback: firmaJefeMipe,
          identificacionRegistra: identificacion,
        );
        await OfflineSyncService.enqueue('monitoreo_trips_poscosecha', payload);
        fila.dirty = false;
        fila.pendienteSync = true;
        fila.monitor = monitor;
        fila.asistenteTecnico = asistente;
        fila.cuadroManual = cuadroManual;
        fila.firmaMonitorBase64 = firmaMonitor;
        fila.firmaJefeMipeBase64 = firmaJefeMipe;
      }

      final iso = IcaCatalogosService.formatIsoDate(_fechaSeleccionada);
      _encabezadoModificado = false;
      _borradoresPorFecha.remove(iso);
      await _persistirBorradores();

      if (!mounted) return true;
      await _refrescarDesdeLocal();

      unawaited(
        OfflineSyncService.syncPending(
          supabaseUrl: _login.supabaseUrl,
          apiKey: _login.apiKey,
        ).then(_alTerminarSubida).catchError((_) {}),
      );

      final total = filasParaActualizar.length + filasNuevas.length;
      Get.snackbar(
        'Planilla guardada',
        '$total registro(s) guardados en el dispositivo. Se suben a la nube automáticamente.',
        backgroundColor: _teal,
        colorText: Colors.white,
        snackPosition: SnackPosition.BOTTOM,
        duration: const Duration(seconds: 3),
      );
      return true;
    } catch (e) {
      if (!mounted) return false;
      Get.snackbar(
        'Error al guardar',
        e.toString().replaceFirst('Exception: ', ''),
        backgroundColor: Colors.redAccent,
        colorText: Colors.white,
        snackPosition: SnackPosition.BOTTOM,
        duration: const Duration(seconds: 6),
      );
      return false;
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  Future<void> _eliminarOLimpiarFila(int index) async {
    final fila = _filasDia[index];
    if (fila.pendienteSync) {
      Get.snackbar(
        'Pendiente de sincronizar',
        'Espera a que este registro suba al servidor para poder eliminarlo.',
        snackPosition: SnackPosition.BOTTOM,
      );
      return;
    }

    if (fila.id == null) {
      setState(() {
        if (_filasDia.length > _totalFilasHoja) {
          _filasDia.removeAt(index);
        } else {
          fila.limpiar();
        }
        _notificarEstadoCambios();
      });
      unawaited(_guardarBorradorDiaActual());
      return;
    }

    final confirmar = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            title: const Text('Eliminar fila'),
            content: Text(
              '¿Deseas eliminar el registro de "${fila.variedad ?? ''}" (${fila.totalTallos ?? 0} tallos)?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('Cancelar'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.redAccent,
                  foregroundColor: Colors.white,
                ),
                onPressed: () => Navigator.of(ctx).pop(true),
                child: const Text('Eliminar'),
              ),
            ],
          ),
    );

    if (confirmar != true) return;

    try {
      await OfflineSyncService.enqueue(
        'monitoreo_trips_poscosecha',
        <String, dynamic>{},
        method: 'DELETE',
        query: 'id=eq.${fila.id}',
        recordId: '${fila.id}',
      );

      final iso = IcaCatalogosService.formatIsoDate(_fechaSeleccionada);
      final borrador = _borradoresPorFecha[iso];
      if (borrador != null && borrador['editadas'] is Map) {
        (borrador['editadas'] as Map).remove(fila.id.toString());
        await _persistirBorradores();
      }

      if (!mounted) return;
      await _refrescarDesdeLocal();

      unawaited(
        OfflineSyncService.syncPending(
          supabaseUrl: _login.supabaseUrl,
          apiKey: _login.apiKey,
        ).then(_alTerminarSubida).catchError((_) {}),
      );

      Get.snackbar(
        'Registro eliminado',
        'Eliminado en el dispositivo. Se sincronizará con la nube.',
        backgroundColor: _teal,
        colorText: Colors.white,
        snackPosition: SnackPosition.BOTTOM,
      );
    } catch (e) {
      if (!mounted) return;
      Get.snackbar(
        'Error al eliminar',
        e.toString().replaceFirst('Exception: ', ''),
        backgroundColor: Colors.redAccent,
        colorText: Colors.white,
        snackPosition: SnackPosition.BOTTOM,
      );
    }
  }

  Future<String?> _pedirAccionPoscosechaTexto(String? valorActual) async {
    final ctrl = TextEditingController(
      text:
          (valorActual != null && valorActual != 'Ninguna')
              ? valorActual
              : '',
    );
    final res = await showDialog<String>(
      context: context,
      builder:
          (ctx) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            title: const Text('Acción tomada por la Poscosecha'),
            content: TextField(
              controller: ctrl,
              autofocus: true,
              decoration: const InputDecoration(
                hintText: 'Ej: Retener lote, baja, revisión...',
                border: OutlineInputBorder(),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Cancelar'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _teal,
                  foregroundColor: Colors.white,
                ),
                onPressed: () => Navigator.of(ctx).pop(ctrl.text.trim()),
                child: const Text('Aplicar'),
              ),
            ],
          ),
    );
    ctrl.dispose();

    if (res != null && res.isNotEmpty) return res;
    return null;
  }

  Future<void> _mostrarOpcionesExportacion() async {
    if (_exportando) return;

    final modo = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        final tabDia = IcaCatalogosService.formatTabDate(_fechaSeleccionada);
        final mesNombre = DateFormat(
          'MMMM yyyy',
          'es',
        ).format(_fechaSeleccionada);
        final registrosDiaCount =
            _filasDia.where((f) => f.tieneAlgunDato).length;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Exportar planilla ICA a Excel',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF17324D),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Genera el archivo oficial con los logos, bordes y desplegables del Excel.',
                  style: TextStyle(
                    color: Colors.blueGrey.shade600,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 16),
                _buildExportTile(
                  icon: Icons.today_rounded,
                  title: 'Solo este día ($tabDia)',
                  subtitle: '$registrosDiaCount registro(s) en una hoja',
                  onTap: () => Navigator.of(ctx).pop('dia'),
                ),
                const SizedBox(height: 8),
                _buildExportTile(
                  icon: Icons.date_range_rounded,
                  title: 'Mes ($mesNombre) — días con registros',
                  subtitle: 'Crea una pestaña por cada día que tenga datos',
                  onTap: () => Navigator.of(ctx).pop('mes_con_datos'),
                ),
                const SizedBox(height: 8),
                _buildExportTile(
                  icon: Icons.calendar_month_rounded,
                  title: 'Mes completo ($mesNombre) — todos los días',
                  subtitle:
                      'Incluye las 30/31 pestañas diarias (igual al archivo original)',
                  onTap: () => Navigator.of(ctx).pop('mes_completo'),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (modo == null) return;
    await _ejecutarExportacion(modo);
  }

  Widget _buildExportTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return ListTile(
      onTap: onTap,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: Colors.blueGrey.shade100),
      ),
      leading: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: _teal.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, color: _teal),
      ),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: Text(subtitle, style: const TextStyle(fontSize: 12)),
      trailing: const Icon(Icons.download_rounded, color: _teal),
    );
  }

  Future<void> _ejecutarExportacion(String modo) async {
    setState(() => _exportando = true);
    try {
      final monitor = _monitorController.text.trim();
      final asistente = _asistenteController.text.trim();
      final cuadroManual = _cuadroManualController.text.trim();
      final firmaMonitor = _firmaMonitoraVisible;
      final firmaJefeMipe = _firmaJefeMipeVisible;
      final registrosDia =
          _filasDia
              .where((f) => f.tieneAlgunDato)
              .map(
                (f) => f.toMap(
                  fecha: _fechaSeleccionada,
                  monitorFallback:
                      monitor.isNotEmpty ? monitor : _monitorDefecto,
                  asistenteFallback:
                      asistente.isNotEmpty ? asistente : _asistenteDefecto,
                  cuadroManualFallback: cuadroManual,
                  firmaMonitorFallback: firmaMonitor,
                  firmaJefeMipeFallback: firmaJefeMipe,
                ),
              )
              .toList();

      String resultado;
      if (modo == 'dia') {
        resultado = await IcaExcelService.exportarDia(
          fecha: _fechaSeleccionada,
          registros: registrosDia,
          monitor: monitor,
          asistenteTecnico: asistente,
          cuadroManual: cuadroManual,
          firmaMonitorBase64: firmaMonitor,
          firmaJefeMipeBase64: firmaJefeMipe,
        );
      } else {
        await _guardarBorradorDiaActual();
        final anio = _fechaSeleccionada.year;
        final mes = _fechaSeleccionada.month;
        final combinadosMes = <Map<String, dynamic>>[
          for (final r in _registrosMes) Map<String, dynamic>.from(r),
        ];
        final encabezadosPorDia = <String, Map<String, String>>{};

        for (final entry in _borradoresPorFecha.entries) {
          final fechaDraft = IcaCatalogosService.parseFechaIso(entry.key);
          if (fechaDraft == null ||
              fechaDraft.year != anio ||
              fechaDraft.month != mes) {
            continue;
          }
          final borrador = entry.value;
          final monDraft =
              (borrador['monitor'] ?? '').toString().trim().isNotEmpty
                  ? borrador['monitor'].toString().trim()
                  : _monitorDefecto;
          final asisDraft =
              (borrador['asistente'] ?? '').toString().trim().isNotEmpty
                  ? borrador['asistente'].toString().trim()
                  : _asistenteDefecto;
          final cuadroDraft =
              (borrador['cuadro_manual'] ?? '').toString().trim();
          final firmaMonDraft =
              (borrador['firma_monitor_base64'] ?? '').toString().trim();
          final firmaDraft =
              (borrador['firma_jefe_mipe_base64'] ?? '').toString().trim();
          if (borrador['encabezado_modificado'] == true) {
            encabezadosPorDia[entry.key] = {
              'monitor': monDraft,
              'asistente_tecnico': asisDraft,
              if (cuadroDraft.isNotEmpty) 'cuadro_manual': cuadroDraft,
              if (firmaMonDraft.isNotEmpty)
                'firma_monitor_base64': firmaMonDraft,
              if (firmaDraft.isNotEmpty) 'firma_jefe_mipe_base64': firmaDraft,
            };
          }

          final editadas = borrador['editadas'];
          if (editadas is Map) {
            for (final reg in combinadosMes) {
              final idStr = reg['id']?.toString();
              if (idStr != null && editadas[idStr] is Map) {
                final row = _IcaSheetRow.fromMap(reg)
                  ..aplicarBorrador(
                    Map<String, dynamic>.from(editadas[idStr] as Map),
                  );
                reg
                  ..clear()
                  ..addAll(
                    row.toMap(
                      fecha: fechaDraft,
                      monitorFallback: monDraft,
                      asistenteFallback: asisDraft,
                      cuadroManualFallback: cuadroDraft,
                      firmaMonitorFallback: firmaMonDraft,
                      firmaJefeMipeFallback: firmaDraft,
                    ),
                  );
              }
            }
          }

          final nuevas = borrador['nuevas'];
          if (nuevas is List) {
            for (final raw in nuevas) {
              if (raw is! Map) continue;
              final row = _IcaSheetRow()
                ..aplicarBorrador(Map<String, dynamic>.from(raw));
              if (row.tieneAlgunDato) {
                combinadosMes.add(
                  row.toMap(
                    fecha: fechaDraft,
                    monitorFallback: monDraft,
                    asistenteFallback: asisDraft,
                    cuadroManualFallback: cuadroDraft,
                    firmaMonitorFallback: firmaMonDraft,
                    firmaJefeMipeFallback: firmaDraft,
                  ),
                );
              }
            }
          }
        }

        resultado = await IcaExcelService.exportarMes(
          anio: anio,
          mes: mes,
          registrosMes: combinadosMes,
          incluirTodosLosDias: modo == 'mes_completo',
          monitorPorDefecto: _monitorDefecto,
          asistentePorDefecto: _asistenteDefecto,
          encabezadosPorDia:
              encabezadosPorDia.isNotEmpty ? encabezadosPorDia : null,
        );
      }

      if (!mounted) return;
      Get.snackbar(
        'Excel generado',
        resultado,
        backgroundColor: _teal,
        colorText: Colors.white,
        snackPosition: SnackPosition.BOTTOM,
        duration: const Duration(seconds: 4),
      );
    } catch (e) {
      if (!mounted) return;
      Get.snackbar(
        'No se pudo exportar',
        e.toString().replaceFirst('Exception: ', ''),
        backgroundColor: Colors.redAccent,
        colorText: Colors.white,
        snackPosition: SnackPosition.BOTTOM,
      );
    } finally {
      if (mounted) setState(() => _exportando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFE6ECEF),
      appBar: AppBar(
        backgroundColor: _darkTeal,
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Planilla ICA · Monitoreo de Thrips',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
            ),
            Text(
              'Formato oficial ICA para el monitoreo de Thrips en poscosecha',
              style: TextStyle(fontSize: 11, color: Colors.white70),
            ),
          ],
        ),
        actions: [
          if (_puedeEditar)
            ValueListenableBuilder<({int dirty, bool hayCambios})>(
              valueListenable: _estadoCambiosNotifier,
              builder:
                  (context, estado, _) => Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 8,
                      horizontal: 4,
                    ),
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor:
                            estado.hayCambios
                                ? const Color(0xFF1DB954)
                                : Colors.white12,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed:
                          (_guardando || !estado.hayCambios)
                              ? null
                              : _guardarCambios,
                      icon:
                          _guardando
                              ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                              : const Icon(Icons.save_rounded, size: 18),
                      label: Text(
                        estado.dirty > 0
                            ? 'Guardar (${estado.dirty})'
                            : 'Guardar',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
            ),
          IconButton(
            tooltip: 'Recargar datos',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () async {
              await _guardarBorradorDiaActual();
              await _cargarDatosMes();
            },
          ),
          if (_puedeExportar)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF1D6F42),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onPressed: _exportando ? null : _mostrarOpcionesExportacion,
                icon:
                    _exportando
                        ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                        : const Icon(Icons.file_download_rounded, size: 18),
                label: Text(
                  MediaQuery.of(context).size.width >= 600
                      ? 'Exportar Excel'
                      : 'Excel',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child:
                _cargando
                    ? const Center(
                      child: CircularProgressIndicator(color: _teal),
                    )
                    : LayoutBuilder(
                      builder: (context, constraints) {
                        final contentWidth =
                            constraints.maxWidth > (_sheetWidth + 28)
                                ? constraints.maxWidth
                                : (_sheetWidth + 28);
                        return Scrollbar(
                          controller: _horizontalScrollController,
                          thumbVisibility: true,
                          notificationPredicate: (n) => n.depth == 0,
                          child: SingleChildScrollView(
                            controller: _horizontalScrollController,
                            scrollDirection: Axis.horizontal,
                            child: SizedBox(
                              width: contentWidth,
                              height: constraints.maxHeight,
                              child: Center(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 10,
                                  ),
                                  child: _buildPlanillaExcel(),
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
          ),
          _buildBottomTabsBar(),
        ],
      ),
    );
  }

  Widget _buildPlanillaExcel() {
    final fechaTexto = IcaCatalogosService.formatExcelDate(_fechaSeleccionada);

    return Container(
      width: _sheetWidth,
      clipBehavior: Clip.hardEdge,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: Colors.grey.shade400),
      ),
      child: RepaintBoundary(
        child: Scrollbar(
          controller: _verticalScrollController,
          thumbVisibility: true,
          child: CustomScrollView(
            controller: _verticalScrollController,
            cacheExtent: 480,
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildOfficialHeader(),
                    const SizedBox(height: 10),
                    _buildMonitorHeaderRow(),
                  ],
                ),
              ),
            ),
            SliverPersistentHeader(
              pinned: true,
              delegate: _IcaTableHeaderDelegate(
                height: 57,
                child: Container(
                  color: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  alignment: Alignment.bottomCenter,
                  child: _buildTableHeader(),
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              sliver: SliverFixedExtentList(
                itemExtent: 36,
                delegate: SliverChildBuilderDelegate(
                  (context, index) => _IcaRowTile(
                    index: index,
                    fila: _filasDia[index],
                    fechaTexto: fechaTexto,
                    puedeEditar: _puedeEditar,
                    catalogos: _catalogos,
                    onRowChanged: () => _onFilaEditada(index),
                    onDeleteOrClear: () => _eliminarOLimpiarFila(index),
                    onPedirAccionPersonalizada: _pedirAccionPoscosechaTexto,
                  ),
                  childCount: _filasDia.length,
                  addAutomaticKeepAlives: false,
                  addRepaintBoundaries: true,
                  addSemanticIndexes: false,
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              sliver: SliverToBoxAdapter(child: _buildOfficialFooter()),
            ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOfficialHeader() {
    return Container(
      height: 82,
      decoration: BoxDecoration(
        border: Border.all(color: Colors.black87, width: 1.2),
      ),
      child: Row(
        children: [
          Container(
            width: 155,
            padding: const EdgeInsets.all(6),
            decoration: const BoxDecoration(
              border: Border(right: BorderSide(color: Colors.black54)),
            ),
            child: Image.asset(
              'assets/ica_logo_planicie.png',
              fit: BoxFit.contain,
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: const [
                  Text(
                    'CULTIVOS LA PLANICIE S.A.S.',
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 14,
                      color: Colors.black,
                    ),
                  ),
                  Text(
                    'MIPE',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w900,
                      color: Colors.black,
                    ),
                  ),
                  Text(
                    'PLANILLA DE MONITOREO DE THRIPS EN POSCOSECHA',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: Colors.black87,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Container(
            width: 140,
            padding: const EdgeInsets.all(5),
            decoration: const BoxDecoration(
              border: Border(
                left: BorderSide(color: Colors.black54),
                right: BorderSide(color: Colors.black54),
              ),
            ),
            child: Image.asset('assets/ica_logo_ica.png', fit: BoxFit.contain),
          ),
          SizedBox(
            width: 165,
            child: Column(
              children: [
                _metaCell('Versión 1', borderBottom: true),
                _metaCell('Noviembre 2020', borderBottom: true),
                _metaCell('Página 1 de 1', borderBottom: false),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _metaCell(String text, {required bool borderBottom}) {
    return Expanded(
      child: Container(
        alignment: Alignment.center,
        decoration: BoxDecoration(
          border:
              borderBottom
                  ? const Border(bottom: BorderSide(color: Colors.black54))
                  : null,
        ),
        child: Text(
          text,
          style: const TextStyle(fontSize: 12, color: Colors.black87),
        ),
      ),
    );
  }

  Widget _buildMonitorHeaderRow() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Row(
        children: [
          const Text(
            'Monitor: ',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
          ),
          SizedBox(
            width: 340,
            child: TextField(
              controller: _monitorController,
              enabled: _puedeEditar,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                decoration: TextDecoration.underline,
              ),
              decoration: const InputDecoration(
                isDense: true,
                contentPadding: EdgeInsets.symmetric(vertical: 4, horizontal: 4),
                border: UnderlineInputBorder(),
              ),
              onChanged: (_) {
                if (_programandoTexto) return;
                if (!_encabezadoModificado) {
                  _encabezadoModificado = true;
                  _notificarEstadoCambios();
                }
                unawaited(_guardarBorradorDiaActual());
              },
            ),
          ),
          const SizedBox(width: 60),
          const Text(
            'Vo. Bo. Asistente Tecnico: ',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
          ),
          Expanded(
            child: TextField(
              controller: _asistenteController,
              enabled: _puedeEditar,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                decoration: TextDecoration.underline,
              ),
              decoration: const InputDecoration(
                isDense: true,
                contentPadding: EdgeInsets.symmetric(vertical: 4, horizontal: 4),
                border: UnderlineInputBorder(),
              ),
              onChanged: (_) {
                if (_programandoTexto) return;
                if (!_encabezadoModificado) {
                  _encabezadoModificado = true;
                  _notificarEstadoCambios();
                }
                unawaited(_guardarBorradorDiaActual());
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTableHeader() {
    return Container(
      decoration: BoxDecoration(
        color: _excelHeaderBg,
        border: Border.all(color: Colors.black87, width: 1.2),
      ),
      child: Row(
        children: [
          _headerCell('#', 40, 54),
          _headerCell('Fecha', 105, 54),
          _headerCell('Variedad', 155, 54),
          _headerCell('Total Tallos', 92, 54),
          SizedBox(
            width: 116,
            height: 54,
            child: Column(
              children: [
                Container(
                  height: 28,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    border: Border(
                      right: BorderSide(color: Colors.black87),
                      bottom: BorderSide(color: Colors.black87),
                    ),
                  ),
                  child: const Text.rich(
                    TextSpan(
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 11,
                      ),
                      children: [
                        TextSpan(text: 'Presencia de '),
                        TextSpan(
                          text: 'Thrips',
                          style: TextStyle(fontStyle: FontStyle.italic),
                        ),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: Row(
                    children: [
                      _subHeaderCell('Si', 58),
                      _subHeaderCell('No', 58),
                    ],
                  ),
                ),
              ],
            ),
          ),
          _headerCell('% de\nIncidencia(*)', 112, 54),
          _headerCell('Observaciones/Acciones Tomadas', 420, 54),
          SizedBox(
            width: 132,
            height: 54,
            child: Column(
              children: [
                Container(
                  height: 28,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    border: Border(
                      right: BorderSide(color: Colors.black87),
                      bottom: BorderSide(color: Colors.black87),
                    ),
                  ),
                  child: const Text(
                    'Materiales no\nPermitidos(**)',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 10.5,
                      height: 1.05,
                    ),
                  ),
                ),
                Expanded(
                  child: Row(
                    children: [
                      _subHeaderCell('No', 66),
                      _subHeaderCell('Si', 66),
                    ],
                  ),
                ),
              ],
            ),
          ),
          _headerCell('Acción tomada por\nla Poscosecha', 170, 54),
          const Expanded(child: SizedBox(height: 54)),
        ],
      ),
    );
  }

  Widget _headerCell(String text, double width, double height) {
    return Container(
      width: width,
      height: height,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        border: Border(right: BorderSide(color: Colors.black87)),
      ),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: const TextStyle(
          fontWeight: FontWeight.bold,
          fontSize: 11.5,
          color: Colors.black,
        ),
      ),
    );
  }

  Widget _subHeaderCell(String text, double width) {
    return Container(
      width: width,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        border: Border(right: BorderSide(color: Colors.black87)),
      ),
      child: Text(
        text,
        style: const TextStyle(
          fontWeight: FontWeight.bold,
          fontSize: 11.5,
          color: Colors.black,
        ),
      ),
    );
  }

  Future<void> _capturarFirma({
    required String titulo,
    required ValueChanged<String> onFirmada,
  }) async {
    if (!_puedeEditar) return;
    final firma = await mostrarDialogoFirma(
      context,
      titulo: titulo,
      subtitulo: 'La firma se guardará en esta planilla y en el Excel.',
      color: _darkTeal,
    );
    if (firma != null && firma.isNotEmpty && mounted) {
      setState(() {
        onFirmada(firma);
        if (!_encabezadoModificado) {
          _encabezadoModificado = true;
          _notificarEstadoCambios();
        }
      });
      unawaited(_guardarBorradorDiaActual());
    }
  }

  Widget _buildFirmaBox({
    required String etiqueta,
    required String? firmaVisible,
    required VoidCallback onTap,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          etiqueta,
          style: const TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: Colors.black87,
          ),
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            InkWell(
              onTap: _puedeEditar ? onTap : null,
              borderRadius: BorderRadius.circular(8),
              child: Container(
                width: 220,
                height: 66,
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: const Color(0xFFFAFAFA),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: firmaVisible != null ? _teal : Colors.grey.shade400,
                  ),
                ),
                child:
                    firmaVisible != null
                        ? _buildFirmaPreview(firmaVisible)
                        : Center(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.draw_rounded,
                                size: 17,
                                color: Colors.blueGrey.shade500,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                _puedeEditar
                                    ? 'Toca para firmar'
                                    : 'Sin firma',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: Colors.blueGrey.shade600,
                                ),
                              ),
                            ],
                          ),
                        ),
              ),
            ),
            if (_puedeEditar && firmaVisible != null) ...[
              const SizedBox(width: 4),
              IconButton(
                tooltip: 'Cambiar firma',
                onPressed: onTap,
                icon: const Icon(
                  Icons.edit_rounded,
                  size: 16,
                  color: _darkTeal,
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }

  Widget _buildFirmaPreview(String firmaBase64) {
    try {
      final limpia =
          firmaBase64.contains(',')
              ? firmaBase64.substring(firmaBase64.indexOf(',') + 1)
              : firmaBase64;
      final bytes = base64Decode(base64.normalize(limpia));
      return Image.memory(bytes, fit: BoxFit.contain);
    } catch (_) {
      return const Center(
        child: Text(
          'Firma cargada',
          style: TextStyle(fontSize: 11, color: Colors.black54),
        ),
      );
    }
  }

  Widget _buildOfficialFooter() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          '(*)(Total Ramos infectados/Total Ramos)*100',
          style: TextStyle(fontSize: 11, color: Colors.black87),
        ),
        const Text(
          '(**)Materiales no permitidos(Estupefacientes, armas, explosivos,alucinogenos)',
          style: TextStyle(fontSize: 11, color: Colors.black87),
        ),
        const Text(
          'Nota: Esta inspeccion cumple con los parametros establecidos por el programa de seguridad BASC',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.bold,
            color: Colors.black87,
          ),
        ),
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Revisión de Funcionario ICA: _____________________________________________',
                    style: TextStyle(fontSize: 11.5, color: Colors.black87),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    width: 352,
                    height: 54,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      border: Border.all(color: Colors.black87, width: 1.0),
                    ),
                    child: TextField(
                      controller: _cuadroManualController,
                      enabled: _puedeEditar,
                      textAlign: TextAlign.center,
                      textAlignVertical: TextAlignVertical.center,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: Colors.black87,
                      ),
                      decoration: const InputDecoration(
                        isDense: true,
                        border: InputBorder.none,
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 10,
                        ),
                      ),
                      onChanged: (_) {
                        if (_programandoTexto) return;
                        if (!_encabezadoModificado) {
                          _encabezadoModificado = true;
                          _notificarEstadoCambios();
                        }
                        unawaited(_guardarBorradorDiaActual());
                      },
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 24),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Revisión del Jefe MIPE: _____________________________________________',
                    style: TextStyle(fontSize: 11.5, color: Colors.black87),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 16,
                    runSpacing: 12,
                    children: [
                      _buildFirmaBox(
                        etiqueta: 'Firma de la Monitora',
                        firmaVisible: _firmaMonitoraVisible,
                        onTap:
                            () => _capturarFirma(
                              titulo: 'Firma de la Monitora',
                              onFirmada: (f) => _firmaMonitoraCapturada = f,
                            ),
                      ),
                      _buildFirmaBox(
                        etiqueta: 'Firma del Jefe MIPE',
                        firmaVisible: _firmaJefeMipeVisible,
                        onTap:
                            () => _capturarFirma(
                              titulo: 'Firma del Jefe MIPE',
                              onFirmada: (f) => _firmaJefeMipeCapturada = f,
                            ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildBottomTabsBar() {
    final totalDiasMes =
        DateTime(_fechaSeleccionada.year, _fechaSeleccionada.month + 1, 0).day;
    final conteoMes = _conteoPorDiaDelMes;
    final mesTexto = DateFormat('MMM yyyy', 'es').format(_fechaSeleccionada);

    return Container(
      height: 50,
      decoration: BoxDecoration(
        color: const Color(0xFFF3F4F6),
        border: Border(top: BorderSide(color: Colors.grey.shade400)),
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Mes anterior',
            icon: const Icon(Icons.chevron_left_rounded, color: _darkTeal),
            onPressed:
                () => _cambiarFecha(
                  DateTime(
                    _fechaSeleccionada.year,
                    _fechaSeleccionada.month - 1,
                    1,
                  ),
                ),
          ),
          InkWell(
            onTap: _elegirFechaDialogo,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.grey.shade300),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.calendar_month_rounded,
                    size: 16,
                    color: _teal,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    mesTexto.toUpperCase(),
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF17324D),
                    ),
                  ),
                ],
              ),
            ),
          ),
          IconButton(
            tooltip: 'Mes siguiente',
            icon: const Icon(Icons.chevron_right_rounded, color: _darkTeal),
            onPressed:
                () => _cambiarFecha(
                  DateTime(
                    _fechaSeleccionada.year,
                    _fechaSeleccionada.month + 1,
                    1,
                  ),
                ),
          ),
          const VerticalDivider(width: 1),
          Expanded(
            child: ListView.builder(
              controller: _tabsScrollController,
              scrollDirection: Axis.horizontal,
              itemCount: totalDiasMes,
              itemBuilder: (context, index) {
                final day = index + 1;
                final fechaTab = DateTime(
                  _fechaSeleccionada.year,
                  _fechaSeleccionada.month,
                  day,
                );
                final label = IcaCatalogosService.formatTabDate(fechaTab);
                final activa = day == _fechaSeleccionada.day;
                final count = conteoMes[day] ?? 0;

                return InkWell(
                  onTap: () => _cambiarFecha(fechaTab),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: activa ? Colors.white : const Color(0xFFEAECEF),
                      border: Border(
                        right: BorderSide(color: Colors.grey.shade300),
                        top:
                            activa
                                ? const BorderSide(color: _teal, width: 3)
                                : BorderSide.none,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          label,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight:
                                activa ? FontWeight.w800 : FontWeight.w500,
                            color: activa ? _darkTeal : Colors.black87,
                          ),
                        ),
                        if (count > 0) ...[
                          const SizedBox(width: 5),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 5,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color:
                                  activa
                                      ? _teal
                                      : _teal.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              '$count',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: activa ? Colors.white : _darkTeal,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _IcaTableHeaderDelegate extends SliverPersistentHeaderDelegate {
  const _IcaTableHeaderDelegate({required this.height, required this.child});

  final double height;
  final Widget child;

  @override
  double get minExtent => height;

  @override
  double get maxExtent => height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return child;
  }

  @override
  bool shouldRebuild(covariant _IcaTableHeaderDelegate oldDelegate) {
    return oldDelegate.height != height || oldDelegate.child != child;
  }
}

class _IcaRowTile extends StatefulWidget {
  const _IcaRowTile({
    required this.index,
    required this.fila,
    required this.fechaTexto,
    required this.puedeEditar,
    required this.catalogos,
    required this.onRowChanged,
    required this.onDeleteOrClear,
    required this.onPedirAccionPersonalizada,
  });

  final int index;
  final _IcaSheetRow fila;
  final String fechaTexto;
  final bool puedeEditar;
  final IcaCatalogosData catalogos;
  final VoidCallback onRowChanged;
  final VoidCallback onDeleteOrClear;
  final Future<String?> Function(String? valorActual) onPedirAccionPersonalizada;

  @override
  State<_IcaRowTile> createState() => _IcaRowTileState();
}

class _IcaRowTileState extends State<_IcaRowTile> {
  static const Color _excelBorder = Color(0xFFBDBDBD);
  static const Color _darkTeal = Color(0xFF005B4F);
  static const Color _teal = Color(0xFF00897B);

  static const BoxDecoration _rightBorder = BoxDecoration(
    border: Border(right: BorderSide(color: _excelBorder)),
  );

  static const BoxDecoration _evenRowDeco = BoxDecoration(
    color: Colors.white,
    border: Border(
      left: BorderSide(color: Colors.black87, width: 1.2),
      right: BorderSide(color: Colors.black87, width: 1.2),
      bottom: BorderSide(color: _excelBorder),
    ),
  );

  static const BoxDecoration _oddRowDeco = BoxDecoration(
    color: Color(0xFFFAFAFA),
    border: Border(
      left: BorderSide(color: Colors.black87, width: 1.2),
      right: BorderSide(color: Colors.black87, width: 1.2),
      bottom: BorderSide(color: _excelBorder),
    ),
  );

  static const BoxDecoration _dirtyRowDeco = BoxDecoration(
    color: Color(0xFFFFFBE6),
    border: Border(
      left: BorderSide(color: Colors.black87, width: 1.2),
      right: BorderSide(color: Colors.black87, width: 1.2),
      bottom: BorderSide(color: _excelBorder),
    ),
  );

  static const TextStyle _fechaStyle = TextStyle(
    fontSize: 12,
    color: Colors.black87,
  );
  static const TextStyle _indexNormalStyle = TextStyle(
    fontSize: 11,
    color: Color(0xFF757575),
  );
  static const TextStyle _indexDirtyStyle = TextStyle(
    fontSize: 11,
    fontWeight: FontWeight.bold,
    color: Color(0xFFE65100),
  );

  void _aplicarCambio(VoidCallback mutar) {
    setState(() {
      mutar();
      widget.fila.dirty = true;
    });
    widget.onRowChanged();
  }

  Future<void> _seleccionarString({
    required BuildContext cellContext,
    required double width,
    required List<String> opciones,
    required String? valorActual,
    required ValueChanged<String> onSelected,
  }) async {
    final seleccionado = await _mostrarMenuCelda<String>(
      cellContext: cellContext,
      width: width,
      opciones: opciones,
      valorActual: valorActual,
      labelBuilder: (s) => s,
    );
    if (!mounted || seleccionado == null) return;
    _aplicarCambio(() => onSelected(seleccionado));
  }

  Future<void> _seleccionarTallos(BuildContext cellContext) async {
    final seleccionado = await _mostrarMenuCelda<int>(
      cellContext: cellContext,
      width: 92,
      opciones: IcaCatalogosService.totalTallosOpciones,
      valorActual: widget.fila.totalTallos,
      centered: true,
      labelBuilder: (t) => '$t',
    );
    if (!mounted || seleccionado == null) return;
    _aplicarCambio(() => widget.fila.totalTallos = seleccionado);
  }

  Future<void> _seleccionarIncidencia(BuildContext cellContext) async {
    final seleccionado = await _mostrarMenuCelda<double>(
      cellContext: cellContext,
      width: 112,
      opciones: IcaCatalogosService.incidenciaOpciones,
      valorActual: widget.fila.porcentajeIncidencia,
      centered: true,
      labelBuilder: IcaCatalogosService.formatIncidenciaComa,
    );
    if (!mounted || seleccionado == null) return;
    _aplicarCambio(() {
      widget.fila.porcentajeIncidencia = seleccionado;
      if (seleccionado > 0) {
        widget.fila.presenciaTrips = true;
      }
    });
  }

  Future<void> _seleccionarPoscosecha(BuildContext cellContext) async {
    const extraOtra = PopupMenuItem<String>(
      value: '__otra__',
      height: 34,
      child: Text(
        'Escribir otra...',
        style: TextStyle(
          fontSize: 12,
          fontStyle: FontStyle.italic,
          color: _darkTeal,
          fontWeight: FontWeight.w600,
        ),
      ),
    );

    final seleccionado = await _mostrarMenuCelda<String>(
      cellContext: cellContext,
      width: 170,
      opciones: widget.catalogos.accionesPoscosecha,
      valorActual: widget.fila.accionPoscosecha,
      labelBuilder: (s) => s,
      extraItems: const [extraOtra],
    );
    if (!mounted || seleccionado == null) return;

    if (seleccionado == '__otra__') {
      final texto = await widget.onPedirAccionPersonalizada(
        widget.fila.accionPoscosecha,
      );
      if (!mounted || texto == null || texto.isEmpty) return;
      _aplicarCambio(() => widget.fila.accionPoscosecha = texto);
      return;
    }

    _aplicarCambio(() => widget.fila.accionPoscosecha = seleccionado);
  }

  Future<T?> _mostrarMenuCelda<T>({
    required BuildContext cellContext,
    required double width,
    required List<T> opciones,
    required T? valorActual,
    required String Function(T) labelBuilder,
    bool centered = false,
    List<PopupMenuEntry<T>>? extraItems,
  }) async {
    final renderBox = cellContext.findRenderObject() as RenderBox?;
    final overlayBox =
        Overlay.maybeOf(cellContext)?.context.findRenderObject() as RenderBox?;
    if (renderBox == null || overlayBox == null) return null;

    final topLeft = renderBox.localToGlobal(Offset.zero, ancestor: overlayBox);
    final position = RelativeRect.fromRect(
      Rect.fromLTWH(
        topLeft.dx,
        topLeft.dy + renderBox.size.height,
        renderBox.size.width,
        0,
      ),
      Offset.zero & overlayBox.size,
    );

    final lista = <T>[
      if (valorActual != null && !opciones.contains(valorActual)) valorActual,
      ...opciones,
    ];

    final items = <PopupMenuEntry<T>>[
      for (final op in lista)
        PopupMenuItem<T>(
          value: op,
          height: 34,
          child: Row(
            children: [
              Expanded(
                child: Text(
                  labelBuilder(op),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: centered ? TextAlign.center : TextAlign.start,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight:
                        op == valorActual ? FontWeight.bold : FontWeight.normal,
                    color: op == valorActual ? _darkTeal : Colors.black87,
                  ),
                ),
              ),
              if (op == valorActual)
                const Padding(
                  padding: EdgeInsets.only(left: 6),
                  child: Icon(Icons.check_rounded, size: 15, color: _teal),
                ),
            ],
          ),
        ),
      if (extraItems != null) ...extraItems,
    ];

    final maxW = width < 220 ? 220.0 : width;
    return showMenu<T>(
      context: cellContext,
      position: position,
      color: Colors.white,
      elevation: 6,
      constraints: BoxConstraints(
        minWidth: width,
        maxWidth: maxW,
        maxHeight: 320,
      ),
      items: items,
    );
  }

  @override
  Widget build(BuildContext context) {
    final fila = widget.fila;
    final deco =
        fila.dirty
            ? _dirtyRowDeco
            : (widget.index.isEven ? _evenRowDeco : _oddRowDeco);
    final enabled = widget.puedeEditar;

    return Container(
      height: 36,
      decoration: deco,
      child: Row(
        children: [
          // # Fila
          Container(
            width: 40,
            alignment: Alignment.center,
            decoration: _rightBorder,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '${widget.index + 1}',
                  style: fila.dirty ? _indexDirtyStyle : _indexNormalStyle,
                ),
                if (fila.pendienteSync)
                  const Icon(
                    Icons.cloud_upload_outlined,
                    size: 11,
                    color: Colors.deepOrange,
                  ),
              ],
            ),
          ),

          // Fecha
          Container(
            width: 105,
            alignment: Alignment.center,
            decoration: _rightBorder,
            child: Text(widget.fechaTexto, style: _fechaStyle),
          ),

          // Variedad (Col C)
          _ExcelPickerCell(
            width: 155,
            text: fila.variedad ?? '',
            enabled: enabled,
            onTap:
                enabled
                    ? (ctx) => _seleccionarString(
                      cellContext: ctx,
                      width: 155,
                      opciones: widget.catalogos.variedades,
                      valorActual: fila.variedad,
                      onSelected: (v) => fila.variedad = v,
                    )
                    : null,
          ),

          // Total tallos (Col D)
          _ExcelPickerCell(
            width: 92,
            text: fila.totalTallos != null ? '${fila.totalTallos}' : '',
            centered: true,
            enabled: enabled,
            onTap: enabled ? _seleccionarTallos : null,
          ),

          // Presencia de Trips: Si (Col E)
          _ExcelToggleCell(
            width: 58,
            checked: fila.presenciaTrips == true,
            onTap:
                enabled
                    ? () => _aplicarCambio(() => fila.presenciaTrips = true)
                    : null,
          ),

          // Presencia de Trips: No (Col F)
          _ExcelToggleCell(
            width: 58,
            checked: fila.presenciaTrips == false,
            onTap:
                enabled
                    ? () => _aplicarCambio(() {
                      fila.presenciaTrips = false;
                      fila.porcentajeIncidencia ??= 0.0;
                    })
                    : null,
          ),

          // % de Incidencia(*) (Col G)
          _ExcelPickerCell(
            width: 112,
            text:
                fila.porcentajeIncidencia != null
                    ? IcaCatalogosService.formatIncidenciaComa(
                      fila.porcentajeIncidencia!,
                    )
                    : '',
            centered: true,
            enabled: enabled,
            onTap: enabled ? _seleccionarIncidencia : null,
          ),

          // Observaciones / Plaga (Col H)
          _ExcelPickerCell(
            width: 185,
            text: fila.observacionPlaga ?? '',
            enabled: enabled,
            onTap:
                enabled
                    ? (ctx) => _seleccionarString(
                      cellContext: ctx,
                      width: 185,
                      opciones: widget.catalogos.observacionesPlagas,
                      valorActual: fila.observacionPlaga,
                      onSelected: (v) => fila.observacionPlaga = v,
                    )
                    : null,
          ),

          // Acciones Tomadas (Col I)
          _ExcelPickerCell(
            width: 235,
            text: fila.accionTomada ?? '',
            enabled: enabled,
            onTap:
                enabled
                    ? (ctx) => _seleccionarString(
                      cellContext: ctx,
                      width: 235,
                      opciones: widget.catalogos.accionesTomadas,
                      valorActual: fila.accionTomada,
                      onSelected: (v) => fila.accionTomada = v,
                    )
                    : null,
          ),

          // Materiales no Permitidos: No (Col J - primero NO!)
          _ExcelToggleCell(
            width: 66,
            checked: fila.materialesNoPermitidos == false,
            onTap:
                enabled
                    ? () => _aplicarCambio(
                      () => fila.materialesNoPermitidos = false,
                    )
                    : null,
          ),

          // Materiales no Permitidos: Si (Col K - segundo SI!)
          _ExcelToggleCell(
            width: 66,
            checked: fila.materialesNoPermitidos == true,
            isAlert: true,
            onTap:
                enabled
                    ? () => _aplicarCambio(
                      () => fila.materialesNoPermitidos = true,
                    )
                    : null,
          ),

          // Acción tomada por la Poscosecha (Col L)
          _ExcelPickerCell(
            width: 170,
            text: fila.accionPoscosecha ?? '',
            enabled: enabled,
            onTap: enabled ? _seleccionarPoscosecha : null,
          ),

          // Botón eliminar/limpiar fila
          Expanded(
            child: Center(
              child:
                  (enabled && (fila.id != null || fila.tieneAlgunDato))
                      ? GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: widget.onDeleteOrClear,
                        child: Padding(
                          padding: const EdgeInsets.all(6),
                          child: Icon(
                            fila.id != null
                                ? Icons.delete_outline_rounded
                                : Icons.close_rounded,
                            size: 16,
                            color:
                                fila.id != null
                                    ? Colors.redAccent
                                    : Colors.grey.shade600,
                          ),
                        ),
                      )
                      : const SizedBox.shrink(),
            ),
          ),
        ],
      ),
    );
  }
}

class _ExcelPickerCell extends StatelessWidget {
  const _ExcelPickerCell({
    required this.width,
    required this.text,
    required this.enabled,
    required this.onTap,
    this.centered = false,
  });

  final double width;
  final String text;
  final bool enabled;
  final void Function(BuildContext cellContext)? onTap;
  final bool centered;

  static const BoxDecoration _cellDeco = BoxDecoration(
    border: Border(right: BorderSide(color: Color(0xFFBDBDBD))),
  );
  static const TextStyle _cellTextStyle = TextStyle(
    fontSize: 12,
    color: Colors.black87,
  );
  static const Icon _arrowIcon = Icon(
    Icons.arrow_drop_down_rounded,
    size: 16,
    color: Colors.black54,
  );

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap != null ? () => onTap!(context) : null,
      child: Container(
        width: width,
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 5),
        decoration: _cellDeco,
        child: Row(
          children: [
            Expanded(
              child: Text(
                text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: centered ? TextAlign.center : TextAlign.start,
                style: _cellTextStyle,
              ),
            ),
            if (enabled) _arrowIcon,
          ],
        ),
      ),
    );
  }
}

class _ExcelToggleCell extends StatelessWidget {
  const _ExcelToggleCell({
    required this.width,
    required this.checked,
    required this.onTap,
    this.isAlert = false,
  });

  final double width;
  final bool checked;
  final VoidCallback? onTap;
  final bool isAlert;

  static const BoxDecoration _normalDeco = BoxDecoration(
    border: Border(right: BorderSide(color: Color(0xFFBDBDBD))),
  );
  static final BoxDecoration _alertDeco = BoxDecoration(
    color: Colors.red.withValues(alpha: 0.1),
    border: const Border(right: BorderSide(color: Color(0xFFBDBDBD))),
  );
  static const TextStyle _xNormalStyle = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w900,
    color: Colors.black,
  );
  static const TextStyle _xAlertStyle = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w900,
    color: Color(0xFFC62828),
  );

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        width: width,
        height: 36,
        alignment: Alignment.center,
        decoration: (checked && isAlert) ? _alertDeco : _normalDeco,
        child:
            checked
                ? Text('X', style: isAlert ? _xAlertStyle : _xNormalStyle)
                : const SizedBox.shrink(),
      ),
    );
  }
}
