import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../constants/app_colors.dart';
import '../constants/tutorial_keys.dart';
import '../models/habit_item.dart';
import '../state/app_state_manager.dart';
import '../constants/app_assets.dart';
import '../widgets/celebration_toast.dart';
import '../widgets/app_time_picker.dart';
import '../widgets/hagom_celebration_overlay.dart';

///
/// 1. 다중 알림 시각 지원:
///    - 하루 여러 번 하는 습관에 맞춰 [+ 시각 추가]로 여러 알림 시각을 등록 및 삭제 가능!
/// 2. 균형 잡힌 버튼 레이아웃:
///    - [수정 내용 저장] 버튼이 오른쪽으로 치우치지 않고 시원하고 균형 있게 배치됨
/// 3. 습관 카드 펼침 메뉴에 [🗑️ 삭제] 버튼 및 확인창 추가
/// 4. 주 N회 입력란 스타일을 깔끔하게 정돈
class HabitsTabView extends StatefulWidget {
  const HabitsTabView({super.key});

  @override
  State<HabitsTabView> createState() => _HabitsTabViewState();
}

class _HabitsTabViewState extends State<HabitsTabView> {
  final AppStateManager _state = AppStateManager();

  TimeOfDay? _parseKoreanTime(String value) {
    final match = RegExp(r'(오전|오후)\s*(\d{1,2}):(\d{2})').firstMatch(value);
    if (match == null) return null;
    var hour = int.tryParse(match.group(2)!) ?? 0;
    final minute = int.tryParse(match.group(3)!) ?? 0;
    if (match.group(1) == '오후' && hour < 12) hour += 12;
    if (match.group(1) == '오전' && hour == 12) hour = 0;
    return TimeOfDay(hour: hour, minute: minute);
  }

