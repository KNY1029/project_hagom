import 'package:flutter/material.dart';

import '../constants/app_colors.dart';
import '../constants/tutorial_keys.dart';
import '../models/medication_item.dart';
import '../models/habit_item.dart';
import '../models/task_item.dart';
import '../state/app_state_manager.dart';
import '../widgets/celebration_toast.dart';
import '../widgets/app_time_picker.dart';

/// 📅 [달력 & 할일 탭: 복약(바)·습관(바탕)·할일(핀) 3대 요소 1:1 독립 규격]
///
/// 1. 날짜 셀 컬러링 알고리즘:
///    - 습관(바탕색): 100% 실천 시 셀 전체 연초록 파스텔 틴트(#E6F8F0) / 미완료 시 흰색
///    - 복약(하단 바, 3.5px): 100% 완료 시 딥 포레스트 그린 바(#044E36) / 처방약 미복용 시 레드 바(#EF4444) / 일부 미완료 시 파스텔 연보라 바(#B39DDB)
///    - 할일(모서리 핀, 5.5px): 완료 시 딥 포레스트 그린 핀(#044E36) / 미완료 시 밝은 파스텔 연보라 핀(#C4B5FD)
///    - 오늘 날짜: 보라색 테두리(#7B61A8)
///    - 미래 날짜: 진행도 바/틴트 일체 미표시 (완전 깨끗한 초기화)
/// 2. 데일리 상세 아코디언:
///    - 날짜 터치 시 하단에 그날의 종합 복약/습관/할일 브리핑 펼침
///    - 과거 날짜 복약 완료 사후 수정 지원 ➔ "소급 축하 토스트" 즉시 발동!
/// 3. 할일 관리:
///    - 체크박스 완료 토글
///    - [+ 할일 추가] 모달 지원
class _TaskMemoDialog extends StatefulWidget {
  const _TaskMemoDialog({required this.initialMemo});

  final String initialMemo;

  @override
  State<_TaskMemoDialog> createState() => _TaskMemoDialogState();
}

class _TaskMemoDialogState extends State<_TaskMemoDialog> {
  late final TextEditingController _controller =
      TextEditingController(text: widget.initialMemo);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
    titlePadding: const EdgeInsets.fromLTRB(24, 12, 8, 0),
    contentPadding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
    actionsPadding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
    title: Row(
      children: [
        const Expanded(child: Text('할일 메모')),
        IconButton(
          tooltip: '닫기',
          visualDensity: VisualDensity.compact,
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.close),
        ),
      ],
    ),
    content: SizedBox(
      width: 360,
      child: TextField(
        controller: _controller,
        minLines: 3,
        maxLines: 8,
        keyboardType: TextInputType.multiline,
        decoration: const InputDecoration(
          hintText: '메모를 입력하세요',
          border: OutlineInputBorder(),
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(_controller.text),
        child: const Text('저장'),
      ),
    ],
  );
}

class CalendarTabView extends StatefulWidget {
  const CalendarTabView({super.key});

  @override
  State<CalendarTabView> createState() => _CalendarTabViewState();
}

