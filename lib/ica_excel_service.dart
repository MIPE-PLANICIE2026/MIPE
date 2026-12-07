import 'dart:convert';
import 'package:archive/archive.dart';
import 'package:flutter/services.dart' show ByteData, rootBundle;

import 'excel_file_saver.dart';
import 'ica_catalogos.dart';

class IcaExcelService {
  static const String _templateAsset = 'assets/plantilla_ica_trips.xlsx';
  static const int _filaInicio = 10;
  static const int _filaFin = 510;

  /// Exporta los registros de un único día en una planilla con pestaña `dd-MM-yyyy`.
  static Future<String> exportarDia({
    required DateTime fecha,
    required List<Map<String, dynamic>> registros,
    required String monitor,
    required String asistenteTecnico,
    String? nombreArchivo,
  }) async {
    final templateBytes = await _cargarPlantilla();
    final fechaNorm = DateTime(fecha.year, fecha.month, fecha.day);
    final bytes = generarBytesDesdePlantilla(
      templateBytes: templateBytes,
      registrosPorDia: {fechaNorm: registros},
      monitorPorDefecto: monitor,
      asistentePorDefecto: asistenteTecnico,
    );

    final fileName =
        nombreArchivo ??
        'MONITOREO_TRIPS_POSCOSECHA_${IcaCatalogosService.formatTabDate(fechaNorm)}.xlsx';
    return saveExcelBytes(bytes, fileName);
  }

  /// Exporta un mes completo (una pestaña por día con registros, o todos los
  /// días del mes si [incluirTodosLosDias] es true).
  static Future<String> exportarMes({
    required int anio,
    required int mes,
    required List<Map<String, dynamic>> registrosMes,
    required bool incluirTodosLosDias,
    required String monitorPorDefecto,
    required String asistentePorDefecto,
    Map<String, Map<String, String>>? encabezadosPorDia,
    String? nombreArchivo,
  }) async {
    final templateBytes = await _cargarPlantilla();

    final Map<DateTime, List<Map<String, dynamic>>> agrupados = {};
    for (final reg in registrosMes) {
      final f = IcaCatalogosService.parseFechaIso(reg['fecha']);
      if (f == null || f.year != anio || f.month != mes) continue;
      final key = DateTime(f.year, f.month, f.day);
      agrupados.putIfAbsent(key, () => []).add(reg);
    }

    final Map<DateTime, List<Map<String, dynamic>>> mapaOrdenado = {};
    if (incluirTodosLosDias) {
      final totalDias = DateTime(anio, mes + 1, 0).day;
      for (int d = 1; d <= totalDias; d++) {
        final key = DateTime(anio, mes, d);
        mapaOrdenado[key] = agrupados[key] ?? <Map<String, dynamic>>[];
      }
    } else {
      final fechas = agrupados.keys.toList()..sort();
      if (fechas.isEmpty) {
        throw Exception('No hay registros ICA en el mes seleccionado.');
      }
      for (final f in fechas) {
        mapaOrdenado[f] = agrupados[f]!;
      }
    }

    final bytes = generarBytesDesdePlantilla(
      templateBytes: templateBytes,
      registrosPorDia: mapaOrdenado,
      monitorPorDefecto: monitorPorDefecto,
      asistentePorDefecto: asistentePorDefecto,
      encabezadosPorDia: encabezadosPorDia,
    );

    const nombresMeses = [
      'ENERO',
      'FEBRERO',
      'MARZO',
      'ABRIL',
      'MAYO',
      'JUNIO',
      'JULIO',
      'AGOSTO',
      'SEPTIEMBRE',
      'OCTUBRE',
      'NOVIEMBRE',
      'DICIEMBRE',
    ];
    final mesTexto = nombresMeses[mes - 1];
    final fileName =
        nombreArchivo ??
        'MONITOREO_DE_TRIPS_EN_POSCOSECHA_${mesTexto}_$anio.xlsx';
    return saveExcelBytes(bytes, fileName);
  }

