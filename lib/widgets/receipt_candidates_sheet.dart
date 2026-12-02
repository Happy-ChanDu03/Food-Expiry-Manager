import 'package:flutter/material.dart';

// OCR 결과 중에서 실제로 재료라고 생각되는 항목만 사용자가 고르게 하는 바텀시트입니다.
// 선택된 이름 목록을 HomeScreen으로 다시 돌려줍니다.
class ReceiptCandidatesSheet extends StatefulWidget {
  const ReceiptCandidatesSheet({
    super.key,
    required this.candidates,
    required this.rawText,
  });

  final List<String> candidates;
  final String rawText;

  @override
  State<ReceiptCandidatesSheet> createState() => _ReceiptCandidatesSheetState();
}

class _ReceiptCandidatesSheetState extends State<ReceiptCandidatesSheet> {
  // 기본적으로 앞쪽 3개 후보를 먼저 선택된 상태로 보여줍니다.
  late final Set<String> _selected;

  @override
  void initState() {
    super.initState();
    _selected = widget.candidates.take(3).toSet();
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, bottomInset + 20),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 12,
          children: <Widget>[
            Text(
              '영수증 후보 재료',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const Text('추가할 재료를 고른 뒤, 각각 유통기한을 입력하면 됩니다.'),
            if (widget.candidates.isEmpty)
              const Text('인식된 항목이 없어요. 직접 추가로 등록해주세요.')
            else
              // 각 후보를 체크박스로 보여주고 선택 여부를 바꿀 수 있게 합니다.
              ...widget.candidates.map(
                (String item) => CheckboxListTile(
                  value: _selected.contains(item),
                  title: Text(item),
                  controlAffinity: ListTileControlAffinity.leading,
                  onChanged: (bool? value) {
                    setState(() {
                      if (value ?? false) {
                        _selected.add(item);
                      } else {
                        _selected.remove(item);
                      }
                    });
                  },
                ),
              ),
            // OCR 원문은 디버깅이나 후보 확인용으로 펼쳐서 볼 수 있게 합니다.
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: const Text('OCR 원문 보기'),
              children: <Widget>[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF3F4F6),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(
                    widget.rawText.isEmpty ? '인식된 텍스트가 없습니다.' : widget.rawText,
                  ),
                ),
              ],
            ),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                // 현재 선택한 항목들만 이전 화면으로 넘깁니다.
                onPressed: () => Navigator.of(context).pop(_selected.toList()),
                child: const Text('선택한 재료 열기'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
