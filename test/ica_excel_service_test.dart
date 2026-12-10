import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_application_1/ica_excel_service.dart';

void main() {
  test('generarBytesDesdePlantilla genera archivo Excel válido para 1 y múltiples días', () {
    final templateFile = File('assets/plantilla_ica_trips.xlsx');
    expect(templateFile.existsSync(), isTrue);
    final templateBytes = templateFile.readAsBytesSync();

    final registrosPorDia = <DateTime, List<Map<String, dynamic>>>{
      DateTime(2026, 12, 1): [
        {
          'variedad': 'Caronte',
          'Total_Tallos': 40,
          'presencia_trips': true,
          'porcentaje_incidencia': 2.5,
          'observacion_plaga': 'Thrips flor',
          'accion_tomada': 'Eliminar Vegetal Bloque 405',
          'materiales_no_permitidos': false,
          'accion_poscosecha': 'Ninguna',
          'monitor': 'Daniela Barrera',
          'asistente_tecnico': 'Cristian Mauricio Araque Serrano',
        },
        {
          'variedad': 'Tangelo°',
          'Total_Tallos': 60,
          'presencia_trips': false,
          'porcentaje_incidencia': 0,
          'observacion_plaga': 'Ácaros',
          'accion_tomada': 'N/A',
          'materiales_no_permitidos': true,
          'accion_poscosecha': 'Retener lote',
          'monitor': 'Daniela Barrera',
          'asistente_tecnico': 'Cristian Mauricio Araque Serrano',
        },
      ],
      DateTime(2026, 12, 2): [
        {
          'variedad': 'Bizet',
          'Total_Tallos': 20,
          'presencia_THRITS': false,
          'porcentaje_incidencia': 0,
          'observacion_plaga': 'Ninguna',
          'accion_tomada': 'N/A',
          'materiales_no_permitidos': false,
          'accion_poscosecha': 'Ninguna',
        },
      ],
    };

    final outBytes = IcaExcelService.generarBytesDesdePlantilla(
      templateBytes: templateBytes,
      registrosPorDia: registrosPorDia,
      monitorPorDefecto: 'Monitor Prueba',
      asistentePorDefecto: 'Asistente Prueba',
    );

    final archive = ZipDecoder().decodeBytes(outBytes);
    final fileNames = archive.files.map((f) => f.name).toSet();

    expect(fileNames.contains('xl/worksheets/sheet1.xml'), isTrue);
    expect(fileNames.contains('xl/worksheets/sheet2.xml'), isTrue);
    expect(fileNames.contains('xl/worksheets/sheet3.xml'), isTrue);
    expect(fileNames.contains('xl/worksheets/_rels/sheet2.xml.rels'), isTrue);
    expect(fileNames.contains('xl/worksheets/_rels/sheet3.xml.rels'), isTrue);
    expect(fileNames.contains('xl/drawings/drawing1.xml'), isTrue);
    expect(fileNames.contains('xl/drawings/drawing2.xml'), isTrue);
    expect(fileNames.contains('xl/drawings/_rels/drawing1.xml.rels'), isTrue);
    expect(fileNames.contains('xl/drawings/_rels/drawing2.xml.rels'), isTrue);
    expect(fileNames.contains('xl/media/image1.png'), isTrue);
    expect(fileNames.contains('xl/media/image2.png'), isTrue);

    final workbookXml = utf8.decode(
      archive.findFile('xl/workbook.xml')!.content as List<int>,
    );
    expect(workbookXml, contains('name="lista desplegable"'));
    expect(workbookXml, contains('name="01-12-2026"'));
    expect(workbookXml, contains('name="02-12-2026"'));
    expect(workbookXml, contains("'01-12-2026'!\$A\$1:\$M\$519"));
    expect(workbookXml, contains("'02-12-2026'!\$A\$1:\$M\$519"));

    final contentTypes = utf8.decode(
      archive.findFile('[Content_Types].xml')!.content as List<int>,
    );
    expect(contentTypes, contains('/xl/worksheets/sheet3.xml'));
    expect(contentTypes, contains('/xl/drawings/drawing2.xml'));

    final sheet2 = utf8.decode(
      archive.findFile('xl/worksheets/sheet2.xml')!.content as List<int>,
    );
    expect(sheet2, contains('Monitor: Daniela Barrera'));
    expect(sheet2, contains('Caronte'));
    expect(sheet2, contains('<v>40</v>'));
    expect(sheet2, contains('<v>2.5</v>'));
    // Fila 10: Trips = true -> E10 = X; Materiales = false -> J10 = X
    expect(
      sheet2,
      contains('<c r="E10" s="21" t="inlineStr"><is><t>X</t></is></c>'),
    );
    expect(
      sheet2,
      contains('<c r="J10" s="21" t="inlineStr"><is><t>X</t></is></c>'),
    );
    // Fila 11: Trips = false -> F11 = X; Materiales = true -> K11 = X; UTF-8 tildes preservadas
    expect(sheet2, contains('Ácaros'));
    expect(sheet2, contains('Tangelo°'));
    expect(
      sheet2,
      contains('<c r="F11" s="22" t="inlineStr"><is><t>X</t></is></c>'),
    );
    expect(
      sheet2,
      contains('<c r="K11" s="22" t="inlineStr"><is><t>X</t></is></c>'),
    );

    final sheet3 = utf8.decode(
      archive.findFile('xl/worksheets/sheet3.xml')!.content as List<int>,
    );
    // 2026-12-02 es serial 46358
    expect(sheet3, contains('<v>46358</v>'));
    expect(sheet3, contains('Monitor: Monitor Prueba'));
    expect(sheet3, contains('Bizet'));
  });
}
