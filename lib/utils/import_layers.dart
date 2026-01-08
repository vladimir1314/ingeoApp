import 'dart:io';
import 'package:archive/archive.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:frontend/models/geometry_data.dart';
import 'package:frontend/models/labeled_marker.dart';
import 'package:frontend/models/saved_drawing_layer.dart';
import 'package:frontend/screens/geolocation/components/KmlParser.dart';
import 'package:file_picker/file_picker.dart';
import 'package:xml/xml.dart';

class ImportLayersUtil {
  static Future<SavedDrawingLayer?> importKmlOrKmz() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['kml', 'kmz', 'KML', 'KMZ'],
    );

    if (result == null || result.files.single.path == null) return null;

    final path = result.files.single.path!;
    final fileName = result.files.single.name;

    List<Marker> allMarkers = [];
    List<Polyline> allPolylines = [];
    List<Polygon> allPolygons = [];
    List<GeometryData> allGeometries = [];
    Map<String, dynamic> fileAttributes = {};

    if (path.endsWith('.kmz')) {
      final bytes = File(path).readAsBytesSync();
      final archive = ZipDecoder().decodeBytes(bytes);

      for (final file in archive) {
        if (file.name.toLowerCase().endsWith('.kml')) {
          final kmlContent = String.fromCharCodes(file.content as List<int>);
          final parser = KmlParser(XmlDocument.parse(kmlContent));

          allMarkers.addAll(parser.parsePlacemarks());
          allPolylines.addAll(parser.parsePolylines());
          allPolygons.addAll(parser.parsePolygons());
          allGeometries.addAll(parser.parseAllGeometries());
          
          // Extraer atributos del archivo
          fileAttributes = _extractFileAttributes(XmlDocument.parse(kmlContent), fileName, path);
        }
      }
    } else if (path.endsWith('.kml')) {
      final kmlContent = await File(path).readAsString();
      final parser = KmlParser(XmlDocument.parse(kmlContent));

      allMarkers = parser.parsePlacemarks();
      allPolylines = parser.parsePolylines();
      allPolygons = parser.parsePolygons();
      allGeometries = parser.parseAllGeometries();
      
      // Extraer atributos del archivo
      fileAttributes = _extractFileAttributes(XmlDocument.parse(kmlContent), fileName, path);
    } else {
      return null;
    }

    if (allMarkers.isEmpty && allPolylines.isEmpty && allPolygons.isEmpty) {
      debugPrint('No se encontraron elementos en el archivo.');
      return null;
    }

    return SavedDrawingLayer(
      id: 'external_layer_${DateTime.now().millisecondsSinceEpoch}',
      name: fileName,
      points: allMarkers.map((marker) {
        final labelWidget = (marker.child as Column).children.first;
        final labelText = labelWidget is Text ? labelWidget.data ?? '' : '';

        return LabeledMarker(
          marker: marker,
          label: labelText,
          geometry: GeometryData(
            name: labelText,
            type: 'point',
            coordinates: [marker.point],
          ),
        );
      }).toList(),
      lines: allPolylines
          .map((polyline) => LabeledPolyline(
                polyline: polyline,
                label: '',
              ))
          .toList(),
      polygons: allPolygons,
      rawGeometries: allGeometries,
      timestamp: DateTime.now(),
      // Agregar atributos del archivo
      attributes: fileAttributes,
    );
  }

  // Método para extraer atributos del archivo KML
  static Map<String, dynamic> _extractFileAttributes(XmlDocument document, String fileName, String filePath) {
    final attributes = <String, dynamic>{};
    
    // Información básica del archivo
    attributes['fileName'] = fileName;
    attributes['filePath'] = filePath;
    attributes['fileSize'] = File(filePath).lengthSync();
    attributes['importDate'] = DateTime.now().toIso8601String();
    
    // Extraer información del documento KML
    final kmlElement = document.findAllElements('kml').first;
    final documentElement = kmlElement.findElements('Document').firstOrNull;
    
    if (documentElement != null) {
      // Nombre del documento
      final nameElement = documentElement.findElements('name').firstOrNull;
      if (nameElement != null) {
        attributes['documentName'] = nameElement.text;
      }
      
      // Descripción del documento
      final descriptionElement = documentElement.findElements('description').firstOrNull;
      if (descriptionElement != null) {
        attributes['description'] = descriptionElement.text;
      }
      
      // Autor/Creador
      final authorElement = documentElement.findElements('atom:author').firstOrNull;
      if (authorElement != null) {
        attributes['author'] = authorElement.text;
      }
    }
    
    // Contar elementos
    final placemarks = document.findAllElements('Placemark');
    attributes['totalPlacemarks'] = placemarks.length;
    
    int pointCount = 0;
    int lineCount = 0;
    int polygonCount = 0;
    
    for (final placemark in placemarks) {
      if (placemark.findElements('Point').isNotEmpty) {
        pointCount++;
      } else if (placemark.findElements('LineString').isNotEmpty) {
        lineCount++;
      } else if (placemark.findElements('Polygon').isNotEmpty) {
        polygonCount++;
      }
    }
    
    attributes['pointCount'] = pointCount;
    attributes['lineCount'] = lineCount;
    attributes['polygonCount'] = polygonCount;
    
    return attributes;
  }

  // Método para mostrar los atributos del archivo
  static void showFileAttributes(BuildContext context, Map<String, dynamic> attributes) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Atributos del Archivo'),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildAttributeRow('Nombre del archivo:', attributes['fileName'] ?? 'N/A'),
                _buildAttributeRow('Tamaño:', '${(attributes['fileSize'] ?? 0 / 1024).toStringAsFixed(2)} KB'),
                _buildAttributeRow('Fecha de importación:', _formatDate(attributes['importDate'])),
                if (attributes['documentName'] != null)
                  _buildAttributeRow('Nombre del documento:', attributes['documentName']),
                if (attributes['description'] != null)
                  _buildAttributeRow('Descripción:', attributes['description']),
                if (attributes['author'] != null)
                  _buildAttributeRow('Autor:', attributes['author']),
                const Divider(),
                const Text('Contenido:', style: TextStyle(fontWeight: FontWeight.bold)),
                _buildAttributeRow('Total de elementos:', '${attributes['totalPlacemarks'] ?? 0}'),
                _buildAttributeRow('Puntos:', '${attributes['pointCount'] ?? 0}'),
                _buildAttributeRow('Líneas:', '${attributes['lineCount'] ?? 0}'),
                _buildAttributeRow('Polígonos:', '${attributes['polygonCount'] ?? 0}'),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cerrar'),
            ),
          ],
        );
      },
    );
  }

  static Widget _buildAttributeRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
          ),
          Expanded(
            child: Text(value),
          ),
        ],
      ),
    );
  }

  static String _formatDate(String? dateString) {
    if (dateString == null) return 'N/A';
    try {
      final date = DateTime.parse(dateString);
      return '${date.day}/${date.month}/${date.year} ${date.hour}:${date.minute.toString().padLeft(2, '0')}';
    } catch (e) {
      return dateString;
    }
  }
}