  static Future<List<int>> _cargarPlantilla() async {
    final ByteData data = await rootBundle.load(_templateAsset);
    return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  }

  /// Método puro (útil también para tests) que construye el `.xlsx` final a
  /// partir de los bytes de `assets/plantilla_ica_trips.xlsx`.
  static List<int> generarBytesDesdePlantilla({
    required List<int> templateBytes,
    required Map<DateTime, List<Map<String, dynamic>>> registrosPorDia,
    required String monitorPorDefecto,
    required String asistentePorDefecto,
    Map<String, Map<String, String>>? encabezadosPorDia,
  }) {
    if (registrosPorDia.isEmpty) {
      throw Exception('Debe haber al menos un día para exportar.');
    }

    final srcArchive = ZipDecoder().decodeBytes(templateBytes);
    ArchiveFile? listaSheetFile;
    ArchiveFile? dayTemplateFile;
    ArchiveFile? drawingTemplateFile;
    ArchiveFile? drawingRelsTemplateFile;

    final outArchive = Archive();

    for (final file in srcArchive.files) {
      if (file.name == 'xl/worksheets/sheet1.xml') {
        listaSheetFile = file;
      } else if (file.name == 'xl/worksheets/sheet2.xml') {
        dayTemplateFile = file;
      } else if (file.name == 'xl/drawings/drawing1.xml') {
        drawingTemplateFile = file;
      } else if (file.name == 'xl/drawings/_rels/drawing1.xml.rels') {
        drawingRelsTemplateFile = file;
      } else if (file.name == 'xl/worksheets/_rels/sheet2.xml.rels' ||
          file.name == 'xl/workbook.xml' ||
          file.name == 'xl/_rels/workbook.xml.rels' ||
          file.name == '[Content_Types].xml') {
        // Se regeneran dinámicamente abajo.
      } else {
        // theme, styles, sharedStrings, media/image1.png, media/image2.png, printerSettings1.bin, docProps, _rels/.rels
        outArchive.addFile(
          ArchiveFile(file.name, file.size, List<int>.from(file.content as List<int>)),
        );
      }
    }

    if (listaSheetFile == null ||
        dayTemplateFile == null ||
        drawingTemplateFile == null ||
        drawingRelsTemplateFile == null) {
      throw Exception('La plantilla ICA está incompleta o dañada.');
    }

    final String listaSheetXml = utf8.decode(listaSheetFile.content as List<int>);
    final String dayTemplateXml = utf8.decode(
      dayTemplateFile.content as List<int>,
    );
    final List<int> drawingBytes = List<int>.from(
      drawingTemplateFile.content as List<int>,
    );
    final List<int> drawingRelsBytes = List<int>.from(
      drawingRelsTemplateFile.content as List<int>,
    );

    // Agregar sheet1.xml (lista desplegable)
    _addUtf8File(outArchive, 'xl/worksheets/sheet1.xml', listaSheetXml);

    final fechasOrdenadas = registrosPorDia.keys.toList()..sort();
    final sheetEntriesXml = StringBuffer();
    final definedNamesXml = StringBuffer();
    final workbookRelsXml = StringBuffer();
    final contentTypesOverridesXml = StringBuffer();

    sheetEntriesXml.write(
      '<sheet name="lista desplegable" sheetId="1" r:id="rId1"/>',
    );
    workbookRelsXml.write(
      '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet1.xml"/>',
    );
    contentTypesOverridesXml.write(
      '<Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>',
    );

    for (int i = 0; i < fechasOrdenadas.length; i++) {
      final fecha = fechasOrdenadas[i];
      final registros = registrosPorDia[fecha] ?? const <Map<String, dynamic>>[];
      final sheetNum = i + 2; // sheet2, sheet3, ...
      final drawingNum = i + 1; // drawing1, drawing2, ...
      final tabName = IcaCatalogosService.formatTabDate(fecha);
      final isoKey = IcaCatalogosService.formatIsoDate(fecha);

      String monitor = monitorPorDefecto;
      String asistente = asistentePorDefecto;
      final headerOverride = encabezadosPorDia?[isoKey];
      if (headerOverride != null) {
        if ((headerOverride['monitor'] ?? '').trim().isNotEmpty) {
          monitor = headerOverride['monitor']!.trim();
        }
        if ((headerOverride['asistente_tecnico'] ?? '').trim().isNotEmpty) {
          asistente = headerOverride['asistente_tecnico']!.trim();
        }
      } else if (registros.isNotEmpty) {
        final regMonitor = registros.first['monitor']?.toString().trim() ?? '';
        final regAsistente =
            registros.first['asistente_tecnico']?.toString().trim() ?? '';
        if (regMonitor.isNotEmpty) monitor = regMonitor;
        if (regAsistente.isNotEmpty) asistente = regAsistente;
      }

      final sheetXml = _construirHojaDiaria(
        templateXml: dayTemplateXml,
        fecha: fecha,
        registros: registros,
        monitor: monitor,
        asistenteTecnico: asistente,
        sheetNum: sheetNum,
        esActiva: i == 0,
      );

      _addUtf8File(outArchive, 'xl/worksheets/sheet$sheetNum.xml', sheetXml);

      final sheetRelsXml =
          '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\r\n'
          '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
          '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/printerSettings" Target="../printerSettings/printerSettings1.bin"/>'
          '<Relationship Id="rId2" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/drawing" Target="../drawings/drawing$drawingNum.xml"/>'
          '</Relationships>';
      _addUtf8File(
        outArchive,
        'xl/worksheets/_rels/sheet$sheetNum.xml.rels',
        sheetRelsXml,
      );

      outArchive.addFile(
        ArchiveFile(
          'xl/drawings/drawing$drawingNum.xml',
          drawingBytes.length,
          List<int>.from(drawingBytes),
        ),
      );
      outArchive.addFile(
        ArchiveFile(
          'xl/drawings/_rels/drawing$drawingNum.xml.rels',
          drawingRelsBytes.length,
          List<int>.from(drawingRelsBytes),
        ),
      );

      final escapedTab = _xmlEscape(tabName);
      sheetEntriesXml.write(
        '<sheet name="$escapedTab" sheetId="$sheetNum" r:id="rId$sheetNum"/>',
      );
      final localSheetId = sheetNum - 1;
      definedNamesXml.write(
        '<definedName name="_xlnm.Print_Area" localSheetId="$localSheetId">\'$escapedTab\'!\$A\$1:\$M\$519</definedName>',
      );
      workbookRelsXml.write(
        '<Relationship Id="rId$sheetNum" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet$sheetNum.xml"/>',
      );
      contentTypesOverridesXml.write(
        '<Override PartName="/xl/worksheets/sheet$sheetNum.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>'
        '<Override PartName="/xl/drawings/drawing$drawingNum.xml" ContentType="application/vnd.openxmlformats-officedocument.drawing+xml"/>',
      );
    }

    final nextRelId = fechasOrdenadas.length + 2;
    workbookRelsXml.write(
      '<Relationship Id="rId$nextRelId" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/theme" Target="theme/theme1.xml"/>'
      '<Relationship Id="rId${nextRelId + 1}" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/>'
      '<Relationship Id="rId${nextRelId + 2}" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/sharedStrings" Target="sharedStrings.xml"/>',
    );

    final workbookXml =
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\r\n'
        '<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" '
        'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships" '
        'xmlns:mc="http://schemas.openxmlformats.org/markup-compatibility/2006" '
        'mc:Ignorable="x15 xr xr6 xr10 xr2" '
        'xmlns:x15="http://schemas.microsoft.com/office/spreadsheetml/2010/11/main" '
        'xmlns:xr="http://schemas.microsoft.com/office/spreadsheetml/2014/revision" '
        'xmlns:xr6="http://schemas.microsoft.com/office/spreadsheetml/2016/revision6" '
        'xmlns:xr10="http://schemas.microsoft.com/office/spreadsheetml/2016/revision10" '
        'xmlns:xr2="http://schemas.microsoft.com/office/spreadsheetml/2015/revision2">'
        '<fileVersion appName="xl" lastEdited="7" lowestEdited="7" rupBuild="30625"/>'
        '<workbookPr codeName="ThisWorkbook" defaultThemeVersion="124226"/>'
        '<bookViews><workbookView xWindow="0" yWindow="0" windowWidth="20000" windowHeight="12000" activeTab="1"/></bookViews>'
        '<sheets>$sheetEntriesXml</sheets>'
        '<definedNames>$definedNamesXml</definedNames>'
        '<calcPr calcId="191029"/>'
        '</workbook>';

    final fullWorkbookRelsXml =
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\r\n'
        '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
        '$workbookRelsXml'
        '</Relationships>';

    final fullContentTypesXml =
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\r\n'
        '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
        '<Default Extension="bin" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.printerSettings"/>'
        '<Default Extension="png" ContentType="image/png"/>'
        '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
        '<Default Extension="xml" ContentType="application/xml"/>'
        '<Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>'
        '$contentTypesOverridesXml'
        '<Override PartName="/xl/theme/theme1.xml" ContentType="application/vnd.openxmlformats-officedocument.theme+xml"/>'
        '<Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>'
        '<Override PartName="/xl/sharedStrings.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sharedStrings+xml"/>'
        '<Override PartName="/docProps/core.xml" ContentType="application/vnd.openxmlformats-package.core-properties+xml"/>'
        '<Override PartName="/docProps/app.xml" ContentType="application/vnd.openxmlformats-officedocument.extended-properties+xml"/>'
        '</Types>';

    _addUtf8File(outArchive, 'xl/workbook.xml', workbookXml);
    _addUtf8File(outArchive, 'xl/_rels/workbook.xml.rels', fullWorkbookRelsXml);
    _addUtf8File(outArchive, '[Content_Types].xml', fullContentTypesXml);

    final encoded = ZipEncoder().encode(outArchive);
    if (encoded == null) {
      throw Exception('No se pudo generar el archivo Excel.');
    }
    return encoded;
  }

