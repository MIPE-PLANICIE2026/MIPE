import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ica_catalogos.dart';
import 'login_controller.dart';
import 'offline_sync_service.dart';

class FormularioIcaPage extends StatefulWidget {
  const FormularioIcaPage({
    super.key,
    this.fechaInicial,
    this.monitorInicial,
    this.asistenteInicial,
    this.registroEditar,
  });

  final DateTime? fechaInicial;
  final String? monitorInicial;
  final String? asistenteInicial;
  final Map<String, dynamic>? registroEditar;

  @override
  State<FormularioIcaPage> createState() => _FormularioIcaPageState();
}

class _FormularioIcaPageState extends State<FormularioIcaPage> {
  static const Color _teal = Color(0xFF00897B);
  static const Color _darkTeal = Color(0xFF005B4F);
  static const String _prefMonitorKey = 'ica_ultimo_monitor';
  static const String _prefAsistenteKey = 'ica_ultimo_asistente';

  final LoginController _login = Get.find<LoginController>();
  final _formKey = GlobalKey<FormState>();

  late DateTime _fecha;
  final TextEditingController _monitorController = TextEditingController();
  final TextEditingController _asistenteController = TextEditingController();
  final TextEditingController _accionPoscosechaOtraController =
      TextEditingController();

  IcaCatalogosData _catalogos = IcaCatalogosData(
    variedades: IcaCatalogosService.variedadesPorDefecto,
    observacionesPlagas: IcaCatalogosService.observacionesPlagasPorDefecto,
    accionesTomadas: IcaCatalogosService.accionesTomadasPorDefecto,
    accionesPoscosecha: IcaCatalogosService.accionesPoscosechaPorDefecto,
  );

  String? _variedad;
  int _totalTallos = 20;
  bool _presenciaTrips = false;
  double _porcentajeIncidencia = 0.0;
  String _observacionPlaga = 'Ninguna';
  String _accionTomada = 'N/A';
  bool _materialesNoPermitidos = false;
  String _accionPoscosecha = 'Ninguna';
  bool _usarAccionPoscosechaPersonalizada = false;

  bool _cargandoCatalogos = true;
  bool _guardando = false;
  bool _guardoAlgo = false;
  int _agregadosEnSesion = 0;

  bool get _esEdicion => widget.registroEditar != null;

  @override
  void initState() {
    super.initState();
    final edit = widget.registroEditar;
    final parsedEditDate =
        edit != null ? IcaCatalogosService.parseFechaIso(edit['fecha']) : null;
    _fecha = parsedEditDate ?? widget.fechaInicial ?? DateTime.now();

    if (edit != null) {
      _monitorController.text = (edit['monitor'] ?? '').toString();
      _asistenteController.text = (edit['asistente_tecnico'] ?? '').toString();
      final v = (edit['variedad'] ?? '').toString().trim();
      _variedad = v.isNotEmpty ? v : null;
      _totalTallos =
          int.tryParse((edit['Total_Tallos'] ?? '20').toString()) ?? 20;
      _presenciaTrips = _toBool(edit['presencia_THRITS']);
      _porcentajeIncidencia =
          double.tryParse(
            (edit['porcentaje_incidencia'] ?? '0')
                .toString()
                .replaceAll(',', '.'),
          ) ??
          0.0;
      _observacionPlaga =
          (edit['observacion_plaga'] ?? 'Ninguna').toString().trim();
      if (_observacionPlaga.isEmpty) _observacionPlaga = 'Ninguna';
      _accionTomada = (edit['accion_tomada'] ?? 'N/A').toString().trim();
      if (_accionTomada.isEmpty) _accionTomada = 'N/A';
      _materialesNoPermitidos = _toBool(edit['materiales_no_permitidos']);
      _accionPoscosecha =
          (edit['accion_poscosecha'] ?? 'Ninguna').toString().trim();
      if (_accionPoscosecha.isEmpty) _accionPoscosecha = 'Ninguna';
    } else {
      _inicializarEncabezado();
    }

    _cargarCatalogos();
  }

  Future<void> _inicializarEncabezado() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    final usuarioNombre =
        (_login.loggedInUser.value?['nombres'] ?? '').toString().trim();
    final ultimoMonitor = (prefs.getString(_prefMonitorKey) ?? '').trim();
    final ultimoAsistente = (prefs.getString(_prefAsistenteKey) ?? '').trim();

