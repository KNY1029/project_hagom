import 'package:flutter/material.dart';

/// 🎯 [하곰이 가이드 인터랙티브 타겟 키 모음]
/// 각 화면의 실제 위젯 위치를 찾아 스포트라이트 구멍을 뚫고
/// 터치 이벤트를 연결하기 위한 전역 GlobalKey 레지스트리입니다.
class TutorialKeys {
  /// 1. 복약 탭: 첫 번째 약의 '지금 복용' 버튼
  static final GlobalKey medFirstTakeBtnKey = GlobalKey();

  /// 1-1. 복약 탭: 첫 번째 약 카드 자체 (탭하여 펼치기 / 길게 눌러 순서 변경)
  static final GlobalKey medFirstCardKey = GlobalKey();

  /// 2. 복약 탭: 목록 하단의 '새 복약 추가' 버튼
  static final GlobalKey medAddBtnKey = GlobalKey();

  /// 3. 복약 추가 모달: '약 추가 완료' (저장) 버튼
  static final GlobalKey medSaveBtnKey = GlobalKey();

  /// 4. 습관 탭: 첫 번째 습관의 실천 상태 칩 버튼
  static final GlobalKey habitFirstActionKey = GlobalKey();

  /// 4-1. 습관 탭: 첫 번째 습관 카드 자체 (길게 눌러 순서 변경)
  static final GlobalKey habitFirstCardKey = GlobalKey();

  /// 5. 달력 탭: 상단 달력 표시 안내 ℹ️ 버튼
  static final GlobalKey calendarInfoBtnKey = GlobalKey();

  /// 6. 메인 헤더: 우측 상단 미니 하곰이 아바타
  static final GlobalKey headerCompanionKey = GlobalKey();

  /// 7. 메인 헤더: 우측 상단 설정 ⚙️ 아이콘
  static final GlobalKey headerSettingsKey = GlobalKey();

  /// 8. 하곰이의 방: 중앙 대형 하곰이 캐릭터
  static final GlobalKey roomCompanionKey = GlobalKey();

  /// 9. 하곰이의 방: 상단 뒤로가기 버튼
  static final GlobalKey roomBackButtonKey = GlobalKey();
}
