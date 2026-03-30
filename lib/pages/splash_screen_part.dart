part of geo_capture_app;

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

