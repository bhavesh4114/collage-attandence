import 'dart:io';

import 'package:flutter/material.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  runApp(const GeoCaptureApp());
}

class GeoCaptureApp extends StatelessWidget {
  const GeoCaptureApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Geo Capture',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF3F6DE4)),
        scaffoldBackgroundColor: const Color(0xFFEFF2F9),
        useMaterial3: true,
      ),
      home: const GeoCaptureScreen(),
    );
  }
}

class GeoCaptureScreen extends StatefulWidget {
  const GeoCaptureScreen({super.key});

  @override
  State<GeoCaptureScreen> createState() => _GeoCaptureScreenState();
}

class _GeoCaptureScreenState extends State<GeoCaptureScreen> {
  static const String _imagePathKey = 'capture_image_path';
  static const String _latitudeKey = 'capture_latitude';
  static const String _longitudeKey = 'capture_longitude';
  static const String _altitudeKey = 'capture_altitude';
  static const String _capturedAtKey = 'capture_captured_at';
  static const String _locationTitleKey = 'capture_location_title';

  final ImagePicker _imagePicker = ImagePicker();

  String? _capturedImagePath;
  double? _latitude;
  double? _longitude;
  double? _altitude;
  DateTime? _capturedAt;
  String? _locationTitle;
  String _captureStatus = 'Tap camera to capture location';
  bool _isCapturing = false;

  @override
  void initState() {
    super.initState();
    _loadLastCapture();
  }

  Future<void> _loadLastCapture() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    String? storedPath = prefs.getString(_imagePathKey);
    if (storedPath != null && !File(storedPath).existsSync()) {
      storedPath = null;
    }

    if (!mounted) {
      return;
    }

