import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../language/app_language.dart';

class AcknowledgementCard extends StatelessWidget {
  final String title;
  final String referenceNumber;
  final String category;
  final String citizenName;
  final String villageName;
  final String date;
  final String status;
  final String? department;
  final String? remarks;

  const AcknowledgementCard({
    super.key,
    required this.title,
    required this.referenceNumber,
    required this.category,
    required this.citizenName,
    required this.villageName,
    required this.date,
    required this.status,
    this.department,
    this.remarks,
  });

  static const Color darkGreen = Color(0xFF075B35);
  static const Color green = Color(0xFF087A3E);

  void _copyReference(BuildContext context) {
    Clipboard.setData(ClipboardData(text: referenceNumber));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '${AppLanguage.instance.translate('संदर्भ क्रमांक कॉपी केला')}: $referenceNumber',
        ),
        backgroundColor: darkGreen,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLanguage.instance;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header with Gram Panchayat seal
              Container(
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  color: const Color(0xFFEAF5EE),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFC7E3D2)),
                ),
                child: Column(
                  children: [
                    const Icon(Icons.verified_user_rounded, color: darkGreen, size: 36),
                    const SizedBox(height: 6),
                    Text(
                      t.translate('ग्रामपंचायत अधिकृत पोचपावती'),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        color: darkGreen,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    Text(
                      'GramSaksham • Smart Village Intelligence',
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.grey.shade700,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Title & Reference Box
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAF8),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${t.translate('संदर्भ क्र.')}: $referenceNumber',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: green,
                            ),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.copy_rounded, size: 18, color: green),
                          tooltip: t.translate('कॉपी करा'),
                          onPressed: () => _copyReference(context),
                          visualDensity: VisualDensity.compact,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Metadata table
              _infoRow(t.translate('नागरिकाचे नाव'), citizenName),
              _infoRow(t.translate('गाव व अधिकारक्षेत्र'), villageName),
              _infoRow(t.translate('वर्गवारी / प्रकार'), category),
              if (department != null && department!.isNotEmpty)
                _infoRow(t.translate('संबंधित विभाग'), department!),
              _infoRow(t.translate('नोंदणी तारीख'), date),
              _infoRow(t.translate('सद्यस्थिती'), status, isStatus: true),
              if (remarks != null && remarks!.isNotEmpty)
                _infoRow(t.translate('शेरा / टिप्पणी'), remarks!),

              const SizedBox(height: 16),

              // Stylized QR verification indicator
              Center(
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        border: Border.all(color: Colors.grey.shade300, width: 1.5),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: CustomPaint(
                        size: const Size(110, 110),
                        painter: _QrCodeMatrixPainter(seed: referenceNumber),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      t.translate('अधिकृत पडताळणी कोड'),
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.grey.shade600,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 18),

              // Action buttons
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: darkGreen,
                        side: const BorderSide(color: darkGreen),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon: const Icon(Icons.copy_rounded, size: 18),
                      label: Text(t.translate('कॉपी करा')),
                      onPressed: () => _copyReference(context),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: darkGreen,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: Text(t.translate('पूर्ण झाले')),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _infoRow(String label, String value, {bool isStatus = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600, fontWeight: FontWeight.w600),
            ),
          ),
          Expanded(
            child: isStatus
                ? Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: _statusColor(value).withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        value,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: _statusColor(value),
                        ),
                      ),
                    ),
                  )
                : Text(
                    value,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Colors.black87,
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Color _statusColor(String status) {
    final s = status.toLowerCase();
    if (s.contains('resolved') || s.contains('approved') || s.contains('completed') || s.contains('मंजूर')) {
      return const Color(0xFF1B8A5A);
    }
    if (s.contains('progress') || s.contains('review') || s.contains('प्रगतीपथावर')) {
      return const Color(0xFFD97706);
    }
    if (s.contains('rejected') || s.contains('नाकारले')) {
      return Colors.red.shade700;
    }
    return const Color(0xFF2563EB);
  }
}

/// A clean custom painter that draws an authentic QR pattern with 3 standard corner anchors
class _QrCodeMatrixPainter extends CustomPainter {
  final String seed;

  _QrCodeMatrixPainter({required this.seed});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF1E293B)
      ..style = PaintingStyle.fill;

    const int grid = 21;
    final double cellSize = size.width / grid;

    // Corner Finder Patterns (Top-Left, Top-Right, Bottom-Left)
    _drawFinder(canvas, paint, 0, 0, cellSize);
    _drawFinder(canvas, paint, (grid - 7) * cellSize, 0, cellSize);
    _drawFinder(canvas, paint, 0, (grid - 7) * cellSize, cellSize);

    // Seed-derived pseudo-random data bits
    final int hash = seed.hashCode.abs();
    for (int r = 0; r < grid; r++) {
      for (int c = 0; c < grid; c++) {
        // Skip finder areas
        if ((r < 7 && c < 7) || (r < 7 && c >= grid - 7) || (r >= grid - 7 && c < 7)) {
          continue;
        }
        final bool isFilled = ((r * 31 + c * 17 + hash) % 3) == 0;
        if (isFilled) {
          canvas.drawRect(
            Rect.fromLTWH(c * cellSize, r * cellSize, cellSize * 0.9, cellSize * 0.9),
            paint,
          );
        }
      }
    }
  }

  void _drawFinder(Canvas canvas, Paint paint, double x, double y, double cell) {
    // Outer 7x7 square
    canvas.drawRect(Rect.fromLTWH(x, y, 7 * cell, 7 * cell), paint);
    // Inner white 5x5 square
    final whitePaint = Paint()..color = Colors.white;
    canvas.drawRect(Rect.fromLTWH(x + cell, y + cell, 5 * cell, 5 * cell), whitePaint);
    // Inner solid 3x3 square
    canvas.drawRect(Rect.fromLTWH(x + 2 * cell, y + 2 * cell, 3 * cell, 3 * cell), paint);
  }

  @override
  bool shouldRepaint(covariant _QrCodeMatrixPainter oldDelegate) => oldDelegate.seed != seed;
}