  static String _construirHojaDiaria({
    required String templateXml,
    required DateTime fecha,
    required List<Map<String, dynamic>> registros,
    required String monitor,
    required String asistenteTecnico,
    required int sheetNum,
    required bool esActiva,
  }) {
    String xml = templateXml;

    // Actualizar codeName y active tab
    xml = xml.replaceFirst(
      RegExp(r'codeName="Hoja\d+"'),
      'codeName="Hoja$sheetNum"',
    );
    if (esActiva) {
      xml = xml.replaceFirst(
        '<sheetView ',
        '<sheetView tabSelected="1" ',
      );
    }

    // Reemplazar fecha serial de la columna B (en la plantilla es 46357)
    final excelSerial =
        DateTime.utc(fecha.year, fecha.month, fecha.day)
            .difference(DateTime.utc(1899, 12, 30))
            .inDays;
    xml = xml.replaceAll('<v>46357</v>', '<v>$excelSerial</v>');

    // Encabezado diario: Monitor y Vo. Bo. Asistente Técnico
    xml = _setCellString(xml, 'B6', 'Monitor: $monitor');
    xml = _setCellString(
      xml,
      'G6',
      'Vo. Bo. Asistente Tecnico:  $asistenteTecnico',
    );

    final int limite =
        registros.length > (_filaFin - _filaInicio + 1)
            ? (_filaFin - _filaInicio + 1)
            : registros.length;

    for (int i = 0; i < limite; i++) {
      final row = _filaInicio + i;
      final reg = registros[i];

      final variedad = (reg['variedad'] ?? '').toString().trim();
      final totalTallos =
          int.tryParse((reg['total_tallos'] ?? '').toString()) ?? 20;
      final presenciaTrips = _toBool(reg['presencia_trips']);
      final incidencia =
          num.tryParse(
            (reg['porcentaje_incidencia'] ?? '0')
                .toString()
                .replaceAll(',', '.'),
          ) ??
          0;
      final obsPlaga =
          (reg['observacion_plaga'] ?? 'Ninguna').toString().trim();
      final accionTomada = (reg['accion_tomada'] ?? 'N/A').toString().trim();
      final matNoPermitidos = _toBool(reg['materiales_no_permitidos']);
      final accionPoscosecha =
          (reg['accion_poscosecha'] ?? 'Ninguna').toString().trim();

      if (variedad.isNotEmpty) {
        xml = _setCellString(xml, 'C$row', variedad);
      }
      xml = _setCellNumber(xml, 'D$row', totalTallos);

      // Presencia de Trips: E = Si, F = No
      xml = _setCellString(xml, presenciaTrips ? 'E$row' : 'F$row', 'X');

      // % de Incidencia
      xml = _setCellNumber(xml, 'G$row', incidencia);

      // Observaciones / Acciones Tomadas (H = Plaga, I = Acción)
      if (obsPlaga.isNotEmpty) {
        xml = _setCellString(xml, 'H$row', obsPlaga);
      }
      if (accionTomada.isNotEmpty) {
        xml = _setCellString(xml, 'I$row', accionTomada);
      }

      // Materiales no Permitidos: OJO en el Excel J = No, K = Si
      xml = _setCellString(xml, matNoPermitidos ? 'K$row' : 'J$row', 'X');

      // Acción tomada por la Poscosecha
      if (accionPoscosecha.isNotEmpty) {
        xml = _setCellString(xml, 'L$row', accionPoscosecha);
      }
    }

    return xml;
  }

