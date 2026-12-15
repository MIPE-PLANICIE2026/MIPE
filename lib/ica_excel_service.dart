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
    String? cuadroManual,
    String? firmaMonitorBase64,
    String? firmaJefeMipeBase64,
    String? nombreArchivo,
  }) async {
    final templateBytes = await _cargarPlantilla();
    final fechaNorm = DateTime(fecha.year, fecha.month, fecha.day);
    final isoKey = IcaCatalogosService.formatIsoDate(fechaNorm);
    final bytes = generarBytesDesdePlantilla(
      templateBytes: templateBytes,
      registrosPorDia: {fechaNorm: registros},
      monitorPorDefecto: monitor,
      asistentePorDefecto: asistenteTecnico,
      encabezadosPorDia: {
        isoKey: {
          'monitor': monitor,
          'asistente_tecnico': asistenteTecnico,
          if ((cuadroManual ?? '').trim().isNotEmpty)
            'cuadro_manual': cuadroManual!.trim(),
          if ((firmaMonitorBase64 ?? '').trim().isNotEmpty)
            'firma_monitor_base64': firmaMonitorBase64!.trim(),
          if ((firmaJefeMipeBase64 ?? '').trim().isNotEmpty)
            'firma_jefe_mipe_base64': firmaJefeMipeBase64!.trim(),
        },
      },
    );

    final fileName =
        nombreArchivo ??
        'MONITOREO_THRITS_POSCOSECHA_${IcaCatalogosService.formatTabDate(fechaNorm)}.xlsx';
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
        'MONITOREO_DE_THRIPS_EN_POSCOSECHA_${mesTexto}_$anio.xlsx';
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
    final mediaBySignature = <String, String>{};
    var nextFirmaMediaId = 1;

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
      String cuadroManual = '';
      String firmaMonitorBase64 = '';
      String firmaJefeMipeBase64 = '';
      final headerOverride = encabezadosPorDia?[isoKey];
      if (headerOverride != null) {
        if ((headerOverride['monitor'] ?? '').trim().isNotEmpty) {
          monitor = headerOverride['monitor']!.trim();
        }
        if ((headerOverride['asistente_tecnico'] ?? '').trim().isNotEmpty) {
          asistente = headerOverride['asistente_tecnico']!.trim();
        }
        if ((headerOverride['cuadro_manual'] ?? '').trim().isNotEmpty) {
          cuadroManual = headerOverride['cuadro_manual']!.trim();
        }
        if ((headerOverride['firma_monitor_base64'] ?? '').trim().isNotEmpty) {
          firmaMonitorBase64 = headerOverride['firma_monitor_base64']!.trim();
        }
        if ((headerOverride['firma_jefe_mipe_base64'] ?? '')
            .trim()
            .isNotEmpty) {
          firmaJefeMipeBase64 =
              headerOverride['firma_jefe_mipe_base64']!.trim();
        }
      }
      for (final r in registros) {
        if (monitor == monitorPorDefecto) {
          final regMonitor = r['monitor']?.toString().trim() ?? '';
          if (regMonitor.isNotEmpty) monitor = regMonitor;
        }
        if (asistente == asistentePorDefecto) {
          final regAsistente = r['asistente_tecnico']?.toString().trim() ?? '';
          if (regAsistente.isNotEmpty) asistente = regAsistente;
        }
        if (cuadroManual.isEmpty) {
          final regCuadro = r['cuadro_manual']?.toString().trim() ?? '';
          if (regCuadro.isNotEmpty) cuadroManual = regCuadro;
        }
        if (firmaMonitorBase64.isEmpty) {
          final regFirmaMon = r['firma_monitor_base64']?.toString().trim() ?? '';
          if (regFirmaMon.isNotEmpty) firmaMonitorBase64 = regFirmaMon;
        }
        if (firmaJefeMipeBase64.isEmpty) {
          final regFirma =
              r['firma_jefe_mipe_base64']?.toString().trim() ?? '';
          if (regFirma.isNotEmpty) firmaJefeMipeBase64 = regFirma;
        }
      }

      final sheetXml = _construirHojaDiaria(
        templateXml: dayTemplateXml,
        fecha: fecha,
        registros: registros,
        monitor: monitor,
        asistenteTecnico: asistente,
        cuadroManual: cuadroManual,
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

      final firmaMonitorBytes =
          firmaMonitorBase64.isNotEmpty
              ? _decodificarFirmaPng(firmaMonitorBase64)
              : null;
      final firmaJefeBytes =
          firmaJefeMipeBase64.isNotEmpty
              ? _decodificarFirmaPng(firmaJefeMipeBase64)
              : null;

      if (firmaMonitorBytes != null || firmaJefeBytes != null) {
        var updatedDrawingXml = utf8.decode(drawingBytes);
        var updatedDrawingRelsXml = utf8.decode(drawingRelsBytes);

        void incrustarFirma({
          required String rawBase64,
          required List<int> pngBytes,
          required String relId,
          required int picId,
          required String nombre,
          required int colFrom,
          required int colTo,
          required int rowFrom,
          required int rowTo,
        }) {
          final mediaName = mediaBySignature.putIfAbsent(rawBase64, () {
            final name = 'firma_ica_${nextFirmaMediaId++}.png';
            outArchive.addFile(
              ArchiveFile('xl/media/$name', pngBytes.length, pngBytes),
            );
            return name;
          });
          final anchorXml =
              '<xdr:twoCellAnchor editAs="oneCell">'
              '<xdr:from><xdr:col>$colFrom</xdr:col><xdr:colOff>120000</xdr:colOff><xdr:row>$rowFrom</xdr:row><xdr:rowOff>0</xdr:rowOff></xdr:from>'
              '<xdr:to><xdr:col>$colTo</xdr:col><xdr:colOff>300000</xdr:colOff><xdr:row>$rowTo</xdr:row><xdr:rowOff>0</xdr:rowOff></xdr:to>'
              '<xdr:pic><xdr:nvPicPr><xdr:cNvPr id="$picId" name="$nombre"/>'
              '<xdr:cNvPicPr><a:picLocks noChangeAspect="1"/></xdr:cNvPicPr></xdr:nvPicPr>'
              '<xdr:blipFill><a:blip xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships" r:embed="$relId"/>'
              '<a:stretch><a:fillRect/></a:stretch></xdr:blipFill>'
              '<xdr:spPr><a:prstGeom prst="rect"><a:avLst/></a:prstGeom></xdr:spPr>'
              '</xdr:pic><xdr:clientData/></xdr:twoCellAnchor>';

          updatedDrawingXml = updatedDrawingXml.replaceFirst(
            '</xdr:wsDr>',
            '$anchorXml</xdr:wsDr>',
          );
          updatedDrawingRelsXml = updatedDrawingRelsXml.replaceFirst(
            '</Relationships>',
            '<Relationship Id="$relId" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/image" Target="../media/$mediaName"/></Relationships>',
          );
        }

        if (firmaMonitorBytes != null) {
          incrustarFirma(
            rawBase64: firmaMonitorBase64,
            pngBytes: firmaMonitorBytes,
            relId: 'rId10',
            picId: 10,
            nombre: 'Firma Monitora',
            colFrom: 5,
            colTo: 7,
            rowFrom: 515,
            rowTo: 518,
          );
        }
        if (firmaJefeBytes != null) {
          incrustarFirma(
            rawBase64: firmaJefeMipeBase64,
            pngBytes: firmaJefeBytes,
            relId: 'rId11',
            picId: 11,
            nombre: 'Firma Jefe MIPE',
            colFrom: 8,
            colTo: 11,
            rowFrom: 515,
            rowTo: 518,
          );
        }

        _addUtf8File(
          outArchive,
          'xl/drawings/drawing$drawingNum.xml',
          updatedDrawingXml,
        );
        _addUtf8File(
          outArchive,
          'xl/drawings/_rels/drawing$drawingNum.xml.rels',
          updatedDrawingRelsXml,
        );
      } else {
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
      }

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
    required String cuadroManual,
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
          int.tryParse(
            (reg['total_tallos'] ?? reg['Total_Tallos'] ?? '').toString(),
          ) ??
          20;
      final presenciaTrips = _toBool(
        reg['presencia_thrips'] ?? reg['presencia_THRIPS'],
      );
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

    if (cuadroManual.isNotEmpty) {
      xml = _setCellString(xml, 'B518', cuadroManual);
    }

    return xml;
  }

  static List<int>? _decodificarFirmaPng(String valor) {
    final limpio = valor.trim();
    if (limpio.isEmpty) return null;
    try {
      final base64Parte =
          limpio.contains(',')
              ? limpio.substring(limpio.indexOf(',') + 1)
              : limpio;
      final bytes = base64Decode(base64.normalize(base64Parte));
      return bytes.isEmpty ? null : bytes;
    } catch (_) {
      return null;
    }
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