  Future<void> _showHabitCompletionActions(
    HabitItem habit,
    int completionIndex,
  ) async {
    if (completionIndex < 0 ||
        completionIndex >= habit.completionTimes.length) {
      return;
    }
    final completionThreshold = habit.targetPerDay <= 1
        ? 2
        : habit.targetPerDay;
    final completionLabel = completionIndex + 1 >= completionThreshold
        ? '완료'
        : '조금 실천';
    final completionTextColor = completionLabel == '완료'
        ? AppColors.completedText
        : AppColors.partialText;
    final completionBackgroundColor = completionLabel == '완료'
        ? AppColors.completedBg
        : AppColors.partialBg;
    final action = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      requestFocus: false,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => SafeArea(
        child: Container(
          margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
          decoration: BoxDecoration(
            color: AppColors.cardSurface,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: AppColors.divider),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 38,
                height: 4,
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: AppColors.divider,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '실천 기록',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(sheetContext).pop('close'),
                    icon: Icon(Icons.close, color: AppColors.textMuted),
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: completionBackgroundColor,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      completionLabel,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: completionTextColor,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(Icons.schedule, size: 16, color: AppColors.textMuted),
                  const SizedBox(width: 4),
                  Text(
                    habit.completionTimes[completionIndex],
                    style: TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  const Spacer(),
                  TextButton(
                    onPressed: () => Navigator.of(sheetContext).pop('cancel'),
                    child: Text(
                      '이 기록 취소',
                      style: TextStyle(color: AppColors.warmBrown),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    onPressed: () => Navigator.of(sheetContext).pop('edit'),
                    child: const Text('시각 수정'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );

    if (!mounted) return;
    if (action == 'cancel') {
      _state.cancelHabitCompletion(habit.id, completionIndex);
      CelebrationToast.show(
        context,
        title: '기록을 취소했어요',
        message: '선택한 실천 기록 하나만 취소했어요.',
      );
      return;
    }
    if (action == 'edit') {
      final initial = _parseKoreanTime(habit.completionTimes[completionIndex]);
      final picked = await AppTimePicker.show(
        context,
        initialTime: initial,
        title: '실천 시각 수정',
      );
      if (picked == null) return;
      final period = picked.period == DayPeriod.am ? '오전' : '오후';
      final hour = picked.hourOfPeriod == 0 ? 12 : picked.hourOfPeriod;
      final minute = picked.minute.toString().padLeft(2, '0');
      _state.updateHabitCompletionTime(
        habit.id,
        completionIndex,
        '$period $hour:$minute',
      );
    }
  }

  @override
  void initState() {
    super.initState();
    _state.addListener(_onStateChanged);
  }

  @override
  void dispose() {
    _state.removeListener(_onStateChanged);
    super.dispose();
  }

  void _onStateChanged() {
    if (mounted) setState(() {});
  }

  // 습관 삭제 확인 다이얼로그
  void _confirmDeleteHabit(HabitItem habit) {
    showDialog(
      context: context,
      builder: (dCtx) => AlertDialog(
        title: const Text(
          '습관 삭제',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        content: Text('\'${habit.title}\' 습관을 목록에서 삭제할까요?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dCtx).pop(),
            child: Text('취소', style: TextStyle(color: AppColors.textSecondary)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.neutralDark,
            ),
            onPressed: () {
              _state.deleteHabit(habit.id);
              Navigator.of(dCtx).pop();
            },
            child: const Text(
              '삭제하기',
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

  // 습관 추가 및 정보 수정 모달
  void _showHabitEditModal({HabitItem? habit}) {
    final isEditing = habit != null;

    final titleCtrl = TextEditingController(text: isEditing ? habit.title : '');
    final subCtrl = TextEditingController(
      text: isEditing ? habit.subtitle : '',
    );

    String recurrenceType = isEditing
        ? (habit.recurrenceSummary.startsWith('매주')
              ? '요일 선택'
              : (habit.recurrenceSummary.contains('주')
                    ? '주간 횟수'
                    : '매일'))
        : '매일';

    List<String> selectedDays = isEditing ? List.from(habit.repeatDays) : [];

    final weeklyTimesCtrl = TextEditingController(
      text: isEditing && habit.recurrenceSummary.contains('주')
          ? habit.recurrenceSummary.replaceAll(RegExp(r'[^0-9]'), '')
          : '',
    );
    final pageMessenger = ScaffoldMessenger.of(context);
    void hideWeeklyCountError() {
      pageMessenger.hideCurrentSnackBar();
    }
    int weeklyResetWeekday = isEditing ? habit.weeklyResetWeekday : 1;

    final targetPerDayCtrl = TextEditingController(
      text: isEditing ? habit.targetPerDay.toString() : '1',
    );

    // 🌟 복수 알림 시간 지원 (여러 개 시각 리스트)
    List<String> scheduledTimes = isEditing
        ? List.from(habit.scheduledTimes)
        : [];
    DateTime startDate = DateTime(
      (isEditing ? habit.startDate : DateTime.now()).year,
      (isEditing ? habit.startDate : DateTime.now()).month,
      (isEditing ? habit.startDate : DateTime.now()).day,
    );
    String formatDate(DateTime date) =>
        '${date.year}.${date.month.toString().padLeft(2, '0')}.${date.day.toString().padLeft(2, '0')}';

    showModalBottomSheet(
      context: context,
      useRootNavigator: false,
      isScrollControlled: true,
      requestFocus: false,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Container(
              margin: const EdgeInsets.only(bottom: 8, left: 12, right: 12),
              padding: EdgeInsets.only(
                top: 20,
                left: 20,
                right: 20,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
              ),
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
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          isEditing ? '습관 정보 수정' : '작은 습관 추가',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(
                            Icons.close,
                            color: AppColors.textMuted,
                            size: 20,
                          ),
                          onPressed: () => Navigator.of(ctx).pop(),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // 1. 습관 이름
                    TextField(
                      controller: titleCtrl,
                      decoration: InputDecoration(
                        isDense: true,
                        labelText: '습관 이름',
                        hintText: '',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 11,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // 2. 작은 목표 설명 & 하루 목표 횟수
                    Row(
                      children: [
                        Expanded(
                          flex: 3,
                          child: TextField(
                            controller: subCtrl,
                            decoration: InputDecoration(
                              isDense: true,
                              labelText: '작은 목표 설명',
                              hintText: '',
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 11,
                              ),
                            ),
                          ),
                        ),
                        if (recurrenceType != '주간 횟수') ...[
                          const SizedBox(width: 8),
                          Expanded(
                          flex: 2,
                          child: TextField(
                            controller: targetPerDayCtrl,
                            keyboardType: TextInputType.number,
                            textAlign: TextAlign.center,
                            decoration: InputDecoration(
                              isDense: true,
                              labelText: '하루 목표',
                              suffixText: '회',
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 11,
                              ),
                            ),
                          ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 14),

                    // 3. 습관 시작일
                    Text(
                      '습관 시작일',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: startDate,
                          firstDate: DateTime(2020),
                          lastDate: DateTime(2100),
                          helpText: '습관 시작일 선택',
                        );
                        if (picked != null) {
                          setModalState(() {
                            startDate = DateTime(picked.year, picked.month, picked.day);
                          });
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                        decoration: BoxDecoration(
                          color: AppColors.inputSurface,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: AppColors.divider),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.calendar_today_outlined, size: 15, color: AppColors.primaryPurple),
                            const SizedBox(width: 7),
                            Text(formatDate(startDate), style: TextStyle(fontSize: 12, color: AppColors.textPrimary, fontWeight: FontWeight.w600)),
                            const SizedBox(width: 5),
                            Text('변경', style: TextStyle(fontSize: 11, color: AppColors.primaryPurple)),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // 4. 실천 주기 (매일, 요일 선택, 주 N회, 오늘만)
                    Text(
                      '실천 주기',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      children: ['매일', '요일 선택', '주간 횟수'].map((type) {
                        final isSel = recurrenceType == type;
                        return ChoiceChip(
                          showCheckmark: false,
                          label: Text(type),
                          selected: isSel,
                          selectedColor: AppColors.lightLavender,
                          labelStyle: TextStyle(
                            color: isSel
                                ? AppColors.primaryPurple
                                : AppColors.textPrimary,
                            fontWeight: isSel
                                ? FontWeight.bold
                                : FontWeight.normal,
                            fontSize: 11.5,
                          ),
                          onSelected: (selected) {
                            if (selected) {
                              setModalState(() {
                                recurrenceType = type;
                              });
                            }
                          },
                        );
                      }).toList(),
                    ),

                    // 요일 선택 (7개 요일 균등 1줄 정렬)
                    if (recurrenceType == '요일 선택') ...[
                      const SizedBox(height: 8),
                      Row(
                        children: ['월', '화', '수', '목', '금', '토', '일'].map((
                          day,
                        ) {
                          final isDaySel = selectedDays.contains(day);
                          return Expanded(
                            child: GestureDetector(
                              onTap: () {
                                setModalState(() {
                                  if (isDaySel) {
                                    selectedDays.remove(day);
                                  } else {
                                    selectedDays.add(day);
                                  }
                                });
                              },
                              child: Container(
                                margin: const EdgeInsets.symmetric(
                                  horizontal: 2,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 8,
                                ),
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: isDaySel
                                      ? AppColors.primaryPurple
                                      : AppColors.inputSurface,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: isDaySel
                                        ? AppColors.primaryPurple
                                        : AppColors.divider,
                                  ),
                                ),
                                child: Text(
                                  day,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: isDaySel
                                        ? Colors.white
                                        : AppColors.textPrimary,
                                  ),
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ],

                    // 주간 횟수 직접 입력 (디자인 통일)
                    if (recurrenceType == '주간 횟수') ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.inputSurface,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.divider),
                        ),
                        child: Row(
                          children: [
                            const Text(
                              '일주일에 ',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            SizedBox(
                              width: 50,
                              child: TextField(
                                controller: weeklyTimesCtrl,
                                keyboardType: TextInputType.number,
                                inputFormatters: [
                                  FilteringTextInputFormatter.digitsOnly,
                                  LengthLimitingTextInputFormatter(1),
                                ],
                                textAlign: TextAlign.center,
                                onChanged: (value) {
                                  final entered = int.tryParse(value);
                                  if (entered != null && entered >= 1 && entered <= 6) {
                                    hideWeeklyCountError();
                                  }
                                },
                                decoration: const InputDecoration(
                                  isDense: true,
                                  hintText: '',
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.all(
                                      Radius.circular(8),
                                    ),
                                  ),
                                  contentPadding: EdgeInsets.symmetric(
                                    horizontal: 4,
                                    vertical: 6,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            const Text(
                              '번 실천하기',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '주간 초기화 기준일',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: List.generate(7, (index) {
                          final weekday = index + 1;
                          final day = ['월', '화', '수', '목', '금', '토', '일'][index];
                          final isSelected = weeklyResetWeekday == weekday;
                          return Expanded(
                            child: GestureDetector(
                              onTap: () => setModalState(
                                () => weeklyResetWeekday = weekday,
                              ),
                              child: Container(
                                margin: const EdgeInsets.symmetric(horizontal: 2),
                                padding: const EdgeInsets.symmetric(vertical: 8),
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? AppColors.primaryPurple
                                      : AppColors.inputSurface,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: isSelected
                                        ? AppColors.primaryPurple
                                        : AppColors.divider,
                                  ),
                                ),
                                child: Text(
                                  day,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: isSelected
                                        ? Colors.white
                                        : AppColors.textPrimary,
                                  ),
                                ),
                              ),
                            ),
                          );
                        }),
                      ),
                    ],

                    const SizedBox(height: 14),

                    // 4. 복수 알림 시간 설정
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '알림 시각',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        TextButton.icon(
                          style: TextButton.styleFrom(
                            padding: EdgeInsets.zero,
                            minimumSize: Size.zero,
                          ),
                          icon: Icon(
                            Icons.add,
                            size: 14,
                            color: AppColors.primaryPurple,
                          ),
                          label: Text(
                            '시각 추가',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.primaryPurple,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          onPressed: () async {
                            final time = await AppTimePicker.show(
                              context,
                              initialTime: null,
                              title: '새로운 알림 시각 추가',
                            );
                            if (time != null) {
                              final period = time.period == DayPeriod.am
                                  ? '오전'
                                  : '오후';
                              final hour = time.hourOfPeriod == 0
                                  ? 12
                                  : time.hourOfPeriod;
                              final min = time.minute.toString().padLeft(
                                2,
                                '0',
                              );
                              setModalState(() {
                                scheduledTimes.add('$period $hour:$min');
                              });
                            }
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),

                    if (scheduledTimes.isEmpty)
                      const Text(
                        '시각 미지정 (원할 때 자유롭게 실천)',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textMuted,
                        ),
                      )
                    else
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: scheduledTimes.map((t) {
                          return Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.lightLavender,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: AppColors.primaryPurple.withValues(
                                  alpha: 0.3,
                                ),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  t,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: AppColors.primaryPurple,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                GestureDetector(
                                  onTap: () {
                                    setModalState(() {
                                      scheduledTimes.remove(t);
                                    });
                                  },
                                  child: Icon(
                                    Icons.close,
                                    size: 13,
                                    color: AppColors.primaryPurple,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                      ),

                    const SizedBox(height: 22),

                    // 5. 저장 / 삭제 버튼 (정중앙 균형 잡힌 레이아웃)
                    Row(
                      children: [
                        if (isEditing) ...[
                          OutlinedButton(
                            onPressed: () {
                              Navigator.of(ctx).pop();
                              _confirmDeleteHabit(habit);
                            },
                            style: OutlinedButton.styleFrom(
                              side: const BorderSide(
                                color: AppColors.neutralDark,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.delete_outline,
                                  size: 17,
                                  color: AppColors.neutralDark,
                                ),
                                SizedBox(width: 4),
                                Text(
                                  '삭제',
                                  style: TextStyle(
                                    color: AppColors.neutralDark,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                        ],
                        Expanded(
                          child: SizedBox(
                            height: 44,
                            child: ElevatedButton(
                              onPressed: () {
                                if (titleCtrl.text.trim().isEmpty) return;

                                String recSummary = '매일';
                                if (recurrenceType == '요일 선택') {
                                  recSummary = selectedDays.isEmpty
                                      ? '매일'
                                      : '매주 ${selectedDays.join(",")}';
                                } else if (recurrenceType == '주간 횟수') {
                                  final entered = int.tryParse(weeklyTimesCtrl.text.trim());
                                  if (entered == null || entered < 1 || entered > 6) {
                                    pageMessenger
                                      ..hideCurrentSnackBar()
                                      ..showSnackBar(
                                      const SnackBar(
                                        content: Text('주간 실천 횟수는 1~6회로 입력해주세요.'),
                                        duration: Duration(seconds: 2),
                                      ),
                                    );
                                    return;
                                  }
                                  final n = entered.toString();
                                  recSummary = '주 $n회';
                                }

                                final targetCount =
                                    int.tryParse(
                                      targetPerDayCtrl.text.trim(),
                                    ) ??
                                    1;

                                if (isEditing) {
                                  _state.updateHabit(
                                    id: habit.id,
                                    title: titleCtrl.text.trim(),
                                    subtitle: subCtrl.text.trim().isEmpty
                                        ? '가볍게 실천'
                                        : subCtrl.text.trim(),
                                    recurrenceSummary: recSummary,
                                    repeatDays: recurrenceType == '요일 선택'
                                        ? selectedDays
                                        : [],
                                    scheduledTimes: scheduledTimes,
                                    targetPerDay: targetCount > 0
                                        ? targetCount
                                        : 1,
                                    weeklyResetWeekday: weeklyResetWeekday,
                                    startDate: startDate,
                                  );
                                } else {
                                  _state.addHabit(
                                    title: titleCtrl.text.trim(),
                                    subtitle: subCtrl.text.trim().isEmpty
                                        ? '가볍게 실천'
                                        : subCtrl.text.trim(),
                                    recurrenceSummary: recSummary,
                                    repeatDays: recurrenceType == '요일 선택'
                                        ? selectedDays
                                        : [],
                                    scheduledTimes: scheduledTimes,
                                    targetPerDay: targetCount > 0
                                        ? targetCount
                                        : 1,
                                    weeklyResetWeekday: weeklyResetWeekday,
                                    startDate: startDate,
                                  );
                                }
                                hideWeeklyCountError();
                                Navigator.of(ctx).pop();
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primaryPurple,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              child: Text(
                                isEditing ? '수정 내용 저장' : '습관 추가 완료',
                                style: TextStyle(
                                  color: AppColors.onPrimary,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    // 🌟 1. 오늘 실천해야 하는 일일 습관 (매일/지정요일 습관 중 오늘 해당)
    final todayDailyHabits = _state.habits
        .where((h) => h.isDueToday && !h.isWeeklyFrequencyHabit)
        .toList();

    // 🌟 2. 주간 목표 습관들 (주 N회 목표를 가진 습관들: 침구 정리, 청소하기 등)
    final weeklyHabits = _state.habits
        .where((h) => h.isWeeklyFrequencyHabit)
        .toList();

    // 🌟 3. 오늘은 쉬는 일일 습관 (지정 요일 습관 중 오늘 해당 없는 것)
    final restingDailyHabits = _state.habits
        .where((h) => !h.isDueToday && !h.isWeeklyFrequencyHabit)
        .toList();

    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      children: [
        _buildSlimProgressHeader(),
        const SizedBox(height: 12),

        // 1. 오늘의 일일 습관
        if (todayDailyHabits.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.only(left: 2, bottom: 8),
            child: Text(
              '오늘의 습관',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
          ),
          ReorderableListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            buildDefaultDragHandles: false,
            proxyDecorator: (child, index, animation) => child,
            itemCount: todayDailyHabits.length,
            onReorder: (oldIndex, newIndex) {
              if (newIndex > oldIndex) newIndex--;
              _state.reorderHabits(
                todayDailyHabits.map((habit) => habit.id).toList(),
                oldIndex,
                newIndex,
              );
            },
            itemBuilder: (context, index) {
              final habit = todayDailyHabits[index];
              return ReorderableDelayedDragStartListener(
                key: ValueKey('daily_habit_${habit.id}'),
                index: index,
                child: _buildHabitCard(habit, isFirstCard: index == 0),
              );
            },
          ),
        ],

        // 2. 🗓️ 이번 주 주간 목표 습관
        if (weeklyHabits.isNotEmpty) ...[
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.only(left: 2, bottom: 8),
            child: Text(
              '주간 목표 습관',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
          ),
          ReorderableListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            buildDefaultDragHandles: false,
            proxyDecorator: (child, index, animation) => child,
            itemCount: weeklyHabits.length,
            onReorder: (oldIndex, newIndex) {
              if (newIndex > oldIndex) newIndex--;
              _state.reorderHabits(
                weeklyHabits.map((habit) => habit.id).toList(),
                oldIndex,
                newIndex,
              );
            },
            itemBuilder: (context, index) {
              final habit = weeklyHabits[index];
              return ReorderableDelayedDragStartListener(
                key: ValueKey('weekly_habit_${habit.id}'),
                index: index,
                child: _buildWeeklyHabitCard(habit),
              );
            },
          ),
        ],

        // 3. 오늘은 쉬는 습관
        if (restingDailyHabits.isNotEmpty) ...[
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.only(left: 2, bottom: 6),
            child: Text(
              '오늘은 쉬는 습관',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: AppColors.textSecondary,
              ),
            ),
          ),
          ReorderableListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            buildDefaultDragHandles: false,
            proxyDecorator: (child, index, animation) => child,
            itemCount: restingDailyHabits.length,
            onReorder: (oldIndex, newIndex) {
              if (newIndex > oldIndex) newIndex--;
              _state.reorderHabits(
                restingDailyHabits.map((habit) => habit.id).toList(),
                oldIndex,
                newIndex,
              );
            },
            itemBuilder: (context, index) {
              final habit = restingDailyHabits[index];
              return ReorderableDelayedDragStartListener(
                key: ValueKey('resting_habit_${habit.id}'),
                index: index,
                child: _buildCompactOtherHabitCard(habit),
              );
            },
          ),
        ],

        const SizedBox(height: 14),
        SizedBox(
          width: double.infinity,
          height: 42,
          child: OutlinedButton(
            onPressed: () => _showHabitEditModal(),
            style: OutlinedButton.styleFrom(
              side: BorderSide(color: AppColors.primaryPurple, width: 1.0),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              backgroundColor: AppColors.cardSurface,
            ),
            child: Text(
              '작은 습관 추가',
              style: TextStyle(
                color: AppColors.primaryPurple,
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
          ),
        ),
        const SizedBox(height: 24),
      ],
    );
  }

  // 🌟 주간 목표 습관 전용 직관적 아코디언 카드 (일일 습관과 동일한 UX 경험)
  Widget _buildWeeklyHabitCard(HabitItem habit) {
    final weeklyMatch = RegExp(r'주\s*(\d+)회').firstMatch(habit.recurrenceSummary);
    final weeklyTarget = int.tryParse(weeklyMatch?.group(1) ?? '1') ?? 1;
    final weeklyDays = _state.weeklyHabitCompletionDays(habit);
    final isWeeklyComplete = weeklyDays.length >= weeklyTarget;
    final isDoneToday = habit.score >= 1.0;

    Color getStatusColor() {
      if (isWeeklyComplete || isDoneToday) return AppColors.completedText;
      if (habit.score > 0.0) return AppColors.partialText;
      return AppColors.textSecondary;
    }

    Color getStatusBg() {
      if (isWeeklyComplete || isDoneToday) return AppColors.completedBg;
      if (habit.score > 0.0) return AppColors.partialBg;
      return Colors.transparent;
    }

    Color getStatusBorder() {
      if (isWeeklyComplete || isDoneToday) return AppColors.completedBorder;
      if (habit.score > 0.0) return AppColors.partialBorder;
      return AppColors.divider;
    }

    String statusButtonText;
    if (isWeeklyComplete || isDoneToday) {
      statusButtonText = '완료';
    } else if (habit.score > 0.0) {
      statusButtonText = '조금 실천';
    } else {
      statusButtonText = '대기';
    }

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final monday = today.subtract(Duration(days: today.weekday - 1));

    final weeklyRecords = <Map<String, dynamic>>[];
    final completionThreshold = habit.targetPerDay <= 1 ? 2 : habit.targetPerDay;
    for (int i = 0; i < 7; i++) {
      final day = monday.add(Duration(days: i));
      final score = _state.getHabitScoreForDay(day, habit.id);
      if (score > 0.0) {
        final times = _state.getHabitCompletionTimesForDay(day, habit.id);
        final dayLabel = ['월', '화', '수', '목', '금', '토', '일'][day.weekday - 1];
        if (times.isEmpty) {
          weeklyRecords.add({
            'date': day,
            'dayLabel': dayLabel,
            'time': '오전 10:00',
            'isToday': day.isAtSameMomentAs(today),
            'isFull': score >= 1.0,
            'completionIndex': 0,
          });
        } else {
          for (var tIdx = 0; tIdx < times.length; tIdx++) {
            final bool isFull;
            if (score < 1.0) {
              isFull = false;
            } else if (times.length == 1) {
              isFull = true;
            } else {
              isFull = (tIdx + 1) >= completionThreshold;
            }

            weeklyRecords.add({
              'date': day,
              'dayLabel': dayLabel,
              'time': times[tIdx],
              'isToday': day.isAtSameMomentAs(today),
              'isFull': isFull,
              'completionIndex': tIdx,
            });
          }
        }
      }
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: AppColors.cardSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: habit.isExpanded
              ? AppColors.primaryPurple.withValues(alpha: 0.35)
              : AppColors.divider.withValues(alpha: 0.6),
          width: 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.015),
            blurRadius: 6,
            offset: const Offset(0, 1.5),
          ),
        ],
      ),
      child: Column(
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => _state.toggleHabitExpanded(habit.id),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 5,
                          children: [
                            Text(
                              habit.title,
                              style: TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.bold,
                                color: (isWeeklyComplete || isDoneToday)
                                    ? AppColors.successGreen
                                    : AppColors.textPrimary,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.lightLavender,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                habit.recurrenceSummary,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  color: AppColors.primaryPurple,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (habit.subtitle.isNotEmpty) ...[
                          const SizedBox(height: 3),
                          Text(
                            habit.subtitle,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),

                  // 우측 상태 버튼 (76x32dp, 큰 글꼴 확대 시 자동 확장)
                  Semantics(
                    button: true,
                    label: '${habit.title} 상태: $statusButtonText',
                    child: GestureDetector(
                      onTap: () {
                        if (isDoneToday) {
                          CelebrationToast.show(
                            context,
                            title: '오늘 이미 완료한 습관이에요',
                            message: '\'${habit.title}\' 실천을 되돌릴까요?',
                            actionLabel: '되돌리기',
                            onAction: () {
                              _state.undoHabitProgress(habit.id);
                              CelebrationToast.show(
                                context,
                                title: '되돌리기 완료',
                                message: '\'${habit.title}\' 실천을 되돌렸어요.',
                              );
                            },
                          );
                        } else {
                          final advanced = _state.advanceHabitProgress(habit.id);
                          if (advanced) {
                            CelebrationToast.show(
                              context,
                              title: '주간 습관 실천 완료',
                              message: '\'${habit.title}\' 이번 주 목표에 한 걸음 다가갔어요!',
                            );
                          }
                        }
                      },
                      child: ConstrainedBox(
                        constraints: MediaQuery.textScalerOf(context).scale(1.0) > 1.2
                            ? const BoxConstraints(minWidth: 76, maxWidth: 112, minHeight: 32)
                            : const BoxConstraints.tightFor(width: 76, height: 32),
                        child: Container(
                          alignment: Alignment.center,
                          padding: MediaQuery.textScalerOf(context).scale(1.0) > 1.2
                              ? const EdgeInsets.symmetric(horizontal: 8, vertical: 4)
                              : EdgeInsets.zero,
                          decoration: BoxDecoration(
                            color: getStatusBg(),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: getStatusBorder()),
                          ),
                          child: Text(
                            statusButtonText,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.bold,
                              color: getStatusColor(),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // 카드 탭 시 펼쳐지는 아코디언 옵션 메뉴
          if (habit.isExpanded) ...[
            const Divider(height: 1),
            if (weeklyRecords.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 8, 14, 2),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '실천 기록',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          for (final rec in weeklyRecords)
                            ActionChip(
                              label: Text('${rec['dayLabel']}요일 ${rec['time']}'),
                              onPressed: () => _showWeeklyRecordActionsSheet(
                                habit: habit,
                                date: rec['date'] as DateTime,
                                dayLabel: rec['dayLabel'] as String,
                                timeStr: rec['time'] as String,
                                completionIndex: rec['completionIndex'] as int? ?? 0,
                                isToday: rec['isToday'] as bool,
                                isFull: rec['isFull'] as bool,
                              ),
                              labelStyle: TextStyle(
                                fontSize: 10,
                                color: (rec['isFull'] as bool)
                                    ? AppColors.completedText
                                    : AppColors.partialText,
                                fontWeight: FontWeight.w600,
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 0,
                              ),
                              visualDensity: const VisualDensity(
                                horizontal: -4,
                                vertical: -4,
                              ),
                              materialTapTargetSize:
                                  MaterialTapTargetSize.shrinkWrap,
                              backgroundColor: (rec['isFull'] as bool)
                                  ? AppColors.completedBg
                                  : AppColors.partialBg,
                              side: BorderSide(
                                color: (rec['isFull'] as bool)
                                    ? AppColors.completedBorder
                                    : AppColors.partialBorder,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              child: SizedBox(
                width: double.infinity,
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    TextButton(
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 4,
                        ),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      onPressed: () => _showHabitEditModal(habit: habit),
                      child: Text(
                        '정보 수정',
                        style: TextStyle(
                          color: AppColors.primaryPurple,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (habit.score > 0.0 || weeklyRecords.isNotEmpty)
                      TextButton(
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 4,
                        ),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      onPressed: () {
                        if (habit.score > 0.0) {
                          _state.undoHabitProgress(habit.id);
                          CelebrationToast.show(
                            context,
                            title: '되돌리기 완료',
                            message: '\'${habit.title}\' 오늘 실천을 되돌렸어요.',
                          );
                        } else if (weeklyRecords.isNotEmpty) {
                          final lastRec = weeklyRecords.last;
                          final lastDate = lastRec['date'] as DateTime;
                          final lastDayLabel = lastRec['dayLabel'] as String;
                          _state.resetPastHabitProgress(lastDate, habit.id);
                          CelebrationToast.show(
                            context,
                            title: '되돌리기 완료',
                            message: '\'${habit.title}\' $lastDayLabel요일 실천을 되돌렸어요.',
                          );
                        }
                      },
                      child: Text(
                        '되돌리기',
                        style: TextStyle(
                          color: AppColors.warmBrown,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // 🌟 오늘은 아니거나 이미 완료된 습관을 위한 극도로 슬림하고 단정한 1줄 미니멀 표시
  Widget _buildCompactOtherHabitCard(HabitItem habit) {
    final weeklyMatch = RegExp(r'주\s*(\d+)회').firstMatch(habit.recurrenceSummary);
    final weeklyTarget = int.tryParse(weeklyMatch?.group(1) ?? '0') ?? 0;
    final isWeeklyComplete = weeklyTarget > 0 &&
        habit.weeklyCompletedCount >= weeklyTarget;
    final weeklyDays = _state.weeklyHabitCompletionDays(habit);
    String scheduleText;
    if (isWeeklyComplete) {
      scheduleText = weeklyDays.isNotEmpty
          ? '이번 주 달성 완료 (${weeklyDays.join(', ')}요일)'
          : '이번 주 달성 완료';
    } else if (weeklyTarget > 0) {
      scheduleText = weeklyDays.isNotEmpty
          ? '${weeklyDays.length}/$weeklyTarget회 완료 (${weeklyDays.join(', ')}요일)'
          : '주 $weeklyTarget회 실천 예정';
    } else {
      final weekLabels = ['월', '화', '수', '목', '금', '토', '일'];
      final targetDays = habit.repeatDays.isNotEmpty
          ? habit.repeatDays
          : weekLabels.where((l) => habit.recurrenceSummary.contains(l)).toList();

      if (targetDays.isNotEmpty) {
        final todayWeekday = DateTime.now().weekday; // 1(월) ~ 7(일)
        String? nextDay;
        for (int i = 1; i <= 7; i++) {
          final nextWeekday = ((todayWeekday - 1 + i) % 7) + 1;
          final label = weekLabels[nextWeekday - 1];
          if (targetDays.contains(label)) {
            nextDay = label;
            break;
          }
        }
        scheduleText = nextDay != null ? '${nextDay}요일 예정' : '다음 실천 예정';
      } else {
        scheduleText = '다음 실천 예정';
      }
    }
    final statusColor = isWeeklyComplete
        ? AppColors.successGreen
        : AppColors.textSecondary;
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () {
        if (isWeeklyComplete || weeklyDays.isNotEmpty) {
          _showWeeklyHabitRecordSheet(habit);
        } else {
          _showHabitEditModal(habit: habit);
        }
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: AppColors.inputSurface,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.divider),
        ),
        child: Row(
          children: [
            Container(
              width: 5,
              height: 5,
              decoration: BoxDecoration(
                color: statusColor,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '${habit.title} (${habit.recurrenceSummary})',
                style: TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            InkWell(
              borderRadius: BorderRadius.circular(4),
              onTap: (isWeeklyComplete || weeklyDays.isNotEmpty)
                  ? () => _showWeeklyHabitRecordSheet(habit)
                  : null,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                child: Text(
                  scheduleText,
                  style: TextStyle(
                    fontSize: 11,
                    color: statusColor,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 🌟 이번 주에 실천한 주간 습관의 개별 기록(요일, 시각)을 수정/취소/요일변경하는 바텀시트
  Future<void> _showWeeklyRecordActionsSheet({
    required HabitItem habit,
    required DateTime date,
    required String dayLabel,
    required String timeStr,
    int completionIndex = 0,
    required bool isToday,
    required bool isFull,
  }) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      requestFocus: false,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => SafeArea(
        child: Container(
          margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
          decoration: BoxDecoration(
            color: AppColors.cardSurface,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: AppColors.divider),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: AppColors.divider,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '주간 습관 실천 기록',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${habit.title} · ${habit.recurrenceSummary}',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(sheetContext).pop(),
                    icon: Icon(Icons.close, color: AppColors.textMuted),
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: AppColors.inputSurface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.divider),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                          decoration: BoxDecoration(
                            color: isFull ? AppColors.completedBg : AppColors.partialBg,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: isFull ? AppColors.completedBorder : AppColors.partialBorder,
                            ),
                          ),
                          child: Text(
                            isFull ? '완료' : '조금 실천',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: isFull ? AppColors.completedText : AppColors.partialText,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${date.month}월 ${date.day}일 (${dayLabel}요일)${isToday ? ' · 오늘' : ''}',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.schedule, size: 13.5, color: AppColors.textMuted),
                            const SizedBox(width: 3.5),
                            Text(
                              timeStr,
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    const Divider(height: 1),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton(
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                            visualDensity: VisualDensity.compact,
                          ),
                          onPressed: () {
                            Navigator.of(sheetContext).pop();
                            if (isToday) {
                              if (habit.completionTimes.length > 1 && completionIndex >= 0) {
                                _state.cancelHabitCompletion(habit.id, completionIndex);
                              } else {
                                _state.resetHabitProgress(habit.id);
                              }
                            } else {
                              _state.cancelPastHabitCompletion(date, habit.id, completionIndex);
                            }
                            CelebrationToast.show(
                              context,
                              title: '기록을 취소했어요',
                              message: '$dayLabel요일 $timeStr 실천 기록을 취소했어요.',
                            );
                          },
                          child: Text(
                            '취소',
                            style: TextStyle(
                              color: AppColors.warmBrown,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                            visualDensity: VisualDensity.compact,
                            side: BorderSide(color: AppColors.primaryPurple, width: 0.9),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(7),
                            ),
                          ),
                          onPressed: () async {
                            Navigator.of(sheetContext).pop();
                            await _showChangeWeeklyRecordDayDialog(
                              habit: habit,
                              currentDate: date,
                              currentDayLabel: dayLabel,
                              timeStr: timeStr,
                            );
                          },
                          child: Text(
                            '요일 변경',
                            style: TextStyle(
                              color: AppColors.primaryPurple,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                            visualDensity: VisualDensity.compact,
                            backgroundColor: AppColors.primaryPurple,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(7),
                            ),
                          ),
                          onPressed: () async {
                            Navigator.of(sheetContext).pop();
                            final initial = _parseKoreanTime(timeStr);
                            final picked = await AppTimePicker.show(
                              context,
                              initialTime: initial,
                              title: '실천 시각 수정',
                            );
                            if (picked == null) return;
                            final period = picked.period == DayPeriod.am ? '오전' : '오후';
                            final hour = picked.hourOfPeriod == 0 ? 12 : picked.hourOfPeriod;
                            final newTimeStr = '$period $hour:${picked.minute.toString().padLeft(2, '0')}';
                            _state.updatePastHabitCompletionTime(date, habit.id, newTimeStr, completionIndex);
                            if (mounted) {
                              CelebrationToast.show(
                                context,
                                title: '실천 시각을 수정했어요',
                                message: '$dayLabel요일 시각을 $newTimeStr(으)로 변경했어요.',
                              );
                            }
                          },
                          child: const Text(
                            '시각 수정',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 🌟 이번 주에 완료된 주간 습관의 실천 기록(요일, 시각)을 확인하고 수정/취소/요일변경하는 바텀시트
  Future<void> _showWeeklyHabitRecordSheet(HabitItem habit) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final monday = today.subtract(Duration(days: today.weekday - 1));

    final records = <Map<String, dynamic>>[];
    final completionThreshold = habit.targetPerDay <= 1 ? 2 : habit.targetPerDay;
    for (int i = 0; i < 7; i++) {
      final day = monday.add(Duration(days: i));
      final score = _state.getHabitScoreForDay(day, habit.id);
      if (score > 0.0) {
        final times = _state.getHabitCompletionTimesForDay(day, habit.id);
        final dayLabel = ['월', '화', '수', '목', '금', '토', '일'][day.weekday - 1];
        if (times.isEmpty) {
          records.add({
            'date': day,
            'dayLabel': dayLabel,
            'time': '오전 10:00',
            'isToday': day.isAtSameMomentAs(today),
            'isFull': score >= 1.0,
            'completionIndex': 0,
          });
        } else {
          for (var tIdx = 0; tIdx < times.length; tIdx++) {
            final bool isFull;
            if (score < 1.0) {
              isFull = false;
            } else if (times.length == 1) {
              isFull = true;
            } else {
              isFull = (tIdx + 1) >= completionThreshold;
            }
            records.add({
              'date': day,
              'dayLabel': dayLabel,
              'time': times[tIdx],
              'isToday': day.isAtSameMomentAs(today),
              'isFull': isFull,
              'completionIndex': tIdx,
            });
          }
        }
      }
    }

    if (records.isEmpty) {
      _showHabitEditModal(habit: habit);
      return;
    }

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      requestFocus: false,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => SafeArea(
        child: Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(sheetContext).size.height * 0.85,
          ),
          margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
          decoration: BoxDecoration(
            color: AppColors.cardSurface,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: AppColors.divider),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: AppColors.divider,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '이번 주 실천 기록',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${habit.title} · ${habit.recurrenceSummary}',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(sheetContext).pop(),
                    icon: Icon(Icons.close, color: AppColors.textMuted),
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: records.map((rec) {
                      final date = rec['date'] as DateTime;
                      final dayLabel = rec['dayLabel'] as String;
                      final timeStr = rec['time'] as String;
                      final isToday = rec['isToday'] as bool;
                      final isFull = rec['isFull'] as bool;

                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        decoration: BoxDecoration(
                          color: AppColors.inputSurface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.divider),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // 1. 상단: 상태 칩 + 날짜(요일) + 실천 시각
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                                  decoration: BoxDecoration(
                                    color: isFull ? AppColors.completedBg : AppColors.partialBg,
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(
                                      color: isFull ? AppColors.completedBorder : AppColors.partialBorder,
                                    ),
                                  ),
                                  child: Text(
                                    isFull ? '완료' : '조금 실천',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: isFull ? AppColors.completedText : AppColors.partialText,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    '${date.month}월 ${date.day}일 (${dayLabel}요일)${isToday ? ' · 오늘' : ''}',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                ),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.schedule, size: 13.5, color: AppColors.textMuted),
                                    const SizedBox(width: 3.5),
                                    Text(
                                      timeStr,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: AppColors.textSecondary,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            const Divider(height: 1),
                            const SizedBox(height: 6),

                            // 2. 하단: [취소], [요일 변경], [시각 수정] 버튼들 (기호 없이 단정하게 텍스트만 표시)
                            Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                TextButton(
                                  style: TextButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                                    visualDensity: VisualDensity.compact,
                                  ),
                                  onPressed: () {
                                    Navigator.of(sheetContext).pop();
                                    final cIdx = rec['completionIndex'] as int? ?? 0;
                                    if (isToday) {
                                      if (habit.completionTimes.length > 1 && cIdx >= 0) {
                                        _state.cancelHabitCompletion(habit.id, cIdx);
                                      } else {
                                        _state.resetHabitProgress(habit.id);
                                      }
                                    } else {
                                      _state.cancelPastHabitCompletion(date, habit.id, cIdx);
                                    }
                                    CelebrationToast.show(
                                      context,
                                      title: '기록을 취소했어요',
                                      message: '$dayLabel요일 $timeStr 실천 기록을 취소했어요.',
                                    );
                                  },
                                  child: Text(
                                    '취소',
                                    style: TextStyle(
                                      color: AppColors.warmBrown,
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                OutlinedButton(
                                  style: OutlinedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                    visualDensity: VisualDensity.compact,
                                    side: BorderSide(color: AppColors.primaryPurple, width: 0.9),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(7),
                                    ),
                                  ),
                                  onPressed: () async {
                                    Navigator.of(sheetContext).pop();
                                    await _showChangeWeeklyRecordDayDialog(
                                      habit: habit,
                                      currentDate: date,
                                      currentDayLabel: dayLabel,
                                      timeStr: timeStr,
                                    );
                                  },
                                  child: Text(
                                    '요일 변경',
                                    style: TextStyle(
                                      color: AppColors.primaryPurple,
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                    visualDensity: VisualDensity.compact,
                                    backgroundColor: AppColors.primaryPurple,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(7),
                                    ),
                                  ),
                                  onPressed: () async {
                                    Navigator.of(sheetContext).pop();
                                    final initial = _parseKoreanTime(timeStr);
                                    final picked = await AppTimePicker.show(
                                      context,
                                      initialTime: initial,
                                      title: '실천 시각 수정',
                                    );
                                    if (picked == null) return;
                                    final period = picked.period == DayPeriod.am ? '오전' : '오후';
                                    final hour = picked.hourOfPeriod == 0 ? 12 : picked.hourOfPeriod;
                                    final newTimeStr = '$period $hour:${picked.minute.toString().padLeft(2, '0')}';
                                    final cIdx = rec['completionIndex'] as int? ?? 0;
                                    _state.updatePastHabitCompletionTime(date, habit.id, newTimeStr, cIdx);
                                    if (mounted) {
                                      CelebrationToast.show(
                                        context,
                                        title: '실천 시각을 수정했어요',
                                        message: '$dayLabel요일 시각을 $newTimeStr(으)로 변경했어요.',
                                      );
                                    }
                                  },
                                  child: const Text(
                                    '시각 수정',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 🌟 주간 습관 실천 기록의 요일을 이번 주 내 다른 요일로 변경하는 바텀시트
  Future<void> _showChangeWeeklyRecordDayDialog({
    required HabitItem habit,
    required DateTime currentDate,
    required String currentDayLabel,
    required String timeStr,
  }) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final monday = today.subtract(Duration(days: today.weekday - 1));
    final labels = ['월', '화', '수', '목', '금', '토', '일'];

    final candidates = <Map<String, dynamic>>[];
    for (int i = 0; i < 7; i++) {
      final d = monday.add(Duration(days: i));
      if (d.isAtSameMomentAs(currentDate)) continue;
      final score = _state.getHabitScoreForDay(d, habit.id);
      if (score > 0.0) continue; // 이미 완료/실천 기록이 있는 요일은 제외

      candidates.add({
        'date': d,
        'label': '${labels[i]}요일 (${d.month}월 ${d.day}일)',
        'dayLabel': labels[i],
      });
    }

    if (candidates.isEmpty) {
      CelebrationToast.show(
        context,
        title: '변경 가능한 요일 없음',
        message: '이번 주에 변경할 수 있는 빈 요일이 없어요.',
      );
      return;
    }

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      requestFocus: false,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => SafeArea(
        child: Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(sheetCtx).size.height * 0.85,
          ),
          margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
          decoration: BoxDecoration(
            color: AppColors.cardSurface,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: AppColors.divider),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '실천 요일 변경',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(sheetCtx).pop(),
                    icon: Icon(Icons.close, color: AppColors.textMuted),
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                '현재 \'$currentDayLabel요일\' 실천 기록을 이번 주의 어느 요일로 옮기시겠어요?',
                style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 12),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: candidates.map((cand) {
                      final targetDate = cand['date'] as DateTime;
                      final labelText = cand['label'] as String;
                      final targetDayLabel = cand['dayLabel'] as String;
                      return Container(
                        margin: const EdgeInsets.only(bottom: 6),
                        width: double.infinity,
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                            alignment: Alignment.centerLeft,
                            side: BorderSide(color: AppColors.divider),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          onPressed: () {
                            Navigator.of(sheetCtx).pop();
                            _state.moveWeeklyHabitRecord(habit.id, currentDate, targetDate);
                            CelebrationToast.show(
                              context,
                              title: '실천 요일 변경 완료',
                              message: '$currentDayLabel요일 기록을 $targetDayLabel요일로 변경했어요.',
                            );
                          },
                          child: Text(
                            labelText,
                            style: TextStyle(
                              fontSize: 13.5,
                              color: AppColors.textPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSlimProgressHeader() {
    // 🌟 오늘 실천 대상 습관들만 기준으로 정확한 점수 및 달성률 계산!
    final todayHabits = _state.habits
        .where((h) => h.isDueToday && h.countsTowardDailyCompletion)
        .toList();
    final total = todayHabits.length;
    final score = todayHabits.fold(0.0, (sum, item) => sum + item.score);
    final rate = total == 0 ? 0.0 : (score / total);

    String formatScore(double s) {
      if (s == s.roundToDouble()) {
        return '${s.toInt()}';
      } else {
        // 정확한 실천 수치(소수점 1자리)를 친절하게 표시!
        return s.toStringAsFixed(1);
      }
    }

    final bool boldText = MediaQuery.boldTextOf(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.cardSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.divider.withValues(alpha: 0.6)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 6,
                  runSpacing: 2,
                  children: [
                    Text(
                      '오늘 습관',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: boldText ? FontWeight.bold : FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    Text(
                      '$total개 중 ${formatScore(score)}개',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: boldText ? FontWeight.bold : FontWeight.w600,
                        fontFeatures: const [FontFeature.tabularFigures()],
                        color: AppColors.primaryPurple,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${(rate * 100).toInt()}%',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  fontFeatures: const [FontFeature.tabularFigures()],
                  color: AppColors.primaryPurple,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: rate,
              minHeight: 6,
              backgroundColor: AppColors.lightLavender,
              valueColor: AlwaysStoppedAnimation<Color>(
                AppColors.primaryPurple,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHabitCard(HabitItem habit, {bool isFirstCard = false}) {
    final isWeekly = _isWeeklyHabit(habit);
    final weeklyDays = isWeekly
        ? _state.weeklyHabitCompletionDays(habit)
        : const <String>[];
    Color getStatusColor() {
      final s = habit.score;
      if (s >= 1.0) return AppColors.completedText;
      if (s > 0.0) return AppColors.partialText;
      return AppColors.textSecondary;
    }

    Color getStatusBg() {
      final s = habit.score;
      if (s >= 1.0) return AppColors.completedBg;
      if (s > 0.0) return AppColors.partialBg;
      return Colors.transparent;
    }

    return Container(
      key: isFirstCard ? TutorialKeys.habitFirstCardKey : null,
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: AppColors.cardSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: habit.isExpanded
              ? AppColors.primaryPurple.withValues(alpha: 0.35)
              : AppColors.divider.withValues(alpha: 0.6),
          width: 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.015),
            blurRadius: 6,
            offset: const Offset(0, 1.5),
          ),
        ],
      ),
      child: Column(
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => _state.toggleHabitExpanded(habit.id),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 5,
                          children: [
                            Text(
                              habit.title,
                              style: TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.bold,
                                color: habit.score >= 1.0
                                    ? AppColors.successGreen
                                    : AppColors.textPrimary,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.lightLavender,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                habit.recurrenceSummary,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  color: AppColors.primaryPurple,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            if (habit.targetPerDay > 1)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.warmBrown.withValues(
                                    alpha: 0.12,
                                  ),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  '하루 ${habit.targetPerDay}회',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    color: AppColors.warmBrown,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ...habit.scheduledTimes.map(
                              (t) => Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.inputSurface,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  t,
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    color: AppColors.textSecondary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                            if (isWeekly)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.inputSurface,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  '${weeklyDays.length}회 완료${weeklyDays.isEmpty ? '' : ' · ${weeklyDays.join(', ')}'}',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    color: AppColors.textSecondary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          habit.subtitle,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(width: 8),

                  // 🔒 [우측 상태 칩: 76x32dp 복약 탭과 칼정렬, 큰 글꼴 확대 시 자동 확장]
                  Semantics(
                    button: true,
                    label: '${habit.title} 상태: ${habit.statusLabel}',
                    child: GestureDetector(
                      onTap: () {
        final todayHabits = _state.habits
            .where((h) => h.isDueToday && h.countsTowardDailyCompletion)
                            .toList();
                        final wasAllHabitsDoneBefore =
                            todayHabits.isNotEmpty &&
                            todayHabits.every((h) => h.score >= 1.0);
                        final advanced = _state.advanceHabitProgress(habit.id);
                        if (advanced) {
                          final isAllHabitsDoneNow =
                              todayHabits.isNotEmpty &&
                              todayHabits.every((h) => h.score >= 1.0);
                          if (!wasAllHabitsDoneBefore && isAllHabitsDoneNow) {
                            // 🎉 오늘 하루 해야 하는 모든 습관 100% 올클리어! 축하 오버레이 팝업 등장!
                            HagomCelebrationOverlay.show(
                              context,
                              assetPath: AppAssets.habitsAllDoneWebp,
                              title: '오늘 습관 모두 실천 완료!',
                              subtitle: '스스로와의 약속을 멋지게 지켜내셨어요.',
                            );
                          } else if (habit.score >= 1.0) {
                            CelebrationToast.show(
                              context,
                              title: '습관 실천 완료',
                              message: '\'${habit.title}\' 목표를 달성했어요. 훌륭해요.',
                            );
                          } else if (habit.score > 0.0) {
                            CelebrationToast.show(
                              context,
                              title: '작은 발걸음 성공',
                              message: '조금이라도 실천한 것이 정말 큰 의미가 있어요.',
                            );
                          }
                        } else {
                          // 이미 완료된 상태에서 다시 눌렀을 때 토스트 안에서 바로 1초 되돌리기 지원!
                          CelebrationToast.show(
                            context,
                            title: '이미 완료한 습관이에요',
                            message: '\'${habit.title}\' 목표를 달성한 상태예요.',
                            actionLabel: '되돌리기',
                            onAction: () {
                              _state.undoHabitProgress(habit.id);
                              CelebrationToast.show(
                                context,
                                title: '되돌리기 완료',
                                message: '\'${habit.title}\' 실천을 한 단계 되돌렸어요.',
                              );
                            },
                          );
                        }
                      },
                      child: ConstrainedBox(
                        key: isFirstCard ? TutorialKeys.habitFirstActionKey : null,
                        constraints: MediaQuery.textScalerOf(context).scale(1.0) > 1.2
                            ? const BoxConstraints(minWidth: 76, maxWidth: 112, minHeight: 32)
                            : const BoxConstraints.tightFor(width: 76, height: 32),
                        child: Container(
                          alignment: Alignment.center,
                          padding: MediaQuery.textScalerOf(context).scale(1.0) > 1.2
                              ? const EdgeInsets.symmetric(horizontal: 8, vertical: 4)
                              : EdgeInsets.zero,
                          decoration: BoxDecoration(
                            color: getStatusBg(),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: habit.score >= 1.0
                                  ? AppColors.completedBorder
                                  : (habit.score > 0.0
                                        ? AppColors.partialBorder
                                        : AppColors.divider),
                            ),
                          ),
                          child: Text(
                            habit.statusLabel,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.bold,
                              color: getStatusColor(),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // 카드 탭 시 펼쳐지는 아코디언 옵션 메뉴
          if (habit.isExpanded) ...[
            const Divider(height: 1),
            if (habit.completionTimes.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 8, 14, 2),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '실천 기록',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          for (var i = 0; i < habit.completionTimes.length; i++)
                            ActionChip(
                              label: Text(habit.completionTimes[i]),
                              onPressed: () =>
                                  _showHabitCompletionActions(habit, i),
                              labelStyle: TextStyle(
                                fontSize: 10,
                                color: i + 1 >=
                                        (habit.targetPerDay <= 1
                                            ? 2
                                            : habit.targetPerDay)
                                    ? AppColors.completedText
                                    : AppColors.partialText,
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 0,
                              ),
                              visualDensity: const VisualDensity(
                                horizontal: -4,
                                vertical: -4,
                              ),
                              materialTapTargetSize:
                                  MaterialTapTargetSize.shrinkWrap,
                              backgroundColor: i + 1 >=
                                      (habit.targetPerDay <= 1
                                          ? 2
                                          : habit.targetPerDay)
                                  ? AppColors.completedBg
                                  : AppColors.partialBg,
                              side: BorderSide(
                                color: i + 1 >=
                                        (habit.targetPerDay <= 1
                                            ? 2
                                            : habit.targetPerDay)
                                    ? AppColors.completedBorder
                                    : AppColors.partialBorder,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              child: SizedBox(
                width: double.infinity,
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    TextButton(
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 4,
                        ),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      onPressed: () => _showHabitEditModal(habit: habit),
                      child: Text(
                        '정보 수정',
                        style: TextStyle(
                          color: AppColors.primaryPurple,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (habit.score > 0.0)
                      TextButton(
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 4,
                          ),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        onPressed: () {
                          _state.undoHabitProgress(habit.id);
                          CelebrationToast.show(
                            context,
                            title: '되돌리기 완료',
                            message: '\'${habit.title}\' 실천을 한 단계 되돌렸어요.',
                          );
                        },
                        child: Text(
                          '되돌리기',
                          style: TextStyle(
                            color: AppColors.warmBrown,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  bool _isWeeklyHabit(HabitItem habit) => habit.isWeeklyFrequencyHabit;
}
