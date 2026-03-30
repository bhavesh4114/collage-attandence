part of geo_capture_app;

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

