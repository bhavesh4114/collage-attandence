import 'dart:io';

import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:gallery_saver_plus/gallery_saver.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const GeoCaptureApp());
}

class GeoCaptureApp extends StatelessWidget {
  const GeoCaptureApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: AppThemeController.themeMode,
      builder: (BuildContext context, ThemeMode mode, _) {
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          title: 'Geo Capture',
          themeMode: mode,
          theme: ThemeData(
            colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF3F6DE4)),
            scaffoldBackgroundColor: const Color(0xFFEFF2F9),
            useMaterial3: true,
          ),
          darkTheme: ThemeData(
            brightness: Brightness.dark,
            colorScheme: ColorScheme.fromSeed(
              seedColor: const Color(0xFF6E92FB),
              brightness: Brightness.dark,
            ),
            scaffoldBackgroundColor: const Color(0xFF0E131C),
            useMaterial3: true,
          ),
          home: const SplashScreen(),
        );
      },
    );
  }
}

class AppThemeController {
  static final ValueNotifier<ThemeMode> themeMode =
      ValueNotifier<ThemeMode>(ThemeMode.light);

  static void toggleTheme() {
    themeMode.value = themeMode.value == ThemeMode.dark
        ? ThemeMode.light
        : ThemeMode.dark;
  }
}

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(const Duration(seconds: 3), () {
      if (!mounted) {
        return;
      }
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => const GeoCaptureScreen(),
        ),
      );
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0B121D) : const Color(0xFFEAF0FE),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 88,
              height: 88,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isDark ? const Color(0xFF1C2940) : const Color(0xFF2C63DD),
              ),
              child: const Icon(
                Icons.location_searching_rounded,
                color: Colors.white,
                size: 44,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Geo Capture',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w700,
                color: isDark ? const Color(0xFFE8EEFB) : const Color(0xFF254BB8),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Track. Capture. Navigate.',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: isDark ? const Color(0xFF97A6C3) : const Color(0xFF5D6F99),
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: 120,
              child: LinearProgressIndicator(
                minHeight: 4,
                borderRadius: BorderRadius.circular(999),
                color: isDark ? const Color(0xFF7EA2FF) : const Color(0xFF2D61DA),
                backgroundColor:
                    isDark ? const Color(0xFF26344F) : const Color(0xFFC8D7FA),
              ),
            ),
          ],
        ),
      ),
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
  bool _locationPermissionGranted = false;
  bool _isRequestingLocationPermission = false;
  bool _hasShownStartupAd = false;
  bool _isStartupAdVisible = false;

  @override
  void initState() {
    super.initState();
    _loadLastCapture();
    _scheduleStartupAd();
  }

  void _scheduleStartupAd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _hasShownStartupAd) {
        return;
      }
      _hasShownStartupAd = true;
      Future<void>.delayed(const Duration(milliseconds: 450), () {
        if (!mounted) {
          return;
        }
        _showStartupAdDialog();
      });
    });
  }

  Future<void> _showStartupAdDialog() async {
    if (!mounted) {
      return;
    }
    setState(() {
      _isStartupAdVisible = true;
    });
    try {
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (BuildContext context) {
          return const _StartupAdDialog();
        },
      );
    } finally {
      if (mounted) {
        setState(() {
          _isStartupAdVisible = false;
        });
      }
    }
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

    if (!_locationPermissionGranted) {
      await _requestLocationPermissionFirst(fromCaptureTap: true);
      if (!_locationPermissionGranted) {
        if (mounted) {
          setState(() {
            _captureStatus = 'Please allow location permission first';
          });
          _showStatusSnack(_captureStatus);
        }
        return;
      }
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
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      throw Exception('Please allow location permission first.');
    }

    return Geolocator.getCurrentPosition(
      desiredAccuracy: LocationAccuracy.high,
    );
  }

  Future<void> _requestLocationPermissionFirst({
    bool fromCaptureTap = false,
  }) async {
    if (_isRequestingLocationPermission) {
      return;
    }
    _isRequestingLocationPermission = true;
    try {
    final bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      if (!mounted) {
        return;
      }
      setState(() {
        _locationPermissionGranted = false;
        _captureStatus = 'Enable GPS first, then allow location permission';
      });
      if (fromCaptureTap) {
        _showStatusSnack(_captureStatus);
        await Geolocator.openLocationSettings();
      }
      return;
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.deniedForever) {
      if (mounted) {
        setState(() {
          _locationPermissionGranted = false;
          _captureStatus =
              'Location permission permanently denied. Open app settings.';
        });
        if (fromCaptureTap) {
          _showStatusSnack(_captureStatus);
          await _askToOpenAppSettings();
        }
      }
      return;
    }

    final bool granted = permission == LocationPermission.whileInUse ||
        permission == LocationPermission.always;

    if (!mounted) {
      return;
    }

    setState(() {
      _locationPermissionGranted = granted;
      if (granted) {
        if (_latitude == null || _longitude == null) {
          _captureStatus = 'Location permission granted. You can capture now';
        }
      } else {
        _captureStatus = 'Please allow location permission first';
        if (fromCaptureTap) {
          _showStatusSnack(_captureStatus);
        }
      }
    });
    } finally {
      _isRequestingLocationPermission = false;
    }
  }

  Future<void> _askToOpenAppSettings() async {
    if (!mounted) {
      return;
    }
    final bool? shouldOpen = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Permission Needed'),
          content: const Text(
            'Camera capture with location needs location permission. Open app settings?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('No'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Open'),
            ),
          ],
        );
      },
    );
    if (shouldOpen == true) {
      await Geolocator.openAppSettings();
    }
  }

  void _showStatusSnack(String message) {
    if (!mounted || message.trim().isEmpty) {
      return;
    }
    final ScaffoldMessengerState? messenger = ScaffoldMessenger.maybeOf(context);
    messenger?.hideCurrentSnackBar();
    messenger?.showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 2),
      ),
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
      if ((place?.name ?? '').trim().isNotEmpty) place!.name!.trim(),
      if ((place?.subLocality ?? '').trim().isNotEmpty)
        place!.subLocality!.trim(),
      if ((place?.locality ?? '').trim().isNotEmpty) place!.locality!.trim(),
      if ((place?.administrativeArea ?? '').trim().isNotEmpty)
        place!.administrativeArea!.trim(),
      if ((place?.country ?? '').trim().isNotEmpty) place!.country!.trim(),
    ].toSet().toList();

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
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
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
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Container(
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF161C27) : const Color(0xFFF7F8FC),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  children: [
                    const _TopBar(),
                    Divider(
                      height: 1,
                      color: isDark
                          ? const Color(0xFF2A3140)
                          : const Color(0xFFE1E4EE),
                    ),
                    Expanded(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
                        child: Column(
                          children: [
                            _CameraSection(
                              onCaptureTap: _captureWithLocation,
                              isCapturing: _isCapturing,
                              capturedImagePath: _capturedImagePath,
                            ),
                            const SizedBox(height: 24),
                            _LocationCard(
                              locationTitle: titleText,
                              coordinatesLine1: coordinateLine1,
                              coordinatesLine2: coordinateLine2,
                              timestampLine1: timestampLine1,
                              timestampLine2: timestampLine2,
                              statusText: _captureStatus,
                              latitude: _latitude,
                              longitude: _longitude,
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (!_isStartupAdVisible)
                      const Padding(
                        padding: EdgeInsets.fromLTRB(14, 0, 14, 10),
                        child: _MiniAdBanner(
                          title: 'Advertise With Us',
                          subtitle: 'Boost your brand reach in Geo Capture',
                          ctaLabel: 'Book Slot',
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
                              latitude: _latitude,
                              longitude: _longitude,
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
  const _TopBar();

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color accent = isDark ? const Color(0xFF8DACFF) : const Color(0xFF2A58D9);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Text(
            'Geo Capture',
            style: TextStyle(
              color: accent,
              fontWeight: FontWeight.w700,
              fontSize: 20,
            ),
          ),
          const Spacer(),
          InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: AppThemeController.toggleTheme,
            child: Padding(
              padding: EdgeInsets.all(4),
              child: Icon(
                isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
                color: accent,
                size: 20,
              ),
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
  });

  final VoidCallback onCaptureTap;
  final bool isCapturing;
  final String? capturedImagePath;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    return SizedBox(
      height: 492,
      child: Stack(
        children: [
          Positioned.fill(
            bottom: 38,
            child: Container(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 16),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1A212E) : const Color(0xFFF2F3F7),
                borderRadius: BorderRadius.circular(28),
                boxShadow: [
                  BoxShadow(
                    color: isDark
                        ? const Color(0x33000000)
                        : const Color(0x18000000),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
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
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onCaptureTap,
                onTapDown: (_) => onCaptureTap(),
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
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF404754) : const Color(0xFF585E67),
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
  });

  final String? capturedImagePath;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF131A26) : const Color(0xFF1A1D23),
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
                    _dial(42, isDark),
                    const Spacer(),
                    Container(
                      width: 56,
                      height: 28,
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF0D1420)
                            : const Color(0xFF0F1117),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Icon(
                        Icons.lens_blur,
                        color: isDark
                            ? const Color(0xFF4B566A)
                            : const Color(0xFF2F353F),
                        size: 23,
                      ),
                    ),
                    const Spacer(),
                    _dial(34, isDark),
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
                          Border.all(
                            color: isDark
                                ? const Color(0xFF323A47)
                                : const Color(0xFF282C34),
                            width: 2,
                          ),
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
                        if (capturedImagePath == null ||
                            !File(capturedImagePath!).existsSync())
                          Positioned.fill(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(2),
                              child: Image.network(
                                'https://images.unsplash.com/photo-1464822759023-fed622ff2c3b?auto=format&fit=crop&w=1200&q=80',
                                fit: BoxFit.cover,
                                errorBuilder:
                                    (
                                      BuildContext context,
                                      Object error,
                                      StackTrace? stackTrace,
                                    ) => Container(
                                      decoration: const BoxDecoration(
                                        gradient: LinearGradient(
                                          begin: Alignment.topLeft,
                                          end: Alignment.bottomRight,
                                          colors: <Color>[
                                            Color(0xFF38414A),
                                            Color(0xFF7D8188),
                                            Color(0xFF545A61),
                                          ],
                                        ),
                                      ),
                                    ),
                              ),
                            ),
                          ),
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
                                  color: Color(0xFFD9DDE3),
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
                            color: isDark
                                ? const Color(0x401A1F2B)
                                : const Color(0x30000000),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          Positioned(
            right: 6,
            top: 74,
            child: Column(
              children: [
                _sideControl(20, isDark),
                const SizedBox(height: 7),
                _sideControl(30, isDark),
                const SizedBox(height: 7),
                _sideControl(20, isDark),
                const SizedBox(height: 7),
                _sideControl(20, isDark),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _dial(double size, bool isDark) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: isDark ? const Color(0xFF0B111D) : const Color(0xFF0E1117),
      ),
    );
  }

  Widget _sideControl(double size, bool isDark) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1D2430) : const Color(0xFF161A20),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: isDark ? const Color(0xFF384456) : const Color(0xFF2A303A),
          width: 1,
        ),
      ),
      child: Icon(
        Icons.circle,
        size: size * 0.28,
        color: isDark ? const Color(0xFFA3AEBD) : const Color(0xFF7D8492),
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
    required this.latitude,
    required this.longitude,
  });

  final String locationTitle;
  final String coordinatesLine1;
  final String coordinatesLine2;
  final String timestampLine1;
  final String timestampLine2;
  final String statusText;
  final double? latitude;
  final double? longitude;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color cardColor =
        isDark ? const Color(0xFF1A212E) : const Color(0xFFE7E7EA);
    final Color labelColor =
        isDark ? const Color(0xFF94A1B8) : const Color(0xFF9AA0AA);
    final Color titleColor =
        isDark ? const Color(0xFFE1E8F6) : const Color(0xFF2E323A);
    final Color statusColor =
        isDark ? const Color(0xFF9AA6BD) : const Color(0xFF7A818C);

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'CURRENT LOCATION',
            style: TextStyle(
              color: labelColor,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
              fontSize: 10,
            ),
          ),
          const SizedBox(height: 7),
          Text(
            locationTitle,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: titleColor,
              height: 1.25,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 8),
          Text(
            statusText,
            style: TextStyle(
              color: statusColor,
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
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: SizedBox(
              height: 140,
              width: double.infinity,
              child: latitude != null && longitude != null
                  ? _ExactLocationMap(
                      latitude: latitude!,
                      longitude: longitude!,
                    )
                  : _mapFallback(isDark),
            ),
          ),
        ],
      ),
    );
  }


  Widget _mapFallback(bool isDark) {
    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF253044) : const Color(0xFFD8DCE3),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Center(
        child: Text(
          'Capture photo to load map',
          style: TextStyle(
            color: isDark ? const Color(0xFFA1ADC4) : const Color(0xFF727A86),
            fontWeight: FontWeight.w600,
            fontSize: 12,
          ),
        ),
      ),
    );
  }
}

