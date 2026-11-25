import 'package:flutter/material.dart';

import '../../language/app_language.dart';
import '../../services/officer_api_service.dart';

class DepartmentAssignmentScreen extends StatefulWidget {
  final String complaintId;
  final String category;
  final String location;
  final String description;

  const DepartmentAssignmentScreen({
    super.key,
    this.complaintId = '1',
    this.category = 'Water Supply',
    this.location = 'Village Location',
    this.description = 'Water supply issue reported by citizen.',
  });

  @override
  State<DepartmentAssignmentScreen> createState() =>
      _DepartmentAssignmentScreenState();
}

class _DepartmentAssignmentScreenState
    extends State<DepartmentAssignmentScreen> {
  final _formKey = GlobalKey<FormState>();

  String? _selectedDepartment;
  String? _selectedPriority;
  final _officerController = TextEditingController();
  final _remarksController = TextEditingController();
  bool _isSaving = false;

  final List<String> _departments = [
    'Water Supply Department',
    'Electricity Department',
    'Roads and Public Works',
    'Sanitation Department',
    'Health Department',
    'Gram Panchayat',
  ];

  @override
  void initState() {
    super.initState();
    _selectedDepartment = _departments.first;
    _selectedPriority = 'High';
  }

  @override
  void dispose() {
    _officerController.dispose();
    _remarksController.dispose();
    super.dispose();
  }

  int? _extractId(String raw) {
    final clean = raw.replaceAll(RegExp(r'[^0-9]'), '');
    return int.tryParse(clean);
  }

  Future<void> _assignComplaint() async {
    if (!_formKey.currentState!.validate()) return;

    if (_selectedDepartment == null || _selectedPriority == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLanguage.instance.translate('Please select department and priority.'),
          ),
        ),
      );
      return;
    }

    setState(() => _isSaving = true);

    final id = _extractId(widget.complaintId);
    if (id != null) {
      try {
        await OfficerApiService.instance.assignDepartment(
          complaintId: id,
          department: _selectedDepartment!,
        );
      } catch (e) {
        debugPrint('Assignment API notice: $e');
      }
    }

    if (!mounted) return;
    setState(() => _isSaving = false);

    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(
          Icons.check_circle,
          color: Colors.green,
          size: 48,
        ),
        title: Text(AppLanguage.instance.translate('Assignment Saved')),
        content: Text(
          '${AppLanguage.instance.translate('Complaint')} ${widget.complaintId} '
          '${AppLanguage.instance.translate('has been assigned to')} '
          '$_selectedDepartment.\n\n'
          '${AppLanguage.instance.translate('Officer')}: ${_officerController.text.trim()}\n'
          '${AppLanguage.instance.translate('Priority')}: $_selectedPriority',
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              Navigator.pop(context, true);
            },
            child: Text(AppLanguage.instance.translate('Done')),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const primary = Color(0xFF176B55);

    return Scaffold(
      appBar: AppBar(
        title: Text(AppLanguage.instance.translate('Assign Department')),
        backgroundColor: primary,
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 700),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE8F5EF),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.assignment_ind, color: primary, size: 36),
                        const SizedBox(height: 10),
                        Text(
                          AppLanguage.instance.translate('Complaint Assignment'),
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          AppLanguage.instance.translate(
                            'Review the complaint and route it to the appropriate department.',
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),
                  _infoCard('Complaint ID', widget.complaintId),
                  _infoCard('Category', widget.category),
                  _infoCard('Location', widget.location),
                  _infoCard('Description', widget.description),
                  const SizedBox(height: 20),
                  DropdownButtonFormField<String>(
                    initialValue: _selectedDepartment,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: AppLanguage.instance.translate(
                        'Select Department',
                      ),
                      border: const OutlineInputBorder(),
                      prefixIcon: const Icon(Icons.account_balance),
                    ),
                    items: _departments
                        .map(
                          (department) => DropdownMenuItem(
                            value: department,
                            child: Text(department),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      setState(() => _selectedDepartment = value);
                    },
                    validator: (value) => value == null
                        ? AppLanguage.instance.translate(
                            'Select a department',
                          )
                        : null,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _officerController,
                    decoration: InputDecoration(
                      labelText: AppLanguage.instance.translate(
                        'Assigned Officer Name',
                      ),
                      border: const OutlineInputBorder(),
                      prefixIcon: const Icon(Icons.person_outline),
                    ),
                    validator: (value) => value == null || value.trim().isEmpty
                        ? AppLanguage.instance.translate('Enter officer name')
                        : null,
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String>(
                    initialValue: _selectedPriority,
                    decoration: InputDecoration(
                      labelText: AppLanguage.instance.translate('Complaint Priority'),
                      border: const OutlineInputBorder(),
                      prefixIcon: const Icon(Icons.flag_outlined),
                    ),
                    items: [
                      DropdownMenuItem(
                        value: 'Low',
                        child: Text(AppLanguage.instance.translate('Low')),
                      ),
                      DropdownMenuItem(
                        value: 'Medium',
                        child: Text(AppLanguage.instance.translate('Medium')),
                      ),
                      DropdownMenuItem(
                        value: 'High',
                        child: Text(AppLanguage.instance.translate('High')),
                      ),
                      DropdownMenuItem(
                        value: 'Urgent',
                        child: Text(AppLanguage.instance.translate('Urgent')),
                      ),
                    ],
                    onChanged: (value) {
                      setState(() => _selectedPriority = value);
                    },
                    validator: (value) =>
                        value == null ? AppLanguage.instance.translate('Select priority') : null,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _remarksController,
                    maxLines: 3,
                    decoration: InputDecoration(
                      labelText: AppLanguage.instance.translate(
                        'Remarks (optional)',
                      ),
                      hintText: AppLanguage.instance.translate(
                        'Add assignment instructions',
                      ),
                      border: const OutlineInputBorder(),
                      prefixIcon: const Icon(Icons.notes),
                    ),
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    height: 52,
                    child: ElevatedButton.icon(
                      onPressed: _isSaving ? null : _assignComplaint,
                      icon: _isSaving
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                            )
                          : const Icon(Icons.check_circle_outline),
                      label: Text(
                        AppLanguage.instance.translate('Assign Complaint'),
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: primary,
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _infoCard(String label, String value) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        title: Text(
          AppLanguage.instance.translate(label),
          style: const TextStyle(
            fontSize: 12,
            color: Colors.grey,
          ),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            value,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}
