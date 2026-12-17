import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_compass/flutter_compass.dart';

import '../services/location_service.dart';
import '../widgets/qibla_dial_painter.dart';

/// Tab 2: Kompas Kiblat Akurat dengan auto-deteksi GPS & fallback area.
class KiblatTab extends StatefulWidget {
  const KiblatTab({super.key});

  @override
  State<KiblatTab> createState() => _KiblatTabState();
}

class _KiblatTabState extends State<KiblatTab> {
  final LocationService _locationService = LocationService();

  double _latitude = -6.175392;
  double _longitude = 106.827153;
  String _coordinateLabel = 'Mendeteksi lokasi GPS...';

  double _headingDeg = 0;
  double _manualHeadingDeg = 0;
  bool _hasCompassSensor = false;
  bool _isLoadingLocation = true;
  bool _wasAligned = false;
  String? _locationMessage;

  StreamSubscription<CompassEvent>? _compassSub;

  bool get _supportsMobileCompass =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  @override
  void initState() {
    super.initState();
    _initCompass();
    _detectLocationAuto();
  }

  @override
  void dispose() {
    _compassSub?.cancel();
    super.dispose();
  }

  void _initCompass() {
    if (!_supportsMobileCompass) {
      _hasCompassSensor = false;
      return;
    }
    try {
      final stream = FlutterCompass.events;
      if (stream == null) {
        _hasCompassSensor = false;
        return;
      }
      _compassSub = stream.listen(
        (event) {
          final heading = event.heading;
          if (heading == null || !mounted) return;
          final normalized = (heading + 360.0) % 360.0;
          final bearing = QiblaMath.calculateBearing(
            latitude: _latitude,
            longitude: _longitude,
          );
          final aligned =
              QiblaMath.signedAngleDiff(bearing, normalized).abs() <= 3.0;
          if (aligned && !_wasAligned) {
            HapticFeedback.mediumImpact();
          }
          setState(() {
            _hasCompassSensor = true;
            _headingDeg = normalized;
            _wasAligned = aligned;
          });
        },
        onError: (_) {
          if (mounted) setState(() => _hasCompassSensor = false);
        },
      );
    } catch (_) {
      _hasCompassSensor = false;
    }
  }

  Future<void> _detectLocationAuto() async {
    setState(() {
      _isLoadingLocation = true;
      _locationMessage = null;
    });

    final detected = await _locationService.detectCoordinates(
      requestPermissionIfDenied: true,
    );

    if (!mounted) return;
    final areaText = detected.cityName != null ? ' (${detected.cityName})' : '';
    final label = switch (detected.source) {
      LocationSourceType.gps => 'GPS Aktif$areaText',
      LocationSourceType.networkArea => 'Auto Area$areaText',
      LocationSourceType.defaultFallback => 'Default$areaText',
      LocationSourceType.manual => 'Koordinat Manual',
    };

    setState(() {
      _latitude = detected.latitude;
      _longitude = detected.longitude;
      _coordinateLabel = label;
      _locationMessage = detected.statusNote;
      _isLoadingLocation = false;
    });
  }

