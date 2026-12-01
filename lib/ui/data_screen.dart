import 'package:flutter/material.dart';

import '../config.dart';
import 'app_card.dart';
import 'data_mode_bar.dart';
import 'page_header.dart';

/// Dónde se guardan los datos (servidor o este dispositivo) y sincronización.
class DataScreen extends StatelessWidget {
  const DataScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      body: ListView(
        padding: pagePadding(context),
        children: [
          const PageHeader(
            title: 'Datos y conexión',
            subtitle: 'Elige dónde se guardan los perfiles y el progreso.',
            crumbs: ['Menú', 'Datos y conexión'],
          ),
          const SizedBox(height: 28),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const TintedIcon(Icons.cloud_outlined, size: 36),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Conexión', style: text.titleMedium),
                          SelectableText(apiUrl, style: text.bodySmall),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                DataModeBar(onChanged: () {}),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
