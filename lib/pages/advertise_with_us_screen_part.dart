part of geo_capture_app;

class AdvertiseWithUsScreen extends StatefulWidget {
  const AdvertiseWithUsScreen({super.key});

  @override
  State<AdvertiseWithUsScreen> createState() => _AdvertiseWithUsScreenState();
}

class _AdvertiseWithUsScreenState extends State<AdvertiseWithUsScreen> {
  static const String _whatsAppBusinessNumber =
      '916356137551'; // Replace with your WhatsApp number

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

  String _buildWhatsAppMessage() {
    final List<String> lines = <String>[
      'New Advertise With Us Form',
      '',
      'Full Name: ${_fullNameController.text.trim()}',
      'Company/Brand: ${_companyNameController.text.trim()}',
      'Mobile: ${_mobileController.text.trim()}',
      'Email: ${_emailController.text.trim()}',
      'City/Target Market: ${_cityController.text.trim()}',
      'Website: ${_websiteController.text.trim().isEmpty ? '-' : _websiteController.text.trim()}',
      'Ad Type: $_selectedAdType',
      'Target Audience: $_selectedAudience',
      'Start Date: ${_startDateController.text.trim()}',
      'End Date: ${_endDateController.text.trim()}',
      'Budget (INR): ${_budgetController.text.trim()}',
      'Notes: ${_notesController.text.trim().isEmpty ? '-' : _notesController.text.trim()}',
      'Contact Permission: ${_agreeToContact ? 'Yes' : 'No'}',
    ];
    return lines.join('\n');
  }

  Future<bool> _launchWhatsAppWithMessage(String message) async {
    final String encoded = Uri.encodeComponent(message);
    final Uri appUri = Uri.parse(
      'whatsapp://send?phone=$_whatsAppBusinessNumber&text=$encoded',
    );
    if (await canLaunchUrl(appUri)) {
      return launchUrl(appUri, mode: LaunchMode.externalApplication);
    }

    final Uri webUri = Uri.parse(
      'https://wa.me/$_whatsAppBusinessNumber?text=$encoded',
    );
    return launchUrl(webUri, mode: LaunchMode.externalApplication);
  }

  Future<void> _submitAdvertiseForm() async {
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
    final String message = _buildWhatsAppMessage();
    final bool launched = await _launchWhatsAppWithMessage(message);
    if (!mounted) {
      return;
    }

    if (launched) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('WhatsApp opened with form details')),
      );
      Navigator.of(context).pop();
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Could not open WhatsApp. Please install or try again.'),
      ),
    );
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