  Future<void> _showManualCoordinateDialog() async {
    final latCtrl = TextEditingController(text: _latitude.toStringAsFixed(6));
    final lonCtrl = TextEditingController(text: _longitude.toStringAsFixed(6));

    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Atur Koordinat Manual'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: latCtrl,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true, signed: true),
              decoration: const InputDecoration(
                labelText: 'Latitude (contoh: -6.175392)',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: lonCtrl,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true, signed: true),
              decoration: const InputDecoration(
                labelText: 'Longitude (contoh: 106.827153)',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );

    if (result == true && mounted) {
      final lat = double.tryParse(latCtrl.text.replaceAll(',', '.'));
      final lon = double.tryParse(lonCtrl.text.replaceAll(',', '.'));
      if (lat != null &&
          lon != null &&
          lat >= -90 &&
          lat <= 90 &&
          lon >= -180 &&
          lon <= 180) {
        setState(() {
          _latitude = lat;
          _longitude = lon;
          _coordinateLabel = 'Koordinat Manual';
          _locationMessage = null;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final qiblaBearing = QiblaMath.calculateBearing(
      latitude: _latitude,
      longitude: _longitude,
    );
    final distanceKm = QiblaMath.distanceToKaabaKm(
      latitude: _latitude,
      longitude: _longitude,
    );
    final activeHeading = _hasCompassSensor ? _headingDeg : _manualHeadingDeg;
    final diff = QiblaMath.signedAngleDiff(qiblaBearing, activeHeading);
    final isAligned = diff.abs() <= 3.0;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                Text(
                  'Arah Kiblat: ${qiblaBearing.toStringAsFixed(1)}° (${QiblaMath.compassCardinal(qiblaBearing)})',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: theme.colorScheme.primary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Jarak ke Ka\'bah: ${distanceKm.toStringAsFixed(0)} km • $_coordinateLabel',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: 280,
                  height: 280,
                  child: CustomPaint(
                    painter: QiblaDialPainter(
                      headingDeg: activeHeading,
                      qiblaBearingDeg: qiblaBearing,
                      isAligned: isAligned,
                      primaryColor: theme.colorScheme.primary,
                      accentColor: const Color(0xFFD97706),
                      surfaceColor: theme.colorScheme.surfaceContainerHighest
                          .withValues(alpha: 0.35),
                      onSurfaceColor: theme.colorScheme.onSurface,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: isAligned
                        ? const Color(0xFF047857).withValues(alpha: 0.14)
                        : theme.colorScheme.surfaceContainerHighest
                            .withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: isAligned
                          ? const Color(0xFFD97706)
                          : Colors.transparent,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isAligned
                            ? Icons.verified_rounded
                            : Icons.explore_outlined,
                        color: isAligned
                            ? const Color(0xFF047857)
                            : theme.colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        isAligned
                            ? 'Sejajar Arah Kiblat!'
                            : 'Putar ${diff.abs().toStringAsFixed(1)}° ke ${diff > 0 ? 'Kanan' : 'Kiri'}',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: isAligned
                              ? const Color(0xFF047857)
                              : theme.colorScheme.onSurface,
                        ),
                      ),
                    ],
                  ),
                ),
                if (!_hasCompassSensor) ...[
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFD97706).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      children: [
                        Text(
                          'Sensor kompas magnetometer tidak aktif di perangkat Desktop/Web. Gunakan sudut ${qiblaBearing.toStringAsFixed(1)}° (${QiblaMath.compassCardinal(qiblaBearing)} dari Utara sejati) atau geser simulasi arah hadap di bawah:',
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 12),
                        ),
                        Slider(
                          value: _manualHeadingDeg,
                          min: 0,
                          max: 359,
                          divisions: 359,
                          label: '${_manualHeadingDeg.round()}°',
                          onChanged: (v) {
                            setState(() => _manualHeadingDeg = v);
                          },
                        ),
                        Text(
                          'Simulasi Arah Hadap: ${_manualHeadingDeg.round()}° dari Utara',
                          style: theme.textTheme.labelMedium,
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Deteksi Koordinat GPS Otomatis',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Lat: ${_latitude.toStringAsFixed(5)}°, Lon: ${_longitude.toStringAsFixed(5)}°',
                  style: theme.textTheme.bodyMedium,
                ),
                if (_locationMessage != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    _locationMessage!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: const Color(0xFFD97706),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      onPressed:
                          _isLoadingLocation ? null : _detectLocationAuto,
                      icon: _isLoadingLocation
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.my_location_rounded),
                      label: const Text('Auto Deteksi GPS'),
                    ),
                    OutlinedButton.icon(
                      onPressed: _showManualCoordinateDialog,
                      icon: const Icon(Icons.edit_location_rounded),
                      label: const Text('Input Manual'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
