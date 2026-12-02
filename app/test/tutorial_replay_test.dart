import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hagom_app/models/medication_item.dart';
import 'package:hagom_app/screens/main_navigation_shell.dart';
import 'package:hagom_app/state/app_state_manager.dart';
import 'package:hagom_app/widgets/tutorial_overlay.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('가이드 다시보기 중 예시 데이터만 표시되고 종료 시 기존 데이터와 빈 상태가 그대로 복원된다', () async {
    SharedPreferences.setMockInitialValues({});
    final state = AppStateManager();
    await state.ensureInitialized();

    // 1. 완전히 비어 있는 상태에서도 가이드 다시보기 시작 시 예시 데이터 로드 확인
    await state.finishTutorialCleanSlate();
    expect(state.medications, isEmpty);
    expect(state.habits, isEmpty);

    await state.startTutorialReplayWithDemoData();
    expect(state.isTutorialDemoMode, isTrue);
    expect(state.medications.map((m) => m.id), contains('med_tutorial_1'));
    expect(state.habits.map((h) => h.id), containsAll(['habit_tutorial_1', 'habit_tutorial_2']));

    // 체험 중 복용 완료 / 습관 진행 / 영양제 추가를 수행해도
    state.completeNextSlot('med_tutorial_1');
    state.addTutorialSampleMedication();
    state.advanceHabitProgress('habit_tutorial_1');
    await state.reloadFromDisk(); // 포그라운드 복귀 시에도 예시 데이터 유지
    expect(state.isTutorialDemoMode, isTrue);
    expect(state.medications.map((m) => m.id), contains('med_tutorial_2'));

    // 종료 시 다시 빈 상태로 복원
    await state.restoreAfterTutorialReplay();
    expect(state.isTutorialDemoMode, isFalse);
    expect(state.isDevSimulationMode, isFalse);
    expect(state.medications, isEmpty);
    expect(state.habits, isEmpty);

    // 2. 실제 사용자 데이터가 있는 상태에서 가이드 다시보기 후 원복 확인
    state.addMedication(
      name: '실제 복용약',
      dosage: '1정',
      isPrescription: true,
      doseSlots: [
        DoseSlot(label: '아침', scheduledTime: '오전 8:00', isCompleted: false),
      ],
    );
    state.addHabit(title: '실제 습관', subtitle: '매일 1회');
    final originalMedId = state.medications.single.id;
    final originalHabitId = state.habits.single.id;

    await state.startTutorialReplayWithDemoData();
    expect(state.isTutorialDemoMode, isTrue);
    expect(state.medications.map((m) => m.id), ['med_tutorial_1']);
    expect(state.medications.map((m) => m.id), isNot(contains(originalMedId)));

    state.completeNextSlot('med_tutorial_1');
    state.addTutorialSampleMedication();
    state.advanceHabitProgress('habit_tutorial_1');

    await state.restoreAfterTutorialReplay();
    expect(state.isTutorialDemoMode, isFalse);
    expect(state.isDevSimulationMode, isFalse);
    expect(state.medications.length, 1);
    expect(state.medications.single.id, originalMedId);
    expect(state.medications.single.name, '실제 복용약');
    expect(state.medications.single.doseSlots.single.isCompleted, isFalse);
    expect(state.medications.single.doseSlots.single.takenTime, isNull);
    expect(state.habits.length, 1);
    expect(state.habits.single.id, originalHabitId);
    expect(state.habits.single.title, '실제 습관');
    expect(state.habits.single.currentCount, 0);
  });

  testWidgets('인터랙티브 가이드가 결과 확인 단계, 실제 약 추가 모달, 수동 탭 전환 순서로 진행된다', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    Future<void> settleFrame() async {
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 60));
      }
      await tester.pump();
    }

    SharedPreferences.setMockInitialValues({});
    final state = AppStateManager();
    await state.ensureInitialized();
    await state.setupTutorialDemoData();

    await tester.pumpWidget(
      const MaterialApp(
        home: MainNavigationShell(
          startWithTutorial: true,
          preserveDataOnTutorialFinish: true,
        ),
      ),
    );
    await settleFrame();

    // Step 0: '지금 복용' 실제 버튼 터치
    expect(find.text('오늘의 복약 체크'), findsOneWidget);
    await tester.tap(find.text('지금 복용'));
    await settleFrame();

    // 올클리어 축하 다이얼로그가 열렸다면 닫아 결과 화면 확인
    if (find.text('오늘 복약 모두 완료!').evaluate().isNotEmpty) {
      await tester.tapAt(const Offset(20, 20));
      await settleFrame();
    }

    // 결과를 본 뒤 '다음으로'를 누르기 전까지 Step 1로 자동 이동하지 않아야 함
    expect(find.text('복약이 기록되었어요'), findsOneWidget);
    expect(find.text('카드 눌러서 메뉴 펼치기'), findsNothing);
    await tester.tap(find.text('다음으로'));
    await settleFrame();

    // Step 1: 실제 약 카드 탭 -> 상세 메뉴 펼침 결과 확인
    expect(find.text('카드 눌러서 메뉴 펼치기'), findsOneWidget);
    await tester.tap(find.text('처방약 (예시)'));
    await settleFrame();
    expect(find.text('카드 상세 메뉴가 펼쳐졌어요'), findsOneWidget);
    await tester.tap(find.text('다음으로'));
    await settleFrame();

    // Step 2: 실제 '새 복약 추가' 버튼 탭 -> 실제 모달이 예시 데이터와 함께 열림
    expect(find.text('새로운 복약 등록'), findsOneWidget);
    await tester.tap(find.text('새 복약 추가'));
    await settleFrame();

    expect(find.text('새로운 약 추가'), findsOneWidget);
    expect(find.text('일반 영양제 (예시)'), findsOneWidget);
    expect(find.text('실제 약 추가 화면 체험'), findsOneWidget);

    // 실제 모달 1단계 -> 2단계
    await tester.tap(find.text('복용 시간 설정 ➔'));
    await settleFrame();
    expect(find.text('복용 주기 및 시간 확인'), findsOneWidget);

    // 실제 모달 '약 추가 완료' -> 등록 결과 확인
    await tester.tap(find.text('약 추가 완료'));
    await settleFrame();
    expect(find.text('새로운 약이 추가되었어요'), findsOneWidget);
    expect(state.medications.length, 2);

    await tester.tap(find.text('다음으로'));
    await settleFrame();

    // Step 3: 순서 변경 단계 (수동 드래그/재정렬 반영 시 결과 확인으로 이동)
    expect(find.text('꾹 눌러서 순서 바꾸기'), findsOneWidget);
    state.reorderMedications(
      state.medications.map((m) => m.id).toList(),
      0,
      1,
    );
    await settleFrame();
    expect(find.text('순서가 변경되었어요'), findsOneWidget);

    await tester.tap(find.text('다음으로'));
    await settleFrame();

    // Step 4: 습관 탭으로 자동 이동하지 않고 '습관' 탭 터치를 유도함
    expect(find.text('작은 습관 탭으로 이동하기'), findsOneWidget);
    expect(find.text('대기 ➔ 조금 실천'), findsNothing);

    await tester.tap(find.text('습관'));
    await settleFrame();
    expect(find.text('대기에서 조금 실천으로'), findsOneWidget);
  });

  testWidgets('가이드 툴팁과 다이얼로그가 2배 글꼴 확대에서도 오버플로우 없이 표시된다', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    SharedPreferences.setMockInitialValues({});
    final state = AppStateManager();
    await state.ensureInitialized();
    await state.setupTutorialDemoData();

    final controller = TutorialWalkthroughController();

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(412, 915),
          textScaler: TextScaler.linear(2.0),
        ),
        child: MaterialApp(
          home: Scaffold(
            body: Stack(
              children: [
                TutorialOverlay(
                  onFinishTutorial: () {},
                  onSwitchTab: (_) {},
                  controller: controller,
                  preserveDataOnFinish: true,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('1 / 11'), findsOneWidget);
    expect(find.text('오늘의 복약 체크'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('건너뛰기'));
    await tester.pump();
    expect(find.text('가이드 건너뛰기'), findsOneWidget);
    expect(tester.takeException(), isNull);

    controller.confirmSkipToFinish();
    await tester.pump();
    expect(find.text('가이드 완료'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('메인 3개 탭이 2배 글꼴 확대에서도 오버플로우 없이 표시된다', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    SharedPreferences.setMockInitialValues({});
    final state = AppStateManager();
    await state.ensureInitialized();
    await state.setupTutorialDemoData();

    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(
          size: Size(412, 915),
          textScaler: TextScaler.linear(2.0),
        ),
        child: MaterialApp(
          home: MainNavigationShell(
            startWithTutorial: false,
            preserveDataOnTutorialFinish: true,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));

    expect(find.text('오늘 복약'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('습관'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    expect(find.text('오늘 습관'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('달력'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    expect(tester.takeException(), isNull);
  });
}