class _ExactLocationMap extends StatelessWidget {
  const _ExactLocationMap({
    required this.latitude,
    required this.longitude,
  });

  final double latitude;
  final double longitude;

  @override
  Widget build(BuildContext context) {
    final LatLng point = LatLng(latitude, longitude);

    return FlutterMap(
      options: MapOptions(
        initialCenter: point,
        initialZoom: 15,
      ),
      children: [
        TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'com.example.geolocation',
        ),
        MarkerLayer(
          markers: [
            Marker(
              point: point,
              width: 44,
              height: 44,
              child: const Icon(
                Icons.location_on_rounded,
                color: Color(0xFF2E66DA),
                size: 36,
              ),
            ),
          ],
        ),
      ],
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
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color boxColor =
        isDark ? const Color(0xFF283244) : const Color(0xFFD9DCE1);
    final Color labelColor =
        isDark ? const Color(0xFFA4B0C6) : const Color(0xFF8F95A0);
    final Color valueColor = blueText
        ? (isDark ? const Color(0xFF8FB3FF) : const Color(0xFF3C6FD8))
        : (isDark ? const Color(0xFFD7DEEC) : const Color(0xFF4D545E));

    return Container(
      padding: const EdgeInsets.fromLTRB(9, 10, 9, 9),
      decoration: BoxDecoration(
        color: boxColor,
        borderRadius: BorderRadius.circular(9),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              color: labelColor,
              fontWeight: FontWeight.w700,
              fontSize: 9,
              letterSpacing: 0.7,
            ),
          ),
          const SizedBox(height: 7),
          Text(
            line1,
            style: TextStyle(
              color: valueColor,
              fontWeight: FontWeight.w700,
              fontSize: 15,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            line2,
            style: TextStyle(
              color: valueColor,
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
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color shellColor =
        isDark ? const Color(0xFF1A212E) : const Color(0xFFECEEF3);
    final Color captureColor =
        activeHome ? const Color(0xFF3F6DE4) : const Color(0xFF5F83E9);

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
      child: SizedBox(
        height: 86,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.topCenter,
          children: [
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(
                height: 66,
                decoration: BoxDecoration(
                  color: shellColor,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: isDark
                          ? const Color(0x2D000000)
                          : const Color(0x14000000),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _NavItem(
                        icon: Icons.photo_library_rounded,
                        label: 'GALLERY',
                        active: activeGallery,
                        onTap: onGalleryTap,
                      ),
                    ),
                    const SizedBox(width: 92),
                    Expanded(
                      child: _NavItem(
                        icon: Icons.settings,
                        label: 'SETTINGS',
                        active: activeSettings,
                        onTap: onSettingsTap,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              top: 0,
              child: GestureDetector(
                onTap: onHomeTap,
                child: Container(
                  width: 70,
                  height: 70,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        captureColor,
                        isDark ? const Color(0xFF4D73DE) : const Color(0xFF6D48A7),
                      ],
                    ),
                    border: Border.all(
                      color: isDark ? const Color(0xFF2A3140) : const Color(0xFFF5F6FA),
                      width: 3,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF7C55C9).withValues(alpha: 0.33),
                        blurRadius: 14,
                        offset: const Offset(0, 7),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.camera_alt_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
                      const SizedBox(height: 1),
                      Text(
                        'HOME',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.95),
                          fontSize: 10,
                          letterSpacing: 0.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

const String _demoYoutubeVideoId = 'RYwE1exebz4';

bool get _supportsEmbeddedYoutube {
  if (kIsWeb) {
    return true;
  }
  return Platform.isAndroid || Platform.isIOS || Platform.isMacOS;
}

class _AdVideoPreview extends StatefulWidget {
  const _AdVideoPreview({
    required this.aspectRatio,
    this.borderRadius = 12,
    this.label,
    this.compact = false,
  });

  final double aspectRatio;
  final double borderRadius;
  final String? label;
  final bool compact;

  @override
  State<_AdVideoPreview> createState() => _AdVideoPreviewState();
}

class _AdVideoPreviewState extends State<_AdVideoPreview> {
  YoutubePlayerController? _controller;
  bool _embedAvailable = false;

  @override
  void initState() {
    super.initState();
    if (!_supportsEmbeddedYoutube) {
      return;
    }
    try {
      _controller = YoutubePlayerController.fromVideoId(
        videoId: _demoYoutubeVideoId,
        autoPlay: true,
        params: const YoutubePlayerParams(
          pointerEvents: PointerEvents.none,
          showControls: false,
          showFullscreenButton: false,
          loop: true,
          strictRelatedVideos: true,
          enableCaption: false,
        ),
      )..mute();
      _embedAvailable = true;
    } catch (_) {
      _embedAvailable = false;
    }
  }

  @override
  void dispose() {
    _controller?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(widget.borderRadius),
      child: AspectRatio(
        aspectRatio: widget.aspectRatio,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (_embedAvailable && _controller != null)
              Positioned.fill(
                child: IgnorePointer(
                  child: YoutubePlayer(
                    controller: _controller!,
                    aspectRatio: widget.aspectRatio,
                  ),
                ),
              )
            else
              Container(
                color: const Color(0xFF22314C),
                alignment: Alignment.center,
                child: const Icon(
                  Icons.play_circle_fill_rounded,
                  color: Colors.white70,
                  size: 28,
                ),
              ),
            Positioned.fill(
              child: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    colors: [
                      Color(0x85000000),
                      Color(0x25000000),
                      Color(0x00000000),
                    ],
                  ),
                ),
              ),
            ),
            if (widget.label != null)
              Positioned(
                left: 10,
                bottom: 8,
                child: Text(
                  widget.label!,
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: widget.compact ? 9 : 11,
                    letterSpacing: 0.35,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _AdVideoFill extends StatefulWidget {
  const _AdVideoFill({
    this.borderRadius = 14,
  });

  final double borderRadius;

  @override
  State<_AdVideoFill> createState() => _AdVideoFillState();
}

class _AdVideoFillState extends State<_AdVideoFill> {
  YoutubePlayerController? _controller;
  bool _embedAvailable = false;

  @override
  void initState() {
    super.initState();
    if (!_supportsEmbeddedYoutube) {
      return;
    }
    try {
      _controller = YoutubePlayerController.fromVideoId(
        videoId: _demoYoutubeVideoId,
        autoPlay: true,
        params: const YoutubePlayerParams(
          pointerEvents: PointerEvents.none,
          showControls: false,
          showFullscreenButton: false,
          loop: true,
          strictRelatedVideos: true,
          enableCaption: false,
        ),
      )..mute();
      _embedAvailable = true;
    } catch (_) {
      _embedAvailable = false;
    }
  }

  @override
  void dispose() {
    _controller?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(widget.borderRadius),
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final double width = constraints.maxWidth;
          final double videoHeight = width * 9 / 16;

          return Stack(
            fit: StackFit.expand,
            children: [
              if (_embedAvailable && _controller != null)
                Center(
                  child: SizedBox(
                    width: width,
                    height: videoHeight,
                    child: IgnorePointer(
                      child: YoutubePlayer(
                        controller: _controller!,
                        aspectRatio: 16 / 9,
                      ),
                    ),
                  ),
                )
              else
                Container(
                  color: const Color(0xFF1E2E4D),
                  alignment: Alignment.center,
                  child: const Icon(
                    Icons.play_circle_fill_rounded,
                    color: Colors.white70,
                    size: 30,
                  ),
                ),
              Positioned.fill(
                child: Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color(0x33000000),
                        Color(0x67000000),
                        Color(0x88000000),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _StartupAdDialog extends StatefulWidget {
  const _StartupAdDialog();

  @override
  State<_StartupAdDialog> createState() => _StartupAdDialogState();
}

class _StartupAdDialogState extends State<_StartupAdDialog> {
  static const int _cancelDelaySeconds = 15;
  static const int _autoCloseAfterCancelSeconds = 5;
  int _secondsLeft = _cancelDelaySeconds;
  Timer? _countdownTimer;
  Timer? _autoCloseTimer;

  @override
  void initState() {
    super.initState();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (Timer timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_secondsLeft <= 1) {
        timer.cancel();
        setState(() {
          _secondsLeft = 0;
        });
        _startAutoCloseTimer();
        return;
      }
      setState(() {
        _secondsLeft -= 1;
      });
    });
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _autoCloseTimer?.cancel();
    super.dispose();
  }

  void _startAutoCloseTimer() {
    if (_autoCloseTimer != null) {
      return;
    }
    _autoCloseTimer = Timer(
      const Duration(seconds: _autoCloseAfterCancelSeconds),
      _closeAdDialog,
    );
  }

  void _closeAdDialog() {
    if (!mounted) {
      return;
    }
    _countdownTimer?.cancel();
    _autoCloseTimer?.cancel();
    final NavigatorState navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
      return;
    }
    Navigator.of(context, rootNavigator: true).maybePop();
  }

  void _tryCloseAd() {
    if (_secondsLeft > 0) {
      return;
    }
    _closeAdDialog();
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color cardColor = isDark ? const Color(0xFF111826) : Colors.white;
    final double maxDialogHeight = MediaQuery.sizeOf(context).height * 0.72;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 390,
          maxHeight: maxDialogHeight,
        ),
        child: Container(
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(22),
            boxShadow: const [
              BoxShadow(
                color: Color(0x36000000),
                blurRadius: 24,
                offset: Offset(0, 12),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
            child: Stack(
              children: [
                const _AdVideoPreview(
                  aspectRatio: 16 / 9,
                  borderRadius: 16,
                  label: '',
                ),
                Positioned(
                  top: 8,
                  right: 8,
                  child: Material(
                    color: Colors.transparent,
                    child: SizedBox(
                      width: 40,
                      height: 40,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(999),
                        onTap: _tryCloseAd,
                        child: Center(
                          child: Container(
                            width: 30,
                            height: 30,
                            decoration: BoxDecoration(
                              color: _secondsLeft == 0
                                  ? const Color(0x830B1220)
                                  : const Color(0x5B0B1220),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: const Color(0x35FFFFFF),
                                width: 0.7,
                              ),
                            ),
                            child: Center(
                              child: _secondsLeft == 0
                                  ? const Icon(
                                      Icons.close_rounded,
                                      color: Colors.white,
                                      size: 16,
                                    )
                                  : Text(
                                      '$_secondsLeft',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MiniAdBanner extends StatefulWidget {
  const _MiniAdBanner({
    required this.title,
    required this.subtitle,
    required this.ctaLabel,
  });

  final String title;
  final String subtitle;
  final String ctaLabel;

  @override
  State<_MiniAdBanner> createState() => _MiniAdBannerState();
}

class _MiniAdBannerState extends State<_MiniAdBanner> {
  bool _isVisible = true;

  void _dismissBanner() {
    if (!_isVisible || !mounted) {
      return;
    }
    setState(() {
      _isVisible = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!_isVisible) {
      return const SizedBox.shrink();
    }

    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color closeBg = isDark ? const Color(0xCC20304F) : const Color(0xCC1B2740);

    return Container(
      height: 76,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF243958) : const Color(0xFF355FC9),
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: isDark ? const Color(0x30000000) : const Color(0x1A2E5ED6),
            blurRadius: 14,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: Stack(
        children: [
          const Positioned.fill(
            child: IgnorePointer(
              ignoring: true,
              child: _AdVideoFill(borderRadius: 14),
            ),
          ),
          Positioned(
            top: 2,
            right: 2,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _dismissBanner,
              onTapDown: (_) => _dismissBanner(),
              child: SizedBox(
                width: 40,
                height: 40,
                child: Center(
                  child: Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: closeBg,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: const Color(0x55FFFFFF),
                        width: 0.7,
                      ),
                    ),
                    child: const Icon(
                      Icons.close_rounded,
                      color: Colors.white,
                      size: 14,
                    ),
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
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color iconColor =
        active
            ? const Color(0xFF3F6DE4)
            : (isDark ? const Color(0xFF8B97AB) : const Color(0xFF9DA6B5));
    final Color textColor =
        active
            ? const Color(0xFF3F6DE4)
            : (isDark ? const Color(0xFF8B97AB) : const Color(0xFF95A0B1));

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 20, color: iconColor),
            const SizedBox(height: 3),
            Text(
              label,
              style: TextStyle(
                color: textColor,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.55,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class GalleryPreviewScreen extends StatefulWidget {
  const GalleryPreviewScreen({
    super.key,
    this.capturedImagePath,
    this.locationTitle,
    this.coordinatesLine1,
    this.coordinatesLine2,
    this.timestampLine1,
    this.timestampLine2,
    this.latitude,
    this.longitude,
  });

  final String? capturedImagePath;
  final String? locationTitle;
  final String? coordinatesLine1;
  final String? coordinatesLine2;
  final String? timestampLine1;
  final String? timestampLine2;
  final double? latitude;
  final double? longitude;

  @override
  State<GalleryPreviewScreen> createState() => _GalleryPreviewScreenState();
}

class _GalleryPreviewScreenState extends State<GalleryPreviewScreen> {
  static const String _imagePathKey = 'capture_image_path';
  static const String _latitudeKey = 'capture_latitude';
  static const String _longitudeKey = 'capture_longitude';
  static const String _altitudeKey = 'capture_altitude';
  static const String _capturedAtKey = 'capture_captured_at';
  static const String _locationTitleKey = 'capture_location_title';

  final ImagePicker _imagePicker = ImagePicker();

  String? _capturedImagePath;
  String _locationTitle = 'Presidio, San Francisco, CA';
  String _coordinatesLine1 = '37.7989° N,';
  String _coordinatesLine2 = '122.4662° W';
  String _timestampLine1 = 'OCT 24, 2023 •';
  String _timestampLine2 = '08:42 AM';
  double? _latitude;
  double? _longitude;

  bool _isSavingToGallery = false;
  bool _isRetaking = false;
  DateTime _overlayDateTime = DateTime.now();

  @override
  void initState() {
    super.initState();
    _capturedImagePath = widget.capturedImagePath;
    _locationTitle = widget.locationTitle ?? _locationTitle;
    _coordinatesLine1 = widget.coordinatesLine1 ?? _coordinatesLine1;
    _coordinatesLine2 = widget.coordinatesLine2 ?? _coordinatesLine2;
    _timestampLine1 = widget.timestampLine1 ?? _timestampLine1;
    _timestampLine2 = widget.timestampLine2 ?? _timestampLine2;
    _latitude = widget.latitude;
    _longitude = widget.longitude;
    _loadInitialOverlayDateTime();
  }

  Future<void> _loadInitialOverlayDateTime() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? raw = prefs.getString(_capturedAtKey);
    final DateTime? parsed = raw == null ? null : DateTime.tryParse(raw);
    if (!mounted || parsed == null) {
      return;
    }
    setState(() {
      _overlayDateTime = parsed;
    });
  }

  Future<void> _pickOverlayDate() async {
    final DateTime initial = _overlayDateTime;
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null) {
      return;
    }
    final DateTime updated = DateTime(
      picked.year,
      picked.month,
      picked.day,
      initial.hour,
      initial.minute,
    );
    await _applyEditedOverlayDateTime(updated);
  }

  Future<void> _pickOverlayTime() async {
    final DateTime initial = _overlayDateTime;
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (picked == null) {
      return;
    }
    final DateTime updated = DateTime(
      initial.year,
      initial.month,
      initial.day,
      picked.hour,
      picked.minute,
    );
    await _applyEditedOverlayDateTime(updated);
  }

  Future<void> _applyEditedOverlayDateTime(DateTime value) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    if (!mounted) {
      return;
    }
    setState(() {
      _overlayDateTime = value;
      _timestampLine1 = _formatDate(value);
      _timestampLine2 = '${_formatTime(value)}\n${_utcOffsetLabel(value.timeZoneOffset)}';
    });
    await prefs.setString(_capturedAtKey, value.toIso8601String());
  }

  Future<void> _saveToGallery() async {
    final String? path = _capturedImagePath;
    if (path == null || !File(path).existsSync()) {
      _showSnack('No captured image to save');
      return;
    }

    setState(() {
      _isSavingToGallery = true;
    });

    String? overlayImagePath;
    try {
      try {
        overlayImagePath = await _buildOverlayImageForSave(path);
      } catch (_) {
        overlayImagePath = null;
      }

      final bool? success = await GallerySaver.saveImage(
        overlayImagePath ?? path,
        albumName: 'GeoCapture',
      );
      if (!mounted) {
        return;
      }
      _showSnack(
        success == true
            ? 'Image saved to mobile gallery'
            : 'Gallery save failed',
      );
    } catch (error) {
      if (!mounted) {
        return;
      }
      _showSnack('Gallery save failed: ${_friendlyError(error)}');
    } finally {
      if (overlayImagePath != null) {
        final File overlayFile = File(overlayImagePath);
        if (await overlayFile.exists()) {
          await overlayFile.delete();
        }
      }
      if (mounted) {
        setState(() {
          _isSavingToGallery = false;
        });
      }
    }
  }

  Future<String> _buildOverlayImageForSave(String sourcePath) async {
    final Uint8List bytes = await File(sourcePath).readAsBytes();
    final ui.Codec codec = await ui.instantiateImageCodec(bytes);
    final ui.FrameInfo frameInfo = await codec.getNextFrame();
    final ui.Image sourceImage = frameInfo.image;

    final double width = sourceImage.width.toDouble();
    final double height = sourceImage.height.toDouble();
    final Rect fullRect = Rect.fromLTWH(0, 0, width, height);

    final ui.PictureRecorder recorder = ui.PictureRecorder();
    final Canvas canvas = Canvas(recorder);
    canvas.drawImageRect(sourceImage, fullRect, fullRect, Paint());

    final double overlayHeight = height * 0.40;
    final double overlayTop = height - overlayHeight;
    final Rect overlayRect = Rect.fromLTWH(0, overlayTop, width, overlayHeight);
    canvas.drawRect(
      overlayRect,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(0, overlayTop),
          Offset(0, height),
          const <Color>[
            Color(0x0011151A),
            Color(0xC011151A),
            Color(0xEF10141D),
          ],
          const <double>[0, 0.33, 1],
        ),
    );

    final double outerPadding = width * 0.045;
    final double panelTop = overlayTop + (overlayHeight * 0.06);
    final double panelHeight = overlayHeight * 0.88;
    final RRect panel = RRect.fromRectAndRadius(
      Rect.fromLTWH(
        outerPadding,
        panelTop,
        width - (outerPadding * 2),
        panelHeight,
      ),
      Radius.circular(width * 0.028),
    );
    canvas.drawRRect(panel, Paint()..color = const Color(0x3A0E1623));
    canvas.drawRRect(
      panel,
      Paint()
        ..color = const Color(0x4AFFFFFF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = (width * 0.0022).clamp(1.2, 2.0).toDouble(),
    );

    final double labelSize = (width * 0.034).clamp(13.0, 24.0).toDouble();
    final double titleSize = (width * 0.065).clamp(21.0, 44.0).toDouble();
    final double valueSize = (width * 0.046).clamp(16.0, 32.0).toDouble();
    final double metaLabelSize = (width * 0.030).clamp(12.0, 20.0).toDouble();

    final double contentStartX = outerPadding + (width * 0.048);
    final double contentWidth = width - (contentStartX * 2);
    double currentY = panelTop + (overlayHeight * 0.08);

    final double headingHeight = _paintOverlayText(
      canvas: canvas,
      text: 'CURRENT LOCATION',
      offset: Offset(contentStartX, currentY),
      maxWidth: contentWidth,
      fontSize: labelSize,
      fontWeight: FontWeight.w700,
      color: const Color(0xFFD6DEE8),
      letterSpacing: 1.3,
      maxLines: 1,
    );
    currentY += headingHeight + (overlayHeight * 0.018);

    final double titleHeight = _paintOverlayText(
      canvas: canvas,
      text: _locationTitle,
      offset: Offset(contentStartX, currentY),
      maxWidth: contentWidth,
      fontSize: titleSize,
      fontWeight: FontWeight.w700,
      color: Colors.white,
      letterSpacing: 0.1,
      maxLines: 2,
      height: 1.08,
    );
    currentY += titleHeight + (overlayHeight * 0.030);

    final double boxGap = width * 0.028;
    final double boxWidth = (contentWidth - boxGap) / 2;
    final double boxHeight = overlayHeight * 0.30;
    final double maxBoxTop = (panelTop + panelHeight) - boxHeight - (overlayHeight * 0.06);
    final double boxTop = currentY > maxBoxTop ? maxBoxTop : currentY;

    final RRect leftBox = RRect.fromRectAndRadius(
      Rect.fromLTWH(contentStartX, boxTop, boxWidth, boxHeight),
      Radius.circular(width * 0.026),
    );
    final RRect rightBox = RRect.fromRectAndRadius(
      Rect.fromLTWH(
        contentStartX + boxWidth + boxGap,
        boxTop,
        boxWidth,
        boxHeight,
      ),
      Radius.circular(width * 0.026),
    );

    final Paint boxPaint = Paint()..color = const Color(0x2EFFFFFF);
    canvas.drawRRect(leftBox, boxPaint);
    canvas.drawRRect(rightBox, boxPaint);

    final double innerPadX = boxWidth * 0.09;
    final double innerPadY = boxHeight * 0.13;
    final double boxContentWidth = boxWidth - (innerPadX * 2);
    final double firstLineY = boxTop + innerPadY;

    _paintOverlayText(
      canvas: canvas,
      text: 'COORDINATES',
      offset: Offset(contentStartX + innerPadX, firstLineY),
      maxWidth: boxContentWidth,
      fontSize: metaLabelSize,
      fontWeight: FontWeight.w700,
      color: const Color(0xFFD7E2ED),
      letterSpacing: 1.15,
      maxLines: 1,
    );
    _paintOverlayText(
      canvas: canvas,
      text: '$_coordinatesLine1\n$_coordinatesLine2',
      offset: Offset(
        contentStartX + innerPadX,
        firstLineY + (metaLabelSize * 1.45),
      ),
      maxWidth: boxContentWidth,
      fontSize: valueSize,
      fontWeight: FontWeight.w600,
      color: Colors.white,
      letterSpacing: 0.2,
      maxLines: 2,
      height: 1.12,
    );

    final double rightX = contentStartX + boxWidth + boxGap + innerPadX;
    _paintOverlayText(
      canvas: canvas,
      text: 'TIMESTAMP',
      offset: Offset(rightX, firstLineY),
      maxWidth: boxContentWidth,
      fontSize: metaLabelSize,
      fontWeight: FontWeight.w700,
      color: const Color(0xFFD7E2ED),
      letterSpacing: 1.15,
      maxLines: 1,
    );
    _paintOverlayText(
      canvas: canvas,
      text: '$_timestampLine1\n$_timestampLine2',
      offset: Offset(rightX, firstLineY + (metaLabelSize * 1.45)),
      maxWidth: boxContentWidth,
      fontSize: valueSize,
      fontWeight: FontWeight.w600,
      color: Colors.white,
      letterSpacing: 0.2,
      maxLines: 3,
      height: 1.12,
    );

    final ui.Image outputImage = await recorder
        .endRecording()
        .toImage(sourceImage.width, sourceImage.height);
    final ByteData? pngData = await outputImage.toByteData(
      format: ui.ImageByteFormat.png,
    );
    if (pngData == null) {
      throw Exception('Failed to render overlay image');
    }

    final Directory tempDir = await getTemporaryDirectory();
    final String outputPath =
        '${tempDir.path}${Platform.pathSeparator}geocapture_overlay_${DateTime.now().millisecondsSinceEpoch}.png';
    final File outputFile = File(outputPath);
    await outputFile.writeAsBytes(
      pngData.buffer.asUint8List(),
      flush: true,
    );
    return outputFile.path;
  }

  double _paintOverlayText({
    required Canvas canvas,
    required String text,
    required Offset offset,
    required double maxWidth,
    required double fontSize,
    required FontWeight fontWeight,
    required Color color,
    required double letterSpacing,
    required int maxLines,
    double height = 1.22,
  }) {
    final TextPainter painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: fontSize,
          fontWeight: fontWeight,
          letterSpacing: letterSpacing,
          height: height,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: maxLines,
      ellipsis: '...',
    );
    painter.layout(maxWidth: maxWidth);
    painter.paint(canvas, offset);
    return painter.height;
  }

  Future<void> _retakePhoto() async {
    if (_isRetaking) {
      return;
    }

    setState(() {
      _isRetaking = true;
    });

    try {
      final XFile? photo = await _imagePicker.pickImage(
        source: ImageSource.camera,
        imageQuality: 95,
      );
      if (photo == null) {
        if (mounted) {
          _showSnack('Retake cancelled');
        }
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
        _locationTitle = locationTitle;
        _overlayDateTime = capturedAt;
        _coordinatesLine1 = _formatCoordinate(position.latitude, true);
        _coordinatesLine2 = _formatCoordinate(position.longitude, false);
        _timestampLine1 = _formatDate(capturedAt);
        _timestampLine2 =
            '${_formatTime(capturedAt)}\n${_utcOffsetLabel(capturedAt.timeZoneOffset)}';
      });

      _showSnack('New photo captured');
    } catch (error) {
      if (!mounted) {
        return;
      }
      _showSnack(_friendlyError(error));
    } finally {
      if (mounted) {
        setState(() {
          _isRetaking = false;
        });
      }
    }
  }

  Future<Position> _getAccuratePosition() async {
    final bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      throw Exception('Enable GPS first');
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      throw Exception('Location permission required');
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
      return places.isEmpty ? null : places.first;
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
    return File(sourcePath).copy(targetPath).then((File f) => f.path);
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
      if ((place?.name ?? '').trim().isNotEmpty) place!.name!.trim(),
      if ((place?.subLocality ?? '').trim().isNotEmpty)
        place!.subLocality!.trim(),
      if ((place?.locality ?? '').trim().isNotEmpty) place!.locality!.trim(),
      if ((place?.administrativeArea ?? '').trim().isNotEmpty)
        place!.administrativeArea!.trim(),
      if ((place?.country ?? '').trim().isNotEmpty) place!.country!.trim(),
    ].toSet().toList();

    if (parts.isEmpty) {
      return 'Lat ${latitude.toStringAsFixed(4)}, Lon ${longitude.toStringAsFixed(4)}';
    }
    return parts.join(', ');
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

  String _friendlyError(Object error) {
    final String message = error.toString().replaceFirst('Exception: ', '');
    return message.trim().isEmpty ? 'Operation failed' : message;
  }

  void _showSnack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color headerColor =
        isDark ? const Color(0xFFE1E8F6) : const Color(0xFF131B33);
    final Color accent = isDark ? const Color(0xFF8DACFF) : const Color(0xFF2656D9);
    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0F141D) : const Color(0xFFF0F2F6),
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
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: Icon(
                            Icons.arrow_back_rounded,
                            color: accent,
                            size: 34,
                          ),
                        ),
                      ),
                      const SizedBox(width: 20),
                      Text(
                        'Preview',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: headerColor,
                        ),
                      ),
                      const Spacer(),
                      InkWell(
                        borderRadius: BorderRadius.circular(24),
                        onTap: AppThemeController.toggleTheme,
                        child: Padding(
                          padding: EdgeInsets.all(3),
                          child: Icon(
                            isDark
                                ? Icons.light_mode_rounded
                                : Icons.dark_mode_rounded,
                            color: accent,
                            size: 24,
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
                          capturedImagePath: _capturedImagePath,
                          locationTitle: _locationTitle,
                          coordinatesLine1: _coordinatesLine1,
                          coordinatesLine2: _coordinatesLine2,
                          timestampLine1: _timestampLine1,
                          timestampLine2: _timestampLine2,
                        ),
                        const SizedBox(height: 12),
                        _DateTimeEditorCard(
                          dateText: _timestampLine1,
                          timeText: _timestampLine2.split('\n').first.trim(),
                          onEditDate: _pickOverlayDate,
                          onEditTime: _pickOverlayTime,
                        ),
                        const SizedBox(height: 20),
                        _PrimaryActionButton(
                          onTap: _saveToGallery,
                          isLoading: _isSavingToGallery,
                        ),
                        const SizedBox(height: 12),
                        _RetakeButton(
                          onTap: _retakePhoto,
                          isLoading: _isRetaking,
                        ),
                        if (_capturedImagePath != null &&
                            _latitude != null &&
                            _longitude != null) ...[
                          const SizedBox(height: 14),
                          _SavedImageLocationPanel(
                            locationTitle: _locationTitle,
                            coordinatesLine1: _coordinatesLine1,
                            coordinatesLine2: _coordinatesLine2,
                            timestampLine1: _timestampLine1,
                            timestampLine2: _timestampLine2,
                            latitude: _latitude!,
                            longitude: _longitude!,
                          ),
                        ],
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
                const Padding(
                  padding: EdgeInsets.fromLTRB(20, 0, 20, 10),
                  child: _MiniAdBanner(
                    title: 'New Ad Campaign',
                    subtitle: 'Run location-based promotions from settings',
                    ctaLabel: 'Explore',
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

class _DateTimeEditorCard extends StatelessWidget {
  const _DateTimeEditorCard({
    required this.dateText,
    required this.timeText,
    required this.onEditDate,
    required this.onEditTime,
  });

  final String dateText;
  final String timeText;
  final VoidCallback onEditDate;
  final VoidCallback onEditTime;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color labelColor =
        isDark ? const Color(0xFF9AA8C1) : const Color(0xFF6E7A8E);
    final Color valueColor =
        isDark ? const Color(0xFFE4EBFA) : const Color(0xFF1A2233);
    final Color cardColor =
        isDark ? const Color(0xFF1A212E) : const Color(0xFFF2F4F8);
    final Color borderColor =
        isDark ? const Color(0xFF2B3446) : const Color(0xFFE0E5EE);
    final Color actionColor =
        isDark ? const Color(0xFF8DACFF) : const Color(0xFF2C5ED8);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        children: [
          Expanded(
            child: _DateTimeEditTile(
              icon: Icons.calendar_month_rounded,
              label: 'DATE',
              value: dateText,
              labelColor: labelColor,
              valueColor: valueColor,
              actionColor: actionColor,
              onTap: onEditDate,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _DateTimeEditTile(
              icon: Icons.access_time_rounded,
              label: 'TIME',
              value: timeText,
              labelColor: labelColor,
              valueColor: valueColor,
              actionColor: actionColor,
              onTap: onEditTime,
            ),
          ),
        ],
      ),
    );
  }
}

class _DateTimeEditTile extends StatelessWidget {
  const _DateTimeEditTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.labelColor,
    required this.valueColor,
    required this.actionColor,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color labelColor;
  final Color valueColor;
  final Color actionColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        child: Row(
          children: [
            Icon(icon, size: 18, color: actionColor),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      color: labelColor,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.8,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: valueColor,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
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

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color headingColor =
        isDark ? const Color(0xFFE1E8F6) : const Color(0xFF131B33);
    final Color accent = isDark ? const Color(0xFF8DACFF) : const Color(0xFF2656D9);
    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0F141D) : const Color(0xFFF0F2F6),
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
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: Icon(
                            Icons.arrow_back_rounded,
                            color: accent,
                            size: 30,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        'Settings',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: headingColor,
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
                  child: Container(
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF1A212E) : const Color(0xFFF2F3F5),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: isDark
                            ? const Color(0xFF2B3444)
                            : const Color(0xFFE7E9EE),
                      ),
                    ),
                    child: Column(
                      children: [
                        _SettingsRow(
                          icon: Icons.help_rounded,
                          title: 'Help Center',
                          trailingIcon: Icons.open_in_new_rounded,
                          trailingExternalBox: true,
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => const HelpCenterScreen(),
                              ),
                            );
                          },
                        ),
                        Divider(
                          height: 1,
                          color: isDark
                              ? const Color(0xFF303A4A)
                              : const Color(0xFFE2E5EA),
                        ),
                        _SettingsRow(
                          icon: Icons.privacy_tip_rounded,
                          title: 'Privacy Policy',
                          trailingIcon: Icons.chevron_right_rounded,
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => const PrivacyPolicyScreen(),
                              ),
                            );
                          },
                        ),
                        Divider(
                          height: 1,
                          color: isDark
                              ? const Color(0xFF303A4A)
                              : const Color(0xFFE2E5EA),
                        ),
                        _SettingsRow(
                          icon: Icons.campaign_rounded,
                          title: 'Advertise With Us',
                          trailingIcon: Icons.chevron_right_rounded,
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => const AdvertiseWithUsScreen(),
                              ),
                            );
                          },
                        ),
                        Divider(
                          height: 1,
                          color: isDark
                              ? const Color(0xFF303A4A)
                              : const Color(0xFFE2E5EA),
                        ),
                        const _SettingsRow(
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
                const Padding(
                  padding: EdgeInsets.fromLTRB(18, 0, 18, 10),
                  child: _MiniAdBanner(
                    title: 'Grow With Geo Capture',
                    subtitle: 'Promote events, products and services',
                    ctaLabel: 'Start Now',
                  ),
                ),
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
    this.onTap,
  });

  final IconData icon;
  final String title;
  final IconData? trailingIcon;
  final String? trailingText;
  final bool muted;
  final bool trailingExternalBox;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color textColor =
        muted
            ? (isDark ? const Color(0xFF6E7787) : const Color(0xFFA8ADB5))
            : (isDark ? const Color(0xFFDEE5F2) : const Color(0xFF4D525A));
    final Color trailingColor =
        muted
            ? (isDark ? const Color(0xFF7E8797) : const Color(0xFFB3B9C2))
            : (isDark ? const Color(0xFF96A0B2) : const Color(0xFFA4AAB3));
    final Color iconBackgroundColor =
        muted
            ? (isDark ? const Color(0xFF4B5566) : const Color(0xFFD2D7DE))
            : (isDark ? const Color(0xFF5E697A) : const Color(0xFF666B73));

    return InkWell(
      onTap: onTap,
      child: Padding(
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
                        border: Border.all(
                          color: isDark
                              ? const Color(0xFF556174)
                              : const Color(0xFFD2D6DD),
                        ),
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
      ),
    );
  }
}

class HelpCenterScreen extends StatelessWidget {
  const HelpCenterScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color pageBg = isDark ? const Color(0xFF0F141D) : const Color(0xFFF0F2F6);
    final Color cardBg = isDark ? const Color(0xFF1A212E) : const Color(0xFFF6F7FA);
    final Color heading = isDark ? const Color(0xFFE1E8F6) : const Color(0xFF131B33);
    final Color text = isDark ? const Color(0xFFB9C4D8) : const Color(0xFF4F5663);
    final Color accent = isDark ? const Color(0xFF8DACFF) : const Color(0xFF2656D9);
    final Color border = isDark ? const Color(0xFF2D3645) : const Color(0xFFE2E6ED);

    return Scaffold(
      backgroundColor: pageBg,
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
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: Icon(
                            Icons.arrow_back_rounded,
                            color: accent,
                            size: 30,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        'Help Center',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: heading,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(18, 8, 18, 20),
                    child: Column(
                      children: [
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
                          decoration: BoxDecoration(
                            color: cardBg,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: border),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'How can we help you?',
                                style: TextStyle(
                                  color: heading,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 16,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'This is a  help page for support .',
                                style: TextStyle(
                                  color: text,
                                  fontWeight: FontWeight.w500,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                          decoration: BoxDecoration(
                            color: cardBg,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: border),
                          ),
                          child: Column(
                            children: [
                              _HelpItem(
                                icon: Icons.my_location_rounded,
                                title: 'Location not updating',
                                subtitle:
                                    'Allow GPS permission and keep device location ON.',
                              ),
                              Divider(height: 18, color: border),
                              _HelpItem(
                                icon: Icons.photo_camera_front_rounded,
                                title: 'Camera issue',
                                subtitle:
                                    'Check camera permission and restart capture once.',
                              ),
                              Divider(height: 18, color: border),
                              _HelpItem(
                                icon: Icons.download_done_rounded,
                                title: 'Image save problem',
                                subtitle:
                                    'Ensure storage/media permission is granted.',
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                          decoration: BoxDecoration(
                            color: cardBg,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: border),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 38,
                                height: 38,
                                decoration: BoxDecoration(
                                  color: accent.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Icon(
                                  Icons.support_agent_rounded,
                                  color: accent,
                                  size: 21,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Contact Support',
                                      style: TextStyle(
                                        color: heading,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 14,
                                      ),
                                    ),
                                    Text(
                                      'support@geocapture.app',
                                      style: TextStyle(
                                        color: text,
                                        fontWeight: FontWeight.w500,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HelpItem extends StatelessWidget {
  const _HelpItem({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color heading = isDark ? const Color(0xFFE1E8F6) : const Color(0xFF131B33);
    final Color text = isDark ? const Color(0xFFB9C4D8) : const Color(0xFF5A6372);
    final Color accent = isDark ? const Color(0xFF8DACFF) : const Color(0xFF2656D9);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(icon, color: accent, size: 18),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  color: heading,
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: TextStyle(
                  color: text,
                  fontWeight: FontWeight.w500,
                  fontSize: 12,
                  height: 1.3,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color pageBg = isDark ? const Color(0xFF0F141D) : const Color(0xFFF0F2F6);
    final Color cardBg = isDark ? const Color(0xFF1A212E) : const Color(0xFFF6F7FA);
    final Color heading = isDark ? const Color(0xFFE1E8F6) : const Color(0xFF131B33);
    final Color text = isDark ? const Color(0xFFB9C4D8) : const Color(0xFF4F5663);
    final Color accent = isDark ? const Color(0xFF8DACFF) : const Color(0xFF2656D9);

    return Scaffold(
      backgroundColor: pageBg,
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
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: Icon(
                            Icons.arrow_back_rounded,
                            color: accent,
                            size: 30,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        'Privacy Policy',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: heading,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(18, 8, 18, 20),
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
                      decoration: BoxDecoration(
                        color: cardBg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isDark
                              ? const Color(0xFF2D3645)
                              : const Color(0xFFE3E7EF),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _policySection(
                            heading: '1. Information We Collect',
                            body:
                                'We collect location data, captured photos, and basic usage information only to provide geo-tagging and run tracking features inside the app.',
                            headingColor: heading,
                            textColor: text,
                          ),
                          _policySection(
                            heading: '2. How We Use Data',
                            body:
                                'Your location and image metadata are used to show coordinates, timestamp, and map preview in your app experience. Data is not sold to third parties.',
                            headingColor: heading,
                            textColor: text,
                          ),
                          _policySection(
                            heading: '3. Storage & Security',
                            body:
                                'Captured records are stored locally on your device and app storage. You can remove saved data at any time by deleting captures.',
                            headingColor: heading,
                            textColor: text,
                          ),
                          _policySection(
                            heading: '4. Permissions',
                            body:
                                'Camera permission is needed to capture photos. Location permission is required for accurate tagging and route features.',
                            headingColor: heading,
                            textColor: text,
                          ),
                          _policySection(
                            heading: '5. Contact',
                            body:
                                'For privacy questions, contact: support@geocapture.app',
                            headingColor: heading,
                            textColor: text,
                            last: true,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _policySection({
    required String heading,
    required String body,
    required Color headingColor,
    required Color textColor,
    bool last = false,
  }) {
    return Padding(
      padding: EdgeInsets.only(bottom: last ? 0 : 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            heading,
            style: TextStyle(
              color: headingColor,
              fontWeight: FontWeight.w700,
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            body,
            style: TextStyle(
              color: textColor,
              fontSize: 13,
              height: 1.42,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class AdvertiseWithUsScreen extends StatefulWidget {
  const AdvertiseWithUsScreen({super.key});

  @override
  State<AdvertiseWithUsScreen> createState() => _AdvertiseWithUsScreenState();
}

class _AdvertiseWithUsScreenState extends State<AdvertiseWithUsScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  final TextEditingController _fullNameController = TextEditingController();
  final TextEditingController _companyNameController = TextEditingController();
  final TextEditingController _mobileController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _cityController = TextEditingController();
  final TextEditingController _websiteController = TextEditingController();
  final TextEditingController _startDateController = TextEditingController();
  final TextEditingController _endDateController = TextEditingController();
  final TextEditingController _budgetController = TextEditingController();
  final TextEditingController _notesController = TextEditingController();

  String _selectedAdType = 'In-App Banner';
  String _selectedAudience = 'All App Users';
  bool _agreeToContact = true;

  @override
  void dispose() {
    _fullNameController.dispose();
    _companyNameController.dispose();
    _mobileController.dispose();
    _emailController.dispose();
    _cityController.dispose();
    _websiteController.dispose();
    _startDateController.dispose();
    _endDateController.dispose();
    _budgetController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _pickDate(TextEditingController controller) async {
    final DateTime now = DateTime.now();
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: now,
      lastDate: DateTime(now.year + 3),
    );
    if (picked == null) {
      return;
    }
    controller.text =
        '${picked.day.toString().padLeft(2, '0')}-${picked.month.toString().padLeft(2, '0')}-${picked.year}';
  }

  bool _isValidEmail(String value) {
    return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value);
  }

  void _submitAdvertiseForm() {
    if (!_formKey.currentState!.validate()) {
      return;
    }
    if (!_agreeToContact) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please allow contact permission checkbox')),
      );
      return;
    }

    FocusScope.of(context).unfocus();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Details submitted. Team will contact you soon.')),
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color headingColor =
        isDark ? const Color(0xFFE1E8F6) : const Color(0xFF131B33);
    final Color bodyText = isDark ? const Color(0xFFA6B3C9) : const Color(0xFF667085);
    final Color accent = isDark ? const Color(0xFF8DACFF) : const Color(0xFF2656D9);

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0F141D) : const Color(0xFFF0F2F6),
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
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: Icon(
                            Icons.arrow_back_rounded,
                            color: accent,
                            size: 30,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        'Advertise With Us',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: headingColor,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF1A212E) : const Color(0xFFF6F7FA),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isDark
                              ? const Color(0xFF2D3645)
                              : const Color(0xFFE2E6ED),
                        ),
                      ),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Share your brand details and campaign requirement. Our team will connect with the best ad plan.',
                              style: TextStyle(
                                color: bodyText,
                                fontWeight: FontWeight.w500,
                                fontSize: 13,
                                height: 1.3,
                              ),
                            ),
                            const SizedBox(height: 12),
                            _RunMateInputField(
                              label: 'Full Name',
                              hint: 'Ex. Rishi Prajapati',
                              controller: _fullNameController,
                              validator: (String? value) {
                                if ((value ?? '').trim().isEmpty) {
                                  return 'Full name is required';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 12),
                            _RunMateInputField(
                              label: 'Company / Brand Name',
                              hint: 'Ex. FastFit Nutrition',
                              controller: _companyNameController,
                              validator: (String? value) {
                                if ((value ?? '').trim().isEmpty) {
                                  return 'Company name is required';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 12),
                            _RunMateInputField(
                              label: 'Mobile Number',
                              hint: 'Ex. 9876543210',
                              controller: _mobileController,
                              keyboardType: TextInputType.phone,
                              validator: (String? value) {
                                final String cleaned = (value ?? '')
                                    .trim()
                                    .replaceAll(RegExp(r'\s+'), '');
                                if (cleaned.length < 10) {
                                  return 'Enter valid mobile number';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 12),
                            _RunMateInputField(
                              label: 'Email Address',
                              hint: 'Ex. contact@brand.com',
                              controller: _emailController,
                              keyboardType: TextInputType.emailAddress,
                              validator: (String? value) {
                                final String email = (value ?? '').trim();
                                if (email.isEmpty || !_isValidEmail(email)) {
                                  return 'Enter valid email address';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 12),
                            _RunMateInputField(
                              label: 'City / Target Market',
                              hint: 'Ex. Ahmedabad, Gujarat',
                              controller: _cityController,
                              validator: (String? value) {
                                if ((value ?? '').trim().isEmpty) {
                                  return 'City is required';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 12),
                            _RunMateInputField(
                              label: 'Website (Optional)',
                              hint: 'Ex. https://yourbrand.com',
                              controller: _websiteController,
                              keyboardType: TextInputType.url,
                            ),
                            const SizedBox(height: 12),
                            _RunMateDropdownField(
                              label: 'Ad Type',
                              value: _selectedAdType,
                              items: const <String>[
                                'In-App Banner',
                                'Featured Listing',
                                'Full Screen Interstitial',
                                'Sponsored Notification',
                              ],
                              onChanged: (String? value) {
                                if (value == null) {
                                  return;
                                }
                                setState(() {
                                  _selectedAdType = value;
                                });
                              },
                            ),
                            const SizedBox(height: 12),
                            _RunMateDropdownField(
                              label: 'Target Audience',
                              value: _selectedAudience,
                              items: const <String>[
                                'All App Users',
                                'Runners Only',
                                'Cycling Community',
                                'Location Based Users',
                              ],
                              onChanged: (String? value) {
                                if (value == null) {
                                  return;
                                }
                                setState(() {
                                  _selectedAudience = value;
                                });
                              },
                            ),
                            const SizedBox(height: 12),
                            _RunMateInputField(
                              label: 'Campaign Start Date',
                              hint: 'Select date',
                              controller: _startDateController,
                              readOnly: true,
                              onTap: () => _pickDate(_startDateController),
                              suffixIcon: Icons.calendar_today_rounded,
                              validator: (String? value) {
                                if ((value ?? '').trim().isEmpty) {
                                  return 'Start date is required';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 12),
                            _RunMateInputField(
                              label: 'Campaign End Date',
                              hint: 'Select date',
                              controller: _endDateController,
                              readOnly: true,
                              onTap: () => _pickDate(_endDateController),
                              suffixIcon: Icons.event_available_rounded,
                              validator: (String? value) {
                                if ((value ?? '').trim().isEmpty) {
                                  return 'End date is required';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 12),
                            _RunMateInputField(
                              label: 'Budget (INR)',
                              hint: 'Ex. 25000',
                              controller: _budgetController,
                              keyboardType:
                                  const TextInputType.numberWithOptions(decimal: true),
                              validator: (String? value) {
                                final double? budget = double.tryParse(
                                  (value ?? '').trim(),
                                );
                                if (budget == null || budget <= 0) {
                                  return 'Enter valid budget';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 12),
                            _RunMateInputField(
                              label: 'Campaign Notes',
                              hint: 'Ex. Want top banner for 10 days',
                              controller: _notesController,
                              maxLines: 3,
                            ),
                            const SizedBox(height: 8),
                            Container(
                              decoration: BoxDecoration(
                                color: isDark
                                    ? const Color(0xFF202838)
                                    : const Color(0xFFECEFF6),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: isDark
                                      ? const Color(0xFF334055)
                                      : const Color(0xFFD9DEE8),
                                ),
                              ),
                              child: SwitchListTile(
                                value: _agreeToContact,
                                onChanged: (bool value) {
                                  setState(() {
                                    _agreeToContact = value;
                                  });
                                },
                                activeColor: const Color(0xFF2C5ED8),
                                title: Text(
                                  'Allow team to contact for advertisement details',
                                  style: TextStyle(
                                    color: isDark
                                        ? const Color(0xFFDEE5F2)
                                        : const Color(0xFF2B3139),
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13,
                                  ),
                                ),
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),
                            SizedBox(
                              width: double.infinity,
                              height: 54,
                              child: ElevatedButton.icon(
                                onPressed: _submitAdvertiseForm,
                                icon: const Icon(Icons.campaign_rounded),
                                label: const Text(
                                  'Submit Details',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF2D60D8),
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class AddRunMateFormScreen extends StatefulWidget {
  const AddRunMateFormScreen({super.key});

  @override
  State<AddRunMateFormScreen> createState() => _AddRunMateFormScreenState();
}

class _AddRunMateFormScreenState extends State<AddRunMateFormScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _promotionTitleController =
      TextEditingController();
  final TextEditingController _promotedForController = TextEditingController();
  final TextEditingController _offerCodeController = TextEditingController();
  final TextEditingController _discountController = TextEditingController();
  final TextEditingController _budgetController = TextEditingController();
  final TextEditingController _startDateController = TextEditingController();
  final TextEditingController _endDateController = TextEditingController();
  final TextEditingController _launchTimeController = TextEditingController();
  final TextEditingController _targetAreaController = TextEditingController();
  final TextEditingController _notesController = TextEditingController();

  String _selectedPromotionType = 'Run Event Promotion';
  String _selectedAudience = 'All Users';
  String _selectedChannel = 'In-App Banner';
  bool _publishNow = true;
  bool _sendPushAlert = true;

  @override
  void dispose() {
    _promotionTitleController.dispose();
    _promotedForController.dispose();
    _offerCodeController.dispose();
    _discountController.dispose();
    _budgetController.dispose();
    _startDateController.dispose();
    _endDateController.dispose();
    _launchTimeController.dispose();
    _targetAreaController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _pickDate(TextEditingController controller) async {
    final DateTime now = DateTime.now();
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: now,
      lastDate: DateTime(now.year + 2),
    );
    if (picked == null) {
      return;
    }
    controller.text =
        '${picked.day.toString().padLeft(2, '0')}-${picked.month.toString().padLeft(2, '0')}-${picked.year}';
  }

  Future<void> _pickLaunchTime() async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
    );
    if (picked == null) {
      return;
    }
    final int hour = picked.hourOfPeriod == 0 ? 12 : picked.hourOfPeriod;
    final String minute = picked.minute.toString().padLeft(2, '0');
    final String period = picked.period == DayPeriod.am ? 'AM' : 'PM';
    _launchTimeController.text =
        '${hour.toString().padLeft(2, '0')}:$minute $period';
  }

  void _submitRunMateForm() {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    FocusScope.of(context).unfocus();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Promotion created successfully')),
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color headingColor =
        isDark ? const Color(0xFFE1E8F6) : const Color(0xFF131B33);
    final Color bodyText = isDark ? const Color(0xFFA6B3C9) : const Color(0xFF667085);
    final Color accent = isDark ? const Color(0xFF8DACFF) : const Color(0xFF2656D9);
    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0F141D) : const Color(0xFFF0F2F6),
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
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: Icon(
                            Icons.arrow_back_rounded,
                            color: accent,
                            size: 30,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        'Add Promotion',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: headingColor,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF1A212E) : const Color(0xFFF6F7FA),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isDark
                              ? const Color(0xFF2D3645)
                              : const Color(0xFFE2E6ED),
                        ),
                      ),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Create a promotion campaign for the app and publish it to users.',
                              style: TextStyle(
                                color: bodyText,
                                fontWeight: FontWeight.w500,
                                fontSize: 13,
                                height: 1.3,
                              ),
                            ),
                            const SizedBox(height: 12),
                            _RunMateInputField(
                              label: 'Promotion Title',
                              hint: 'Ex. Summer Run Challenge Offer',
                              controller: _promotionTitleController,
                              validator: (String? value) {
                                if (value == null || value.trim().isEmpty) {
                                  return 'Promotion title is required';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 12),
                            _RunMateInputField(
                              label: 'Promoted For',
                              hint: 'Ex. 5K Run Registration',
                              controller: _promotedForController,
                              validator: (String? value) {
                                if ((value ?? '').trim().isEmpty) {
                                  return 'Promoted item is required';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: _RunMateDropdownField(
                                    label: 'Promotion Type',
                                    value: _selectedPromotionType,
                                    items: const <String>[
                                      'Run Event Promotion',
                                      'Referral Promotion',
                                      'Banner Promotion',
                                      'Discount Campaign',
                                    ],
                                    onChanged: (String? value) {
                                      if (value == null) {
                                        return;
                                      }
                                      setState(() {
                                        _selectedPromotionType = value;
                                      });
                                    },
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: _RunMateDropdownField(
                                    label: 'Channel',
                                    value: _selectedChannel,
                                    items: const <String>[
                                      'In-App Banner',
                                      'Push Notification',
                                      'WhatsApp',
                                      'Instagram',
                                    ],
                                    onChanged: (String? value) {
                                      if (value == null) {
                                        return;
                                      }
                                      setState(() {
                                        _selectedChannel = value;
                                      });
                                    },
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            _RunMateInputField(
                              label: 'Target Area / City',
                              hint: 'Ex. Ahmedabad, Gujarat',
                              controller: _targetAreaController,
                              validator: (String? value) {
                                if ((value ?? '').trim().isEmpty) {
                                  return 'Target area is required';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: _RunMateInputField(
                                    label: 'Start Date',
                                    hint: 'Select date',
                                    controller: _startDateController,
                                    readOnly: true,
                                    onTap: () => _pickDate(_startDateController),
                                    suffixIcon: Icons.calendar_today_rounded,
                                    validator: (String? value) {
                                      if ((value ?? '').trim().isEmpty) {
                                        return 'Required';
                                      }
                                      return null;
                                    },
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: _RunMateInputField(
                                    label: 'End Date',
                                    hint: 'Select date',
                                    controller: _endDateController,
                                    readOnly: true,
                                    onTap: () => _pickDate(_endDateController),
                                    suffixIcon: Icons.event_available_rounded,
                                    validator: (String? value) {
                                      if ((value ?? '').trim().isEmpty) {
                                        return 'Required';
                                      }
                                      return null;
                                    },
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: _RunMateInputField(
                                    label: 'Launch Time',
                                    hint: 'Select time',
                                    controller: _launchTimeController,
                                    readOnly: true,
                                    onTap: _pickLaunchTime,
                                    suffixIcon: Icons.access_time_rounded,
                                    validator: (String? value) {
                                      if ((value ?? '').trim().isEmpty) {
                                        return 'Required';
                                      }
                                      return null;
                                    },
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: _RunMateInputField(
                                    label: 'Budget (INR)',
                                    hint: 'Ex. 10000',
                                    controller: _budgetController,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                          decimal: true,
                                        ),
                                    validator: (String? value) {
                                      final double? budget = double.tryParse(
                                        (value ?? '').trim(),
                                      );
                                      if (budget == null || budget <= 0) {
                                        return 'Valid budget';
                                      }
                                      return null;
                                    },
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: _RunMateInputField(
                                    label: 'Discount (%)',
                                    hint: 'Ex. 20',
                                    controller: _discountController,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                          decimal: true,
                                        ),
                                    validator: (String? value) {
                                      final double? discount = double.tryParse(
                                        (value ?? '').trim(),
                                      );
                                      if (discount == null ||
                                          discount <= 0 ||
                                          discount > 100) {
                                        return '1-100 only';
                                      }
                                      return null;
                                    },
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            _RunMateInputField(
                              label: 'Promo Code',
                              hint: 'Ex. RUN20',
                              controller: _offerCodeController,
                              validator: (String? value) {
                                if ((value ?? '').trim().isEmpty) {
                                  return 'Promo code required';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 12),
                            _RunMateDropdownField(
                              label: 'Target Audience',
                              value: _selectedAudience,
                              items: const <String>[
                                'All Users',
                                'New Users',
                                'City Wise Users',
                                'Intermediate',
                                'Advanced',
                              ],
                              onChanged: (String? value) {
                                if (value == null) {
                                  return;
                                }
                                setState(() {
                                  _selectedAudience = value;
                                });
                              },
                            ),
                            const SizedBox(height: 12),
                            _RunMateInputField(
                              label: 'Promotion Notes',
                              hint: 'Ex. Highlight banner for first 3 days',
                              controller: _notesController,
                              maxLines: 3,
                            ),
                            const SizedBox(height: 8),
                            Container(
                              decoration: BoxDecoration(
                                color: const Color(0xFFECEFF6),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: SwitchListTile(
                                value: _publishNow,
                                onChanged: (bool value) {
                                  setState(() {
                                    _publishNow = value;
                                  });
                                },
                                activeColor: const Color(0xFF2C5ED8),
                                title: const Text(
                                  'Publish promotion immediately',
                                  style: TextStyle(
                                    color: Color(0xFF2B3139),
                                    fontWeight: FontWeight.w600,
                                    fontSize: 14,
                                  ),
                                ),
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Container(
                              decoration: BoxDecoration(
                                color: const Color(0xFFECEFF6),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: SwitchListTile(
                                value: _sendPushAlert,
                                onChanged: (bool value) {
                                  setState(() {
                                    _sendPushAlert = value;
                                  });
                                },
                                activeColor: const Color(0xFF2C5ED8),
                                title: const Text(
                                  'Send push alert to target audience',
                                  style: TextStyle(
                                    color: Color(0xFF2B3139),
                                    fontWeight: FontWeight.w600,
                                    fontSize: 14,
                                  ),
                                ),
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),
                            SizedBox(
                              width: double.infinity,
                              height: 54,
                              child: ElevatedButton.icon(
                                onPressed: _submitRunMateForm,
                                icon: const Icon(Icons.campaign_rounded),
                                label: const Text(
                                  'Save Promotion',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF2D60D8),
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RunMateInputField extends StatelessWidget {
  const _RunMateInputField({
    required this.label,
    required this.hint,
    required this.controller,
    this.validator,
    this.keyboardType,
    this.maxLines = 1,
    this.readOnly = false,
    this.onTap,
    this.suffixIcon,
  });

  final String label;
  final String hint;
  final TextEditingController controller;
  final String? Function(String?)? validator;
  final TextInputType? keyboardType;
  final int maxLines;
  final bool readOnly;
  final VoidCallback? onTap;
  final IconData? suffixIcon;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color labelColor =
        isDark ? const Color(0xFFAEBAD0) : const Color(0xFF596171);
    final Color inputTextColor =
        isDark ? const Color(0xFFE3E9F5) : const Color(0xFF1E2530);
    final Color fillColor =
        isDark ? const Color(0xFF202838) : const Color(0xFFECEFF6);
    final Color borderColor =
        isDark ? const Color(0xFF334055) : const Color(0xFFD9DEE8);
    final Color hintColor =
        isDark ? const Color(0xFF8E99AE) : const Color(0xFF8B93A1);
    final Color focusColor =
        isDark ? const Color(0xFF8DACFF) : const Color(0xFF2C5ED8);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: labelColor,
            fontSize: 12,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: 6),
        TextFormField(
          controller: controller,
          validator: validator,
          keyboardType: keyboardType,
          maxLines: maxLines,
          readOnly: readOnly,
          onTap: onTap,
          style: TextStyle(
            fontSize: 14,
            color: inputTextColor,
            fontWeight: FontWeight.w500,
          ),
          decoration: InputDecoration(
            hintText: hint,
            filled: true,
            fillColor: fillColor,
            hintStyle: TextStyle(
              color: hintColor,
              fontSize: 13,
            ),
            suffixIcon: suffixIcon == null
                ? null
                : Icon(
                    suffixIcon,
                    size: 18,
                    color: isDark
                        ? const Color(0xFFA6B1C6)
                        : const Color(0xFF6B7280),
                  ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: borderColor),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: borderColor),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: focusColor, width: 1.2),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: Color(0xFFD24747), width: 1.1),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: Color(0xFFD24747), width: 1.1),
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 12,
            ),
          ),
        ),
      ],
    );
  }
}

class _RunMateDropdownField extends StatelessWidget {
  const _RunMateDropdownField({
    required this.label,
    required this.value,
    required this.items,
    required this.onChanged,
  });

  final String label;
  final String value;
  final List<String> items;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color labelColor =
        isDark ? const Color(0xFFAEBAD0) : const Color(0xFF596171);
    final Color fillColor =
        isDark ? const Color(0xFF202838) : const Color(0xFFECEFF6);
    final Color borderColor =
        isDark ? const Color(0xFF334055) : const Color(0xFFD9DEE8);
    final Color focusColor =
        isDark ? const Color(0xFF8DACFF) : const Color(0xFF2C5ED8);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: labelColor,
            fontSize: 12,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: 6),
        DropdownButtonFormField<String>(
          initialValue: value,
          isExpanded: true,
          items: items
              .map(
                (String item) => DropdownMenuItem<String>(
                  value: item,
                  child: Text(
                    item,
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                  ),
                ),
              )
              .toList(),
          onChanged: onChanged,
          decoration: InputDecoration(
            filled: true,
            fillColor: fillColor,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: borderColor),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: borderColor),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: focusColor, width: 1.2),
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 10,
            ),
          ),
          style: TextStyle(
            fontSize: 14,
            color: isDark ? const Color(0xFFE3E9F5) : const Color(0xFF1E2530),
            fontWeight: FontWeight.w600,
          ),
          iconEnabledColor:
              isDark ? const Color(0xFFA9B4CA) : const Color(0xFF586173),
          dropdownColor:
              isDark ? const Color(0xFF1B2231) : const Color(0xFFF1F4FA),
        ),
      ],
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
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    return SizedBox(
      height: 520,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(28),
              border: Border.all(
                color: isDark ? const Color(0xFF343E50) : const Color(0xFFDEE1E7),
                width: 2,
              ),
              color: isDark ? const Color(0xFF1A212E) : const Color(0xFFFAFAFC),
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
                    const Positioned.fill(child: _PreviewDefaultImage()),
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
                color: isDark ? const Color(0xFF2B3447) : const Color(0xFFDDE1F5),
                borderRadius: BorderRadius.circular(999),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x14000000),
                    blurRadius: 12,
                    offset: Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'HD SIGNAL',
                    style: TextStyle(
                      color: isDark
                          ? const Color(0xFFD3DBEA)
                          : const Color(0xFF4A516A),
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

class _PreviewDefaultImage extends StatelessWidget {
  const _PreviewDefaultImage();

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    return Image.network(
      'https://images.unsplash.com/photo-1544717305-2782549b5136?auto=format&fit=crop&w=900&q=80',
      fit: BoxFit.cover,
      errorBuilder: (BuildContext context, Object error, StackTrace? stackTrace) {
        return Container(
          color: isDark ? const Color(0xFF253044) : const Color(0xFFDCE1EA),
          alignment: Alignment.center,
          child: Text(
            'Preview Image',
            style: TextStyle(
              color: isDark ? const Color(0xFFC8D2E7) : const Color(0xFF4B5566),
              fontSize: 20,
              fontWeight: FontWeight.w700,
            ),
          ),
        );
      },
      loadingBuilder: (
        BuildContext context,
        Widget child,
        ImageChunkEvent? loadingProgress,
      ) {
        if (loadingProgress == null) {
          return child;
        }
        return Container(
          color: isDark ? const Color(0xFF253044) : const Color(0xFFDCE1EA),
          alignment: Alignment.center,
          child: CircularProgressIndicator(
            color: isDark ? const Color(0xFF8FB3FF) : const Color(0xFF5B6C8F),
            strokeWidth: 2.2,
          ),
        );
      },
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

class _SavedImageLocationPanel extends StatelessWidget {
  const _SavedImageLocationPanel({
    required this.locationTitle,
    required this.coordinatesLine1,
    required this.coordinatesLine2,
    required this.timestampLine1,
    required this.timestampLine2,
    required this.latitude,
    required this.longitude,
  });

  final String locationTitle;
  final String coordinatesLine1;
  final String coordinatesLine2;
  final String timestampLine1;
  final String timestampLine2;
  final double latitude;
  final double longitude;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1A212E) : const Color(0xFFE7EAF0),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'SAVED IMAGE LOCATION',
            style: TextStyle(
              color: isDark ? const Color(0xFFA3AFC4) : const Color(0xFF7D8492),
              fontWeight: FontWeight.w700,
              fontSize: 10,
              letterSpacing: 1,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            locationTitle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: isDark ? const Color(0xFFE1E8F6) : const Color(0xFF2E323A),
              fontWeight: FontWeight.w700,
              fontSize: 14,
              height: 1.2,
            ),
          ),
          const SizedBox(height: 10),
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
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(
              height: 130,
              child: _ExactLocationMap(
                latitude: latitude,
                longitude: longitude,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PrimaryActionButton extends StatelessWidget {
  const _PrimaryActionButton({
    required this.onTap,
    this.isLoading = false,
  });

  final VoidCallback onTap;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    return InkWell(
      onTap: isLoading ? null : onTap,
      borderRadius: BorderRadius.circular(28),
      child: Container(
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
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (isLoading)
              const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2.2,
                  color: Colors.white,
                ),
              )
            else
              const Icon(
                Icons.cloud_upload_rounded,
                color: Colors.white,
                size: 24,
              ),
            const SizedBox(width: 10),
            Text(
              isLoading ? 'Saving...' : 'Save to Gallery',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RetakeButton extends StatelessWidget {
  const _RetakeButton({
    required this.onTap,
    this.isLoading = false,
  });

  final VoidCallback onTap;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    return InkWell(
      onTap: isLoading ? null : onTap,
      borderRadius: BorderRadius.circular(28),
      child: Container(
        width: double.infinity,
        height: 62,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          border: Border.all(
            color: isDark ? const Color(0xFF3A4558) : const Color(0xFFD1D6DD),
            width: 4,
          ),
          color: isDark ? const Color(0xFF1D2533) : const Color(0xFFF3F4F7),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (isLoading)
              const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2.1,
                  color: Color(0xFF222A32),
                ),
              )
            else
              Icon(
                Icons.replay_rounded,
                color: isDark ? Color(0xFFD6DEEC) : Color(0xFF222A32),
                size: 24,
              ),
            const SizedBox(width: 8),
            Text(
              isLoading ? 'Retaking...' : 'Retake Photo',
              style: TextStyle(
                color: isDark ? const Color(0xFFD6DEEC) : const Color(0xFF222A32),
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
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
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      height: 140,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1A212E) : const Color(0xFFE6E9EE),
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
              color: isDark ? const Color(0xFF263248) : const Color(0xFFEFF2F7),
              border: Border.all(
                color: isDark ? const Color(0xFF38465F) : const Color(0xFFD7DBE3),
                width: 2,
              ),
            ),
            child: Icon(
              icon,
              color: isDark ? const Color(0xFF8FB3FF) : const Color(0xFF2F64DE),
              size: 16,
            ),
          ),
          const Spacer(),
          Text(
            label,
            style: TextStyle(
              color: isDark ? const Color(0xFFA8B4C9) : const Color(0xFF5C636C),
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
                  style: TextStyle(
                    color: isDark
                        ? const Color(0xFFE1E8F6)
                        : const Color(0xFF1D252D),
                    fontWeight: FontWeight.w600,
                    fontSize: 18,
                  ),
                ),
                TextSpan(
                  text: ' $suffix',
                  style: TextStyle(
                    color: isDark
                        ? const Color(0xFFB2BDD1)
                        : const Color(0xFF4E5660),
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
