import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../controllers/fridge_controller.dart';
import '../models/fridge_item.dart';
import '../models/ai_recipe_exception.dart';
import 'ai_settings_sheet.dart';

// 재료를 실제로 저장하기 전에 값을 입력하거나 기존 정보를 수정하는 바텀시트입니다.
class ItemEditorSheet extends StatefulWidget {
  const ItemEditorSheet({
    super.key,
    this.item,
    required this.source,
    this.prefillName,
    this.prefillCategory,
    this.prefillNote,
    this.barcode,
    required this.controller,
  });

  final FridgeItem? item;
  final ItemSource source;
  final String? prefillName;
  final String? prefillCategory;
  final String? prefillNote;
  final String? barcode;
  final FridgeController controller;

  @override
  State<ItemEditorSheet> createState() => _ItemEditorSheetState();
}

class _ItemEditorSheetState extends State<ItemEditorSheet> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _categoryController = TextEditingController();
  final _quantityController = TextEditingController();
  final _unitController = TextEditingController();
  final _noteController = TextEditingController();

  late DateTime _expiryDate;
  String? _barcode;
  bool _isPredicting = false;

  @override
  void initState() {
    super.initState();

    if (widget.item != null) {
      final item = widget.item!;
      _nameController.text = item.name;
      _categoryController.text = item.category;
      _quantityController.text = item.quantity.toString();
      _unitController.text = item.unit;
      _noteController.text = item.note ?? '';
      _expiryDate = item.expiryDate;
      _barcode = item.barcode;
    } else {
      _nameController.text = widget.prefillName ?? '';
      _categoryController.text = widget.prefillCategory ?? '기타';
      _quantityController.text = '1';
      _unitController.text = '개';
      _noteController.text = widget.prefillNote ?? '';
      _expiryDate = DateTime.now().add(const Duration(days: 7));
      _barcode = widget.barcode;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _categoryController.dispose();
    _quantityController.dispose();
    _unitController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final formatter = DateFormat('yyyy.MM.dd');

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, bottomInset + 20),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            spacing: 16,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE6F4F1),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(widget.item != null ? '재료 수정' : _sourceLabel(widget.source)),
                  ),
                  const Spacer(),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              Text(
                widget.item != null ? '재료 정보 수정' : '새 재료 추가',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: '재료명',
                  hintText: '예: 두부, 토마토, 우유',
                ),
                validator: (String? value) {
                  if (value == null || value.trim().isEmpty) {
                    return '재료명을 입력해주세요.';
                  }
                  return null;
                },
              ),
              TextFormField(
                controller: _categoryController,
                decoration: const InputDecoration(
                  labelText: '카테고리',
                  hintText: '채소, 유제품, 단백질 등',
                ),
              ),
              Row(
                children: <Widget>[
                  Expanded(
                    child: TextFormField(
                      controller: _quantityController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: '수량'),
                      validator: (String? value) {
                        final quantity = int.tryParse(value ?? '');
                        if (quantity == null || quantity < 1) {
                          return '1 이상';
                        }
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _unitController,
                      decoration: const InputDecoration(
                        labelText: '단위',
                        hintText: '개, 팩, 봉지',
                      ),
                    ),
                  ),
                ],
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: _pickExpiryDate,
                      borderRadius: BorderRadius.circular(20),
                      child: InputDecorator(
                        decoration: const InputDecoration(
                          labelText: '유통기한',
                          border: OutlineInputBorder(),
                        ),
                        child: Text(formatter.format(_expiryDate)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    height: 56,
                    child: OutlinedButton(
                      onPressed: _isPredicting ? null : _predictExpiry,
                      style: OutlinedButton.styleFrom(
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                      child: _isPredicting
                          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.auto_awesome, size: 20, color: Colors.orange),
                                Text('AI 예측', style: TextStyle(fontSize: 10)),
                              ],
                            ),
                    ),
                  ),
                ],
              ),
              if (_barcode != null)
                InputDecorator(
                  decoration: const InputDecoration(
                    labelText: '바코드',
                    border: OutlineInputBorder(),
                  ),
                  child: Text(_barcode!),
                ),
              TextFormField(
                controller: _noteController,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: '메모',
                  hintText: '보관 위치나 상태를 적어둘 수 있어요.',
                ),
              ),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _submit,
                  child: Text(widget.item != null ? '수정 완료' : '저장하기'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickExpiryDate() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: _expiryDate,
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now().add(const Duration(days: 3650)),
    );

    if (selected == null) {
      return;
    }

    setState(() {
      _expiryDate = selected;
    });
  }

  Future<void> _predictExpiry() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('재료명을 먼저 입력해주세요.')),
      );
      return;
    }

    setState(() => _isPredicting = true);
    try {
      final predicted = await widget.controller.predictExpiryDate(name);
      setState(() {
        _expiryDate = predicted;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('AI가 추천하는 유통기한으로 설정되었습니다.')),
        );
      }
    } on AiRecipeException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message)),
        );
        // API 키가 없거나 잘못된 경우 설정 창을 띄워줌 (레시피 추천과 동일한 방식)
        if (e.code == AiRecipeErrorCode.invalidApiKey) {
          showModalBottomSheet(
            context: context,
            isScrollControlled: true,
            builder: (_) => AiSettingsSheet(controller: widget.controller),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('예측에 실패했습니다.')),
        );
      }
    } finally {
      if (mounted) setState(() => _isPredicting = false);
    }
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final now = DateTime.now();
    final item = FridgeItem(
      id: widget.item?.id ?? '${now.microsecondsSinceEpoch}',
      name: _nameController.text.trim(),
      category: _categoryController.text.trim().isEmpty
          ? '기타'
          : _categoryController.text.trim(),
      quantity: int.parse(_quantityController.text.trim()),
      unit: _unitController.text.trim().isEmpty ? '개' : _unitController.text.trim(),
      expiryDate: _expiryDate,
      source: widget.item?.source ?? widget.source,
      createdAt: widget.item?.createdAt ?? now,
      barcode: _barcode,
      note: _noteController.text.trim().isEmpty ? null : _noteController.text.trim(),
    );

    Navigator.of(context).pop(item);
  }

  String _sourceLabel(ItemSource source) {
    switch (source) {
      case ItemSource.manual:
        return '직접 입력';
      case ItemSource.receipt:
        return '영수증 인식';
      case ItemSource.barcode:
        return '바코드';
    }
  }
}
