import 'package:flutter_test/flutter_test.dart';
import 'package:hagom_app/models/medication_item.dart';
import 'package:hagom_app/state/app_state_manager.dart';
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
}
