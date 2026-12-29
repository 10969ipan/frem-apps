import 'package:flutter/material.dart';

import '../../../app/theme/frem_tokens.dart';

/// Multi-select batch editing screen (`galeri_batch_edit`):
/// supports filter tabs (Semua, RAW, Diedit, Tanpa Latar),
/// Auto RAW Color Adaptation, Paste All, Batch Background Removal, and Batch Export.
class BatchEditScreen extends StatelessWidget {
  const BatchEditScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Batch Edit'),
      ),
      body: const Padding(
        padding: EdgeInsets.all(FremSpacing.pageMargin),
        child: Center(
          child: Text('Galeri Batch Edit (Fase 2 & 3)'),
        ),
      ),
    );
  }
}
