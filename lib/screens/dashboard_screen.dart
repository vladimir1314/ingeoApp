import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:frontend/screens/geolocation/geolocation_screen.dart';
import 'package:frontend/screens/overlap/overlap_screen.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final List<DashboardOption> options = [
      DashboardOption(
        title: 'Geolocalización',
        description:
            'Localización, Mapeo y Captura de Datos de Campo Georreferenciados.',
        icon: Icons.location_on,
        backgroundColor: const Color(0xFF008E12),
        textColor: Colors.white,
        isAvailable: true,
      ),
      DashboardOption(
        title: 'Análisis de Superposición',
        description:
            'Analiza la viabilidad geográfica de tus proyectos mediante superposición de capas en tiempo real.',
        icon: Icons.layers,
        backgroundColor: const Color(0xFFE21818),
        textColor: Colors.white,
        isAvailable: true,
      ),
      DashboardOption(
        title: 'Libreta D\'Campo',
        description: 'Registra hallazgos y evidencias',
        icon: Icons.book,
        backgroundColor: const Color(0xFF0097BD),
        textColor: Colors.white,
        isAvailable: false,
      ),
      DashboardOption(
        title: 'Encuentra tu punto (AquiSitoNo+)',
        description: 'Localiza y comparte ubicaciones',
        icon: Icons.place,
        backgroundColor: const Color(0xFFB06000),
        textColor: Colors.white,
        isAvailable: false,
      ),
      DashboardOption(
        title: 'Análisis GIS Básico',
        description: 'Herramientas esenciales de GIS',
        icon: Icons.map,
        backgroundColor: const Color(0xFFA6A09B),
        textColor: Colors.white,
        isAvailable: false,
      ),
      DashboardOption(
        title: 'Análisis GIS Intermedio',
        description: 'Consultas y visualización avanzada',
        icon: Icons.analytics,
        backgroundColor: const Color(0xFF44403B),
        textColor: Colors.white,
        isAvailable: false,
      ),
      DashboardOption(
        title: 'Cronograma D\'MiTrabajo',
        description: 'Planifica actividades y tareas',
        icon: Icons.calendar_today,
        backgroundColor: const Color(0xFF6A7F00),
        textColor: Colors.white,
        isAvailable: false,
      ),
      DashboardOption(
        title: 'Administrar mi BD',
        description: 'Gestiona tu base de datos',
        icon: Icons.storage,
        backgroundColor: const Color(0xFF009570),
        textColor: Colors.white,
        isAvailable: false,
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.transparent,
        centerTitle: true,
        title: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.public, color: Colors.teal),
            SizedBox(width: 8),
            Text('InGeo', style: TextStyle(fontWeight: FontWeight.bold)),
          ],
        ),
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFF8FAFC), Color(0xFFE2E8F0)],
          ),
        ),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.asset('assets/icon/icon.png',
                        width: 42, height: 42),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      'Transforma tu celular en un GPS inteligente y analiza la viabilidad geográfica de tus proyectos en tiempo real y con datos de campo.',
                      style: TextStyle(fontSize: 12, color: Colors.black87),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: GridView.builder(
                padding: const EdgeInsets.all(16.0),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 16.0,
                  mainAxisSpacing: 16.0,
                  childAspectRatio: 0.9,
                ),
                itemCount: options.length,
                itemBuilder: (context, index) =>
                    DashboardCard(option: options[index]),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class DashboardOption {
  final String title;
  final String description;
  final IconData icon;
  final Color backgroundColor;
  final Color textColor;
  final bool isAvailable;

  DashboardOption({
    required this.title,
    required this.description,
    required this.icon,
    required this.backgroundColor,
    required this.textColor,
    required this.isAvailable,
  });
}

class DashboardCard extends StatelessWidget {
  final DashboardOption option;

  const DashboardCard({
    super.key,
    required this.option,
  });

  @override
  Widget build(BuildContext context) {
    final isDisabled = !option.isAvailable;
    final cardColor = isDisabled ? Colors.grey.shade400 : option.backgroundColor;
    final textColor = isDisabled ? Colors.black54 : option.textColor;

    return InkWell(
      onTap: isDisabled
          ? null
          : () {
              if (option.title == 'Geolocalización') {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const GeolocationScreen()),
                );
              } else if (option.title == 'Análisis de Superposición') {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const OverlapScreen()),
                );
              }
            },
      borderRadius: BorderRadius.circular(16),
      child: Container(
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withOpacity(0.08),
                blurRadius: 12,
                offset: const Offset(0, 6)),
          ],
        ),
        child: Stack(
          children: [
            Positioned(
              right: -20,
              bottom: -20,
              child: Icon(
                option.icon,
                size: 120,
                color:
                    (isDisabled ? Colors.black : Colors.white).withOpacity(0.08),
              ),
            ),
            if (isDisabled)
              Positioned(
                top: 14,
                right: -44,
                child: IgnorePointer(
                  child: Transform.rotate(
                    angle: -math.pi / 4,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 44,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade700.withOpacity(0.85),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Text(
                        'proximanente',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.6,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.start,
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.2),
                        shape: BoxShape.circle),
                    child: Icon(option.icon, color: textColor),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    option.title,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: textColor,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    option.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: textColor.withOpacity(0.9),
                    ),
                  ),
                  Spacer(),
                  Align(
                    alignment: Alignment.bottomRight,
                    child: Icon(
                      Icons.arrow_forward_rounded,
                      color: textColor,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