    setState(() {
      _capturedImagePath = storedPath;
      _latitude = prefs.getDouble(_latitudeKey);
      _longitude = prefs.getDouble(_longitudeKey);
      _altitude = prefs.getDouble(_altitudeKey);
      _locationTitle = prefs.getString(_locationTitleKey);

      final String? savedAt = prefs.getString(_capturedAtKey);
      _capturedAt = savedAt == null ? null : DateTime.tryParse(savedAt);

      if (_latitude != null && _longitude != null) {
        _captureStatus = 'Last capture loaded from local storage';
      }
    });
  }

  Future<void> _captureWithLocation() async {
    if (_isCapturing) {
      return;
    }

    setState(() {
      _isCapturing = true;
      _captureStatus = 'Capturing photo and fetching GPS...';
    });

    try {
      final XFile? photo = await _imagePicker.pickImage(
        source: ImageSource.camera,
        imageQuality: 95,
      );
      if (photo == null) {
        if (!mounted) {
          return;
        }
        setState(() {
          _captureStatus = 'Capture cancelled';
          _isCapturing = false;
        });
        return;
      }

      final Position position = await _getAccuratePosition();
      final Placemark? place = await _reverseGeocode(
        position.latitude,
        position.longitude,
      );
      final DateTime capturedAt = DateTime.now();
      final String savedImagePath = await _persistCapturedImage(photo.path);
      final String locationTitle = _buildLocationTitle(
        place: place,
        latitude: position.latitude,
        longitude: position.longitude,
      );

      await _saveCapture(
        imagePath: savedImagePath,
        latitude: position.latitude,
        longitude: position.longitude,
        altitude: position.altitude,
        capturedAt: capturedAt,
        locationTitle: locationTitle,
      );

      if (!mounted) {
        return;
      }

      setState(() {
        _capturedImagePath = savedImagePath;
        _latitude = position.latitude;
        _longitude = position.longitude;
        _altitude = position.altitude;
        _capturedAt = capturedAt;
        _locationTitle = locationTitle;
        _captureStatus = 'Photo + location saved';
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _captureStatus = _friendlyError(error);
      });
    } finally {
      if (mounted) {
        setState(() {
          _isCapturing = false;
        });
      }
    }
  }

  Future<Position> _getAccuratePosition() async {
    final bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      throw Exception('Location service is off. Please enable GPS.');
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      throw Exception('Location permission denied.');
    }

    return Geolocator.getCurrentPosition(
      desiredAccuracy: LocationAccuracy.high,
    );
  }

  Future<Placemark?> _reverseGeocode(double latitude, double longitude) async {
    try {
      final List<Placemark> places = await placemarkFromCoordinates(
        latitude,
        longitude,
      );
      if (places.isEmpty) {
        return null;
      }
      return places.first;
    } catch (_) {
      return null;
    }
  }

  Future<String> _persistCapturedImage(String sourcePath) async {
    final Directory appDirectory = await getApplicationDocumentsDirectory();
    final Directory captureDirectory = Directory(
      '${appDirectory.path}${Platform.pathSeparator}captures',
    );
    if (!await captureDirectory.exists()) {
      await captureDirectory.create(recursive: true);
    }

    final String extension = _fileExtension(sourcePath);
    final String targetPath =
        '${captureDirectory.path}${Platform.pathSeparator}capture_${DateTime.now().millisecondsSinceEpoch}.$extension';
    final File copiedFile = await File(sourcePath).copy(targetPath);
    return copiedFile.path;
  }

  Future<void> _saveCapture({
    required String imagePath,
    required double latitude,
    required double longitude,
    required double altitude,
    required DateTime capturedAt,
    required String locationTitle,
  }) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(_imagePathKey, imagePath);
    await prefs.setDouble(_latitudeKey, latitude);
    await prefs.setDouble(_longitudeKey, longitude);
    await prefs.setDouble(_altitudeKey, altitude);
    await prefs.setString(_capturedAtKey, capturedAt.toIso8601String());
    await prefs.setString(_locationTitleKey, locationTitle);
  }

  String _fileExtension(String path) {
    final int dotIndex = path.lastIndexOf('.');
    if (dotIndex == -1 || dotIndex == path.length - 1) {
      return 'jpg';
    }
    return path.substring(dotIndex + 1);
  }

  String _buildLocationTitle({
    required Placemark? place,
    required double latitude,
    required double longitude,
  }) {
    final List<String> parts = <String>[
      if ((place?.locality ?? '').trim().isNotEmpty) place!.locality!.trim(),
      if ((place?.administrativeArea ?? '').trim().isNotEmpty)
        place!.administrativeArea!.trim(),
      if ((place?.country ?? '').trim().isNotEmpty) place!.country!.trim(),
    ];

    if (parts.isEmpty) {
      return 'Lat ${latitude.toStringAsFixed(4)}, Lon ${longitude.toStringAsFixed(4)}';
    }
    return parts.join(', ');
  }

  String _friendlyError(Object error) {
    final String message = error.toString().replaceFirst('Exception: ', '');
    if (message.trim().isEmpty) {
      return 'Unable to capture location';
    }
    return message;
  }

  String _formatCoordinate(double value, bool latitude) {
    final String suffix = latitude
        ? (value >= 0 ? 'N' : 'S')
        : (value >= 0 ? 'E' : 'W');
    return '${value.abs().toStringAsFixed(4)}° $suffix';
  }

  String _formatDate(DateTime dateTime) {
    const List<String> months = <String>[
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${months[dateTime.month - 1]} ${dateTime.day}, ${dateTime.year}';
  }

  String _formatTime(DateTime dateTime) {
    final int hour24 = dateTime.hour;
    final int hour12 = hour24 % 12 == 0 ? 12 : hour24 % 12;
    final String minute = dateTime.minute.toString().padLeft(2, '0');
    final String meridiem = hour24 >= 12 ? 'PM' : 'AM';
    return '${hour12.toString().padLeft(2, '0')}:$minute $meridiem';
  }

  String _utcOffsetLabel(Duration offset) {
    final String sign = offset.isNegative ? '-' : '+';
    final int hours = offset.inHours.abs();
    final int minutes = (offset.inMinutes.abs() % 60);
    return 'UTC$sign${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final String titleText = _locationTitle ?? 'Capture a photo to tag location';
    final String coordinateLine1 = _latitude == null
        ? '--'
        : _formatCoordinate(_latitude!, true);
    final String coordinateLine2 = _longitude == null
        ? '--'
        : _formatCoordinate(_longitude!, false);
    final String timestampLine1 =
        _capturedAt == null ? '--' : _formatDate(_capturedAt!);
    final String timestampLine2 = _capturedAt == null
        ? '--'
        : '${_formatTime(_capturedAt!)}\n${_utcOffsetLabel(_capturedAt!.timeZoneOffset)}';
    final String altitudeText =
        _altitude == null ? '--' : '${_altitude!.round()}m';

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Container(
                decoration: BoxDecoration(
                  color: const Color(0xFFF7F8FC),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  children: [
                    _TopBar(
                      onSettingsTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const SettingsScreen(),
                          ),
                        );
                      },
                    ),
                    const Divider(height: 1, color: Color(0xFFE1E4EE)),
                    Expanded(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
                        child: Column(
                          children: [
                            _CameraSection(
                              onCaptureTap: _captureWithLocation,
                              isCapturing: _isCapturing,
                              capturedImagePath: _capturedImagePath,
                              altitudeText: altitudeText,
                            ),
                            const SizedBox(height: 24),
                            _LocationCard(
                              locationTitle: titleText,
                              coordinatesLine1: coordinateLine1,
                              coordinatesLine2: coordinateLine2,
                              timestampLine1: timestampLine1,
                              timestampLine2: timestampLine2,
                              statusText: _captureStatus,
                            ),
                          ],
                        ),
                      ),
                    ),
                    _BottomBar(
                      activeHome: true,
                      onGalleryTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => GalleryPreviewScreen(
                              capturedImagePath: _capturedImagePath,
                              locationTitle: titleText,
                              coordinatesLine1: coordinateLine1,
                              coordinatesLine2: coordinateLine2,
                              timestampLine1: timestampLine1,
                              timestampLine2: timestampLine2,
                            ),
                          ),
                        );
                      },
                      onSettingsTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const SettingsScreen(),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({this.onSettingsTap});

  final VoidCallback? onSettingsTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          const Icon(Icons.menu, color: Color(0xFF2A58D9), size: 19),
          const SizedBox(width: 16),
          const Text(
            'Geo Capture',
            style: TextStyle(
              color: Color(0xFF2A58D9),
              fontWeight: FontWeight.w700,
              fontSize: 20,
            ),
          ),
          const Spacer(),
          InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: onSettingsTap,
            child: const Padding(
              padding: EdgeInsets.all(4),
              child: Icon(Icons.settings, color: Color(0xFF2A58D9), size: 19),
            ),
          ),
        ],
      ),
    );
  }
}