  static bool _toBool(dynamic v) {
    if (v is bool) return v;
    final s = v?.toString().trim().toLowerCase() ?? '';
    return s == 'true' || s == '1' || s == 'si' || s == 'sí' || s == 's';
  }

  static String _setCellString(String sheetXml, String cellRef, String value) {
    final pattern = RegExp(
      '<c\\s+r="$cellRef"(?=\\s|>|/)([^>]*?)(?:/>|>.*?</c>)',
      dotAll: true,
    );
    return sheetXml.replaceFirstMapped(pattern, (match) {
      final attrs = match.group(1) ?? '';
      final styleMatch = RegExp(r's="(\d+)"').firstMatch(attrs);
      final styleAttr =
          styleMatch != null ? ' s="${styleMatch.group(1)}"' : '';
      final escaped = _xmlEscape(value);
      final needsPreserve =
          value.startsWith(' ') || value.endsWith(' ') || value.contains('\n');
      final spaceAttr = needsPreserve ? ' xml:space="preserve"' : '';
      return '<c r="$cellRef"$styleAttr t="inlineStr"><is><t$spaceAttr>$escaped</t></is></c>';
    });
  }

  static String _setCellNumber(String sheetXml, String cellRef, num value) {
    final pattern = RegExp(
      '<c\\s+r="$cellRef"(?=\\s|>|/)([^>]*?)(?:/>|>.*?</c>)',
      dotAll: true,
    );
    return sheetXml.replaceFirstMapped(pattern, (match) {
      final attrs = match.group(1) ?? '';
      final styleMatch = RegExp(r's="(\d+)"').firstMatch(attrs);
      final styleAttr =
          styleMatch != null ? ' s="${styleMatch.group(1)}"' : '';
      final numText =
          value == value.roundToDouble()
              ? value.toInt().toString()
              : value.toString();
      return '<c r="$cellRef"$styleAttr><v>$numText</v></c>';
    });
  }

  static String _xmlEscape(String input) {
    return input
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;')
        .replaceAll("'", '&apos;');
  }

  static void _addUtf8File(Archive archive, String path, String content) {
    final bytes = utf8.encode(content);
    archive.addFile(ArchiveFile(path, bytes.length, bytes));
  }
}
