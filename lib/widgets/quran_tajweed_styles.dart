import 'package:flutter/material.dart';

class QuranTajweedLegendEntry {
  const QuranTajweedLegendEntry({
    required this.label,
    required this.description,
    required this.color,
  });

  final String label;
  final String description;
  final Color color;
}

class QuranTajweedStyles {
  const QuranTajweedStyles._();

  static const List<QuranTajweedLegendEntry> legend = [
    QuranTajweedLegendEntry(
      label: 'Madd',
      description: 'Lengthening sounds',
      color: Color(0xFF7C3AED),
    ),
    QuranTajweedLegendEntry(
      label: 'Qalqalah',
      description: 'Echoing letters',
      color: Color(0xFFDC2626),
    ),
    QuranTajweedLegendEntry(
      label: 'Ghunnah',
      description: 'Nasal sound',
      color: Color(0xFF16A34A),
    ),
    QuranTajweedLegendEntry(
      label: 'Ikhfa',
      description: 'Hidden sound',
      color: Color(0xFF0F766E),
    ),
    QuranTajweedLegendEntry(
      label: 'Idgham',
      description: 'Merged sound',
      color: Color(0xFF2563EB),
    ),
    QuranTajweedLegendEntry(
      label: 'Iqlab',
      description: 'Changed sound',
      color: Color(0xFFBE185D),
    ),
    QuranTajweedLegendEntry(
      label: 'Wasl/Silent',
      description: 'Join or silent letters',
      color: Color(0xFF718096),
    ),
    QuranTajweedLegendEntry(
      label: 'Shamsi',
      description: 'Sun-letter laam',
      color: Color(0xFFD97706),
    ),
  ];

  static Color? colorForClass(String? className) {
    switch (className) {
      case 'ham_wasl':
      case 'slnt':
        return const Color(0xFF718096);
      case 'laam_shamsiyah':
        return const Color(0xFFD97706);
      case 'madda_normal':
      case 'madda_permissible':
      case 'madda_necessary':
      case 'madda_obligatory':
        return const Color(0xFF7C3AED);
      case 'qlq':
        return const Color(0xFFDC2626);
      case 'ikhfa':
      case 'ikhfa_shafawi':
        return const Color(0xFF0F766E);
      case 'ghunnah':
        return const Color(0xFF16A34A);
      case 'idgham_w_ghunnah':
      case 'idgham_wo_ghunnah':
      case 'idgham_shafawi':
        return const Color(0xFF2563EB);
      case 'iqlab':
        return const Color(0xFFBE185D);
      default:
        return null;
    }
  }
}
