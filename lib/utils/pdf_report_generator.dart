import 'dart:io';
import 'dart:math' as math;
import 'package:flutter_map/flutter_map.dart';
import 'package:frontend/models/labeled_marker.dart';
import 'package:latlong2/latlong.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:path_provider/path_provider.dart';
import 'package:frontend/models/saved_drawing_layer.dart';

import 'package:flutter/services.dart';
import 'package:utm/utm.dart';
import 'package:excel/excel.dart';
import 'package:share_plus/share_plus.dart';

class PdfReportGenerator {
  static Future<File> generateReport(List<SavedDrawingLayer> layers) async {
    final pdf = pw.Document();

    final font = await rootBundle.load("assets/fonts/Roboto-Regular.ttf");
    final ttf = pw.Font.ttf(font);

    // Cargar el logo de InGeo
    final logoImage = await rootBundle.load('assets/icon/icon.png');
    final logoImageData = logoImage.buffer.asUint8List();
    final logo = pw.MemoryImage(logoImageData);

    // Añadir contenido al final del documento
    pdf.addPage(
      pw.MultiPage(
        pageTheme: pw.PageTheme(
          theme: pw.ThemeData.withFont(base: ttf),
          pageFormat: PdfPageFormat.a4,
          buildBackground: (context) => pw.Container(
            decoration: pw.BoxDecoration(
              border: pw.Border.all(width: 1, color: PdfColors.grey300),
            ),
          ),
        ),
        build: (context) => [
          pw.Container(
            padding: const pw.EdgeInsets.all(20),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Header(
                  level: 0,
                  child: pw.Text('Reporte de Geometrías',
                      style: pw.TextStyle(fontSize: 24, font: ttf)),
                ),
                pw.SizedBox(height: 10),
                pw.Text('Fecha: ${DateTime.now().toString().split('.')[0]}',
                    style: pw.TextStyle(font: ttf)),
                pw.SizedBox(height: 20),
                pw.Text('Resumen General:',
                    style: pw.TextStyle(font: ttf, fontSize: 16)),
                pw.SizedBox(height: 10),
                _buildSummaryTable(layers),
              ],
            ),
          ),
          for (var layer in layers)
            if (layer.id.startsWith('saved_layer_')) ...[
              pw.Header(
                  level: 1,
                  child: pw.Text(layer.name, style: pw.TextStyle(font: ttf))),
              _buildLayerStatistics(layer),
              pw.SizedBox(height: 20),
              if (layer.points.isNotEmpty) buildScatterPlot(layer.points),
              if (layer.lines.isNotEmpty) _buildLinesVisualization(layer.lines),
              if (layer.polygons.isNotEmpty)
                _buildPolygonsVisualization(layer.polygons),

              pw.SizedBox(height: 20),
              // Insertamos la nueva tabla de detalles ANTES de coordenadas
              _buildObjectDetailsTable(layer),
              pw.SizedBox(height: 20),
              _buildCoordinatesTable(layer),
            ],
          // Añadir la página final con el logo y la información
          pw.SizedBox(height: 40),
          pw.Container(
            padding: const pw.EdgeInsets.all(20),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                    'Fecha de Reporte: ${DateTime.now().toString().split(".")[0]}',
                    style: pw.TextStyle(
                        fontSize: 14, fontWeight: pw.FontWeight.bold)),
                pw.Text('Usuario: Admin 1',
                    style: pw.TextStyle(
                        fontSize: 14, fontWeight: pw.FontWeight.bold)),
                pw.Text('Autor: InGeo V1-2025',
                    style: pw.TextStyle(
                        fontSize: 14, fontWeight: pw.FontWeight.bold)),
                pw.SizedBox(height: 40),
                pw.Center(
                  child: pw.Container(
                    width: 300,
                    height: 300,
                    child: pw.Image(logo),
                  ),
                ),
                pw.SizedBox(height: 40),
                pw.Center(
                  child: pw.Column(
                    children: [
                      pw.Text(
                          'Transforma tu celular en un GPS inteligente y analiza la viabilidad geográfica',
                          style: const pw.TextStyle(fontSize: 12)),
                      pw.Text(
                          'de tus proyectos en tiempo real y con datos de campo',
                          style: const pw.TextStyle(fontSize: 12)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    final directory = await getTemporaryDirectory();
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final file = File('${directory.path}/reporte_$timestamp.pdf');
    await file.writeAsBytes(await pdf.save());

    try {
      await Share.shareXFiles([XFile(file.path)],
          text: 'Reporte de geometrías (PDF)');
    } catch (_) {}

    return file;
  }

  static Rect _getBoundsFromPoints(List<LatLng> points) {
    double minLat = double.infinity;
    double maxLat = -double.infinity;
    double minLng = double.infinity;
    double maxLng = -double.infinity;

    for (var point in points) {
      minLat = math.min(minLat, point.latitude);
      maxLat = math.max(maxLat, point.latitude);
      minLng = math.min(minLng, point.longitude);
      maxLng = math.max(maxLng, point.longitude);
    }

    return Rect.fromLTRB(minLng, maxLat, maxLng, minLat);
  }

  // Construye la tabla "Detalles de los objetos"
  static pw.Widget _buildObjectDetailsTable(SavedDrawingLayer layer) {
    final rows = <pw.TableRow>[
      pw.TableRow(
        decoration: const pw.BoxDecoration(color: PdfColors.grey300),
        children: [
          pw.Padding(
              padding: const pw.EdgeInsets.all(5), child: pw.Text('Tipo')),
          pw.Padding(
              padding: const pw.EdgeInsets.all(5), child: pw.Text('Nombre')),
          pw.Padding(
              padding: const pw.EdgeInsets.all(5), child: pw.Text('Localidad')),
          pw.Padding(
              padding: const pw.EdgeInsets.all(5),
              child: pw.Text('Observación')),
        ],
      ),
    ];

    // Puntos
    for (final p in layer.points) {
      final parsed = _parseLabel(p.label);
      rows.add(
        pw.TableRow(
          children: [
            pw.Padding(
                padding: const pw.EdgeInsets.all(5), child: pw.Text('Punto')),
            pw.Padding(
                padding: const pw.EdgeInsets.all(5),
                child: pw.Text(parsed['nombre'] ?? '')),
            pw.Padding(
                padding: const pw.EdgeInsets.all(5),
                child: pw.Text(parsed['localidad'] ?? '')),
            pw.Padding(
                padding: const pw.EdgeInsets.all(5),
                child: pw.Text(parsed['observacion'] ?? '')),
          ],
        ),
      );
    }

    // Líneas
    for (final l in layer.lines) {
      final parsed = _parseLabel(l.label);
      rows.add(
        pw.TableRow(
          children: [
            pw.Padding(
                padding: const pw.EdgeInsets.all(5), child: pw.Text('Línea')),
            pw.Padding(
                padding: const pw.EdgeInsets.all(5),
                child: pw.Text(parsed['nombre'] ?? '')),
            pw.Padding(
                padding: const pw.EdgeInsets.all(5),
                child: pw.Text(parsed['localidad'] ?? '')),
            pw.Padding(
                padding: const pw.EdgeInsets.all(5),
                child: pw.Text(parsed['observacion'] ?? '')),
          ],
        ),
      );
    }

    // Polígonos
    for (final poly in layer.polygons) {
      final parsed = _parseLabel(poly.label);
      rows.add(
        pw.TableRow(
          children: [
            pw.Padding(
                padding: const pw.EdgeInsets.all(5),
                child: pw.Text('Polígono')),
            pw.Padding(
                padding: const pw.EdgeInsets.all(5),
                child: pw.Text(parsed['nombre'] ?? '')),
            pw.Padding(
                padding: const pw.EdgeInsets.all(5),
                child: pw.Text(parsed['localidad'] ?? '')),
            pw.Padding(
                padding: const pw.EdgeInsets.all(5),
                child: pw.Text(parsed['observacion'] ?? '')),
          ],
        ),
      );
    }

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Header(level: 2, text: 'Detalles de los objetos:'),
        pw.SizedBox(height: 10),
        pw.Table(border: pw.TableBorder.all(), children: rows),
      ],
    );
  }

  // Extrae nombre, localidad y observación desde el label.
  static Map<String, String> _parseLabel(String? label) {
    final result = {
      'nombre': '',
      'localidad': '',
      'observacion': '',
    };
    if (label == null || label.trim().isEmpty) return result;

    final lines = label.split('\n').map((l) => l.trim()).toList();

    // Nombre: primera línea que no sea una clave conocida
    isMeta(String l) {
      final lower = l.toLowerCase();
      return lower.startsWith('coordenadas') ||
          lower.startsWith('localidad') ||
          lower.startsWith('lat') ||
          lower.startsWith('lng') ||
          lower.startsWith('utm') ||
          lower.startsWith('observacion') ||
          lower.startsWith('observación');
    }

    result['nombre'] =
        lines.firstWhere((l) => l.isNotEmpty && !isMeta(l), orElse: () => '');

    for (final l in lines) {
      final lower = l.toLowerCase();
      if (lower.startsWith('localidad')) {
        result['localidad'] =
            l.split(':').length > 1 ? l.split(':')[1].trim() : '';
      } else if (lower.startsWith('observación') ||
          lower.startsWith('observacion')) {
        result['observacion'] =
            l.split(':').length > 1 ? l.split(':')[1].trim() : '';
      }
    }
    return result;
  }

  static pw.Widget _buildLinesVisualization(List<LabeledPolyline> lines) {
    // Extraer todos los puntos de todas las líneas
    final allPoints = lines.expand((line) => line.polyline.points).toList();

    // Calcular límites globales
    final bounds = _getBoundsFromPoints(allPoints);
    final latRange = (bounds.top - bounds.bottom) * 1.1;
    final lngRange = (bounds.right - bounds.left) * 1.1;
    final offsetLat = bounds.top;
    final offsetLng = bounds.left;

    return pw.Container(
      height: 200,
      margin: const pw.EdgeInsets.symmetric(vertical: 10),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text('Visualización de Líneas:',
              style: const pw.TextStyle(fontSize: 14)),
          pw.SizedBox(height: 10),
          pw.Container(
            height: 160,
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: PdfColors.grey),
            ),
            child: pw.CustomPaint(
              size: const PdfPoint(400, 160),
              painter: (context, size) {
                for (var line in lines) {
                  final points = line.polyline.points;
                  if (points.length < 2) continue;

                  final normalizedPoints = _normalizePointsGlobal(
                    points,
                    size,
                    offsetLat,
                    offsetLng,
                    latRange,
                    lngRange,
                  );

                  final color = line.polyline.color;
                  context.setStrokeColor(PdfColor(
                    color.red / 255,
                    color.green / 255,
                    color.blue / 255,
                  ));
                  context.setLineWidth(line.polyline.strokeWidth);

                  context.moveTo(normalizedPoints[0].x, normalizedPoints[0].y);
                  for (var i = 1; i < normalizedPoints.length; i++) {
                    context.lineTo(
                        normalizedPoints[i].x, normalizedPoints[i].y);
                  }

                  context.strokePath();
                }
              },
            ),
          ),
        ],
      ),
    );
  }

  static List<PdfPoint> _normalizePointsGlobal(
    List<LatLng> points,
    PdfPoint size,
    double offsetLat,
    double offsetLng,
    double latRange,
    double lngRange,
  ) {
    final safeLatRange = latRange == 0 ? 1e-9 : latRange;
    final safeLngRange = lngRange == 0 ? 1e-9 : lngRange;
    return points.map((point) {
      final x = (point.longitude - offsetLng) / safeLngRange * size.x;
      final y = (offsetLat - point.latitude) / safeLatRange * size.y;
      return PdfPoint(x, y);
    }).toList();
  }

  static Rect _getGlobalBounds(List<Polygon> polygons) {
    double minLat = double.infinity;
    double maxLat = -double.infinity;
    double minLng = double.infinity;
    double maxLng = -double.infinity;

    for (var polygon in polygons) {
      for (var point in polygon.points) {
        minLat = math.min(minLat, point.latitude);
        maxLat = math.max(maxLat, point.latitude);
        minLng = math.min(minLng, point.longitude);
        maxLng = math.max(maxLng, point.longitude);
      }
    }

    return Rect.fromLTRB(minLng, maxLat, maxLng, minLat);
  }

  static pw.Widget _buildPolygonsVisualization(List<Polygon> polygons) {
    final bounds = _getGlobalBounds(polygons);
    final latRange = (bounds.top - bounds.bottom) * 1.1;
    final lngRange = (bounds.right - bounds.left) * 1.1;
    final offsetLat = bounds.top;
    final offsetLng = bounds.left;

    return pw.Container(
      height: 200,
      margin: const pw.EdgeInsets.symmetric(vertical: 10),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text('Visualización de Polígonos:',
              style: const pw.TextStyle(fontSize: 14)),
          pw.SizedBox(height: 10),
          pw.Container(
            height: 160,
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: PdfColors.grey),
            ),
            child: pw.CustomPaint(
              size: const PdfPoint(400, 160),
              painter: (context, size) {
                for (var polygon in polygons) {
                  if (polygon.points.length < 3) continue;

                  final normalizedPoints = _normalizePointsGlobal(
                    polygon.points,
                    size,
                    offsetLat,
                    offsetLng,
                    latRange,
                    lngRange,
                  );

                  final color = polygon.color;

                  context.setFillColor(PdfColor(
                    color.red / 255,
                    color.green / 255,
                    color.blue / 255,
                    color.opacity,
                  ));

                  context.setStrokeColor(PdfColor(
                    color.red / 255,
                    color.green / 255,
                    color.blue / 255,
                  ));

                  context.setLineWidth(polygon.borderStrokeWidth);

                  context.moveTo(normalizedPoints[0].x, normalizedPoints[0].y);
                  for (var i = 1; i < normalizedPoints.length; i++) {
                    context.lineTo(
                        normalizedPoints[i].x, normalizedPoints[i].y);
                  }
                  context.closePath();

                  if (polygon.isFilled) {
                    context.fillPath();
                  }

                  context.strokePath();
                }
              },
            ),
          ),
        ],
      ),
    );
  }

  static List<PdfPoint> _normalizePoints(List<LatLng> points, PdfPoint size) {
    if (points.isEmpty) return [];

    // Encontrar los límites
    double minLat = points[0].latitude;
    double maxLat = points[0].latitude;
    double minLng = points[0].longitude;
    double maxLng = points[0].longitude;

    for (var point in points) {
      minLat = math.min(minLat, point.latitude);
      maxLat = math.max(maxLat, point.latitude);
      minLng = math.min(minLng, point.longitude);
      maxLng = math.max(maxLng, point.longitude);
    }

    // Agregar un margen del 10%
    final latRangeRaw = (maxLat - minLat) * 1.1;
    final lngRangeRaw = (maxLng - minLng) * 1.1;
    final latRange = latRangeRaw == 0 ? 1e-9 : latRangeRaw;
    final lngRange = lngRangeRaw == 0 ? 1e-9 : lngRangeRaw;

    return points.map((point) {
      final x = (point.longitude - minLng) / lngRange * size.x;
      final y = (maxLat - point.latitude) / latRange * size.y;
      return PdfPoint(x, y);
    }).toList();
  }

  static pw.Widget _buildSummaryTable(List<SavedDrawingLayer> layers) {
    int totalPoints = 0;
    int totalLines = 0;
    int totalPolygons = 0;

    for (var layer in layers) {
      if (layer.id.startsWith('saved_layer_')) {
        totalPoints += layer.points.length;
        totalLines += layer.lines.length;
        totalPolygons += layer.polygons.length;
      }
    }

    return pw.Table(
      border: pw.TableBorder.all(),
      children: [
        pw.TableRow(
          children: [
            pw.Padding(
                padding: const pw.EdgeInsets.all(5),
                child: pw.Text('Total de Capas')),
            pw.Padding(
                padding: const pw.EdgeInsets.all(5),
                child: pw.Text(layers
                    .where((l) => l.id.startsWith('saved_layer_'))
                    .length
                    .toString())),
          ],
        ),
        pw.TableRow(
          children: [
            pw.Padding(
                padding: const pw.EdgeInsets.all(5),
                child: pw.Text('Total de Puntos')),
            pw.Padding(
                padding: const pw.EdgeInsets.all(5),
                child: pw.Text(totalPoints.toString())),
          ],
        ),
        pw.TableRow(
          children: [
            pw.Padding(
                padding: const pw.EdgeInsets.all(5),
                child: pw.Text('Total de Líneas')),
            pw.Padding(
                padding: const pw.EdgeInsets.all(5),
                child: pw.Text(totalLines.toString())),
          ],
        ),
        pw.TableRow(
          children: [
            pw.Padding(
                padding: const pw.EdgeInsets.all(5),
                child: pw.Text('Total de Polígonos')),
            pw.Padding(
                padding: const pw.EdgeInsets.all(5),
                child: pw.Text(totalPolygons.toString())),
          ],
        ),
      ],
    );
  }

  static pw.Widget _buildLayerStatistics(SavedDrawingLayer layer) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text('Estadísticas de la Capa:'),
        pw.SizedBox(height: 10),
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceEvenly,
          children: [
            _buildStatCircle('Puntos', layer.points.length),
            _buildStatCircle('Líneas', layer.lines.length),
            _buildStatCircle('Polígonos', layer.polygons.length),
          ],
        ),
      ],
    );
  }

  static pw.Widget _buildStatCircle(String label, int value) {
    return pw.Container(
      height: 60,
      width: 60,
      decoration: pw.BoxDecoration(
        shape: pw.BoxShape.circle,
        border: pw.Border.all(),
      ),
      child: pw.Column(
        mainAxisAlignment: pw.MainAxisAlignment.center,
        children: [
          pw.Text(value.toString()),
          pw.Text(label, style: const pw.TextStyle(fontSize: 8)),
        ],
      ),
    );
  }

  static pw.Widget buildScatterPlot(List<LabeledMarker> points) {
    if (points.isEmpty) {
      return pw.Text('Gráfico de Dispersión de Puntos: (sin datos)',
          style: const pw.TextStyle(fontSize: 12));
    }
    const double chartSize = 200.0;

    double? minLat, maxLat, minLng, maxLng;
    for (var p in points) {
      final lat = p.marker.point.latitude;
      final lng = p.marker.point.longitude;
      minLat = (minLat == null) ? lat : math.min(minLat, lat);
      maxLat = (maxLat == null) ? lat : math.max(maxLat, lat);
      minLng = (minLng == null) ? lng : math.min(minLng, lng);
      maxLng = (maxLng == null) ? lng : math.max(maxLng, lng);
    }

    final latRangeRaw = (maxLat! - minLat!) * 1.1;
    final lngRangeRaw = (maxLng! - minLng!) * 1.1;
    final latRange = latRangeRaw == 0 ? 1e-9 : latRangeRaw;
    final lngRange = lngRangeRaw == 0 ? 1e-9 : lngRangeRaw;

    final dots = points.map((point) {
      final lat = point.marker.point.latitude;
      final lng = point.marker.point.longitude;
      final x = ((lng - minLng!) / lngRange) * chartSize;
      final y = ((maxLat! - lat) / latRange) * chartSize;

      return pw.Positioned(
        left: x,
        top: y,
        child: pw.Container(
          width: 4,
          height: 4,
          decoration: const pw.BoxDecoration(
            color: PdfColors.red,
            shape: pw.BoxShape.circle,
          ),
        ),
      );
    }).toList();

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text('Gráfico de Dispersión de Puntos:',
            style: const pw.TextStyle(fontSize: 14)),
        pw.SizedBox(height: 8),
        pw.Container(
          width: chartSize,
          height: chartSize,
          decoration: pw.BoxDecoration(
            border: pw.Border.all(),
          ),
          child: pw.Stack(children: dots),
        ),
        pw.SizedBox(height: 10),
        pw.Text('Detalles de los Puntos:',
            style: const pw.TextStyle(fontSize: 12)),
        pw.SizedBox(height: 5),
        pw.Table(
          border: pw.TableBorder.all(),
          columnWidths: {
            0: const pw.FlexColumnWidth(1),
            1: const pw.FlexColumnWidth(2),
            2: const pw.FlexColumnWidth(3),
          },
          children: [
            pw.TableRow(
              decoration: const pw.BoxDecoration(color: PdfColors.grey300),
              children: [
                pw.Padding(
                  padding: const pw.EdgeInsets.all(4),
                  child:
                      pw.Text('Tipo', style: const pw.TextStyle(fontSize: 10)),
                ),
                pw.Padding(
                  padding: const pw.EdgeInsets.all(4),
                  child: pw.Text('Nombre',
                      style: const pw.TextStyle(fontSize: 10)),
                ),
                pw.Padding(
                  padding: const pw.EdgeInsets.all(4),
                  child: pw.Text('Coordenadas',
                      style: const pw.TextStyle(fontSize: 10)),
                ),
              ],
            ),
            ...points.map((point) {
              final latLng = point.marker.point;
              final parsed = _parseLabel(point.label);
              return pw.TableRow(
                children: [
                  pw.Padding(
                    padding: const pw.EdgeInsets.all(4),
                    child: pw.Text('Punto',
                        style: const pw.TextStyle(fontSize: 10)),
                  ),
                  pw.Padding(
                    padding: const pw.EdgeInsets.all(4),
                    child: pw.Text(parsed['nombre'] ?? '',
                        style: const pw.TextStyle(fontSize: 10)),
                  ),
                  pw.Padding(
                    padding: const pw.EdgeInsets.all(4),
                    child: pw.Text(
                      '(${latLng.latitude.toStringAsFixed(5)}, ${latLng.longitude.toStringAsFixed(5)})',
                      style: const pw.TextStyle(fontSize: 10),
                    ),
                  ),
                ],
              );
            }).toList(),
          ],
        ),
      ],
    );
  }

  static LatLng _getPolygonCentroid(List<LatLng> points) {
    double latitude = 0;
    double longitude = 0;
    for (final point in points) {
      latitude += point.latitude;
      longitude += point.longitude;
    }
    return LatLng(latitude / points.length, longitude / points.length);
  }

  static pw.Widget _buildCoordinatesTable(SavedDrawingLayer layer) {
    final List<pw.TableRow> rows = [];

    // Encabezado
    rows.add(
      pw.TableRow(
        decoration: const pw.BoxDecoration(color: PdfColors.grey300),
        children: [
          pw.Padding(
              padding: const pw.EdgeInsets.all(5), child: pw.Text('Tipo')),
          pw.Padding(
              padding: const pw.EdgeInsets.all(5), child: pw.Text('Nombre')),
          pw.Padding(
              padding: const pw.EdgeInsets.all(5),
              child: pw.Text('Coordenadas')),
          pw.Padding(
              padding: const pw.EdgeInsets.all(5), child: pw.Text('UTM')),
          pw.Padding(
              padding: const pw.EdgeInsets.all(5),
              child: pw.Text('Dimensiones')),
        ],
      ),
    );

    // Puntos
    for (var point in layer.points) {
      final latLng = point.marker.point;
      final utm = UTM.fromLatLon(lat: latLng.latitude, lon: latLng.longitude);
      final parsed = _parseLabel(point.label);
      rows.add(
        pw.TableRow(
          children: [
            pw.Padding(
                padding: const pw.EdgeInsets.all(5), child: pw.Text('Punto')),
            pw.Padding(
                padding: const pw.EdgeInsets.all(5),
                child: pw.Text(parsed['nombre'] ?? '')),
            pw.Padding(
                padding: const pw.EdgeInsets.all(5),
                child: pw.Text(
                    '(${latLng.latitude.toStringAsFixed(5)}, ${latLng.longitude.toStringAsFixed(5)})')),
            pw.Padding(
                padding: const pw.EdgeInsets.all(5),
                child: pw.Text(
                    '${utm.easting.round()}E ${utm.northing.round()}N ${utm.zoneNumber}${utm.zoneLetter}')),
            pw.Padding(padding: const pw.EdgeInsets.all(5), child: pw.Text('')),
          ],
        ),
      );
    }

    // Líneas
    for (var line in layer.lines) {
      final points = line.polyline.points;
      if (points.length < 2) continue;

      final start = points.first;
      final end = points.last;
      final startUtm =
          UTM.fromLatLon(lat: start.latitude, lon: start.longitude);
      final endUtm = UTM.fromLatLon(lat: end.latitude, lon: end.longitude);

      final lenM = _calculateLineLengthMeters(points);
      final lenKm = lenM / 1000.0;
      final parsed = _parseLabel(line.label);

      rows.add(
        pw.TableRow(
          children: [
            pw.Padding(
                padding: const pw.EdgeInsets.all(5), child: pw.Text('Línea')),
            pw.Padding(
                padding: const pw.EdgeInsets.all(5),
                child: pw.Text(parsed['nombre'] ?? '')),
            pw.Padding(
                padding: const pw.EdgeInsets.all(5),
                child: pw.Text(
                    'Inicio: (${start.latitude.toStringAsFixed(5)}, ${start.longitude.toStringAsFixed(5)})\n'
                    'Fin: (${end.latitude.toStringAsFixed(5)}, ${end.longitude.toStringAsFixed(5)})')),
            pw.Padding(
                padding: const pw.EdgeInsets.all(5),
                child: pw.Text(
                    'Inicio: ${startUtm.easting.round()}E ${startUtm.northing.round()}N ${startUtm.zoneNumber}${startUtm.zoneLetter}\n'
                    'Fin: ${endUtm.easting.round()}E ${endUtm.northing.round()}N ${endUtm.zoneNumber}${endUtm.zoneLetter}')),
            pw.Padding(
                padding: const pw.EdgeInsets.all(5),
                child: pw.Text(
                    '${lenM.toStringAsFixed(2)} m\n${lenKm.toStringAsFixed(3)} km')),
          ],
        ),
      );
    }

    // Polígonos
    for (var polygon in layer.polygons) {
      final parsed = _parseLabel(polygon.label);
      final center = _getPolygonCentroid(polygon.points);
      final centerUtm =
          UTM.fromLatLon(lat: center.latitude, lon: center.longitude);

      final areaM2 = _calculatePolygonAreaMeters2(polygon.points);
      final areaKm2 = areaM2 / 1000000.0;

      rows.add(
        pw.TableRow(
          children: [
            pw.Padding(
                padding: const pw.EdgeInsets.all(5),
                child: pw.Text('Polígono')),
            pw.Padding(
                padding: const pw.EdgeInsets.all(5),
                child: pw.Text(parsed['nombre'] ?? '')),
            pw.Padding(
                padding: const pw.EdgeInsets.all(5),
                child: pw.Text(
                    'Centroide: (${center.latitude.toStringAsFixed(5)}, ${center.longitude.toStringAsFixed(5)})')),
            pw.Padding(
                padding: const pw.EdgeInsets.all(5),
                child: pw.Text(
                    '${centerUtm.easting.round()}E ${centerUtm.northing.round()}N ${centerUtm.zoneNumber}${centerUtm.zoneLetter}')),
            pw.Padding(
                padding: const pw.EdgeInsets.all(5),
                child: pw.Text(
                    '${areaM2.toStringAsFixed(2)} m²\n${areaKm2.toStringAsFixed(4)} km²')),
          ],
        ),
      );
    }

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text('Tabla de Coordenadas y Metadatos:',
            style: const pw.TextStyle(fontSize: 14)),
        pw.SizedBox(height: 10),
        pw.Table(
          border: pw.TableBorder.all(),
          children: rows,
        ),
      ],
    );
  }

  static double _calculateLineLengthMeters(List<LatLng> points) {
    if (points.length < 2) return 0;
    const d = Distance();
    double total = 0;
    for (int i = 0; i < points.length - 1; i++) {
      total += d.as(LengthUnit.Meter, points[i], points[i + 1]);
    }
    return total;
  }

  static double _calculatePolygonAreaMeters2(List<LatLng> points) {
    if (points.length < 3) return 0;
    final utmPoints = points.map((p) {
      final utm = UTM.fromLatLon(lat: p.latitude, lon: p.longitude);
      return [utm.easting, utm.northing];
    }).toList();

    if (utmPoints.first[0] != utmPoints.last[0] ||
        utmPoints.first[1] != utmPoints.last[1]) {
      utmPoints.add(utmPoints.first);
    }

    double area = 0;
    for (int i = 0; i < utmPoints.length - 1; i++) {
      area += utmPoints[i][0] * utmPoints[i + 1][1] -
          utmPoints[i + 1][0] * utmPoints[i][1];
    }
    return area.abs() / 2.0;
  }

  static double _calculatePolygonPerimeter(List<LatLng> points) {
    if (points.length < 2) return 0;
    const distance = Distance();
    double perimeter = 0;
    for (int i = 0; i < points.length - 1; i++) {
      perimeter += distance(points[i], points[i + 1]);
    }
    // Close the polygon
    perimeter += distance(points.last, points.first);
    return perimeter;
  }

  static Future<File> generateExcelReport(
      List<SavedDrawingLayer> layers) async {
    final excel = Excel.createExcel();

    // Crear hojas específicas
    final sheetPoints = excel['Puntos'];
    final sheetLines = excel['Líneas'];
    final sheetPolygons = excel['Polígonos'];

    // Eliminar la hoja por defecto si se desea, o dejarla.
    // Excel crea una hoja "Sheet1" por defecto.
    if (excel.sheets.containsKey('Sheet1')) {
      excel.delete('Sheet1');
    }

    // Encabezados para Puntos
    sheetPoints.appendRow([
      'Capa',
      'Etiqueta',
      'Latitud',
      'Longitud',
      'UTM Este',
      'UTM Norte',
      'Zona',
      'Fecha'
    ]);

    // Encabezados para Líneas
    sheetLines.appendRow([
      'Capa',
      'Etiqueta',
      'Longitud (m)',
      'Inicio Lat',
      'Inicio Lon',
      'Fin Lat',
      'Fin Lon',
      'Fecha'
    ]);

    // Encabezados para Polígonos
    sheetPolygons.appendRow([
      'Capa',
      'Etiqueta',
      'Área (m²)',
      'Perímetro (m)',
      'Centroide Lat',
      'Centroide Lon',
      'Fecha'
    ]);

    for (final layer in layers) {
      // Puntos
      for (final point in layer.points) {
        final latLng = point.marker.point;
        final utm =
            UTM.fromLatLon(lat: latLng.latitude, lon: latLng.longitude);

        sheetPoints.appendRow([
          layer.name,
          point.label,
          latLng.latitude.toStringAsFixed(6),
          latLng.longitude.toStringAsFixed(6),
          utm.easting.round(),
          utm.northing.round(),
          '${utm.zoneNumber}${utm.zoneLetter}',
          layer.timestamp.toString().split('.')[0],
        ]);
      }

      // Líneas
      for (final line in layer.lines) {
        final pts = line.polyline.points;
        if (pts.length < 2) continue;
        
        // Calcular longitud total
        double length = 0;
        final distance = const Distance();
        for (int i = 0; i < pts.length - 1; i++) {
          length += distance(pts[i], pts[i + 1]);
        }

        final start = pts.first;
        final end = pts.last;

        sheetLines.appendRow([
          layer.name,
          line.label,
          length.toStringAsFixed(2),
          start.latitude.toStringAsFixed(6),
          start.longitude.toStringAsFixed(6),
          end.latitude.toStringAsFixed(6),
          end.longitude.toStringAsFixed(6),
          layer.timestamp.toString().split('.')[0],
        ]);
      }

      // Polígonos
      for (final polygon in layer.polygons) {
        if (polygon.points.length < 3) continue;
        
        final center = _getPolygonCentroid(polygon.points);
        final area = _calculatePolygonAreaMeters2(polygon.points);
        final perimeter = _calculatePolygonPerimeter(polygon.points);

        sheetPolygons.appendRow([
          layer.name,
          polygon.label?.split('\n').first ?? 'Sin etiqueta',
          area.toStringAsFixed(2),
          perimeter.toStringAsFixed(2),
          center.latitude.toStringAsFixed(6),
          center.longitude.toStringAsFixed(6),
          layer.timestamp.toString().split('.')[0],
        ]);
      }
    }

    final bytes = excel.encode()!;
    final dir = await getTemporaryDirectory();
    final fileName =
        'reporte_geometrias_${DateTime.now().millisecondsSinceEpoch}.xlsx';
    final file = File('${dir.path}/$fileName');
    await file.writeAsBytes(bytes, flush: true);

    return file;
  }
}