class _CalendarTabViewState extends State<CalendarTabView> {
  final AppStateManager _state = AppStateManager();
  late DateTime _selectedDate;
  late DateTime _currentMonth;
  bool _isMedDetailsExpanded = false; // 복약 상세 펼침 여부 (기본은 접힘)
  bool _isHabitDetailsExpanded = false; // 습관 현황 상세 펼침 여부 (기본은 접힘)
  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedDate = DateTime(now.year, now.month, now.day);
    _currentMonth = DateTime(now.year, now.month, 1);
    _state.addListener(_onStateChange);
    _state.onOpenCalendarLegend = () {
      if (mounted) _showCalendarLegend();
    };
  }

  @override
  void dispose() {
    _state.onOpenCalendarLegend = null;
    _state.removeListener(_onStateChange);
    super.dispose();
  }

  void _onStateChange() {
    if (!mounted) return;
    if (_state.requestedCalendarDate != null) {
      final req = _state.requestedCalendarDate!;
      setState(() {
        _selectedDate = DateTime(req.year, req.month, req.day);
        _currentMonth = DateTime(req.year, req.month, 1);
      });
      _state.requestedCalendarDate = null;
    } else {
      setState(() {});
    }
  }

  // 월 이동
  void _changeMonth(int delta) {
    setState(() {
      _currentMonth = DateTime(
        _currentMonth.year,
        _currentMonth.month + delta,
        1,
      );
    });
  }

  // 오늘로 이동
  void _goToToday() {
    final now = DateTime.now();
    setState(() {
      _currentMonth = DateTime(now.year, now.month, 1);
      _selectedDate = DateTime(now.year, now.month, now.day);
    });
  }

  TimeOfDay? _parseTaskTime(String value) {
    final match = RegExp(r'^(오전|오후)\s*(\d{1,2}):(\d{2})$').firstMatch(value);
    if (match == null) return null;
    var hour = int.tryParse(match.group(2) ?? '');
    final minute = int.tryParse(match.group(3) ?? '');
    if (hour == null || minute == null || hour < 1 || hour > 12 || minute > 59) {
      return null;
    }
    if (match.group(1) == '오후' && hour != 12) hour += 12;
    if (match.group(1) == '오전' && hour == 12) hour = 0;
    return TimeOfDay(hour: hour, minute: minute);
  }

  Future<void> _showCalendarLegend() async {
    // 다크모드 여부 판단 (전색맹 포함 모든 테마 대응)
    final bool isDarkLegend = AppColors.background == AppColors.darkTheme.background ||
        (AppColors.achromatopsiaModeEnabled &&
            (AppColors.background == const Color(0xFF121212) ||
                AppColors.background == const Color(0xFF181818)));
    final Color legendStrokeColor = isDarkLegend ? const Color(0xFFCCCCCC) : const Color(0xFF333333);
    final Color legendDotColor = isDarkLegend ? const Color(0xFFCCCCCC) : const Color(0xFF222222);
    final Color monoFilledDotColor = isDarkLegend ? const Color(0xFFCCCCCC) : const Color(0xFF555555);
    // 일반(비전색맹) 모드 미완료 색상: 다크모드에서는 더 밝게
    final Color normalMedPartialColor = isDarkLegend ? const Color(0xFFB0B8C8) : const Color(0xFF9CA3AF);
    final Color normalTaskPartialColor = isDarkLegend ? const Color(0xFFAAAAAA) : const Color(0xFFD1D5DB);

    Widget row({required Widget marker, required String label}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          SizedBox(width: 42, child: Center(child: marker)),
          const SizedBox(width: 10),
          Expanded(child: Text(label, style: const TextStyle(fontSize: 14))),
        ],
      ),
    );
    Widget bar(Color color) => Container(
      width: 28,
      height: 4,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(4),
      ),
    );
    Widget dot(Color color) => Container(
      width: 12,
      height: 12,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
    Widget outlinedDot({required bool filled}) => Container(
      width: 12,
      height: 12,
      decoration: BoxDecoration(
        color: filled ? monoFilledDotColor : Colors.transparent,
        shape: BoxShape.circle,
        border: Border.all(color: legendStrokeColor, width: 1.5),
      ),
    );
    Widget outlineBar() => Container(
      width: 28,
      height: 6,
      decoration: BoxDecoration(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(2),
        border: Border.all(color: legendStrokeColor, width: 1.4),
      ),
    );
    Widget dottedBar() => SizedBox(
      width: 28,
      height: 5,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: List.generate(
          5,
          (_) => Container(
            width: 4,
            height: 4,
            decoration: BoxDecoration(
              color: legendDotColor,
              shape: BoxShape.circle,
            ),
          ),
        ),
      ),
    );
    Widget cell(Color color) => Container(
      width: 15,
      height: 15,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(3),
        border: Border.all(color: AppColors.divider),
      ),
    );
    Widget plainCell(Color color) => Container(
      width: 15,
      height: 15,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(3),
      ),
    );
    Widget monoCell({required Color fill, required bool strong}) => Container(
      width: 15,
      height: 15,
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(3),
        border: Border.all(
          color: legendStrokeColor,
          width: strong ? 1.5 : 1,
        ),
      ),
    );

    if (_state.isTutorialDemoMode) {
      _state.setTutorialCalendarLegendDialogOpen(true);
    }

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('달력 표시 안내'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (AppColors.achromatopsiaModeEnabled) ...[
              row(marker: dottedBar(), label: '처방약 미복용 · 점선'),
              row(marker: bar(AppColors.successGreen), label: '복약 완료 · 채운 바'),
              row(marker: outlineBar(), label: '일부 복용 · 테두리 바'),
              const Divider(),
              row(marker: outlinedDot(filled: false), label: '할일 미완료 · 빈 원'),
              row(marker: outlinedDot(filled: true), label: '할일 완료 · 채운 원'),
              const Divider(),
              row(marker: plainCell(AppColors.successBg), label: '습관 완료'),
              row(marker: plainCell(AppColors.cardSurface), label: '습관 미완료'),
            ] else ...[
              row(marker: bar(AppColors.missedRed), label: '처방약 미복용'),
              row(marker: bar(AppColors.successGreen), label: '복약 완료'),
              row(marker: bar(normalMedPartialColor), label: '복약 미완료'),
              const Divider(),
              row(marker: dot(AppColors.successGreen), label: '할일 완료'),
              row(marker: dot(normalTaskPartialColor), label: '할일 미완료'),
              const Divider(),
              row(marker: cell(AppColors.successBg), label: '습관 완료'),
              row(marker: cell(AppColors.cardSurface), label: '습관 미완료'),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('확인'),
          ),
        ],
      ),
    );

    if (_state.isTutorialDemoMode) {
      _state.markTutorialCalendarLegendViewed();
    }
  }

  // 🌟 [전체 달 공통 완료 초록 컬러]: 5월의 싱그럽고 선명한 에메랄드 그린 (Emerald 600 #059669)으로 통일!
  Color _getDoneGreenColor(int m) {
    return AppColors.successGreen;
  }

  // 할일/한일 추가 및 수정 모달
  void _showTaskModal({TaskItem? task}) {
    final titleCtrl = TextEditingController(text: task?.title ?? '');
    final memoCtrl = TextEditingController(text: task?.memo ?? '');
    String? selectedTime = task?.time;
    // 다중 선택 알림 목록
    final List<String> selectedReminders = List<String>.from(
      task?.reminders ?? ['정시', '하루 전'],
    );
    if (selectedTime == null) {
      selectedReminders
        ..remove('정시')
        ..remove('30분 전')
        ..remove('1시간 전')
        ..removeWhere((item) => item.contains('시간') || item.contains('분'));
      if (!selectedReminders.contains('하루 전')) selectedReminders.add('하루 전');
    }
    bool isRepeated = task?.isRepeated ?? false;
    String repeatCycle = task?.repeatCycle ?? '매주 특정 요일';
    final List<String> selectedRepeatDays = List<String>.from(
      task?.repeatDays ?? [],
    );
    final availableReminders = selectedTime == null
        ? ['당일', '하루 전']
        : ['정시', '30분 전', '1시간 전', '하루 전'];
    final weekDayLabels = ['월', '화', '수', '목', '금', '토', '일'];

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final isPast = _selectedDate.isBefore(today);
    final modalActionName = task != null
        ? '일정 수정'
        : (isPast ? '한일 추가' : '할일 추가');

    showModalBottomSheet(
      context: context,
      useRootNavigator: false,
      isScrollControlled: true,
      requestFocus: false,
      backgroundColor: Colors.transparent,
      builder: (mCtx) => StatefulBuilder(
        builder: (ctx, setMState) => Container(
          margin: const EdgeInsets.only(bottom: 8, left: 12, right: 12),
          decoration: BoxDecoration(
            color: AppColors.cardSurface,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.12),
                blurRadius: 16,
                offset: const Offset(0, -4),
              ),
            ],
          ),
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '${_selectedDate.month}월 ${_selectedDate.day}일 $modalActionName',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.close, color: AppColors.textSecondary),
                      onPressed: () => Navigator.of(ctx).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: titleCtrl,
                  decoration: InputDecoration(
                    hintText: '',
                    filled: true,
                    fillColor: AppColors.inputSurface,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide(color: AppColors.divider),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide(color: AppColors.primaryPurple),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: memoCtrl,
                  minLines: 2,
                  maxLines: 4,
                  keyboardType: TextInputType.multiline,
                  decoration: InputDecoration(
                    labelText: '추가 설명 (선택)',
                    hintText: '장소, 준비물 등 필요한 정보를 적어 주세요',
                    alignLabelWithHint: true,
                    filled: true,
                    fillColor: AppColors.inputSurface,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide(color: AppColors.divider),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide(color: AppColors.primaryPurple),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                  ),
                ),
                const SizedBox(height: 14),

                // 시간 선택 버튼
                Row(
                  children: [
                    Text(
                      '예정 시각',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    TextButton(
                        onPressed: () => setMState(() {
                          selectedTime = null;
                          selectedReminders
                            ..remove('정시')
                            ..remove('30분 전')
                            ..remove('1시간 전')
                            ..removeWhere((item) => item.contains('시간') || item.contains('분'));
                          if (!selectedReminders.contains('하루 전')) {
                            selectedReminders.add('하루 전');
                          }
                          availableReminders
                            ..clear()
                            ..addAll(['당일', '하루 전']);
                        }),
                        child: const Text('시각 설정 안 함'),
                      ),
                    const Spacer(),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: AppColors.divider),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      onPressed: () async {
                        final t = await AppTimePicker.show(
                          context,
                          initialTime: selectedTime == null ? null : _parseTaskTime(selectedTime!),
                          title: '예정 시각 설정',
                        );
                        if (t == null) return;
                        setMState(() {
                          final p = t.period == DayPeriod.am ? '오전' : '오후';
                          final h = t.hourOfPeriod == 0 ? 12 : t.hourOfPeriod;
                          selectedTime = '$p $h:${t.minute.toString().padLeft(2, '0')}';
                          availableReminders..clear()..addAll(['정시', '30분 전', '1시간 전', '하루 전']);
                          selectedReminders.remove('당일');
                          if (selectedReminders.isEmpty) selectedReminders.add('정시');
                        });
                      },
                      child: Text(selectedTime ?? '시각 미설정'),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // 🔔 알림 설정
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '알림 설정 (중복 선택 가능)',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    TextButton(
                        style: TextButton.styleFrom(
                          padding: EdgeInsets.zero,
                          minimumSize: Size.zero,
                        ),
                        onPressed: () {
                        // 🌟 복합 시간(N시간 N분 전) 및 N일 전 직접 추가 다이얼로그
                        String mode = selectedTime == null ? '일' : '시간/분';
                        int? hours;
                        int? minutes;
                        int days = 1;
                        showDialog(
                          context: context,
                          builder: (dCtx) => StatefulBuilder(
                            builder: (ctx, setDState) => AlertDialog(
                              title: const Text(
                                '직접 알림 추가',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              content: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  // 모드 선택 탭
                                  Row(
                                    children: [
                                      if (selectedTime != null)
                                        ChoiceChip(
                                        label: const Text('시간 / 분 전'),
                                        selected: mode == '시간/분',
                                        showCheckmark: false,
                                        selectedColor: AppColors.lightLavender,
                                        onSelected: (_) =>
                                            setDState(() => mode = '시간/분'),
                                      ),
                                      const SizedBox(width: 8),
                                      ChoiceChip(
                                        label: const Text('며칠 전'),
                                        selected: mode == '일',
                                        showCheckmark: false,
                                        selectedColor: AppColors.lightLavender,
                                        onSelected: (_) =>
                                            setDState(() => mode = '일'),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 14),

                                  if (mode == '시간/분')
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        SizedBox(
                                          width: 50,
                                          child: TextField(
                                            keyboardType: TextInputType.number,
                                            decoration: const InputDecoration(
                                              hintText: '',
                                              contentPadding:
                                                  EdgeInsets.symmetric(
                                                    horizontal: 8,
                                                    vertical: 8,
                                                  ),
                                              border: OutlineInputBorder(
                                                borderRadius: BorderRadius.all(
                                                  Radius.circular(8),
                                                ),
                                              ),
                                            ),
                                            onChanged: (v) =>
                                                hours = int.tryParse(v),
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                        const Text(
                                          '시간',
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        SizedBox(
                                          width: 50,
                                          child: TextField(
                                            keyboardType: TextInputType.number,
                                            decoration: const InputDecoration(
                                              hintText: '',
                                              contentPadding:
                                                  EdgeInsets.symmetric(
                                                    horizontal: 8,
                                                    vertical: 8,
                                                  ),
                                              border: OutlineInputBorder(
                                                borderRadius: BorderRadius.all(
                                                  Radius.circular(8),
                                                ),
                                              ),
                                            ),
                                            onChanged: (v) =>
                                                minutes = int.tryParse(v),
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                        const Text(
                                          '분 전',
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    )
                                  else
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        SizedBox(
                                          width: 60,
                                          child: TextField(
                                            keyboardType: TextInputType.number,
                                            decoration: const InputDecoration(
                                              hintText: '',
                                              contentPadding:
                                                  EdgeInsets.symmetric(
                                                    horizontal: 8,
                                                    vertical: 8,
                                                  ),
                                              border: OutlineInputBorder(
                                                borderRadius: BorderRadius.all(
                                                  Radius.circular(8),
                                                ),
                                              ),
                                            ),
                                            onChanged: (v) =>
                                                days = int.tryParse(v) ?? 0,
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        const Text(
                                          '일 전',
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                ],
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.of(dCtx).pop(),
                                  child: Text(
                                    '취소',
                                    style: TextStyle(
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ),
                                ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.primaryPurple,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                  ),
                                  onPressed: () {
                                    String customRem = '';
                                    final h = hours ?? 0;
                                    final m = minutes ?? 0;
                                    if (mode == '시간/분') {
                                      if (selectedTime == null) return;
                                      if (h > 0 && m > 0) {
                                        customRem = '$h시간 $m분 전';
                                      } else if (h > 0) {
                                        customRem = '$h시간 전';
                                      } else if (m > 0) {
                                        customRem = '$m분 전';
                                      } else {
                                        return;
                                      }
                                    } else {
                                      if (days < 1) return;
                                      customRem = '$days일 전';
                                    }

                                    if (!availableReminders.contains(
                                      customRem,
                                    )) {
                                      availableReminders.add(customRem);
                                    }
                                    if (!selectedReminders.contains(
                                      customRem,
                                    )) {
                                      selectedReminders.add(customRem);
                                    }
                                    setMState(() {});
                                    Navigator.of(dCtx).pop();
                                  },
                                  child: const Text(
                                    '추가',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                        },
                        child: Text(
                          '직접 추가',
                          style: TextStyle(
                          fontSize: 12,
                          color: AppColors.primaryPurple,
                          fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: availableReminders.map((rem) {
                    final isChecked = selectedReminders.contains(rem);
                    return ChoiceChip(
                      label: Text(rem),
                      selected: isChecked,
                      showCheckmark: false,
                      labelStyle: TextStyle(
                        fontSize: 12,
                        fontWeight: isChecked
                            ? FontWeight.bold
                            : FontWeight.w500,
                        color: isChecked
                            ? AppColors.primaryPurple
                            : AppColors.textSecondary,
                      ),
                      selectedColor: AppColors.lightLavender,
                      backgroundColor: AppColors.inputSurface,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                        side: BorderSide(
                          color: isChecked
                              ? AppColors.primaryPurple.withValues(alpha: 0.5)
                              : AppColors.divider,
                        ),
                      ),
                      onSelected: (val) {
                        setMState(() {
                          if (val) {
                            if (selectedTime == null &&
                                (rem == '정시' ||
                                    rem.contains('시간') ||
                                    rem.contains('분'))) {
                              return;
                            }
                            selectedReminders.add(rem);
                          } else {
                            selectedReminders.remove(rem);
                          }
                        });
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 14),

                // 🔁 반복 설정 섹션
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '반복 설정',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    Switch(
                      value: isRepeated,
                      activeThumbColor: AppColors.primaryPurple,
                      onChanged: (val) => setMState(() => isRepeated = val),
                    ),
                  ],
                ),
                if (isRepeated) ...[
                  const SizedBox(height: 6),
                  // 반복 주기 라디오/칩 (매일, 특정 요일, 매달 이 날)
                  Wrap(
                    spacing: 8,
                    children: ['매일', '매주 특정 요일', '매달 이 날'].map((cycle) {
                      final isSel = repeatCycle == cycle;
                      return ChoiceChip(
                        label: Text(cycle),
                        selected: isSel,
                        showCheckmark: false,
                        labelStyle: TextStyle(
                          fontSize: 12,
                          fontWeight: isSel ? FontWeight.bold : FontWeight.w500,
                          color: isSel
                              ? AppColors.primaryPurple
                              : AppColors.textSecondary,
                        ),
                        selectedColor: AppColors.lightLavender,
                        backgroundColor: AppColors.inputSurface,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                          side: BorderSide(
                            color: isSel
                                ? AppColors.primaryPurple.withValues(alpha: 0.5)
                                : AppColors.divider,
                          ),
                        ),
                        onSelected: (val) {
                          if (val) setMState(() => repeatCycle = cycle);
                        },
                      );
                    }).toList(),
                  ),
                  if (repeatCycle == '매주 특정 요일') ...[
                    const SizedBox(height: 8),
                    // 요일 다중 선택 칩
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: weekDayLabels.map((day) {
                        final isDaySel = selectedRepeatDays.contains(day);
                        return InkWell(
                          borderRadius: BorderRadius.circular(6),
                          onTap: () {
                            setMState(() {
                              if (isDaySel) {
                                selectedRepeatDays.remove(day);
                              } else {
                                selectedRepeatDays.add(day);
                              }
                            });
                          },
                          child: Container(
                            width: 36,
                            height: 32,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: isDaySel
                                  ? AppColors.lightLavender
                                  : AppColors.inputSurface,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: isDaySel
                                    ? AppColors.primaryPurple
                                    : AppColors.divider,
                              ),
                            ),
                            child: Text(
                              day,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: isDaySel
                                    ? FontWeight.bold
                                    : FontWeight.w500,
                                color: isDaySel
                                    ? AppColors.primaryPurple
                                    : AppColors.textSecondary,
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ],
                const SizedBox(height: 18),

                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryPurple,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    onPressed: () {
                      if (titleCtrl.text.trim().isEmpty) return;
                      if (task != null) {
                        _state.updateTask(
                          id: task.id,
                          title: titleCtrl.text.trim(),
                          memo: memoCtrl.text.trim(),
                          time: selectedTime,
                          reminders: selectedReminders,
                          isRepeated: isRepeated,
                          repeatCycle: repeatCycle,
                          repeatDays: selectedRepeatDays,
                        );
                        Navigator.of(ctx).pop();
                        CelebrationToast.show(
                          context,
                          title: '일정 수정 완료',
                          message: '\'${titleCtrl.text.trim()}\' 내용이 수정되었어요.',
                        );
                      } else {
                        _state.addTask(
                          title: titleCtrl.text.trim(),
                          memo: memoCtrl.text.trim(),
                          date: _selectedDate,
                          time: selectedTime,
                          reminders: selectedReminders,
                          isRepeated: isRepeated,
                          repeatCycle: repeatCycle,
                          repeatDays: selectedRepeatDays,
                        );
                        Navigator.of(ctx).pop();
                        CelebrationToast.show(
                          context,
                          title: isPast ? '한일 등록 완료' : '새 일정 등록 완료',
                          message: '\'${titleCtrl.text.trim()}\' 일정이 기록되었어요.',
                        );
                      }
                    },
                    child: Text(
                      task != null ? '수정 완료' : '일정 저장',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showTaskMemoEditor(TaskItem task) async {
    final editable = !_selectedDate.isAfter(DateTime.now());
    if (!editable) {
      await showDialog<void>(
        context: context,
        useRootNavigator: false,
        requestFocus: false,
        builder: (dialogContext) => AlertDialog(
          title: const Text('할일 메모'),
          content: SizedBox(
            width: 360,
            child: SingleChildScrollView(child: SelectableText(task.memo.isEmpty ? '메모가 없어요.' : task.memo)),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('닫기'),
            ),
          ],
        ),
      );
      return;
    }

    final result = await showDialog<String>(
      context: context,
      useRootNavigator: false,
      requestFocus: false,
      builder: (dialogContext) => _TaskMemoDialog(initialMemo: task.memo),
    );
    if (result == null || !mounted) return;
    _state.updateTaskMemo(task.id, result);
  }

  // 🌟 과거 복약 완료 기록 시 복용 시간 묻는 다이얼로그 (모름/기억 안 남 포함!)
  void _showPastMedTimeDialog(MedicationItem med, int slotIdx, DoseSlot slot) {
    showDialog(
      context: context,
      builder: (dCtx) => AlertDialog(
        title: Text(
          '${med.name} ${slot.label} 복약 기록',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${_selectedDate.month}월 ${_selectedDate.day}일에 이 약을 어떻게 하셨나요?',
            ),
            const SizedBox(height: 8),
            Text(
              '복용하지 않으셨다면 [미복용으로 기록]을, 복용하셨다면 복용 시각을 선택해 주세요.',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
          ],
        ),
        actions: [
          // 1) 🌟 미복용으로 기록 버튼 (완료했다가 취소할 필요 없이 원클릭 미복용 처리!)
          TextButton(
            onPressed: () {
              Navigator.of(dCtx).pop();
              _state.setPastSlotCompleted(_selectedDate, med.id, slotIdx, false);
              CelebrationToast.show(
                context,
                title: '미복용 기록 완료',
                message: '${med.name} ${slot.label} 미복용으로 기록했어요.',
              );
            },
            child: Text(
              '미복용으로 기록',
              style: TextStyle(
                color: AppColors.primaryPurple,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          // 2) 기억 안 남 버튼
          TextButton(
            onPressed: () {
              Navigator.of(dCtx).pop();
              _state.setPastSlotCompleted(_selectedDate, med.id, slotIdx, true);
              CelebrationToast.show(
                context,
                title: '소중한 기록 완료',
                message: '${med.name} ${slot.label} 복용을 기록했어요 (복용 시간 미지정).',
              );
            },
            child: Text(
              '기억 안 남 (모름)',
              style: TextStyle(color: AppColors.textSecondary),
            ),
          ),
          // 3) 예정 시각 그대로 복용 버튼
          TextButton(
            onPressed: () {
              Navigator.of(dCtx).pop();
              _state.setPastSlotCompleted(
                _selectedDate,
                med.id,
                slotIdx,
                true,
                takenTime: slot.scheduledTime,
              );
              CelebrationToast.show(
                context,
                title: '소중한 기록 완료',
                message: '${med.name} ${slot.label} 예정 시각에 잘 챙겨 드셨어요.',
              );
            },
            child: Text(
              '${slot.scheduledTime ?? '예정 시각'}에 복용',
              style: TextStyle(
                color: AppColors.primaryPurple,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          // 4) 직접 시간 선택 버튼
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryPurple,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            onPressed: () async {
              Navigator.of(dCtx).pop();
              final t = await AppTimePicker.show(
                context,
                initialTime: null,
                title: '${med.name} 복용 시각',
              );
              final timeStr = t != null
                  ? '${t.period == DayPeriod.am ? '오전' : '오후'} ${t.hourOfPeriod == 0 ? 12 : t.hourOfPeriod}:${t.minute.toString().padLeft(2, '0')}'
                  : '복용 완료';
              _state.setPastSlotCompleted(
                _selectedDate,
                med.id,
                slotIdx,
                true,
                takenTime: timeStr,
              );
              CelebrationToast.show(
                context,
                title: '소중한 기록 완료',
                message: '${med.name} $timeStr에 복약한 기록을 남겼어요.',
              );
            },
            child: Text(
              '직접 시간 입력',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // 과거 복약 되돌리기 확인 다이얼로그
  void _showPastMedRevertDialog(
    MedicationItem med,
    int slotIdx,
    DoseSlot slot,
  ) {
    showDialog(
      context: context,
      builder: (dCtx) => AlertDialog(
        title: const Text(
          '복약 상태 되돌리기',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        content: Text(
          '${_selectedDate.month}월 ${_selectedDate.day}일 \'${med.name} ${slot.label}\' 복약 완료 기록을 미복용(미완료)으로 되돌릴까요?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dCtx).pop(),
            child: Text('취소', style: TextStyle(color: AppColors.textSecondary)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.warmBrown,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            onPressed: () {
              Navigator.of(dCtx).pop();
              _state.setPastSlotCompleted(_selectedDate, med.id, slotIdx, false);
              CelebrationToast.show(
                context,
                title: '되돌리기 완료',
                message: '${med.name} ${slot.label} 상태를 미복용으로 되돌렸어요.',
              );
            },
            child: Text(
              '되돌리기 확정',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // 과거 습관 되돌리기 확인 다이얼로그
  void _showPastHabitRevertDialog(HabitItem habit) {
    showDialog(
      context: context,
      builder: (dCtx) => AlertDialog(
        title: const Text(
          '습관 상태 되돌리기',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        content: Text(
          '${_selectedDate.month}월 ${_selectedDate.day}일 \'${habit.title}\' 실천 상태를 대기로 되돌릴까요?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dCtx).pop(),
            child: Text('취소', style: TextStyle(color: AppColors.textSecondary)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.warmBrown,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            onPressed: () {
              Navigator.of(dCtx).pop();
              _state.resetPastHabitProgress(_selectedDate, habit.id);
              CelebrationToast.show(
                context,
                title: '되돌리기 완료',
                message: '\'${habit.title}\' 실천 상태를 대기로 되돌렸어요.',
              );
            },
            child: const Text(
              '되돌리기 확정',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // 🌟 주간 목표 이미 달성 시 다른 날짜에서 안내만 단정하게 표시하는 알림 다이얼로그
  void _showWeeklyHabitGoalReachedDialog(
    HabitItem habit,
    List<String> weeklyDays,
    int targetPerWeek,
  ) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(Icons.info_outline, color: AppColors.primaryPurple, size: 22),
            const SizedBox(width: 8),
            const Text(
              '주간 목표 달성 완료',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ],
        ),
        content: Text(
          '\'${habit.title}\'은(는) 이미 이번 주(${weeklyDays.join(', ')}요일)에 주간 목표(주 $targetPerWeek회)를 모두 달성했어요.\n\n이 날짜(${_selectedDate.month}월 ${_selectedDate.day}일)로 실천 기록을 변경하시려면, 먼저 완료했던 ${weeklyDays.join(', ')}요일에서 완료를 취소한 후 진행해주세요.',
          style: TextStyle(
            fontSize: 13.5,
            height: 1.5,
            color: AppColors.textPrimary,
          ),
        ),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryPurple,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text(
              '확인',
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  // 🌟 과거 습관 탭 시 분기: 주간 목표 초과 시 안내 팝업, 아니면 소급 수정 다이얼로그
  void _onHabitBadgeTap(HabitItem habit, bool isFull, bool isPart) {
    final bool isWeekly = habit.isWeeklyFrequencyHabit;
    if (isWeekly) {
      final weeklyDays = _state.weeklyHabitCompletionDaysForDate(habit, _selectedDate);
      final weeklyMatch = RegExp(r'주\s*(\d+)회').firstMatch(habit.recurrenceSummary);
      final targetPerWeek = int.tryParse(weeklyMatch?.group(1) ?? '1') ?? 1;

      final bool isDoneOnSelectedDate = isFull;
      final bool isMaxWeeklyCompletedElsewhere = !isDoneOnSelectedDate && weeklyDays.length >= targetPerWeek;

      if (isMaxWeeklyCompletedElsewhere) {
        // 🌟 사용자가 요청한 깔끔한 안내 전용 다이얼로그 팝업!
        _showWeeklyHabitGoalReachedDialog(habit, weeklyDays, targetPerWeek);
        return;
      }
    }

    _showPastHabitChoiceDialog(habit, isFull, isPart);
  }

  // 🌟 과거 습관 수정 시 바로 바뀌지 않고 상태를 신중히 선택하는 다이얼로그
  void _showPastHabitChoiceDialog(HabitItem habit, bool isFull, bool isPart) {
    // 해당 날짜(_selectedDate)에 직접 완료한 상태인지
    final bool isDoneOnSelectedDate = isFull;

    showDialog(
      context: context,
      builder: (dCtx) => AlertDialog(
        title: Text(
          '\'${habit.title}\' 실천 기록',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${_selectedDate.month}월 ${_selectedDate.day}일에 이 습관을 어떻게 실천하셨나요?',
            ),
          ],
        ),
        actions: [
          // 1) 대기 / 미완료로 되돌리기 (취소)
          TextButton(
            onPressed: () {
              Navigator.of(dCtx).pop();
              _state.resetPastHabitProgress(_selectedDate, habit.id);
              final now = DateTime.now();
              final today = DateTime(now.year, now.month, now.day);
              final isPast = _selectedDate.isBefore(today);
              CelebrationToast.show(
                context,
                title: isDoneOnSelectedDate
                    ? '실천 기록 취소'
                    : (isPast ? '미완료 상태로 변경' : '대기 상태로 변경'),
                message: isDoneOnSelectedDate
                    ? '\'${habit.title}\' 실천 기록을 취소했어요.'
                    : (isPast
                        ? '\'${habit.title}\'을(를) 미완료로 기록했어요.'
                        : '\'${habit.title}\'을(를) 대기로 변경했어요.'),
              );
            },
            child: Text(
              isDoneOnSelectedDate ? '완료 취소' : '미완료',
              style: TextStyle(
                color: isDoneOnSelectedDate ? AppColors.warmBrown : AppColors.textSecondary,
                fontWeight: isDoneOnSelectedDate ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ),
          // 2) 조금 실천 (전색맹 모드에서는 표시 안 함)
          if (!AppColors.achromatopsiaModeEnabled)
            TextButton(
              onPressed: () {
                Navigator.of(dCtx).pop();
                _state.resetPastHabitProgress(_selectedDate, habit.id);
                _state.advancePastHabitProgress(_selectedDate, habit.id);
                CelebrationToast.show(
                  context,
                  title: '작은 발걸음 기록',
                  message: '조금이라도 실천한 것이 정말 큰 의미가 있어요.',
                );
              },
              child: Text(
                '조금 실천',
                style: TextStyle(
                  color: AppColors.partialText,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          // 3) 완료
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryPurple,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            onPressed: () {
              Navigator.of(dCtx).pop();
              _state.resetPastHabitProgress(_selectedDate, habit.id);
              _state.advancePastHabitProgress(_selectedDate, habit.id);
              _state.advancePastHabitProgress(_selectedDate, habit.id);
              CelebrationToast.show(
                context,
                title: '습관 실천 완료',
                message: '\'${habit.title}\' 목표를 달성했어요. 언제든 멋져요.',
              );
            },
            child: const Text(
              '완료',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final daysInMonth = DateUtils.getDaysInMonth(
      _currentMonth.year,
      _currentMonth.month,
    );
    final firstWeekday =
        DateTime(_currentMonth.year, _currentMonth.month, 1).weekday %
        7; // 일요일=0

    final selectedDayTasks = _state.getTasksForDay(_selectedDate);
    final isSelectedDatePast = _selectedDate.isBefore(today);
    final isSelectedDateToday = _selectedDate.isAtSameMomentAs(today);
    final isSelectedDateFuture = _selectedDate.isAfter(today);
    final isSelectedDateBeforeTracking = _state.isBeforeTrackingStart(
      _selectedDate,
    );
    final selectedMedRate = _state.getMedRateForDay(_selectedDate);
    final selectedHabitRate = _state.getHabitRateForDay(_selectedDate);
    final selectedMedComplete =
        !isSelectedDateBeforeTracking &&
        selectedMedRate != null &&
        selectedMedRate >= 1.0;
    final selectedMedPartial =
        !isSelectedDateBeforeTracking &&
        selectedMedRate != null &&
        selectedMedRate > 0.0;
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      children: [
        // 1. 월 네비게이션 헤더
        SizedBox(
          width: double.infinity,
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      '${_currentMonth.year}년 ${_currentMonth.month}월',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.bold,
                        fontFeatures: const [FontFeature.tabularFigures()],
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 2),
                  IconButton(
                    tooltip: '이전 달',
                    icon: Icon(
                      Icons.chevron_left,
                      size: 22,
                      color: AppColors.textSecondary,
                    ),
                    onPressed: () => _changeMonth(-1),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 44,
                      minHeight: 44,
                    ),
                  ),
                  IconButton(
                    tooltip: '다음 달',
                    icon: Icon(
                      Icons.chevron_right,
                      size: 22,
                      color: AppColors.textSecondary,
                    ),
                    onPressed: () => _changeMonth(1),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 44,
                      minHeight: 44,
                    ),
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      minimumSize: const Size(44, 44),
                      tapTargetSize: MaterialTapTargetSize.padded,
                    ),
                    icon: ExcludeSemantics(
                      child: Icon(Icons.today, size: 16, color: AppColors.primaryPurple),
                    ),
                    label: Text(
                      '오늘',
                      style: TextStyle(
                        color: AppColors.primaryPurple,
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                    onPressed: _goToToday,
                  ),
                  IconButton(
                    key: TutorialKeys.calendarInfoBtnKey,
                    tooltip: '달력 표시 안내',
                    onPressed: _showCalendarLegend,
                    icon: const Icon(Icons.info_outline, size: 19),
                    color: AppColors.primaryPurple,
                    constraints: const BoxConstraints(
                      minWidth: 44,
                      minHeight: 44,
                    ),
                    padding: EdgeInsets.zero,
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),

        // 2. 6안 캘린더 그리드 컨테이너
        Container(
          key: TutorialKeys.calendarCardKey,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.cardSurface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.divider.withValues(alpha: 0.6)),
          ),
          child: Column(
            children: [
              // 요일 헤더 (안티-슬롭 폰트 웨이트 정돈: w600으로 단정하게)
              Padding(
                padding: EdgeInsets.only(bottom: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    Text(
                      '일',
                      style: TextStyle(
                        color: AppColors.missedRed,
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                    ),
                    Text(
                      '월',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w500,
                        fontSize: 12,
                      ),
                    ),
                    Text(
                      '화',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w500,
                        fontSize: 12,
                      ),
                    ),
                    Text(
                      '수',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w500,
                        fontSize: 12,
                      ),
                    ),
                    Text(
                      '목',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w500,
                        fontSize: 12,
                      ),
                    ),
                    Text(
                      '금',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w500,
                        fontSize: 12,
                      ),
                    ),
                    Text(
                      '토',
                      style: TextStyle(
                        color: AppColors.primaryPurple,
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: AppColors.divider),
              const SizedBox(height: 6),

              // 날짜 셀 그리드
              LayoutBuilder(
                builder: (context, constraints) {
                  // 태블릿에서도 날짜 숫자와 상태 표시가 셀 크기와 함께 커지도록 한다.
                  final calendarScale = (constraints.maxWidth / 336.0).clamp(
                    1.0,
                    1.6,
                  );
                  return GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: 42, // 6주 x 7일
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 7,
                      mainAxisSpacing: 4,
                      // 🌟 전체 달 공통 레이아웃 (8월 비교안: 가로로 긴 독립형 카드)
                      // 칸 자체는 서로 붙지 않고, 하단 바도 각 날짜 안에서만 표시한다.
                      crossAxisSpacing: 0,
                      childAspectRatio: 1.02,
                    ),
                    itemBuilder: (ctx, idx) {
                      final dayOffset = idx - firstWeekday + 1;
                      if (dayOffset < 1 || dayOffset > daysInMonth) {
                        return const SizedBox.shrink(); // 이전/다음달 빈칸
                      }

                      final cellDate = DateTime(
                        _currentMonth.year,
                        _currentMonth.month,
                        dayOffset,
                      );
                      final isToday = cellDate.isAtSameMomentAs(today);
                      final isSelected = cellDate.isAtSameMomentAs(
                        _selectedDate,
                      );
                      final medRate = _state.getMedRateForDay(cellDate);
                      final habitRate = _state.getHabitRateForDay(cellDate);
                      final dayTasks = _state.getTasksForDay(cellDate);
                      final hasTasks = dayTasks.isNotEmpty;
                      final isTasksAllDone =
                          hasTasks && dayTasks.every((t) => t.isCompleted);
                      final hasMissedPrescription = _state
                          .hasMissedPrescriptionForDay(cellDate);
                      // 🌟 26년 12월 등 미래 날짜에 하단 바 추가되던 예외를 완전히 떼어내고, 실제 미래 날짜는 깨끗하게 비표시!
                      final isFuture = cellDate.isAfter(today);
                      final isBeforeTracking = _state.isBeforeTrackingStart(
                        cellDate,
                      );

                      // 🌟 [전체 달 공통 레이아웃 & 5월 컬러 팔레트 전면 통일]:
                      // - 레이아웃: 8월 비교안 (가로로 긴 독립형 카드, 모서리 8px, 하단 바 좌우 여백 8px)
                      // - 색상: 5월 컬러 팔레트 (완료: 에메랄드 #059669, 미완료: 소프트 쿨그레이 #9CA3AF, 핀: 쿨그레이 #D1D5DB, 처방약 누락: 빨강 #EF4444)
                      final bool isAchromatopsia =
                          AppColors.achromatopsiaModeEnabled;
                      final bool isDarkCalendar =
                          AppColors.background == AppColors.darkTheme.background ||
                          (isAchromatopsia &&
                              (AppColors.background == const Color(0xFF181818) ||
                                  AppColors.background == const Color(0xFF121212)));
                      final Color currentDoneGreen = AppColors.successGreen;
                      final Color pendingBarColor = isAchromatopsia
                          ? (isDarkCalendar
                                ? const Color(0xFFCCCCCC)
                                : const Color(0xFF333333))
                          : isDarkCalendar
                          ? const Color(0xFF7B7285)
                          : const Color(0xFF9CA3AF);
                      final Color pendingPinColor = isAchromatopsia
                          ? (isDarkCalendar
                                ? const Color(0xFFE0E0E0)
                                : const Color(0xFF555555))
                          : isDarkCalendar
                          ? const Color(0xFF9B8DB1)
                          : const Color(0xFFD1D5DB);
                      final double barThickness = (3.5 * calendarScale).clamp(
                        3.5,
                        5.5,
                      );
                      final BorderRadius cellRadius = BorderRadius.circular(
                        (8 * calendarScale).clamp(8, 12),
                      );
                      final isMed100 = medRate != null && medRate >= 1.0;
                      final isHabit100 =
                          !isFuture &&
                          !isBeforeTracking &&
                          habitRate != null &&
                          habitRate >= 1.0;
                      final selectedBorderWidth = isSelected && isToday
                          ? 3.2
                          : (isSelected
                                ? 1.8
                                : (isToday ? 1.2 : 0.0));

                      Color medBarColor = currentDoneGreen;
                      bool hasMedBar = false;

                      if (!isFuture && !isBeforeTracking && medRate != null) {
                        if (isMed100) {
                          medBarColor = currentDoneGreen;
                          hasMedBar = true;
                        } else if (!isToday) {
                          if (hasMissedPrescription) {
                            medBarColor = AppColors.missedRed;
                            hasMedBar = true;
                          } else {
                            medBarColor = pendingBarColor;
                            hasMedBar = true;
                          }
                        }
                      }
                      return GestureDetector(
                        onTap: () {
                          setState(() {
                            _selectedDate = cellDate;
                          });
                        },
                        child: Container(
                          decoration: BoxDecoration(
                            color: isHabit100
                                ? AppColors.successBg
                                : AppColors.cardSurface,
                            borderRadius: cellRadius,
                            border: Border.all(
                              color: isSelected
                                  ? (isAchromatopsia
                                        ? (isDarkCalendar
                                              ? const Color(0xFFFFFFFF)
                                              : const Color(0xFF111111))
                                        : AppColors.primaryPurple)
                                  : (isToday
                                        ? (isAchromatopsia
                                              ? (isDarkCalendar
                                                    ? const Color(0xFFAAAAAA)
                                                    : const Color(0xFF777777))
                                              : AppColors.primaryPurple.withValues(
                                                  alpha: 0.5,
                                                ))
                                        : Colors.transparent),
                              // 오늘을 선택한 경우에만 현재 위치가 확실히 보이도록 더 굵게 표시한다.
                              width: selectedBorderWidth,
                            ),
                          ),
                          child: Stack(
                            children: [
                              // 🌟 [할일 모서리 핀]:
                              // - 할일 전부 완료: 연초록 바탕에서도 선명하게 구분되는 딥 포레스트 그린(Deep Forest Green #044E36)
                              // - 할일 덜 끝냄/미완료: 초록색과 명도 대비가 극명하게 나는 밝고 부드러운 파스텔 연보라(#C4B5FD)
                              if (hasTasks)
                                Positioned(
                                  top: 4 * calendarScale,
                                  right: 4 * calendarScale,
                                  child: Container(
                                    width: 5.5 * calendarScale,
                                    height: 5.5 * calendarScale,
                                    decoration: BoxDecoration(
                                      color: isAchromatopsia
                                          ? (isTasksAllDone
                                                ? currentDoneGreen
                                                : Colors.transparent)
                                          : (isTasksAllDone
                                                ? currentDoneGreen
                                                : pendingPinColor),
                                      shape: BoxShape.circle,
                                      border: isAchromatopsia
                                          ? Border.all(
                                              color: pendingPinColor,
                                              width: 1.2,
                                            )
                                          : null,
                                    ),
                                  ),
                                ),

                              // 날짜 숫자
                              Center(
                                child: Text(
                                  '$dayOffset',
                                  style: TextStyle(
                                    fontSize: 13 * calendarScale,
                                    fontWeight: (isToday || isSelected)
                                        ? FontWeight.bold
                                        : FontWeight.w500,
                                    // 전체 완료한 날이라도 일요일이면 빨간색 유지! 평일은 기본 텍스트 색 유지! (전색맹은 흑백 보존)
                                    color: isAchromatopsia
                                        ? (isDarkCalendar
                                              ? Colors.white
                                              : const Color(0xFF111111))
                                        : (cellDate.weekday == DateTime.sunday
                                              ? AppColors.missedRed
                                              : AppColors.textPrimary),
                                  ),
                                ),
                              ),

                              // 🌟 [복약 독립 하단 바 규격 (두께 3.5px 도톰하게 개선)]:
                              // 1) 복약 100% 완료: 할일 핀 완료색과 같은 짙은 딥 포레스트 그린 바 (#044E36)
                              // 2) 처방약 놓친 날: 🚨 선명한 경고 레드 바 (#EF4444)
                              // 3) 일부 복용/일반약 미완료: 차분하고 통일감 있는 연보라 바 (#B39DDB)
                              // - 과거 날짜: 상태에 따라 3가지 바 중 하나 표시
                              // - 오늘 날짜: 아직 하루가 진행 중이므로 완료했을 때만 초록 바를 띄우고 미완료 경고는 보류
                              if (hasMedBar)
                                Positioned(
                                  bottom: 4 * calendarScale,
                                  // 🌟 8월 레이아웃 통일: 좌우 여백(점선은 하단에 넓게 확장), 두께 3.5px, 둥근 모서리
                                  left: isAchromatopsia && hasMissedPrescription
                                      ? 4 * calendarScale
                                      : 8 * calendarScale,
                                  right: isAchromatopsia && hasMissedPrescription
                                      ? 4 * calendarScale
                                      : 8 * calendarScale,
                                  child: isAchromatopsia &&
                                          hasMissedPrescription
                                      ? Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceBetween,
                                          children: List.generate(
                                            9,
                                            (_) => Container(
                                              width: barThickness,
                                              height: barThickness,
                                              decoration: BoxDecoration(
                                                color: medBarColor,
                                                shape: BoxShape.circle,
                                              ),
                                            ),
                                          ),
                                        )
                                      : Container(
                                          height: isAchromatopsia && !isMed100
                                              ? (5.0 * calendarScale).clamp(
                                                  5.0,
                                                  7.0,
                                                )
                                              : barThickness,
                                          decoration: BoxDecoration(
                                            color: isAchromatopsia &&
                                                    !isMed100
                                                ? Colors.transparent
                                                : medBarColor,
                                            border: isAchromatopsia &&
                                                    !isMed100
                                                ? Border.all(
                                                    color: isDarkCalendar
                                                        ? const Color(0xFFEEEEEE)
                                                        : const Color(0xFF222222),
                                                    width: 1.4,
                                                  )
                                                : null,
                                            borderRadius: BorderRadius.circular(
                                              (isAchromatopsia && !isMed100
                                                      ? (5.0 * calendarScale).clamp(5.0, 7.0)
                                                      : barThickness) /
                                                  2,
                                            ),
                                          ),
                                        ),
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 3. 하단 데일리 종합 아코디언 패널
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.cardSurface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.divider.withValues(alpha: 0.6)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 헤더: 선택 날짜 및 일정 수
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        Text(
                          '${_selectedDate.month.toString().padLeft(2, '0')}/${_selectedDate.day.toString().padLeft(2, '0')}',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            fontFeatures: const [FontFeature.tabularFigures()],
                            color: AppColors.textPrimary,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: isSelectedDateToday
                                ? AppColors.lightLavender
                                : AppColors.inputSurface,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            isSelectedDateToday
                                ? '오늘'
                                : (isSelectedDatePast ? '지난 기록' : '예정일'),
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: isSelectedDateToday
                                  ? AppColors.primaryPurple
                                  : AppColors.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  // 일정 추가 버튼
                  Semantics(
                    button: true,
                    label: isSelectedDatePast ? '한일 추가' : '할일 추가',
                    child: InkWell(
                      onTap: () => _showTaskModal(),
                      borderRadius: BorderRadius.circular(8),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 44),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 6,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              ExcludeSemantics(
                                child: Icon(
                                  Icons.add,
                                  size: 16,
                                  color: AppColors.primaryPurple,
                                ),
                              ),
                              const SizedBox(width: 2),
                              Text(
                                isSelectedDatePast ? '한일 추가' : '할일 추가',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: AppColors.primaryPurple,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              const Divider(height: 1),
              const SizedBox(height: 12),

              // 1. 🗓️ [할일 및 일정 영역] - 과거: 그날의 한일, 오늘: 오늘의 할일, 미래: 그날의 할일
              Builder(
                builder: (context) {
                  final now = DateTime.now();
                  final today = DateTime(now.year, now.month, now.day);
                  final sel = DateTime(
                    _selectedDate.year,
                    _selectedDate.month,
                    _selectedDate.day,
                  );
                  final String taskHeaderTitle = sel.isBefore(today)
                      ? '그날의 한일'
                      : (sel.isAtSameMomentAs(today) ? '오늘의 할일' : '그날의 할일');

                  return Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 6,
                          runSpacing: 2,
                          children: [
                            Text(
                              taskHeaderTitle,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.bold,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            Text(
                              '(${selectedDayTasks.length}건)',
                              style: TextStyle(
                                fontSize: 12,
                                fontFeatures: const [FontFeature.tabularFigures()],
                                color: AppColors.textSecondary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (selectedDayTasks.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        Text(
                          '${selectedDayTasks.where((t) => !isSelectedDateFuture && t.isCompleted).length}/${selectedDayTasks.length} 완료',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontFeatures: const [FontFeature.tabularFigures()],
                            color: AppColors.primaryPurple,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ],
                  );
                },
              ),
              const SizedBox(height: 8),

              // 할일 목록 리스트
              if (selectedDayTasks.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: const Center(
                    child: Text(
                      '등록된 일정이 없어요.',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ),
                )
              else
                ReorderableListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  buildDefaultDragHandles: false,
                  proxyDecorator: (child, index, animation) => child,
                  itemCount: selectedDayTasks.length,
                  onReorder: (oldIndex, newIndex) {
                    if (newIndex > oldIndex) newIndex--;
                    _state.reorderTasksForDay(_selectedDate, oldIndex, newIndex);
                  },
                  itemBuilder: (context, index) {
                    final t = selectedDayTasks[index];
                    final taskIsCompleted =
                        !isSelectedDateFuture && t.isCompleted;
                    return ReorderableDelayedDragStartListener(
                      key: ValueKey('task_${t.id}'),
                      index: index,
                      child: Container(
                      margin: const EdgeInsets.only(bottom: 6),
                      decoration: BoxDecoration(
                        color: AppColors.inputSurface,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: t.isExpanded
                              ? AppColors.primaryPurple.withValues(alpha: 0.3)
                              : AppColors.divider.withValues(alpha: 0.5),
                        ),
                      ),
                      child: Column(
                        children: [
                          InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: () {
                              setState(() {
                                t.isExpanded = !t.isExpanded;
                              });
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 8,
                              ),
                              child: Row(
                                children: [
                                  Checkbox(
                                    value: taskIsCompleted,
                                    activeColor: AppColors.primaryPurple,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    onChanged: isSelectedDateFuture
                                        ? null
                                        : (_) {
                                      final wasCompleted = t.isCompleted;
                                      _state.toggleTaskCompleted(t.id);
                                      if (!wasCompleted) {
                                        CelebrationToast.show(
                                          context,
                                          title: '일정 완료',
                                          message: '\'${t.title}\'을(를) 잘 마쳤어요.',
                                        );
                                      } else {
                                        CelebrationToast.show(
                                          context,
                                          title: '일정 완료 취소',
                                          message: '\'${t.title}\' 완료를 취소했어요.',
                                        );
                                      }
                                    },
                                  ),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          t.title,
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                            decoration: taskIsCompleted
                                                ? TextDecoration.lineThrough
                                                : null,
                                            color: taskIsCompleted
                                                ? AppColors.textMuted
                                                : AppColors.textPrimary,
                                          ),
                                        ),
                                        if (t.time != null ||
                                            t.reminders.isNotEmpty ||
                                            t.isRepeated)
                                          Text(
                                            [
                                              if (t.time != null) t.time!,
                                              if (t.reminders.isNotEmpty)
                                                t.reminderSummary,
                                              if (t.isRepeated) t.repeatSummary,
                                            ].join(' · '),
                                            style: TextStyle(
                                              fontSize: 11,
                                              color: AppColors.textSecondary,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                  InkWell(
                                    borderRadius: BorderRadius.circular(6),
                                    onTap: () => _showTaskMemoEditor(t),
                                    child: Padding(
                                      padding: const EdgeInsets.only(
                                        left: 10,
                                        right: 4,
                                        top: 10,
                                        bottom: 10,
                                      ),
                                      child: Text(
                                        '메모',
                                        style: TextStyle(
                                          color: t.memo.trim().isEmpty
                                              ? AppColors.textMuted
                                              : AppColors.primaryPurple,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),

                          // 🌟 카드를 톡 눌렀을 때만 아래로 펼쳐지는 복약/습관 스타일의 아코디언 메뉴!
                          if (t.isExpanded) ...[
                            const Divider(height: 1, color: Color(0xFFE5E7EB)),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              child: Row(
                                children: [
                                  TextButton(
                                    style: TextButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 4,
                                      ),
                                      minimumSize: Size.zero,
                                      tapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                    ),
                                    onPressed: () => _showTaskModal(task: t),
                                    child: Text(
                                      '정보 수정',
                                      style: TextStyle(
                                        color: AppColors.primaryPurple,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  const Spacer(),
                                  TextButton(
                                    style: TextButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 4,
                                      ),
                                      minimumSize: Size.zero,
                                      tapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                    ),
                                    onPressed: () async {
                                      final shouldDelete = await showDialog<bool>(
                                        context: context,
                                        useRootNavigator: false,
                                        builder: (dialogContext) => AlertDialog(
                                          title: const Text('일정 삭제'),
                                          content: Text(
                                            '\'${t.title}\' 일정을 삭제할까요?',
                                          ),
                                          actions: [
                                            TextButton(
                                              onPressed: () => Navigator.of(dialogContext).pop(false),
                                              child: const Text('취소'),
                                            ),
                                            TextButton(
                                              onPressed: () => Navigator.of(dialogContext).pop(true),
                                              child: const Text('삭제'),
                                            ),
                                          ],
                                        ),
                                      ) ?? false;
                                      if (!shouldDelete || !mounted) return;
                                      _state.deleteTask(t.id);
                                      CelebrationToast.show(
                                        context,
                                        title: '삭제 완료',
                                        message: '\'${t.title}\' 일정을 삭제했어요.',
                                      );
                                    },
                                    child: const Text(
                                      '삭제',
                                      style: TextStyle(
                                        color: AppColors.neutralDark,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                      ),
                    );
                  },
                ),
              const SizedBox(height: 12),
              const Divider(height: 1),
              const SizedBox(height: 12),

              // 2. 💊 [복약 상태 요약 및 과거 기록 수정 아코디언]
              InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap:
                    (isSelectedDatePast ||
                        isSelectedDateToday ||
                        isSelectedDateFuture)
                    ? () {
                        setState(() {
                          _isMedDetailsExpanded = !_isMedDetailsExpanded;
                        });
                      }
                    : null,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 44),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Wrap(
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 8,
                            runSpacing: 4,
                            children: [
                              Text(
                                '복약 현황',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              // 전체 완료 여부 뱃지
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: selectedMedComplete
                                      ? AppColors.completedBg
                                      : (selectedMedPartial
                                            ? AppColors.partialOrange.withValues(
                                                alpha: 0.12,
                                              )
                                            : AppColors.inputSurface),
                                  borderRadius: BorderRadius.circular(5),
                                  border: selectedMedComplete
                                      ? Border.all(color: AppColors.completedBorder)
                                      : null,
                                ),
                                child: Text(
                                  isSelectedDateBeforeTracking ||
                                      (!isSelectedDateFuture &&
                                          !_state.allMedications.any(
                                            (m) =>
                                                !m.isArchived &&
                                                m.isDueOn(_selectedDate) &&
                                                m.recurrenceSummary != '필요 시' &&
                                                m.recurrenceSummary != '오늘만',
                                          ))
                                      ? '기록 전'
                                      : (isSelectedDateFuture || selectedMedRate == null
                                            ? '기록 대기'
                                            : (selectedMedRate >= 1.0
                                                  ? '전체 완료'
                                                  : (selectedMedRate > 0.0
                                                        ? '일부 복용'
                                                        : '미복용'))),
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.bold,
                                    color: selectedMedComplete
                                        ? AppColors.completedText
                                        : (selectedMedPartial
                                              ? AppColors.partialOrange
                                              : AppColors.textSecondary),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (isSelectedDatePast ||
                            isSelectedDateToday ||
                            isSelectedDateFuture) ...[
                          const SizedBox(width: 8),
                          Text(
                            _isMedDetailsExpanded
                                ? '접기'
                                : (isSelectedDatePast ? '수정하기' : '확인하기'),
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.primaryPurple,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              // 펼쳤을 때만 나오는 상세 약별 / 회차별 핀셋 수정 카드
              if (_isMedDetailsExpanded) ...[
                const SizedBox(height: 10),
                Column(
                  children: _state.allMedications
                      .where((m) => m.isDueOn(_selectedDate))
                      .map((med) {
                        return Container(
                          margin: const EdgeInsets.only(bottom: 6),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            border: Border(
                              bottom: BorderSide(color: AppColors.divider),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Row(
                                    children: [
                                      Text(
                                        med.name,
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.bold,
                                          color: AppColors.textPrimary,
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        med.dosage,
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                  // 🌟 기록 전으로 처리된 과거 날짜에만 '이 약 미복용' 버튼 노출!
                                  if (isSelectedDatePast && isSelectedDateBeforeTracking)
                                    InkWell(
                                      borderRadius: BorderRadius.circular(4),
                                      onTap: () {
                                        _state.setPastMedAllSlotsMissed(_selectedDate, medId: med.id);
                                        CelebrationToast.show(
                                          context,
                                          title: '미복용 기록 완료',
                                          message: '${med.name}을(를) 미복용으로 기록했어요.',
                                        );
                                      },
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                                        child: Text(
                                          '이 약 미복용',
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: AppColors.primaryPurple,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 8),

                              // 회차별 칩 (클릭 시 소급 토글 및 하곰이 소급 축하!)
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: med.doseSlots
                                    .asMap()
                                    .entries
                                    .where((entry) {
                                      if (med.recurrenceSummary != '필요 시') {
                                        return true;
                                      }
                                      final date = entry.value.takenDate;
                                      return date != null &&
                                          date.year == _selectedDate.year &&
                                          date.month == _selectedDate.month &&
                                          date.day == _selectedDate.day;
                                    })
                                    .map((entry) {
                                      final slotIdx = entry.key;
                                      final slot = entry.value;
                                      final isDone = _state
                                          .isSlotCompletedForDay(
                                            _selectedDate,
                                            med.id,
                                            slotIdx,
                                          );

                                      return InkWell(
                                        borderRadius: BorderRadius.circular(6),
                                        onTap: isSelectedDatePast
                                            ? () {
                                                if (!isDone) {
                                                  _showPastMedTimeDialog(
                                                    med,
                                                    slotIdx,
                                                    slot,
                                                  );
                                                } else {
                                                  _showPastMedRevertDialog(
                                                    med,
                                                    slotIdx,
                                                    slot,
                                                  );
                                                }
                                              }
                                            : (isSelectedDateToday
                                                ? () {
                                                    CelebrationToast.show(
                                                      context,
                                                      title: '오늘의 복약 기록',
                                                      message: '오늘 복약 기록은 [복약] 탭에서 체크해 주세요.',
                                                      actionLabel: '복약 탭으로 이동',
                                                      onAction: () {
                                                        _state.targetTabIndexRequested = 0;
                                                        _state.notifyListeners();
                                                      },
                                                      isCompletionNotice: false,
                                                    );
                                                  }
                                                : null),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 9,
                                            vertical: 5,
                                          ),
                                          decoration: BoxDecoration(
                                            color: isDone
                                                ? AppColors.successBg
                                                : AppColors.cardSurface,
                                            borderRadius: BorderRadius.circular(
                                              6,
                                            ),
                                            border: Border.all(
                                              color: isDone
                                                  ? AppColors.successGreen
                                                        .withValues(alpha: 0.4)
                                                  : AppColors.divider,
                                              width: isDone ? 1.2 : 1.0,
                                            ),
                                          ),
                                          child: Builder(
                                            builder: (context) {
                                              final takenTime = _state
                                                  .getSlotTakenTimeForDay(
                                                    _selectedDate,
                                                    med.id,
                                                    slotIdx,
                                                  );
                                              final timePart =
                                                  takenTime != null &&
                                                      takenTime.isNotEmpty
                                                  ? ' ${takenTime.split(' ').last}'
                                                  : (slot.scheduledTime != null
                                                        ? ' ${slot.scheduledTime!.split(' ').last}'
                                                        : '');
                                              final statusText = isDone
                                                  ? '${slot.label}$timePart'
                                                  : (isSelectedDateBeforeTracking
                                                        ? '${slot.label} 기록 전'
                                                        : (isSelectedDateFuture
                                                              ? '${slot.label} 기록 대기'
                                                              : '${slot.label} 미복용'));

                                              return Text(
                                                statusText,
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: isDone
                                                      ? FontWeight.bold
                                                      : FontWeight.w500,
                                                  color: isDone
                                                      ? AppColors.completedText
                                                      : AppColors.textSecondary,
                                                ),
                                              );
                                            },
                                          ),
                                        ),
                                      );
                                    })
                                    .toList(),
                              ),
                            ],
                          ),
                        );
                      })
                      .toList(),
                ),
              ],
              const SizedBox(height: 12),
              const Divider(height: 1),
              const SizedBox(height: 12),

              // 3. 🌱 [습관 현황 요약 및 펼침 아코디언 (내부: 일일 습관 + 주간 목표 습관 분리)]
              Builder(
                builder: (context) {
                  final dailyHabits = _state.allHabits
                      .where((h) => _state.isHabitVisibleOnCalendarDay(h, _selectedDate) && !h.isWeeklyFrequencyHabit)
                      .toList();
                  final weeklyHabits = _state.allHabits
                      .where((h) => _state.isHabitVisibleOnCalendarDay(h, _selectedDate) && h.isWeeklyFrequencyHabit)
                      .toList();

                  double dailyScoreSum = 0.0;
                  for (final h in dailyHabits) {
                    dailyScoreSum += _state.getHabitScoreForDay(_selectedDate, h.id);
                  }
                  final double? currentDailyHabitRate = dailyHabits.isEmpty
                      ? null
                      : (dailyScoreSum / dailyHabits.length);
                  final bool isCurrentDailyComplete = !isSelectedDateBeforeTracking &&
                      currentDailyHabitRate != null &&
                      currentDailyHabitRate >= 1.0;
                  final bool isCurrentDailyPartial = !isSelectedDateBeforeTracking &&
                      currentDailyHabitRate != null &&
                      currentDailyHabitRate > 0.0 &&
                      currentDailyHabitRate < 1.0;

                  final String habitHeaderBadgeText = isSelectedDateBeforeTracking || dailyHabits.isEmpty
                      ? '기록 전'
                      : (isSelectedDateFuture || currentDailyHabitRate == null
                            ? '기록 대기'
                            : (isCurrentDailyComplete
                                  ? '전체 달성'
                                  : (isCurrentDailyPartial
                                        ? (AppColors.achromatopsiaModeEnabled
                                              ? '일부 미완료'
                                              : '${dailyScoreSum.toStringAsFixed(1)}/${dailyHabits.length}개 실천')
                                        : (isSelectedDatePast ? '미완료' : '미실천'))));

                  // 주간 목표 요약 텍스트
                  int weeklyCompletedCount = 0;
                  for (final habit in weeklyHabits) {
                    final weeklyDays = _state.weeklyHabitCompletionDaysForDate(habit, _selectedDate);
                    final weeklyMatch = RegExp(r'주\s*(\d+)회').firstMatch(habit.recurrenceSummary);
                    final targetPerWeek = int.tryParse(weeklyMatch?.group(1) ?? '1') ?? 1;
                    if (weeklyDays.length >= targetPerWeek) {
                      weeklyCompletedCount++;
                    }
                  }
                  final bool isAllWeeklyComplete = weeklyHabits.isNotEmpty &&
                      weeklyCompletedCount >= weeklyHabits.length;
                  final bool isPartialWeeklyComplete = weeklyCompletedCount > 0 && !isAllWeeklyComplete;

                  final selectedMonday = _selectedDate.subtract(Duration(days: _selectedDate.weekday - 1));
                  final selectedSunday = selectedMonday.add(const Duration(days: 6));
                  final bool isWeekFinished = today.isAfter(selectedSunday);

                  String weeklyBadgeText;
                  if (isSelectedDateBeforeTracking) {
                    weeklyBadgeText = '기록 전';
                  } else if (isSelectedDateFuture && today.isBefore(selectedMonday)) {
                    weeklyBadgeText = '기록 대기';
                  } else if (isAllWeeklyComplete) {
                    weeklyBadgeText = '전체 달성';
                  } else if (isPartialWeeklyComplete) {
                    weeklyBadgeText = '$weeklyCompletedCount/${weeklyHabits.length}개 달성';
                  } else {
                    weeklyBadgeText = isWeekFinished ? '미완료' : '진행 대기';
                  }

                  return Column(
                    children: [
                      // 최상위 단일 [습관 현황] 아코디언 헤더
                      InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: (isSelectedDatePast ||
                                isSelectedDateToday ||
                                isSelectedDateFuture)
                            ? () {
                                setState(() {
                                  _isHabitDetailsExpanded = !_isHabitDetailsExpanded;
                                });
                              }
                            : null,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 44),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Wrap(
                                    crossAxisAlignment: WrapCrossAlignment.center,
                                    spacing: 8,
                                    runSpacing: 4,
                                    children: [
                                      Text(
                                        '습관 현황',
                                        style: TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.bold,
                                          color: AppColors.textPrimary,
                                        ),
                                      ),
                                      // 일일 습관 기준 실천 뱃지 (2.0/4개 실천 등)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: isCurrentDailyComplete
                                              ? AppColors.completedBg
                                              : (isCurrentDailyPartial && !AppColors.achromatopsiaModeEnabled
                                                    ? AppColors.partialOrange.withValues(
                                                        alpha: 0.12,
                                                      )
                                                    : AppColors.inputSurface),
                                          borderRadius: BorderRadius.circular(5),
                                          border: isCurrentDailyComplete
                                              ? Border.all(color: AppColors.completedBorder)
                                              : null,
                                        ),
                                        child: Text(
                                          habitHeaderBadgeText,
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.bold,
                                            color: isCurrentDailyComplete
                                                ? AppColors.completedText
                                                : (isCurrentDailyPartial && !AppColors.achromatopsiaModeEnabled
                                                      ? AppColors.partialOrange
                                                      : AppColors.textSecondary),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (isSelectedDatePast ||
                                    isSelectedDateToday ||
                                    isSelectedDateFuture) ...[
                                  const SizedBox(width: 8),
                                  Text(
                                    _isHabitDetailsExpanded
                                        ? '접기'
                                        : (isSelectedDatePast ? '수정하기' : '확인하기'),
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: AppColors.primaryPurple,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),

                      // 펼쳤을 때 나오는 내부 영역: [일일 습관] + [주간 목표 습관] 서브 그룹
                      if (_isHabitDetailsExpanded) ...[
                        const SizedBox(height: 10),

                        // A. 🌱 일일 습관 서브 그룹
                        if (dailyHabits.isNotEmpty) ...[
                          Padding(
                            padding: const EdgeInsets.only(left: 2, bottom: 6),
                            child: Row(
                              children: [
                                Text(
                                  '일일 습관',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Column(
                            children: dailyHabits.map((habit) {
                              final hScore = _state.getHabitScoreForDay(
                                _selectedDate,
                                habit.id,
                              );
                              final isFull =
                                  !isSelectedDateBeforeTracking && hScore >= 1.0;
                              final isPart =
                                  !isSelectedDateBeforeTracking &&
                                  hScore > 0.0 &&
                                  hScore < 1.0;

                              String label;
                              Color bg = AppColors.cardSurface;
                              Color border = AppColors.divider;
                              Color textCol = AppColors.textSecondary;

                              if (isSelectedDateBeforeTracking && hScore == 0.0) {
                                label = '기록 전';
                              } else if (isSelectedDateFuture) {
                                label = '기록 대기';
                              } else if (isFull) {
                                label = '완료';
                                bg = AppColors.completedBg;
                                border = AppColors.completedBorder;
                                textCol = AppColors.completedText;
                              } else if (isPart) {
                                if (AppColors.achromatopsiaModeEnabled) {
                                  label = '미완료';
                                  bg = AppColors.cardSurface;
                                  border = AppColors.divider;
                                  textCol = AppColors.textSecondary;
                                } else {
                                  label = '조금 실천';
                                  bg = AppColors.partialBg;
                                  border = AppColors.partialBorder;
                                  textCol = AppColors.partialText;
                                }
                              } else {
                                label = isSelectedDatePast ? '미완료' : '대기';
                              }

                              return Container(
                                margin: const EdgeInsets.only(bottom: 4),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  border: Border(
                                    bottom: BorderSide(color: AppColors.divider),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            habit.title,
                                            style: TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.bold,
                                              color: AppColors.textPrimary,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            habit.subtitle,
                                            style: TextStyle(
                                              fontSize: 11,
                                              color: AppColors.textSecondary,
                                            ),
                                          ),
                                          if (_state
                                              .getHabitCompletionTimesForDay(
                                                _selectedDate,
                                                habit.id,
                                              )
                                              .isNotEmpty)
                                            Padding(
                                              padding: const EdgeInsets.only(top: 3),
                                              child: Text(
                                                '실천 시각: ${_state.getHabitCompletionTimesForDay(_selectedDate, habit.id).join(' · ')}',
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  color: AppColors.textSecondary,
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),

                                    // 습관 실천 소급 상태 선택 버튼 (클릭 시 확인 다이얼로그 팝업)
                                    Semantics(
                                      button: true,
                                      label: '${habit.title} 상태: $label',
                                      child: InkWell(
                                        borderRadius: BorderRadius.circular(6),
                                        onTap: isSelectedDatePast
                                            ? () => _onHabitBadgeTap(
                                                habit,
                                                isFull,
                                                isPart,
                                              )
                                            : (isSelectedDateToday
                                                ? () {
                                                    CelebrationToast.show(
                                                      context,
                                                      title: '오늘의 습관 실천',
                                                      message: '오늘 습관 실천은 [습관] 탭에서 체크해 주세요.',
                                                      actionLabel: '습관 탭으로 이동',
                                                      onAction: () {
                                                        _state.targetTabIndexRequested = 1;
                                                        _state.notifyListeners();
                                                      },
                                                      isCompletionNotice: false,
                                                    );
                                                  }
                                                : null),
                                        child: ConstrainedBox(
                                          constraints: const BoxConstraints(
                                            minHeight: 44,
                                            minWidth: 56,
                                          ),
                                          child: Container(
                                            alignment: Alignment.center,
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 6,
                                            ),
                                            decoration: BoxDecoration(
                                              color: bg,
                                              borderRadius: BorderRadius.circular(6),
                                              border: Border.all(
                                                color: border,
                                                width: isFull ? 1.2 : 1.0,
                                              ),
                                            ),
                                            child: Text(
                                              label,
                                              style: TextStyle(
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.bold,
                                                color: textCol,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }).toList(),
                          ),
                        ],

                        // B. 🗓️ 주간 목표 습관 서브 그룹
                        if (weeklyHabits.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Padding(
                            padding: const EdgeInsets.only(left: 2, top: 4, bottom: 6),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  '주간 목표 습관',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 1.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isAllWeeklyComplete
                                        ? AppColors.completedBg
                                        : (isPartialWeeklyComplete && !AppColors.achromatopsiaModeEnabled
                                              ? AppColors.partialOrange.withValues(
                                                  alpha: 0.12,
                                                )
                                              : AppColors.inputSurface),
                                    borderRadius: BorderRadius.circular(4),
                                    border: isAllWeeklyComplete
                                        ? Border.all(color: AppColors.completedBorder)
                                        : null,
                                  ),
                                  child: Text(
                                    weeklyBadgeText,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: isAllWeeklyComplete
                                          ? AppColors.completedText
                                          : (isPartialWeeklyComplete && !AppColors.achromatopsiaModeEnabled
                                                ? AppColors.partialOrange
                                                : AppColors.textSecondary),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Column(
                            children: weeklyHabits.map((habit) {
                              final hScore = _state.getHabitScoreForDay(
                                _selectedDate,
                                habit.id,
                              );
                              final isFull =
                                  !isSelectedDateBeforeTracking && hScore >= 1.0;
                              final isPart =
                                  !isSelectedDateBeforeTracking &&
                                  hScore > 0.0 &&
                                  hScore < 1.0;

                              final weeklyDays = _state.weeklyHabitCompletionDaysForDate(habit, _selectedDate);
                              final weeklyMatch = RegExp(r'주\s*(\d+)회').firstMatch(habit.recurrenceSummary);
                              final targetPerWeek = int.tryParse(weeklyMatch?.group(1) ?? '1') ?? 1;
                              final bool isWeeklyComplete = weeklyDays.length >= targetPerWeek;

                              String label;
                              Color bg = AppColors.cardSurface;
                              Color border = AppColors.divider;
                              Color textCol = AppColors.textSecondary;
                              String? weeklyStatusNote;

                              if (isSelectedDateBeforeTracking && hScore == 0.0) {
                                label = '기록 전';
                              } else if (isSelectedDateFuture && today.isBefore(selectedMonday)) {
                                label = '기록 대기';
                              } else if (isWeeklyComplete) {
                                label = '${weeklyDays.join(', ')}요일 완료';
                                bg = AppColors.completedBg;
                                border = AppColors.completedBorder;
                                textCol = AppColors.completedText;
                                weeklyStatusNote = '이번 주 목표 달성 (${weeklyDays.join(', ')}요일 실천)';
                              } else {
                                if (isWeekFinished) {
                                  label = '미완료';
                                } else {
                                  label = '대기';
                                }
                                if (weeklyDays.isNotEmpty) {
                                  weeklyStatusNote = '${weeklyDays.length}/$targetPerWeek회 실천 (${weeklyDays.join(', ')}요일)';
                                } else {
                                  weeklyStatusNote = '주 $targetPerWeek회 실천 예정';
                                }
                              }

                              return Container(
                                margin: const EdgeInsets.only(bottom: 4),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  border: Border(
                                    bottom: BorderSide(color: AppColors.divider),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            '${habit.title} (${habit.recurrenceSummary})',
                                            style: TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.bold,
                                              color: AppColors.textPrimary,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            habit.subtitle,
                                            style: TextStyle(
                                              fontSize: 11,
                                              color: AppColors.textSecondary,
                                            ),
                                          ),
                                          if (weeklyStatusNote != null)
                                            Padding(
                                              padding: const EdgeInsets.only(top: 3),
                                              child: Text(
                                                weeklyStatusNote,
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w600,
                                                  color: AppColors.primaryPurple,
                                                ),
                                              ),
                                            ),
                                          if (_state
                                              .getHabitCompletionTimesForDay(
                                                _selectedDate,
                                                habit.id,
                                              )
                                              .isNotEmpty)
                                            Padding(
                                              padding: const EdgeInsets.only(top: 3),
                                              child: Text(
                                                '실천 시각: ${_state.getHabitCompletionTimesForDay(_selectedDate, habit.id).join(' · ')}',
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  color: AppColors.textSecondary,
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),

                                    // 주간 습관 실천 상태 선택 버튼
                                    Semantics(
                                      button: true,
                                      label: '${habit.title} 상태: $label',
                                      child: InkWell(
                                        borderRadius: BorderRadius.circular(6),
                                        onTap: isSelectedDatePast
                                            ? () => _onHabitBadgeTap(
                                                habit,
                                                isFull,
                                                isPart,
                                              )
                                            : (isSelectedDateToday
                                                ? () {
                                                    CelebrationToast.show(
                                                      context,
                                                      title: '오늘의 습관 실천',
                                                      message: '오늘 습관 실천은 [습관] 탭에서 체크해 주세요.',
                                                      actionLabel: '습관 탭으로 이동',
                                                      onAction: () {
                                                        _state.targetTabIndexRequested = 1;
                                                        _state.notifyListeners();
                                                      },
                                                      isCompletionNotice: false,
                                                    );
                                                  }
                                                : null),
                                        child: ConstrainedBox(
                                          constraints: const BoxConstraints(
                                            minHeight: 44,
                                            minWidth: 56,
                                          ),
                                          child: Container(
                                            alignment: Alignment.center,
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 6,
                                            ),
                                            decoration: BoxDecoration(
                                              color: bg,
                                              borderRadius: BorderRadius.circular(6),
                                              border: Border.all(
                                                color: border,
                                                width: isFull || isWeeklyComplete ? 1.2 : 1.0,
                                              ),
                                            ),
                                            child: Text(
                                              label,
                                              style: TextStyle(
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.bold,
                                                color: textCol,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }).toList(),
                          ),
                        ],
                      ],
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ],
    );
  }
}
