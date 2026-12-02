import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/fridge_item.dart';

// 재료 목록에서 카드 한 장을 그리는 재사용 위젯입니다.
// HomeScreen이 여러 개를 반복해서 사용합니다.
class InventoryItemCard extends StatelessWidget {
  const InventoryItemCard({
    super.key,
    required this.item,
    required this.onDelete,
    this.isSelectionMode = false,
    this.isSelected = false,
    this.onToggleSelect,
  });

  final FridgeItem item;
  final VoidCallback onDelete;
  final bool isSelectionMode;
  final bool isSelected;
  final VoidCallback? onToggleSelect;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final days = item.daysUntilExpiry(now);
    final dateLabel = DateFormat('yyyy.MM.dd').format(item.expiryDate);

    // 유통기한 상태에 따라 카드 뱃지 색상을 다르게 표시합니다.
    final tone = days < 0
        ? const Color(0xFFB42318)
        : days < 5
            ? const Color(0xFFF79009)
            : const Color(0xFF0F766E);

    final expiryText = days < 0
        ? '${days.abs()}일 지남'
        : days == 0
            ? '오늘까지'
            : '$days일 남음';

    final cardContent = Card(
      color: isSelected ? const Color(0xFFEAF8F5) : null,
      shape: isSelected
          ? RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: const BorderSide(color: Color(0xFF0F766E), width: 2),
            )
          : null,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 12,
          children: <Widget>[
            // 이름, 카테고리, 선택 체크 또는 삭제 버튼 영역입니다.
            Row(
              children: <Widget>[
                if (isSelectionMode)
                  Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: Icon(
                      isSelected
                          ? Icons.check_circle_rounded
                          : Icons.radio_button_unchecked,
                      color: isSelected
                          ? const Color(0xFF0F766E)
                          : const Color(0xFFCBD5E1),
                      size: 24,
                    ),
                  ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        item.name,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      Text('${item.quantity}${item.unit} · ${item.category}'),
                    ],
                  ),
                ),
                if (!isSelectionMode)
                  IconButton(
                    onPressed: onDelete,
                    icon: const Icon(Icons.delete_outline),
                  ),
              ],
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                _Badge(label: item.sourceLabel, color: const Color(0xFFE6F4F1)),
                _Badge(
                  label: expiryText,
                  color: tone.withValues(alpha: 0.12),
                  textColor: tone,
                ),
                _Badge(label: dateLabel, color: const Color(0xFFF1F5F9)),
              ],
            ),
            // 메모와 바코드는 있을 때만 보여줍니다.
            if (item.note != null && item.note!.isNotEmpty)
              Text(
                item.note!,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            if (item.barcode != null && item.barcode!.isNotEmpty)
              Text(
                'Barcode: ${item.barcode}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
          ],
        ),
      ),
    );

    if (isSelectionMode) {
      return GestureDetector(
        onTap: onToggleSelect,
        child: cardContent,
      );
    }
    return cardContent;
  }
}

class _Badge extends StatelessWidget {
  const _Badge({
    required this.label,
    required this.color,
    this.textColor,
  });

  final String label;
  final Color color;
  final Color? textColor;

  @override
  Widget build(BuildContext context) {
    // source, 유통기한 상태, 날짜 등을 표시하는 작은 공통 배지입니다.
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: textColor,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