    setState(() {
      _monitorController.text =
          (widget.monitorInicial ?? '').trim().isNotEmpty
              ? widget.monitorInicial!.trim()
              : (ultimoMonitor.isNotEmpty ? ultimoMonitor : usuarioNombre);
      _asistenteController.text =
          (widget.asistenteInicial ?? '').trim().isNotEmpty
              ? widget.asistenteInicial!.trim()
              : (ultimoAsistente.isNotEmpty
                  ? ultimoAsistente
                  : 'Cristian Mauricio Araque Serrano');
    });
  }

  Future<void> _cargarCatalogos() async {
    final data = await IcaCatalogosService.cargar(
      supabaseUrl: _login.supabaseUrl,
      apiKey: _login.apiKey,
    );
    if (!mounted) return;
    setState(() {
      _catalogos = data;
      _cargandoCatalogos = false;
      if (!_catalogos.accionesPoscosecha.contains(_accionPoscosecha)) {
        _usarAccionPoscosechaPersonalizada = true;
        _accionPoscosechaOtraController.text = _accionPoscosecha;
      }
    });
  }

  @override
  void dispose() {
    _monitorController.dispose();
    _asistenteController.dispose();
    _accionPoscosechaOtraController.dispose();
    super.dispose();
  }

  bool _toBool(dynamic v) {
    if (v is bool) return v;
    final s = v?.toString().trim().toLowerCase() ?? '';
    return s == 'true' || s == '1' || s == 'si' || s == 'sí' || s == 's';
  }

  Future<void> _seleccionarFecha() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _fecha,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
      locale: const Locale('es', 'ES'),
    );
    if (picked != null && mounted) {
      setState(() => _fecha = picked);
    }
  }

  Future<String?> _abrirSelectorBuscable({
    required String titulo,
    required List<String> opciones,
    String? valorActual,
  }) async {
    return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder:
          (ctx) => _SearchablePickerSheet(
            titulo: titulo,
            opciones: opciones,
            valorActual: valorActual,
            accentColor: _teal,
          ),
    );
  }

  Map<String, dynamic> _construirPayload() {
    final accionPos =
        _usarAccionPoscosechaPersonalizada
            ? (_accionPoscosechaOtraController.text.trim().isEmpty
                ? 'Ninguna'
                : _accionPoscosechaOtraController.text.trim())
            : _accionPoscosecha;

    return {
      'fecha': IcaCatalogosService.formatIsoDate(_fecha),
      'monitor': _monitorController.text.trim(),
      'asistente_tecnico': _asistenteController.text.trim(),
      'variedad': _variedad ?? '',
      'Total_Tallos': _totalTallos,
      'presencia_trips': _presenciaTrips,
      'porcentaje_incidencia': _porcentajeIncidencia,
      'observacion_plaga': _observacionPlaga,
      'accion_tomada': _accionTomada,
      'materiales_no_permitidos': _materialesNoPermitidos,
      'accion_poscosecha': accionPos,
      'identificacion_registra':
          _login.loggedInUser.value?['identificacion']?.toString(),
    };
  }

  Future<void> _guardar({required bool continuarAgregando}) async {
    if (_guardando) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    if (_variedad == null || _variedad!.trim().isEmpty) {
      Get.snackbar(
        'Falta variedad',
        'Selecciona una variedad antes de guardar.',
        backgroundColor: Colors.orange.shade800,
        colorText: Colors.white,
        snackPosition: SnackPosition.BOTTOM,
      );
      return;
    }

    setState(() => _guardando = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefMonitorKey, _monitorController.text.trim());
      await prefs.setString(
        _prefAsistenteKey,
        _asistenteController.text.trim(),
      );

      final payload = _construirPayload();

      if (_esEdicion) {
        final id = widget.registroEditar?['id'];
        if (id == null) {
          throw Exception('Este registro aún no tiene ID en el servidor.');
        }
        final response = await http
            .patch(
              Uri.parse(
                '${_login.supabaseUrl}/rest/v1/monitoreo_trips_poscosecha?id=eq.$id',
              ),
              headers: {
                'apikey': _login.apiKey,
                'Authorization': 'Bearer ${_login.apiKey}',
                'Content-Type': 'application/json',
                'Prefer': 'return=minimal',
              },
              body: jsonEncode(payload),
            )
            .timeout(const Duration(seconds: 15));

        if (response.statusCode < 200 || response.statusCode >= 300) {
          throw Exception(
            response.body.isEmpty
                ? 'Error al actualizar (${response.statusCode})'
                : response.body,
          );
        }

        if (!mounted) return;
        Navigator.of(context).pop(true);
        Get.snackbar(
          'Registro actualizado',
          'Los cambios se guardaron correctamente.',
          backgroundColor: _teal,
          colorText: Colors.white,
          snackPosition: SnackPosition.BOTTOM,
        );
        return;
      }

      OfflineSyncService.ultimoErrorServidor = null;
      await OfflineSyncService.guardarLocalYSubir(
        table: 'monitoreo_trips_poscosecha',
        payload: payload,
        supabaseUrl: _login.supabaseUrl,
        apiKey: _login.apiKey,
        alTerminar: (subidos) {
          final error = OfflineSyncService.ultimoErrorServidor;
          if (error != null) {
            Get.snackbar(
              'El servidor no aceptó el registro',
              'Quedó guardado en el dispositivo como pendiente. $error',
              backgroundColor: Colors.redAccent,
              colorText: Colors.white,
              snackPosition: SnackPosition.BOTTOM,
              duration: const Duration(seconds: 6),
            );
          }
        },
      );

      if (!mounted) return;
      _guardoAlgo = true;

      if (continuarAgregando) {
        setState(() {
          _agregadosEnSesion++;
          _variedad = null;
          _totalTallos = 20;
          _presenciaTrips = false;
          _porcentajeIncidencia = 0.0;
          _observacionPlaga = 'Ninguna';
          _accionTomada = 'N/A';
          _materialesNoPermitidos = false;
          _accionPoscosecha = 'Ninguna';
          _usarAccionPoscosechaPersonalizada = false;
          _accionPoscosechaOtraController.clear();
        });
        Get.snackbar(
          'Fila guardada ($_agregadosEnSesion)',
          'Puedes seguir agregando registros para esta planilla.',
          backgroundColor: _teal,
          colorText: Colors.white,
          snackPosition: SnackPosition.BOTTOM,
          duration: const Duration(seconds: 2),
        );
      } else {
        Navigator.of(context).pop(true);
        Get.snackbar(
          'Registro guardado',
          'El monitoreo ICA quedó registrado.',
          backgroundColor: _teal,
          colorText: Colors.white,
          snackPosition: SnackPosition.BOTTOM,
        );
      }
    } catch (e) {
      if (!mounted) return;
      Get.snackbar(
        'Error al guardar',
        e.toString().replaceFirst('Exception: ', ''),
        backgroundColor: Colors.redAccent,
        colorText: Colors.white,
        snackPosition: SnackPosition.BOTTOM,
      );
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  InputDecoration _inputDecoration({
    required String label,
    required IconData icon,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon, color: _teal),
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: Colors.blueGrey.shade200),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: Colors.blueGrey.shade200),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: _teal, width: 1.8),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final obsOptions = <String>{
      ..._catalogos.observacionesPlagas,
      _observacionPlaga,
    }.toList();
    final accionOptions = <String>{
      ..._catalogos.accionesTomadas,
      _accionTomada,
    }.toList();
    final poscosechaOptions = <String>{
      ..._catalogos.accionesPoscosecha,
      if (!_usarAccionPoscosechaPersonalizada) _accionPoscosecha,
    }.toList();
    final incidenciaOptions = <double>{
      ...IcaCatalogosService.incidenciaOpciones,
      _porcentajeIncidencia,
    }.toList()
      ..sort();

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop(_guardoAlgo);
      },
      child: Scaffold(
        backgroundColor: const Color(0xFFF0F4F8),
        appBar: AppBar(
          backgroundColor: _darkTeal,
          foregroundColor: Colors.white,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: () => Navigator.of(context).pop(_guardoAlgo),
          ),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _esEdicion
                    ? 'Editar Registro ICA'
                    : 'Nuevo Monitoreo ICA',
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
              ),
              const Text(
                'Planilla de Monitoreo de Thrits en Poscosecha',
                style: TextStyle(fontSize: 11, color: Colors.white70),
              ),
            ],
          ),
          actions: [
            if (_agregadosEnSesion > 0)
              Center(
                child: Container(
                  margin: const EdgeInsets.only(right: 14),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '+$_agregadosEnSesion hoy',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
          ],
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                children: [
                  if (_cargandoCatalogos)
                    const LinearProgressIndicator(
                      color: _teal,
                      minHeight: 3,
                    ),
                  _buildSectionCard(
                    titulo: 'Encabezado de planilla',
                    icono: Icons.assignment_ind_rounded,
                    child: Column(
                      children: [
                        InkWell(
                          onTap: _seleccionarFecha,
                          borderRadius: BorderRadius.circular(14),
                          child: InputDecorator(
                            decoration: _inputDecoration(
                              label: 'Fecha de monitoreo',
                              icon: Icons.calendar_today_rounded,
                              suffixIcon: const Icon(
                                Icons.edit_calendar_rounded,
                                color: _teal,
                              ),
                            ),
                            child: Text(
                              DateFormat(
                                "EEEE d 'de' MMMM, yyyy",
                                'es',
                              ).format(_fecha),
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _monitorController,
                          decoration: _inputDecoration(
                            label: 'Monitor',
                            icon: Icons.person_outline_rounded,
                          ),
                          validator:
                              (v) =>
                                  (v == null || v.trim().isEmpty)
                                      ? 'Ingresa el nombre del monitor'
                                      : null,
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _asistenteController,
                          decoration: _inputDecoration(
                            label: 'Vo. Bo. Asistente Técnico',
                            icon: Icons.verified_user_outlined,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  _buildSectionCard(
                    titulo: 'Datos de inspección del lote',
                    icono: Icons.local_florist_rounded,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        InkWell(
                          onTap: () async {
                            final sel = await _abrirSelectorBuscable(
                              titulo: 'Seleccionar Variedad',
                              opciones: _catalogos.variedades,
                              valorActual: _variedad,
                            );
                            if (sel != null && mounted) {
                              setState(() => _variedad = sel);
                            }
                          },
                          borderRadius: BorderRadius.circular(14),
                          child: InputDecorator(
                            decoration: _inputDecoration(
                              label: 'Variedad *',
                              icon: Icons.local_florist_outlined,
                              suffixIcon: const Icon(
                                Icons.arrow_drop_down_rounded,
                                color: _teal,
                              ),
                            ),
                            child: Text(
                              _variedad ?? 'Toca para buscar y elegir variedad',
                              style: TextStyle(
                                fontWeight:
                                    _variedad != null
                                        ? FontWeight.w700
                                        : FontWeight.normal,
                                color:
                                    _variedad != null
                                        ? Colors.black87
                                        : Colors.grey.shade600,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Total Tallos *',
                          style: TextStyle(
                            fontSize: 13,
                            fontStyle: FontStyle.italic,
                            fontWeight: FontWeight.w700,
                            color: Colors.blueGrey.shade700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 10,
                          runSpacing: 8,
                          children:
                              IcaCatalogosService.totalTallosOpciones.map((
                                cant,
                              ) {
                                final selected = _totalTallos == cant;
                                return ChoiceChip(
                                  label: Text(
                                    '$cant tallos',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color:
                                          selected ? Colors.white : _darkTeal,
                                    ),
                                  ),
                                  selected: selected,
                                  selectedColor: _teal,
                                  backgroundColor: Colors.white,
                                  side: BorderSide(
                                    color:
                                        selected
                                            ? _teal
                                            : Colors.blueGrey.shade200,
                                  ),
                                  onSelected: (_) {
                                    setState(() => _totalTallos = cant);
                                  },
                                );
                              }).toList(),
                        ),
                        const SizedBox(height: 16),
                        _buildYesNoToggle(
                          label: 'Presencia de Thrits',
            
                          
                          value: _presenciaTrips,
                          onChanged: (val) {
                            setState(() {
                              _presenciaTrips = val;
                              if (!val) {
                                _porcentajeIncidencia = 0.0;
                              }
                            });
                          },
                        ),
                        const SizedBox(height: 14),
                        DropdownButtonFormField<double>(
                          key: ValueKey('incidencia_$_porcentajeIncidencia'),
                          initialValue: _porcentajeIncidencia,
                          decoration: _inputDecoration(
                            label: '% de Incidencia (*)',
                            icon: Icons.percent_rounded,
                          ),
                          items:
                              incidenciaOptions
                                  .map(
                                    (val) => DropdownMenuItem<double>(
                                      value: val,
                                      child: Text(
                                        '${IcaCatalogosService.formatIncidencia(val)} %',
                                      ),
                                    ),
                                  )
                                  .toList(),
                          onChanged: (val) {
                            if (val == null) return;
                            setState(() {
                              _porcentajeIncidencia = val;
                              if (val > 0) _presenciaTrips = true;
                            });
                          },
                        ),
                        const SizedBox(height: 14),
                        InkWell(
                          onTap: () async {
                            final sel = await _abrirSelectorBuscable(
                              titulo: 'Observaciones / Plaga',
                              opciones: obsOptions,
                              valorActual: _observacionPlaga,
                            );
                            if (sel != null && mounted) {
                              setState(() => _observacionPlaga = sel);
                            }
                          },
                          borderRadius: BorderRadius.circular(14),
                          child: InputDecorator(
                            decoration: _inputDecoration(
                              label: 'Observaciones / Plaga (Col. H)',
                              icon: Icons.pest_control_outlined,
                              suffixIcon: const Icon(
                                Icons.arrow_drop_down_rounded,
                                color: _teal,
                              ),
                            ),
                            child: Text(
                              _observacionPlaga,
                              style: const TextStyle(fontWeight: FontWeight.w600),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        InkWell(
                          onTap: () async {
                            final sel = await _abrirSelectorBuscable(
                              titulo: 'Acción Tomada (Col. I)',
                              opciones: accionOptions,
                              valorActual: _accionTomada,
                            );
                            if (sel != null && mounted) {
                              setState(() => _accionTomada = sel);
                            }
                          },
                          borderRadius: BorderRadius.circular(14),
                          child: InputDecorator(
                            decoration: _inputDecoration(
                              label: 'Acción Tomada (Col. I)',
                              icon: Icons.build_circle_outlined,
                              suffixIcon: const Icon(
                                Icons.arrow_drop_down_rounded,
                                color: _teal,
                              ),
                            ),
                            child: Text(
                              _accionTomada,
                              style: const TextStyle(fontWeight: FontWeight.w600),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  _buildSectionCard(
                    titulo: 'Seguridad BASC y Poscosecha',
                    icono: Icons.security_rounded,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildYesNoToggle(
                          label: 'Materiales no Permitidos (**)',
                          subtitle:
                              'Estupefacientes, armas, explosivos o alucinógenos',
                          value: _materialesNoPermitidos,
                          siEsAlerta: true,
                          onChanged: (val) {
                            setState(() => _materialesNoPermitidos = val);
                          },
                        ),
                        const SizedBox(height: 14),
                        DropdownButtonFormField<String>(
                          key: ValueKey(
                            'accion_pos_${_usarAccionPoscosechaPersonalizada ? '__otra__' : _accionPoscosecha}',
                          ),
                          initialValue:
                              _usarAccionPoscosechaPersonalizada
                                  ? '__otra__'
                                  : _accionPoscosecha,
                          decoration: _inputDecoration(
                            label: 'Acción tomada por la Poscosecha',
                            icon: Icons.fact_check_outlined,
                          ),
                          items: [
                            ...poscosechaOptions.map(
                              (o) => DropdownMenuItem<String>(
                                value: o,
                                child: Text(o),
                              ),
                            ),
                            const DropdownMenuItem<String>(
                              value: '__otra__',
                              child: Text('Otra (escribir texto)...'),
                            ),
                          ],
                          onChanged: (val) {
                            if (val == null) return;
                            setState(() {
                              if (val == '__otra__') {
                                _usarAccionPoscosechaPersonalizada = true;
                              } else {
                                _usarAccionPoscosechaPersonalizada = false;
                                _accionPoscosecha = val;
                              }
                            });
                          },
                        ),
                        if (_usarAccionPoscosechaPersonalizada) ...[
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _accionPoscosechaOtraController,
                            decoration: _inputDecoration(
                              label: 'Describe la acción de poscosecha',
                              icon: Icons.edit_note_rounded,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  if (_esEdicion)
                    SizedBox(
                      height: 54,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _teal,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        onPressed:
                            _guardando
                                ? null
                                : () => _guardar(continuarAgregando: false),
                        icon:
                            _guardando
                                ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                                : const Icon(Icons.save_rounded),
                        label: const Text(
                          'GUARDAR CAMBIOS',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
                        ),
                      ),
                    )
                  else
                    Column(
                      children: [
                        SizedBox(
                          width: double.infinity,
                          height: 54,
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _teal,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                            onPressed:
                                _guardando
                                    ? null
                                    : () => _guardar(continuarAgregando: true),
                            icon:
                                _guardando
                                    ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                    : const Icon(Icons.playlist_add_rounded),
                            label: const Text(
                              'GUARDAR Y AGREGAR OTRO',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        SizedBox(
                          width: double.infinity,
                          height: 48,
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: _darkTeal,
                              side: const BorderSide(color: _teal, width: 1.5),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                            onPressed:
                                _guardando
                                    ? null
                                    : () => _guardar(continuarAgregando: false),
                            icon: const Icon(Icons.check_rounded),
                            label: const Text(
                              'GUARDAR Y VOLVER',
                              style: TextStyle(fontWeight: FontWeight.bold),
                            ),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSectionCard({
    required String titulo,
    required IconData icono,
    required Widget child,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: _teal.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icono, color: _teal, size: 20),
              ),
              const SizedBox(width: 10),
              Text(
                titulo,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF17324D),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }

  Widget _buildYesNoToggle({
    required String label,
    String? subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
    bool siEsAlerta = true,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF7FAFC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.blueGrey.shade200),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    color: Color(0xFF17324D),
                  ),
                ),
                if (subtitle != null)
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.blueGrey.shade600,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment<bool>(value: false, label: Text('No')),
              ButtonSegment<bool>(value: true, label: Text('Sí')),
            ],
            selected: {value},
            style: ButtonStyle(
              backgroundColor: WidgetStateProperty.resolveWith((states) {
                if (!states.contains(WidgetState.selected)) return Colors.white;
                return value && siEsAlerta ? Colors.red.shade600 : _teal;
              }),
              foregroundColor: WidgetStateProperty.resolveWith((states) {
                return states.contains(WidgetState.selected)
                    ? Colors.white
                    : Colors.blueGrey.shade800;
              }),
            ),
            onSelectionChanged: (sel) => onChanged(sel.first),
          ),
        ],
      ),
    );
  }
}

class _SearchablePickerSheet extends StatefulWidget {
  const _SearchablePickerSheet({
    required this.titulo,
    required this.opciones,
    required this.valorActual,
    required this.accentColor,
  });

  final String titulo;
  final List<String> opciones;
  final String? valorActual;
  final Color accentColor;

  @override
  State<_SearchablePickerSheet> createState() => _SearchablePickerSheetState();
}

class _SearchablePickerSheetState extends State<_SearchablePickerSheet> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final filtradas =
        widget.opciones
            .where((o) => o.toLowerCase().contains(_query.trim().toLowerCase()))
            .toList();

    return DraggableScrollableSheet(
      initialChildSize: 0.72,
      minChildSize: 0.45,
      maxChildSize: 0.92,
      expand: false,
      builder: (context, scrollController) {
        return Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            children: [
              const SizedBox(height: 10),
              Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        widget.titulo,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF17324D),
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: TextField(
                  controller: _searchController,
                  autofocus: true,
                  decoration: InputDecoration(
                    hintText: 'Buscar...',
                    prefixIcon: Icon(Icons.search_rounded, color: widget.accentColor),
                    filled: true,
                    fillColor: const Color(0xFFF3F6F9),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                    contentPadding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  onChanged: (v) => setState(() => _query = v),
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child:
                    filtradas.isEmpty
                        ? Center(
                          child: Text(
                            'Sin coincidencias',
                            style: TextStyle(color: Colors.grey.shade600),
                          ),
                        )
                        : ListView.separated(
                          controller: scrollController,
                          itemCount: filtradas.length,
                          separatorBuilder: (_, _) => const Divider(height: 1),
                          itemBuilder: (context, index) {
                            final item = filtradas[index];
                            final selected = item == widget.valorActual;
                            return ListTile(
                              title: Text(
                                item,
                                style: TextStyle(
                                  fontWeight:
                                      selected
                                          ? FontWeight.w800
                                          : FontWeight.w500,
                                  color:
                                      selected
                                          ? widget.accentColor
                                          : Colors.black87,
                                ),
                              ),
                              trailing:
                                  selected
                                      ? Icon(
                                        Icons.check_circle_rounded,
                                        color: widget.accentColor,
                                      )
                                      : null,
                              onTap: () => Navigator.of(context).pop(item),
                            );
                          },
                        ),
              ),
            ],
          ),
        );
      },
    );
  }
}
