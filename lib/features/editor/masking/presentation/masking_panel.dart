import 'package:flutter/material.dart';

/// Multi-layer Selective Masking panel (`editor_masking_selektif`).
class MaskingPanel extends StatelessWidget {
  const MaskingPanel({
    required this.onOpenBackgroundRemoval,
    super.key,
  });

  final VoidCallback onOpenBackgroundRemoval;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const ListTile(
          dense: true,
          leading: Icon(Icons.auto_awesome_outlined, size: 18),
          title: Text('Langit · AI Deteksi'),
          trailing: Text('-0.40 EV'),
        ),
        ListTile(
          dense: true,
          leading: const Icon(Icons.content_cut_rounded, size: 18),
          title: const Text('Hapus Latar Otomatis · AI'),
          trailing: const Text('Siap'),
          onTap: onOpenBackgroundRemoval,
        ),
      ],
    );
  }
}
