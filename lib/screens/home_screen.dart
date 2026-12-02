import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:table_calendar/table_calendar.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../controllers/auth_controller.dart';
import '../controllers/fridge_controller.dart';
import '../models/ai_recipe_exception.dart';
import '../models/fridge_item.dart';
import '../models/recipe_suggestion.dart';
import '../widgets/ai_settings_sheet.dart';
import '../widgets/inventory_item_card.dart';
import '../widgets/item_editor_sheet.dart';
import '../widgets/receipt_candidates_sheet.dart';
import '../widgets/urgent_item_card.dart';
import '../widgets/recipe_detail_sheet.dart';
import 'barcode_scanner_screen.dart';
import 'profile_screen.dart';
import 'receipt_crop_screen.dart';

enum _MainTab { fridge, home, calendar }
enum _DeleteAction { decrease, removeAll }

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.controller,
    required this.authController,
  });

  final FridgeController controller;
  final AuthController authController;


  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with SingleTickerProviderStateMixin {
  final ImagePicker _imagePicker = ImagePicker();
  _MainTab _selectedTab = _MainTab.home;
  late final PageController _pageController;

  //검색, 정렬기능
  String _searchQuery = "";
  String _sortType = "유통기한순";
  
  // FAB 애니메이션 제어
  bool _isFabOpen = false;
  late AnimationController _fabController;
  late Animation<double> _fabRotation;
  late Animation<double> _subFabScale;

  // 다중 선택 상태
  bool _isSelectionMode = false;
  final Set<String> _selectedIds = {};

  // 달력 상태
  CalendarFormat _calendarFormat = CalendarFormat.month;
  DateTime _focusedDay = DateTime.now();
  DateTime? _selectedDay;

  @override
  void initState() {
    super.initState();
    _selectedDay = _focusedDay;
    _pageController = PageController(initialPage: _selectedTab.index);
    // 애니메이션 설정
    _fabController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 250),
    );
    _fabRotation = Tween<double>(begin: 0.0, end: 0.125).animate( // 45도 회전
      CurvedAnimation(parent: _fabController, curve: Curves.easeOut),
    );
    _subFabScale = CurvedAnimation(parent: _fabController, curve: Curves.easeOutBack);

    // 첫 진입 시 데이터 로드 및 로그인 동기화 보장
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.controller.load();
    });
  }

  @override
  void dispose() {
    _fabController.dispose();
    _pageController.dispose();
    super.dispose();
  }

  void _toggleFab() {
    setState(() {
      _isFabOpen = !_isFabOpen;
      if (_isFabOpen) _fabController.forward();
      else _fabController.reverse();
    });
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([widget.controller, widget.authController]),
      builder: (BuildContext context, Widget? child) {
        return Scaffold(
          appBar: AppBar(
            centerTitle: true,
            title: Text(switch (_selectedTab) {
              _MainTab.fridge => '나의 냉장고',
              _MainTab.home => '홈',
              _MainTab.calendar => '달력',
            }),
            actions: [
              IconButton(
                icon: const Icon(Icons.menu_rounded),
                onPressed: _openMenuSheet,
                tooltip: '메뉴',
              ),
            ],
          ),
          body: Stack(
            children: [
              widget.controller.isBusy
                  ? const Center(child: CircularProgressIndicator())
                  : SafeArea(
                      child: PageView(
                        controller: _pageController,
                        onPageChanged: (index) {
                          setState(() {
                            _selectedTab = _MainTab.values[index];
                            _isSelectionMode = false;
                            _selectedIds.clear();
                          });
                        },
                        children: [
                          _buildFridgeInventory(),
                          _buildHomeTab(context),
                          _buildCalendarTab(),
                        ],
                      ),
                    ),
              // FAB 오픈 시 배경 어둡게 처리
              if (_isFabOpen)
                GestureDetector(
                  onTap: _toggleFab,
                  child: Container(
                    color: Colors.black.withOpacity(0.3),
                  ),
                ),
            ],
          ),
          floatingActionButton: _buildExpandableFab(),
          floatingActionButtonLocation: FloatingActionButtonLocation.startFloat,
          bottomNavigationBar: NavigationBar(
            selectedIndex: _selectedTab.index,
            onDestinationSelected: (int index) {
              _pageController.animateToPage(
                index,
                duration: const Duration(milliseconds: 400),
                curve: Curves.easeInOut,
              );
              if (_isFabOpen) _toggleFab();
            },
            destinations: const <NavigationDestination>[
              NavigationDestination(
                icon: Icon(Icons.kitchen_outlined),
                selectedIcon: Icon(Icons.kitchen_rounded),
                label: '냉장고',
              ),
              NavigationDestination(
                icon: Icon(Icons.home_outlined),
                selectedIcon: Icon(Icons.home_rounded),
                label: '홈',
              ),
              NavigationDestination(
                icon: Icon(Icons.calendar_month_outlined),
                selectedIcon: Icon(Icons.calendar_month_rounded),
                label: '달력',
              ),
            ],
          ),
        );
      },
    );
  }

  void _openMenuSheet() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.auto_awesome_rounded, color: Colors.orange),
                title: const Text('AI 레시피 추천'),
                onTap: () {
                  Navigator.pop(context);
                  _openIngredientSelectionForRecipe();
                },
              ),
              ListTile(
                leading: const Icon(Icons.person_rounded, color: Colors.blue),
                title: const Text('프로필 및 AI 설정'),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ProfileScreen(
                        authController: widget.authController,
                        fridgeController: widget.controller,
                      ),
                    ),
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.settings_outlined),
                title: const Text('AI 간편 설정'),
                onTap: () {
                  Navigator.pop(context);
                  _openAiSettings();
                },
              ),
              ListTile(
                leading: const Icon(Icons.help_outline_rounded, color: Colors.teal),
                title: const Text('AI 레시피 추천 가이드'),
                onTap: () {
                  Navigator.pop(context);
                  _showGuideDialog();
                },
              ),
              const Divider(),
              ListTile(
                leading: const Icon(Icons.logout, color: Colors.red),
                title: const Text('로그아웃', style: TextStyle(color: Colors.red)),
                onTap: () {
                  Navigator.pop(context);
                  widget.authController.logout();
                },
              ),
              const SizedBox(height: 20),
            ],
          ),
        );
      },
    );
  }

  Widget _buildCalendarTab() {
    final items = widget.controller.items;
    
    // 날짜별로 유통기한 아이템 그룹화
    Map<DateTime, List<FridgeItem>> eventSource = {};
    for (var item in items) {
      final date = DateTime(item.expiryDate.year, item.expiryDate.month, item.expiryDate.day);
      if (eventSource[date] == null) eventSource[date] = [];
      eventSource[date]!.add(item);
    }

    List<FridgeItem> getEventsForDay(DateTime day) {
      return eventSource[DateTime(day.year, day.month, day.day)] ?? [];
    }

    final selectedItems = getEventsForDay(_selectedDay ?? _focusedDay);

    return Column(
      children: [
        TableCalendar<FridgeItem>(
          firstDay: DateTime.utc(2020, 1, 1),
          lastDay: DateTime.utc(2030, 12, 31),
          focusedDay: _focusedDay,
          calendarFormat: _calendarFormat,
          selectedDayPredicate: (day) => isSameDay(_selectedDay, day),
          onDaySelected: (selectedDay, focusedDay) {
            setState(() {
              _selectedDay = selectedDay;
              _focusedDay = focusedDay;
            });
          },
          onFormatChanged: (format) {
            setState(() {
              _calendarFormat = format;
            });
          },
          eventLoader: getEventsForDay,
          calendarStyle: const CalendarStyle(
            markerDecoration: BoxDecoration(
              color: Colors.redAccent,
              shape: BoxShape.circle,
            ),
            todayDecoration: BoxDecoration(
              color: Color(0x440F766E),
              shape: BoxShape.circle,
            ),
            selectedDecoration: BoxDecoration(
              color: Color(0xFF0F766E),
              shape: BoxShape.circle,
            ),
          ),
          headerStyle: const HeaderStyle(
            formatButtonVisible: false,
            titleCentered: true,
          ),
        ),
        const Divider(),
        Expanded(
          child: selectedItems.isEmpty
              ? const Center(child: Text('만료되는 재료가 없습니다.'))
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  itemCount: selectedItems.length,
                  itemBuilder: (context, index) {
                    final item = selectedItems[index];
                    return Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: item.isExpired(DateTime.now()) ? Colors.red.shade50 : Colors.orange.shade50,
                          child: Icon(
                            item.isExpired(DateTime.now()) ? Icons.error_outline : Icons.timer_outlined,
                            color: item.isExpired(DateTime.now()) ? Colors.red : Colors.orange,
                          ),
                        ),
                        title: Text(item.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text('${item.quantity}${item.unit} | ${item.category}'),
                        trailing: Text(
                          DateFormat('yyyy.MM.dd').format(item.expiryDate),
                          style: TextStyle(
                            color: item.isExpired(DateTime.now()) ? Colors.red : Colors.grey.shade600,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildExpandableFab() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSubFab(
          icon: Icons.edit_note_rounded,
          label: '직접 입력',
          onTap: () { _toggleFab(); _openItemEditor(source: ItemSource.manual); },
        ),
        const SizedBox(height: 12),
        _buildSubFab(
          icon: Icons.qr_code_scanner_rounded,
          label: '바코드 스캔',
          onTap: () { _toggleFab(); _openBarcodeScanner(); },
        ),
        const SizedBox(height: 12),
        _buildSubFab(
          icon: Icons.receipt_long_rounded,
          label: '영수증 스캔',
          onTap: () { _toggleFab(); _captureReceipt(ImageSource.camera); },
        ),
        const SizedBox(height: 12),
        FloatingActionButton(
          heroTag: 'main_fab',
          onPressed: _toggleFab,
          backgroundColor: const Color(0xFF0F766E),
          child: RotationTransition(
            turns: _fabRotation,
            child: const Icon(Icons.add, color: Colors.white, size: 30),
          ),
        ),
      ],
    );
  }

  Widget _buildSubFab({required IconData icon, required String label, required VoidCallback onTap}) {
    return ScaleTransition(
      scale: _subFabScale,
      child: FadeTransition(
        opacity: _subFabScale,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            FloatingActionButton.small(
              heroTag: label,
              onPressed: onTap,
              backgroundColor: Colors.white,
              child: Icon(icon, color: const Color(0xFF0F766E)),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 4)],
              ),
              child: Text(label, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHomeTab(BuildContext context) {
    final urgentItems = widget.controller.expiringSoonItems;
    final expiredCount = urgentItems.where((i) => i.isExpired(DateTime.now())).length;
    final userName = widget.authController.currentUser?.displayName ?? '사용자';

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(28),
              gradient: const LinearGradient(
                colors: [Color(0xFF0B5D57), Color(0xFF0F766E), Color(0xFFB45309)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('안녕하세요 👋', style: TextStyle(color: Colors.white.withOpacity(0.8), fontSize: 14)),
                const SizedBox(height: 4),
                Text('$userName 님', style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.bold)),
                const SizedBox(height: 20),
                Row(
                  children: [
                    _HeroBadge(icon: Icons.kitchen_rounded, value: '${widget.controller.items.length}', label: '전체', accent: Colors.white),
                    const SizedBox(width: 8),
                    _HeroBadge(icon: Icons.timer_rounded, value: '${urgentItems.length}', label: '임박', accent: Colors.orange),
                    const SizedBox(width: 8),
                    _HeroBadge(icon: Icons.error_rounded, value: '$expiredCount', label: '지남', accent: Colors.redAccent),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          const Text('유통기한 임박 재료', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          if (urgentItems.isEmpty)
            _buildEmptyState('임박한 재료가 없어요!')
          else
            ...urgentItems.map((item) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: UrgentItemCard(item: item),
            )),
        ],
      ),
    );
  }

  Widget _buildEmptyState(String msg) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24)),
      child: Column(
        children: [
          const Icon(Icons.check_circle_outline_rounded, color: Colors.green, size: 48),
          const SizedBox(height: 12),
          Text(msg, style: const TextStyle(fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Widget _buildFridgeInventory() {
    // 1. 데이터 가져오기 및 검색/정렬 처리
    var items = List<FridgeItem>.from(widget.controller.items);

    // [검색 필터]
    if (_searchQuery.isNotEmpty) {
      items = items.where((item) =>
          item.name.toLowerCase().contains(_searchQuery.toLowerCase())
      ).toList();
    }

    // [정렬 로직]
    if (_sortType == "유통기한순") {
      items.sort((a, b) => a.expiryDate.compareTo(b.expiryDate));
    } else {
      items.sort((a, b) => a.name.compareTo(b.name));
    }

    return Column(
      children: [
        // 검색 및 정렬 UI (기존 상단 Row 위에 추가)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  onChanged: (v) => setState(() => _searchQuery = v),
                  decoration: const InputDecoration(
                    hintText: '재료 검색',
                    prefixIcon: Icon(Icons.search),
                    contentPadding: EdgeInsets.symmetric(vertical: 10),
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              DropdownButton<String>(
                value: _sortType,
                items: ['유통기한순', '이름순'].map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
                onChanged: (v) => setState(() => _sortType = v!),
              ),
            ],
          ),
        ),

        // 기존 재료 개수 및 선택 버튼 Row
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            children: [
              Text('${items.length}개의 재료', style: const TextStyle(fontWeight: FontWeight.bold)),
              const Spacer(),
              IconButton(
                onPressed: () => setState(() {
                  _isSelectionMode = !_isSelectionMode;
                  _selectedIds.clear();
                }),
                icon: Icon(_isSelectionMode ? Icons.close : Icons.checklist_rounded),
                tooltip: _isSelectionMode ? '선택 취소' : '재료 선택하기',
              ),
            ],
          ),
        ),

        // 리스트 영역
        Expanded(
          child: items.isEmpty
              ? const Center(child: Text('검색 결과가 없어요.'))
              : ListView.builder(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 80),
            itemCount: items.length,
            itemBuilder: (context, index) {
              final item = items[index];
              final isSelected = _selectedIds.contains(item.id);
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Dismissible(
                  key: Key(item.id),
                  direction: _isSelectionMode ? DismissDirection.none : DismissDirection.endToStart,
                  background: Container(
                    alignment: Alignment.centerRight,
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    decoration: BoxDecoration(
                      color: Colors.red.shade400,
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: const Icon(Icons.delete_sweep_rounded, color: Colors.white, size: 30),
                  ),
                  confirmDismiss: (direction) async {
                    final action = await showDialog<_DeleteAction>(
                      context: context,
                      builder: (context) => AlertDialog(
                        title: Text('${item.name} 삭제'),
                        content: const Text('수량을 1개 줄이거나 전체를 삭제하시겠습니까?'),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(context, _DeleteAction.decrease),
                            child: const Text('1개 사용'),
                          ),
                          TextButton(
                            onPressed: () => Navigator.pop(context, _DeleteAction.removeAll),
                            style: TextButton.styleFrom(foregroundColor: Colors.red),
                            child: const Text('전체 삭제'),
                          ),
                          TextButton(
                            onPressed: () => Navigator.pop(context, null),
                            child: const Text('취소', style: TextStyle(color: Colors.grey)),
                          ),
                        ],
                      ),
                    );

                    if (action == _DeleteAction.decrease) {
                      await widget.controller.decreaseItemQuantity(item.id);
                      return false;
                    } else if (action == _DeleteAction.removeAll) {
                      return true; // onDismissed에서 실제 삭제 처리
                    }
                    return false;
                  },
                  onDismissed: (direction) {
                    widget.controller.removeItem(item.id);
                  },
                  child: InventoryItemCard(
                    item: item,
                    onDelete: () => _confirmRemove(item),
                    isSelectionMode: _isSelectionMode,
                    isSelected: isSelected,
                    onToggleSelect: () {
                      setState(() {
                        if (isSelected) _selectedIds.remove(item.id);
                        else _selectedIds.add(item.id);
                      });
                    },
                  ),
                ),
              );
            },
          ),
        ),

        // 하단 선택 모드 액션 버튼 (삭제 / 요리하기)
        if (_isSelectionMode && _selectedIds.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _bulkDelete,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.red,
                      side: const BorderSide(color: Colors.red),
                      padding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                    icon: const Icon(Icons.delete_sweep_rounded),
                    label: Text('${_selectedIds.length}개 삭제'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: FilledButton.icon(
                    onPressed: _generateRecipeWithSelected,
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.orange.shade800,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                    icon: const Icon(Icons.auto_awesome_rounded),
                    label: const Text('선택한 재료로 요리하기'),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  void _openIngredientSelectionForRecipe() async {
    // 1. 먼저 냉장고 탭으로 부드럽게 이동합니다.
    await _pageController.animateToPage(
      _MainTab.fridge.index,
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeInOut,
    );
    
    // 2. 이동이 완료된 후(await), 선택 모드를 활성화합니다.
    if (mounted) {
      setState(() {
        _isSelectionMode = true;
        _selectedIds.clear();
      });
      _showMessage('요리에 사용할 재료를 선택해주세요.');
    }
  }

  void _generateRecipeWithSelected() {
    final selectedItems = widget.controller.items
        .where((item) => _selectedIds.contains(item.id))
        .toList();
    
    _openRecipeSection(customItems: selectedItems);
  }

  void _openRecipeSection({List<FridgeItem>? customItems}) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => DraggableScrollableSheet(
        initialChildSize: 0.9,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        builder: (_, scrollController) => Container(
          decoration: const BoxDecoration(
            color: Colors.white, 
            borderRadius: BorderRadius.vertical(top: Radius.circular(28))
          ),
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 20),
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Row(
                children: [
                  const Icon(Icons.auto_awesome_rounded, color: Colors.orange),
                  const SizedBox(width: 8),
                  const Text('AI 레시피 추천', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                  const Spacer(),
                  if (customItems != null)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(color: Colors.orange.shade50, borderRadius: BorderRadius.circular(8)),
                      child: Text('선택 재료 ${customItems.length}개', style: TextStyle(color: Colors.orange.shade900, fontSize: 12, fontWeight: FontWeight.bold)),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () async {
                    try {
                      await widget.controller.generateRecipes(customItems: customItems);
                    } catch (e) {
                      _showMessage('레시피 생성 실패: ${e.toString().replaceAll('Exception: ', '')}');
                      _openAiSettings();
                    }
                  },
                  icon: const Icon(Icons.restaurant_menu_rounded),
                  label: const Text('레시피 생성하기'),
                ),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: ListenableBuilder(
                  listenable: widget.controller,
                  builder: (context, _) {
                    if (widget.controller.isGeneratingRecipes) {
                      return const Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            CircularProgressIndicator(),
                            SizedBox(height: 16),
                            Text('맛있는 레시피를 생각하고 있어요...'),
                          ],
                        ),
                      );
                    }
                    
                    if (widget.controller.recipes.isEmpty) {
                      return Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.lightbulb_outline_rounded, size: 48, color: Colors.grey.shade400),
                            const SizedBox(height: 12),
                            const Text('재료를 선택하고 레시피를 생성해보세요!', style: TextStyle(color: Colors.grey)),
                          ],
                        ),
                      );
                    }

                    return ListView.builder(
                      controller: scrollController,
                      itemCount: widget.controller.recipes.length,
                      itemBuilder: (context, i) {
                        final r = widget.controller.recipes[i];
                        return Card(
                          margin: const EdgeInsets.only(bottom: 16),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: () => _showRecipeDetail(r),
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Expanded(
                                        child: Text(r.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF0F766E))),
                                      ),
                                      const Icon(Icons.chevron_right, color: Colors.grey),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Text(r.description, style: TextStyle(color: Colors.grey.shade700)),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              )
            ],
          ),
        ),
      ),
    );
  }

  void _showRecipeDetail(RecipeSuggestion recipe) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => RecipeDetailSheet(
        recipe: recipe,
        currentIngredients: widget.controller.items.map((i) => i.name).toList(),
      ),
    );
  }

  // ── 기능 로직들 ──

  Future<void> _captureReceipt(ImageSource source) async {
    final photo = await _imagePicker.pickImage(source: source);
    if (photo == null || !mounted) return;
    final croppedPath = await Navigator.push<String>(context, MaterialPageRoute(builder: (_) => ReceiptCropScreen(imagePath: photo.path)));
    if (croppedPath == null || !mounted) return;
    try {
      final result = await widget.controller.scanReceipt(croppedPath);
      if (!mounted) return;
      final List<String>? selected = await showModalBottomSheet<List<String>>(
        context: context,
        builder: (_) => ReceiptCandidatesSheet(candidates: result.candidates, rawText: result.rawText),
      );
      if (selected != null) {
        for (final name in selected) {
          await _openItemEditor(source: ItemSource.receipt, prefillName: name);
        }
      }
    } catch (e) { _showMessage('영수증 분석 실패'); }
  }

  Future<void> _openBarcodeScanner() async {
    final String? barcode = await Navigator.push<String>(context, MaterialPageRoute(builder: (_) => const BarcodeScannerScreen()));
    if (barcode == null || !mounted) return;
    
    try {
      final lookup = await widget.controller.lookupBarcodeProduct(barcode);
      
      if (lookup == null) {
        // 데이터가 없는 경우 처리
        if (!mounted) return;
        final bool? addNew = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('정보 없음'),
            content: const Text('데이터베이스에 해당 바코드 정보가 없습니다.\n직접 정보를 등록하시겠습니까? 등록하면 다음번엔 자동으로 불러옵니다.'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('아니오')),
              FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('네, 등록할게요')),
            ],
          ),
        );

        if (addNew == true) {
          final newItem = await _openItemEditor(source: ItemSource.barcode, barcode: barcode);
          if (newItem != null) {
            // 공유 DB에도 저장
            await widget.controller.addFoodToGlobalDb(
              barcode: barcode,
              name: newItem.name,
              category: newItem.category,
            );
          }
        }
        return;
      }

      _openItemEditor(
        source: ItemSource.barcode,
        prefillName: lookup.productName,
        prefillCategory: lookup.productType,
        barcode: barcode,
        prefillNote: lookup.buildPrefillNote(),
      );
    } on AiRecipeException catch (e) {
      if (mounted) {
        _showMessage(e.message);
        _openAiSettings(); // API 키가 없으면 설정 화면 오픈
      }
    } catch (e) {
      _showMessage('상품 정보를 불러올 수 없습니다.');
      _openItemEditor(source: ItemSource.barcode, barcode: barcode);
    }
  }

  Future<FridgeItem?> _openItemEditor({required ItemSource source, FridgeItem? item, String? prefillName, String? prefillCategory, String? prefillNote, String? barcode}) async {
    final result = await showModalBottomSheet<FridgeItem>(
      context: context,
      isScrollControlled: true,
      builder: (_) => ItemEditorSheet(
        source: source,
        item: item,
        prefillName: prefillName,
        prefillCategory: prefillCategory,
        prefillNote: prefillNote,
        barcode: barcode,
        controller: widget.controller,
      ),
    );
    if (result != null) {
      if (item == null) await widget.controller.addItem(result);
      else { await widget.controller.removeItem(item.id); await widget.controller.addItem(result); }
    }
    return result;
  }

  Future<bool> _confirmRemove(FridgeItem item) async {
    final action = await showDialog<_DeleteAction>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('${item.name} 삭제'),
        content: const Text('수량을 1개 줄이거나 전체를 삭제하시겠습니까?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, _DeleteAction.decrease),
            child: const Text('1개 사용'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, _DeleteAction.removeAll),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('전체 삭제'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, null),
            child: const Text('취소', style: TextStyle(color: Colors.grey)),
          ),
        ],
      ),
    );

    if (action == _DeleteAction.decrease) {
      await widget.controller.decreaseItemQuantity(item.id);
      return false; // 수량만 줄이는 것이므로 리스트에서 사라지는 애니메이션(Dismiss)은 안 함
    } else if (action == _DeleteAction.removeAll) {
      await widget.controller.removeItem(item.id);
      return true; // 전체 삭제이므로 애니메이션 실행
    }
    return false;
  }

  Future<void> _bulkDelete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('항목 삭제'),
        content: Text('선택한 ${_selectedIds.length}개의 항목을 모두 삭제할까요?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('취소')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), style: FilledButton.styleFrom(backgroundColor: Colors.red), child: const Text('삭제')),
        ],
      ),
    );
    if (confirmed != true) return;

    final copy = _selectedIds.toList();
    for (final id in copy) await widget.controller.removeItem(id);
    setState(() { _isSelectionMode = false; _selectedIds.clear(); });
  }

  Future<void> _openAiSettings() async {
    await showModalBottomSheet<void>(context: context, isScrollControlled: true, builder: (_) => AiSettingsSheet(controller: widget.controller));
  }

  void _recoverLostReceiptCapture() async {
    final response = await _imagePicker.retrieveLostData();
    if (response.isEmpty || response.file == null || !mounted) return;
  }

  void _showGuideDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.auto_awesome_rounded, color: Colors.teal),
            SizedBox(width: 8),
            Text('AI 레시피 추천 가이드'),
          ],
        ),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  '무료로 AI 레시피 추천을 받기 위해 Gemini API 키를 발급받고 등록하는 방법입니다.',
                  style: TextStyle(fontSize: 13, color: Colors.grey),
                ),
                const SizedBox(height: 20),
                _GuideStep(
                  step: '1',
                  title: 'Google AI Studio 접속',
                  description: 'Google AI Studio에 로그인한 후, 우측 상단의 "API 키 만들기" 버튼을 클릭합니다.',
                  imagePath: 'assets/guide/guide_step1.png',
                  actionLabel: '바로가기',
                  onAction: () async {
                    final url = Uri.parse('https://aistudio.google.com/app/apikey?hl=ko');
                    if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {
                      _showMessage('링크를 열 수 없습니다.');
                    }
                  },
                ),
                _GuideStep(
                  step: '2',
                  title: 'API 키 복사',
                  description: '목록에 생성된 API 키 옆의 복사 아이콘을 눌러 키를 복사합니다.',
                  imagePath: 'assets/guide/guide_step2.png',
                ),
                _GuideStep(
                  step: '3',
                  title: '앱에 등록하기',
                  description: '앱의 [프로필 및 AI 설정] 또는 [AI 간편 설정] 메뉴에서 "Gemini API Key"란에 붙여넣고 저장하세요.',
                  imagePath: 'assets/guide/guide_step3.png',
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('확인')),
        ],
      ),
    );
  }

  void _showMessage(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }
}

