part of geo_capture_app;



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

