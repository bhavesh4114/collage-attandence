part of geo_capture_app;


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
                // const Padding(
                //   padding: EdgeInsets.fromLTRB(18, 0, 18, 10),
                //   child: _MiniAdBanner(
                //     title: 'Grow With Geo Capture',
                //     subtitle: 'Promote events, products and services',
                //     ctaLabel: 'Start Now',
                //   ),
                // ),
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

