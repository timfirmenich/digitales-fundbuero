import 'package:flutter/material.dart';
import 'package:fundbuero_shared/fund_item.dart';

import 'fundbuero_api.dart';

class ItemPhoto extends StatelessWidget {
  const ItemPhoto({
    super.key,
    required this.item,
    required this.api,
    this.height = 160,
  });
  final FundItem item;
  final FundbueroApi api;
  final double height;

  Widget _placeholder() => Container(
    height: height,
    width: double.infinity,
    color: const Color(0xFFE5EEEA),
    child: const Center(child: Icon(Icons.photo_outlined, size: 40)),
  );

  @override
  Widget build(BuildContext context) => item.hasPhoto
      ? Image.network(
          api.photoUrl(item.id),
          headers: api.photoHeaders,
          height: height,
          width: double.infinity,
          fit: BoxFit.contain,
          errorBuilder: (_, _, _) => _placeholder(),
        )
      : _placeholder();
}