class _CameraSection extends StatelessWidget {
  const _CameraSection({
    required this.onCaptureTap,
    required this.isCapturing,
    required this.capturedImagePath,
    required this.altitudeText,
  });

  final VoidCallback onCaptureTap;
  final bool isCapturing;
  final String? capturedImagePath;
  final String altitudeText;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 492,
      child: Stack(
        children: [
          Positioned.fill(
            bottom: 38,
            child: Container(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 16),
              decoration: BoxDecoration(
                color: const Color(0xFFF2F3F7),
                borderRadius: BorderRadius.circular(28),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x18000000),
                    blurRadius: 18,
                    offset: Offset(0, 8),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: _StatusPill(),
                  ),
                  const SizedBox(height: 10),
                  Expanded(
                    child: _CameraBody(
                      capturedImagePath: capturedImagePath,
                      altitudeText: altitudeText,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Center(
              child: InkWell(
                onTap: onCaptureTap,
                borderRadius: BorderRadius.circular(50),
                child: Container(
                  width: 78,
                  height: 78,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFF3F6DE4),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x3A2B57D0),
                        blurRadius: 20,
                        offset: Offset(0, 8),
                      ),
                    ],
                  ),
                  child: isCapturing
                      ? const Padding(
                          padding: EdgeInsets.all(24),
                          child: CircularProgressIndicator(
                            strokeWidth: 3,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(
                          Icons.camera_alt_rounded,
                          color: Colors.white,
                          size: 31,
                        ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFF585E67),
        borderRadius: BorderRadius.circular(999),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.location_on, size: 12, color: Colors.white),
          SizedBox(width: 5),
          Text(
            'GPS ACTIVE',
            style: TextStyle(
              fontSize: 10,
              letterSpacing: 1,
              color: Colors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _CameraBody extends StatelessWidget {
  const _CameraBody({
    required this.capturedImagePath,
    required this.altitudeText,
  });

  final String? capturedImagePath;
  final String altitudeText;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF1A1D23),
        borderRadius: BorderRadius.circular(28),
      ),
      child: Stack(
        children: [
          Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(15, 11, 15, 8),
                child: Row(
                  children: [
                    _dial(42),
                    const Spacer(),
                    Container(
                      width: 56,
                      height: 28,
                      decoration: BoxDecoration(
                        color: const Color(0xFF0F1117),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: const Icon(
                        Icons.lens_blur,
                        color: Color(0xFF2F353F),
                        size: 23,
                      ),
                    ),
                    const Spacer(),
                    _dial(34),
                  ],
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(4),
                      border:
                          Border.all(color: const Color(0xFF282C34), width: 2),
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Color(0xFF38414A),
                          Color(0xFF7D8188),
                          Color(0xFF545A61),
                        ],
                      ),
                    ),
                    child: Stack(
                      children: [
                        if (capturedImagePath != null &&
                            File(capturedImagePath!).existsSync())
                          Positioned.fill(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(2),
                              child: Image.file(
                                File(capturedImagePath!),
                                fit: BoxFit.cover,
                              ),
                            ),
                          ),
                        const Positioned(
                          top: 7,
                          left: 7,
                          right: 7,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'REC  |  16:9',
                                style: TextStyle(
                                  color: Color(0xFFF56A6A),
                                  fontSize: 8,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                'X1  MF  C',
                                style: TextStyle(
                                  color: Color(0xFFD4D7DA),
                                  fontSize: 8,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Center(
                          child: Icon(
                            Icons.remove,
                            color: Color(0xFFE53935),
                            size: 14,
                          ),
                        ),
                        const Positioned(
                          right: 8,
                          bottom: 6,
                          child: Text(
                            '1.88W',
                            style: TextStyle(
                              color: Color(0xFFDCE1E6),
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Positioned(
                          right: 0,
                          top: 0,
                          bottom: 0,
                          child: Container(
                            width: 20,
                            color: const Color(0x30000000),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 0, 95, 14),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'SOWOR',
                    style: TextStyle(
                      letterSpacing: 2,
                      color: Color(0xFFAEB3BB),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
          Positioned(
            right: 10,
            bottom: 9,
            child: Container(
              width: 93,
              padding: const EdgeInsets.fromLTRB(10, 9, 10, 8),
              decoration: BoxDecoration(
                color: const Color(0x99101215),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'ALT',
                    style: TextStyle(
                      color: Color(0xFFC5CBD2),
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    altitudeText,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 29,
                      fontWeight: FontWeight.w700,
                      height: 0.95,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            right: 6,
            top: 74,
            child: Column(
              children: [
                _sideControl(20),
                const SizedBox(height: 7),
                _sideControl(30),
                const SizedBox(height: 7),
                _sideControl(20),
                const SizedBox(height: 7),
                _sideControl(20),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _dial(double size) {
    return Container(
      width: size,
      height: size,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        color: Color(0xFF0E1117),
      ),
    );
  }

  Widget _sideControl(double size) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: const Color(0xFF161A20),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: const Color(0xFF2A303A), width: 1),
      ),
      child: Icon(
        Icons.circle,
        size: size * 0.28,
        color: const Color(0xFF7D8492),
      ),
    );
  }
}

class _LocationCard extends StatelessWidget {
  const _LocationCard({
    required this.locationTitle,
    required this.coordinatesLine1,
    required this.coordinatesLine2,
    required this.timestampLine1,
    required this.timestampLine2,
    required this.statusText,
  });

  final String locationTitle;
  final String coordinatesLine1;
  final String coordinatesLine2;
  final String timestampLine1;
  final String timestampLine2;
  final String statusText;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
      decoration: BoxDecoration(
        color: const Color(0xFFE7E7EA),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'CURRENT LOCATION',
            style: TextStyle(
              color: Color(0xFF9AA0AA),
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
              fontSize: 10,
            ),
          ),
          const SizedBox(height: 7),
          Text(
            locationTitle,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: Color(0xFF2E323A),
              height: 1.25,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 8),
          Text(
            statusText,
            style: const TextStyle(
              color: Color(0xFF7A818C),
              fontWeight: FontWeight.w500,
              fontSize: 11,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _DetailBox(
                  label: 'COORDINATES',
                  line1: coordinatesLine1,
                  line2: coordinatesLine2,
                  blueText: true,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _DetailBox(
                  label: 'TIMESTAMP',
                  line1: timestampLine1,
                  line2: timestampLine2,
                  blueText: false,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Center(child: _TreeArt()),
        ],
      ),
    );
  }
}

class _TreeArt extends StatelessWidget {
  const _TreeArt();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 140,
      height: 86,
      child: Stack(
        children: [
          Positioned(left: 18, top: 2, child: _tree(39)),
          Positioned(right: 18, top: 2, child: _tree(39)),
          Positioned(left: 66, top: 33, child: _trunk()),
          Positioned(left: 24, bottom: 0, child: _dot()),
          Positioned(right: 24, bottom: 0, child: _dot()),
        ],
      ),
    );
  }

  Widget _tree(double size) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: const Color(0xFFB4B6BB),
        border: Border.all(color: const Color(0xFFA9ACB1), width: 1.2),
      ),
    );
  }

  Widget _trunk() {
    return Container(
      width: 8,
      height: 34,
      decoration: BoxDecoration(
        color: const Color(0xFF9EA2AA),
        borderRadius: BorderRadius.circular(5),
      ),
    );
  }

  Widget _dot() {
    return Container(
      width: 22,
      height: 22,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        color: Color(0xFFAFB2B8),
      ),
    );
  }
}

class _DetailBox extends StatelessWidget {
  const _DetailBox({
    required this.label,
    required this.line1,
    required this.line2,
    required this.blueText,
  });

  final String label;
  final String line1;
  final String line2;
  final bool blueText;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(9, 10, 9, 9),
      decoration: BoxDecoration(
        color: const Color(0xFFD9DCE1),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: Color(0xFF8F95A0),
              fontWeight: FontWeight.w700,
              fontSize: 9,
              letterSpacing: 0.7,
            ),
          ),
          const SizedBox(height: 7),
          Text(
            line1,
            style: TextStyle(
              color:
                  blueText ? const Color(0xFF3C6FD8) : const Color(0xFF4D545E),
              fontWeight: FontWeight.w700,
              fontSize: 15,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            line2,
            style: TextStyle(
              color:
                  blueText ? const Color(0xFF3C6FD8) : const Color(0xFF4D545E),
              fontWeight: FontWeight.w700,
              fontSize: 15,
              height: 1.05,
            ),
          ),
        ],
      ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({
    this.activeHome = false,
    this.activeGallery = false,
    this.activeSettings = false,
    this.onHomeTap,
    this.onGalleryTap,
    this.onSettingsTap,
  });

  final bool activeHome;
  final bool activeGallery;
  final bool activeSettings;
  final VoidCallback? onHomeTap;
  final VoidCallback? onGalleryTap;
  final VoidCallback? onSettingsTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 13),
      child: Container(
        height: 62,
        decoration: BoxDecoration(
          color: const Color(0xFFECEEF3),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _NavItem(
              icon: Icons.home_rounded,
              label: 'HOME',
              active: activeHome,
              onTap: onHomeTap,
            ),
            _NavItem(
              icon: Icons.photo_library_rounded,
              label: 'GALLERY',
              active: activeGallery,
              onTap: onGalleryTap,
            ),
            _NavItem(
              icon: Icons.settings,
              label: 'SETTINGS',
              active: activeSettings,
              onTap: onSettingsTap,
            ),
          ],
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.label,
    required this.active,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final Color iconColor =
        active ? const Color(0xFF3F6DE4) : const Color(0xFFA6ADB8);
    final Color textColor =
        active ? const Color(0xFF3F6DE4) : const Color(0xFFA6ADB8);

    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: active ? 24 : 20,
              height: 14,
              decoration: BoxDecoration(
                color: active ? const Color(0xFF3F6DE4) : Colors.transparent,
                borderRadius: BorderRadius.circular(5),
              ),
              alignment: Alignment.center,
              child: Icon(
                icon,
                size: active ? 14 : 16,
                color: active ? Colors.white : iconColor,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                color: textColor,
                fontSize: 10,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class GalleryPreviewScreen extends StatelessWidget {
  const GalleryPreviewScreen({
    super.key,
    this.capturedImagePath,
    this.locationTitle,
    this.coordinatesLine1,
    this.coordinatesLine2,
    this.timestampLine1,
    this.timestampLine2,
  });

  final String? capturedImagePath;
  final String? locationTitle;
  final String? coordinatesLine1;
  final String? coordinatesLine2;
  final String? timestampLine1;
  final String? timestampLine2;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF0F2F6),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 430),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
                  child: Row(
                    children: [
                      InkWell(
                        borderRadius: BorderRadius.circular(30),
                        onTap: () => Navigator.of(context).pop(),
                        child: const Padding(
                          padding: EdgeInsets.all(4),
                          child: Icon(
                            Icons.arrow_back_rounded,
                            color: Color(0xFF2656D9),
                            size: 34,
                          ),
                        ),
                      ),
                      const SizedBox(width: 20),
                      const Text(
                        'Preview',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF131B33),
                        ),
                      ),
                      const Spacer(),
                      InkWell(
                        borderRadius: BorderRadius.circular(24),
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const SettingsScreen(),
                            ),
                          );
                        },
                        child: const Padding(
                          padding: EdgeInsets.all(3),
                          child: Icon(
                            Icons.settings,
                            color: Color(0xFF768398),
                            size: 28,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 22),
                    child: Column(
                      children: [
                        _PreviewPhotoCard(
                          capturedImagePath: capturedImagePath,
                          locationTitle:
                              locationTitle ?? 'Presidio, San Francisco, CA',
                          coordinatesLine1: coordinatesLine1 ?? '37.7989° N,',
                          coordinatesLine2: coordinatesLine2 ?? '122.4662° W',
                          timestampLine1: timestampLine1 ?? 'OCT 24, 2023 •',
                          timestampLine2: timestampLine2 ?? '08:42 AM',
                        ),
                        const SizedBox(height: 20),
                        const _PrimaryActionButton(),
                        const SizedBox(height: 12),
                        const _RetakeButton(),
                        const SizedBox(height: 20),
                        const Row(
                          children: [
                            Expanded(
                              child: _MetricCard(
                                icon: Icons.import_export_rounded,
                                label: 'ALTITUDE',
                                value: '142m',
                                suffix: 'ASL',
                              ),
                            ),
                            SizedBox(width: 16),
                            Expanded(
                              child: _MetricCard(
                                icon: Icons.explore_rounded,
                                label: 'BEARING',
                                value: '312°',
                                suffix: 'NW',
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                      ],
                    ),
                  ),
                ),
                _BottomBar(
                  activeGallery: true,
                  onHomeTap: () {
                    Navigator.of(context).popUntil((route) => route.isFirst);
                  },
                  onSettingsTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const SettingsScreen(),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF0F2F6),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 430),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 14, 18, 10),
                  child: Row(
                    children: [
                      InkWell(
                        borderRadius: BorderRadius.circular(24),
                        onTap: () => Navigator.of(context).pop(),
                        child: const Padding(
                          padding: EdgeInsets.all(4),
                          child: Icon(
                            Icons.arrow_back_rounded,
                            color: Color(0xFF2656D9),
                            size: 30,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Text(
                        'Settings',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF131B33),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
                  child: Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFFF2F3F5),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFE7E9EE)),
                    ),
                    child: const Column(
                      children: [
                        _SettingsRow(
                          icon: Icons.help_rounded,
                          title: 'Help Center',
                          trailingIcon: Icons.open_in_new_rounded,
                          trailingExternalBox: true,
                        ),
                        Divider(height: 1, color: Color(0xFFE2E5EA)),
                        _SettingsRow(
                          icon: Icons.privacy_tip_rounded,
                          title: 'Privacy Policy',
                          trailingIcon: Icons.chevron_right_rounded,
                        ),
                        Divider(height: 1, color: Color(0xFFE2E5EA)),
                        _SettingsRow(
                          icon: Icons.info_rounded,
                          title: 'Version',
                          trailingText: '2.4.0',
                          muted: true,
                        ),
                      ],
                    ),
                  ),
                ),
                const Spacer(),
                _BottomBar(
                  activeSettings: true,
                  onHomeTap: () {
                    Navigator.of(context).popUntil((route) => route.isFirst);
                  },
                  onGalleryTap: () {
                    Navigator.of(context).popUntil((route) => route.isFirst);
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const GalleryPreviewScreen(),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SettingsRow extends StatelessWidget {
  const _SettingsRow({
    required this.icon,
    required this.title,
    this.trailingIcon,
    this.trailingText,
    this.muted = false,
    this.trailingExternalBox = false,
  });

  final IconData icon;
  final String title;
  final IconData? trailingIcon;
  final String? trailingText;
  final bool muted;
  final bool trailingExternalBox;

  @override
  Widget build(BuildContext context) {
    final Color textColor =
        muted ? const Color(0xFFA8ADB5) : const Color(0xFF4D525A);
    final Color trailingColor =
        muted ? const Color(0xFFB3B9C2) : const Color(0xFFA4AAB3);
    final Color iconBackgroundColor =
        muted ? const Color(0xFFD2D7DE) : const Color(0xFF666B73);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      child: Row(
        children: [
          Container(
            width: 18,
            height: 18,
            decoration: BoxDecoration(
              color: iconBackgroundColor,
              shape: muted ? BoxShape.circle : BoxShape.rectangle,
              borderRadius: muted ? null : BorderRadius.circular(3),
            ),
            alignment: Alignment.center,
            child: Icon(icon, size: 10, color: const Color(0xFFF4F5F7)),
          ),
          const SizedBox(width: 10),
          Text(
            title,
            style: TextStyle(
              color: textColor,
              fontSize: 15,
              fontWeight: FontWeight.w500,
            ),
          ),
          const Spacer(),
          if (trailingText != null)
            Text(
              trailingText!,
              style: TextStyle(
                color: trailingColor,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          if (trailingIcon != null)
            trailingExternalBox
                ? Container(
                    width: 18,
                    height: 18,
                    decoration: BoxDecoration(
                      border: Border.all(color: const Color(0xFFD2D6DD)),
                      borderRadius: BorderRadius.circular(2),
                    ),
                    alignment: Alignment.center,
                    child: Icon(
                      trailingIcon,
                      size: 11,
                      color: trailingColor,
                    ),
                  )
                : Icon(
                    trailingIcon,
                    size: 16,
                    color: trailingColor,
                  ),
        ],
      ),
    );
  }
}

class _PreviewPhotoCard extends StatelessWidget {
  const _PreviewPhotoCard({
    required this.capturedImagePath,
    required this.locationTitle,
    required this.coordinatesLine1,
    required this.coordinatesLine2,
    required this.timestampLine1,
    required this.timestampLine2,
  });

  final String? capturedImagePath;
  final String locationTitle;
  final String coordinatesLine1;
  final String coordinatesLine2;
  final String timestampLine1;
  final String timestampLine2;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 520,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(28),
              border: Border.all(color: const Color(0xFFDEE1E7), width: 2),
              color: const Color(0xFFFAFAFC),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x15000000),
                  blurRadius: 20,
                  offset: Offset(0, 8),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(26),
              child: Stack(
                children: [
                  Positioned.fill(
                    child: Container(
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Color(0xFFF9FAFD),
                            Color(0xFFF5F6FA),
                            Color(0xFFDFE3EA),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (capturedImagePath != null &&
                      File(capturedImagePath!).existsSync())
                    Positioned.fill(
                      child: Image.file(
                        File(capturedImagePath!),
                        fit: BoxFit.cover,
                      ),
                    ),
                  if (capturedImagePath == null ||
                      !File(capturedImagePath!).existsSync())
                    const Positioned(
                      left: 0,
                      right: 0,
                      top: 42,
                      child: Center(child: _PreviewPortraitArt()),
                    ),
                  Positioned(
                    left: 78,
                    right: 78,
                    top: 257,
                    child: Container(
                      height: 2,
                      decoration: BoxDecoration(
                        color: const Color(0xFF3874FF),
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: 188,
                    child: Container(
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Color(0x00000000),
                            Color(0x8E11151A),
                            Color(0xE011151A),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 34,
                    right: 34,
                    bottom: 114,
                    child: Row(
                      children: [
                        const Icon(
                          Icons.location_on_rounded,
                          color: Color(0xFFF2F4F7),
                          size: 22,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            locationTitle,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              letterSpacing: 0.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Positioned(
                    left: 34,
                    right: 34,
                    bottom: 26,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: _PreviewMetaBlock(
                            heading: 'COORDINATES',
                            line1: coordinatesLine1,
                            line2: coordinatesLine2,
                          ),
                        ),
                        const SizedBox(width: 20),
                        Expanded(
                          child: _PreviewMetaBlock(
                            heading: 'TIMESTAMP',
                            line1: timestampLine1,
                            line2: timestampLine2,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            right: 18,
            top: -10,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFDDE1F5),
                borderRadius: BorderRadius.circular(999),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x14000000),
                    blurRadius: 12,
                    offset: Offset(0, 4),
                  ),
                ],
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.sensors,
                    color: Color(0xFF6E7590),
                    size: 20,
                  ),
                  SizedBox(width: 10),
                  Text(
                    'HD SIGNAL',
                    style: TextStyle(
                      color: Color(0xFF4A516A),
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.2,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PreviewPortraitArt extends StatelessWidget {
  const _PreviewPortraitArt();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 330,
      height: 305,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 290,
            height: 290,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  const Color(0xFF303845).withOpacity(0.20),
                  Colors.transparent,
                ],
              ),
            ),
          ),
          Positioned(
            bottom: 0,
            child: Container(
              width: 260,
              height: 110,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(110),
                gradient: const LinearGradient(
                  colors: [Color(0xFF20485D), Color(0xFF0F2D3E)],
                ),
              ),
            ),
          ),
          Positioned(
            top: 12,
            child: Container(
              width: 220,
              height: 178,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(180),
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFF242835), Color(0xFF1A1E29)],
                ),
              ),
            ),
          ),
          Positioned(
            top: 68,
            child: Container(
              width: 142,
              height: 170,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(120),
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFFFFD9BD), Color(0xFFD39A7A)],
                ),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x22000000),
                    blurRadius: 16,
                    offset: Offset(0, 8),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            top: 105,
            child: Row(
              children: const [
                Icon(Icons.circle, size: 12, color: Color(0xFF2B2E37)),
                SizedBox(width: 40),
                Icon(Icons.circle, size: 12, color: Color(0xFF2B2E37)),
              ],
            ),
          ),
          Positioned(
            top: 130,
            child: Container(
              width: 34,
              height: 7,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(999),
                color: const Color(0xFFCC806E),
              ),
            ),
          ),
          Positioned(
            top: 176,
            child: Container(
              width: 54,
              height: 10,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(999),
                color: const Color(0xFFCD7468),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PreviewMetaBlock extends StatelessWidget {
  const _PreviewMetaBlock({
    required this.heading,
    required this.line1,
    required this.line2,
  });

  final String heading;
  final String line1;
  final String line2;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          heading,
          style: const TextStyle(
            fontSize: 10,
            color: Color(0xFFB7C2CF),
            fontWeight: FontWeight.w700,
            letterSpacing: 1.3,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          line1,
          style: const TextStyle(
            fontSize: 10,
            color: Color(0xFFE7EDF6),
            fontWeight: FontWeight.w500,
            letterSpacing: 0.8,
            height: 1.2,
          ),
        ),
        Text(
          line2,
          style: const TextStyle(
            fontSize: 10,
            color: Color(0xFFE7EDF6),
            fontWeight: FontWeight.w500,
            letterSpacing: 0.8,
            height: 1.2,
          ),
        ),
      ],
    );
  }
}

class _PrimaryActionButton extends StatelessWidget {
  const _PrimaryActionButton();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: 62,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: const LinearGradient(
          colors: [Color(0xFF2B5ED8), Color(0xFF4F77E7)],
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x333B66DA),
            blurRadius: 20,
            offset: Offset(0, 9),
          ),
        ],
      ),
      child: const Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.cloud_upload_rounded, color: Colors.white, size: 24),
          SizedBox(width: 10),
          Text(
            'Save to Gallery',
            style: TextStyle(
              color: Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _RetakeButton extends StatelessWidget {
  const _RetakeButton();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: 62,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: const Color(0xFFD1D6DD), width: 4),
        color: const Color(0xFFF3F4F7),
      ),
      child: const Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.replay_rounded, color: Color(0xFF222A32), size: 24),
          SizedBox(width: 8),
          Text(
            'Retake Photo',
            style: TextStyle(
              color: Color(0xFF222A32),
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.suffix,
  });

  final IconData icon;
  final String label;
  final String value;
  final String suffix;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 140,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: const Color(0xFFE6E9EE),
        borderRadius: BorderRadius.circular(34),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFFEFF2F7),
              border: Border.all(color: const Color(0xFFD7DBE3), width: 2),
            ),
            child: Icon(icon, color: const Color(0xFF2F64DE), size: 16),
          ),
          const Spacer(),
          Text(
            label,
            style: const TextStyle(
              color: Color(0xFF5C636C),
              fontWeight: FontWeight.w700,
              letterSpacing: 1.4,
              fontSize: 10,
            ),
          ),
          const SizedBox(height: 6),
          RichText(
            text: TextSpan(
              children: [
                TextSpan(
                  text: value,
                  style: const TextStyle(
                    color: Color(0xFF1D252D),
                    fontWeight: FontWeight.w600,
                    fontSize: 18,
                  ),
                ),
                TextSpan(
                  text: ' $suffix',
                  style: const TextStyle(
                    color: Color(0xFF4E5660),
                    fontWeight: FontWeight.w500,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