class _HeroBadge extends StatelessWidget {
  const _HeroBadge({required this.icon, required this.value, required this.label, required this.accent});
  final IconData icon;
  final String value, label;
  final Color accent;
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(color: Colors.white.withOpacity(0.12), borderRadius: BorderRadius.circular(14)),
      child: Row(children: [
        Icon(icon, color: accent, size: 16),
        const SizedBox(width: 6),
        Text(value, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        const SizedBox(width: 4),
        Text(label, style: TextStyle(color: Colors.white.withOpacity(0.6), fontSize: 11)),
      ]),
    );
  }
}

class _GuideStep extends StatelessWidget {
  const _GuideStep({
    required this.step,
    required this.title,
    required this.description,
    this.imagePath,
    this.actionLabel,
    this.onAction,
  });

  final String step;
  final String title;
  final String description;
  final String? imagePath;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 12,
                backgroundColor: const Color(0xFF0F766E),
                child: Text(
                  step,
                  style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
              ),
              if (actionLabel != null && onAction != null)
                TextButton(
                  onPressed: onAction,
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    foregroundColor: Colors.blue,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(actionLabel!),
                      const Icon(Icons.open_in_new, size: 14),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            description,
            style: TextStyle(color: Colors.grey.shade700, fontSize: 14, height: 1.5),
          ),
          if (imagePath != null) ...[
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.asset(
                imagePath!,
                errorBuilder: (context, error, stackTrace) => Container(
                  width: double.infinity,
                  height: 150,
                  color: Colors.grey.shade200,
                  child: const Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.image_not_supported_outlined, color: Colors.grey),
                      SizedBox(height: 8),
                      Text('이미지를 assets 폴더에 추가해주세요', style: TextStyle(color: Colors.grey, fontSize: 12)),
                    ],
                  ),
                ),
              ),
            ),
          ],
          // 이미지가 아직 프로젝트에 추가되지 않았을 수 있으므로, 
          // 현재는 이미지가 없는 상태로 예쁘게 보이도록 디자인했습니다.
        ],
      ),
    );
  }
}
