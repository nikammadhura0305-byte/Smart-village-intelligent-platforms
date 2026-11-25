import 'package:flutter/material.dart';

import '../../language/app_language.dart';
import '../../services/officer_api_service.dart';

class ActionRepairScreen extends StatefulWidget {
  final String complaintId;
  final String category;
  final String location;

  const ActionRepairScreen({
    super.key,
    this.complaintId = '1',
    this.category = 'Water Supply',
    this.location = 'Village Location',
  });

  @override
  State<ActionRepairScreen> createState() => _ActionRepairScreenState();
}

class _ActionRepairScreenState extends State<ActionRepairScreen> {
  static const Color primary = Color(0xFF176B55);

  final _formKey = GlobalKey<FormState>();
  final _officerController = TextEditingController();
  final _remarksController = TextEditingController();

  String _status = 'In Progress';
  String _repairType = 'Repair Work';
  bool _isSaving = false;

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

  Future<void> _saveAction() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);

    final id = _extractId(widget.complaintId);
    if (id != null) {
      try {
        await OfficerApiService.instance.updateStatus(
          complaintId: id,
          status: _status,
          actionNotes:
              '[$_repairType] ${_officerController.text.trim()}: ${_remarksController.text.trim()}',
        );
      } catch (e) {
        debugPrint('Status update error: $e');
      }
    }

    if (!mounted) return;
    setState(() => _isSaving = false);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '${AppLanguage.instance.translate('Complaint')} #${widget.complaintId} '
          '${AppLanguage.instance.translate('status updated to')} "$_status".',
        ),
        backgroundColor: primary,
      ),
    );

    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7F6),
      appBar: AppBar(
        title: Text(AppLanguage.instance.translate('Action / Repair')),
        backgroundColor: primary,
        foregroundColor: Colors.white,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(22),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [
                            Color(0xFF176B55),
                            Color(0xFF25896D),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.handyman_outlined,
                            color: Colors.white,
                            size: 38,
                          ),
                          const SizedBox(height: 14),
                          Text(
                            AppLanguage.instance.translate(
                              'Action & Repair Management',
                            ),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 23,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            AppLanguage.instance.translate(
                              'Record the work performed and update the complaint status.',
                            ),
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 22),
                    _detailCard(
                      Icons.confirmation_number_outlined,
                      'Complaint ID',
                      widget.complaintId,
                    ),
                    _detailCard(
                      Icons.category_outlined,
                      'Complaint Category',
                      widget.category,
                    ),
                    _detailCard(
                      Icons.location_on_outlined,
                      'Village / Location',
                      widget.location,
                    ),
                    const SizedBox(height: 22),
                    Text(
                      AppLanguage.instance.translate('Update Work Details'),
                      style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      initialValue: _repairType,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: AppLanguage.instance.translate('Repair Type'),
                        prefixIcon: const Icon(Icons.build_circle_outlined),
                        border: const OutlineInputBorder(),
                        filled: true,
                        fillColor: Colors.white,
                      ),
                      items: [
                        'Repair Work',
                        'Replacement',
                        'Inspection',
                        'Cleaning / Maintenance',
                      ].map((t) {
                        return DropdownMenuItem(
                          value: t,
                          child: Text(AppLanguage.instance.translate(t)),
                        );
                      }).toList(),
                      onChanged: (val) {
                        if (val != null) setState(() => _repairType = val);
                      },
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _officerController,
                      decoration: InputDecoration(
                        labelText: AppLanguage.instance.translate('Officer Name'),
                        hintText: AppLanguage.instance.translate('Enter officer name'),
                        prefixIcon: const Icon(Icons.badge_outlined),
                        border: const OutlineInputBorder(),
                        filled: true,
                        fillColor: Colors.white,
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return AppLanguage.instance.translate(
                            'Please enter officer name',
                          );
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      initialValue: _status,
                      decoration: InputDecoration(
                        labelText: AppLanguage.instance.translate(
                          'Current Work Status',
                        ),
                        prefixIcon: const Icon(Icons.track_changes),
                        border: const OutlineInputBorder(),
                        filled: true,
                        fillColor: Colors.white,
                      ),
                      items: [
                        'Pending',
                        'In Progress',
                        'Completed',
                        'On Hold',
                      ].map((s) {
                        return DropdownMenuItem(
                          value: s,
                          child: Text(AppLanguage.instance.translate(s)),
                        );
                      }).toList(),
                      onChanged: (value) {
                        if (value != null) {
                          setState(() => _status = value);
                        }
                      },
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _remarksController,
                      maxLines: 3,
                      decoration: InputDecoration(
                        labelText: AppLanguage.instance.translate(
                          'Additional Remarks (Optional)',
                        ),
                        hintText: AppLanguage.instance.translate(
                          'Add any extra information...',
                        ),
                        prefixIcon: const Icon(Icons.notes_outlined),
                        border: const OutlineInputBorder(),
                        filled: true,
                        fillColor: Colors.white,
                        alignLabelWithHint: true,
                      ),
                    ),
                    const SizedBox(height: 24),
                    SizedBox(
                      height: 54,
                      child: ElevatedButton.icon(
                        onPressed: _isSaving ? null : _saveAction,
                        icon: _isSaving
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.save_outlined),
                        label: Text(
                          AppLanguage.instance.translate('Save Action Details'),
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: primary,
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
      ),
    );
  }

  Widget _detailCard(
    IconData icon,
    String title,
    String value,
  ) {
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: Color(0xFFE2E9E5)),
      ),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: const Color(0xFFE5F3EC),
          child: Icon(icon, color: primary),
        ),
        title: Text(
          AppLanguage.instance.translate(title),
          style: const TextStyle(
            color: Colors.grey,
            fontSize: 12,
          ),
        ),
        subtitle: Text(
          value,
          style: const TextStyle(
            color: Color(0xFF24352D),
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
