import 'package:flutter/material.dart';
import 'package:fundbuero_shared/fund_item.dart';

import 'fundbuero_api.dart';
import 'item_photo.dart';

/// Gemeinsamer Rahmen für eine Fundstück-Kachel: Karte, Tippfläche, Abstände
/// und das Foto. Welche Angaben darunter stehen, entscheidet die jeweilige
/// Seite über [children] – Fundliste und Archiv zeigen bewusst Verschiedenes.
class ItemCard extends StatelessWidget {
  const ItemCard({
    super.key,
    required this.item,
    required this.api,
    required this.onTap,
    required this.children,
    this.margin,
  });

  final FundItem item;
  final FundbueroApi api;
  final VoidCallback onTap;
  final List<Widget> children;
  final EdgeInsetsGeometry? margin;

  @override
  Widget build(BuildContext context) => Card(
    margin: margin,
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ItemPhoto(item: item, api: api),
            ...children,
          ],
        ),
      ),
    ),
  );
}
