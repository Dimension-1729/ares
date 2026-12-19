// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Korean (`ko`).
class AppLocalizationsKo extends AppLocalizations {
  AppLocalizationsKo([String locale = 'ko']) : super(locale);

  @override
  String get ng_discover_operation_preparing => '작업 준비 중…';

  @override
  String get ng_discover_operation_confirm => '검토 및 확인';

  @override
  String get ng_discover_operation_updating => '게이트웨이에서 업데이트 중…';

  @override
  String get ng_discover_operation_verifying => '게이트웨이 상태 확인 중…';

  @override
  String get ng_discover_operation_ready => '게이트웨이에서 사용 가능';

  @override
  String get ng_discover_operation_unknown =>
      '결과를 알 수 없습니다. 다시 시도하기 전에 게이트웨이를 확인하세요.';

  @override
  String get ng_discover_operation_failed => '작업 실패';

  @override
  String get ng_discover_operation_check => '게이트웨이 상태 확인';

  @override
  String get ng_discover_operation_setup_help =>
      '표시된 키 또는 서비스를 게이트웨이에서 설정하세요. 필요한 경우 항목을 활성화하거나 수동으로 다시 시작하세요.';

  @override
  String get ng_discover_operation_no_percentage =>
      '게이트웨이는 진행률을 백분율로 보고하지 않습니다.';

  @override
  String get ng_discover_operation_not_started =>
      '작업이 시작되지 않았습니다. 새로고침하고 권한을 확인하세요.';

  @override
  String ng_discover_operation_confirm_update(String name) {
    return '$name을(를) 업데이트할까요?';
  }

  @override
  String get ng_discover_operation_update_ref_notice =>
      '게이트웨이가 업데이트 리비전을 선택합니다. 표시된 커밋은 현재 카탈로그의 참조입니다. 업데이트 후 설치된 버전을 확인하세요.';

  @override
  String get ng_shared_title => '봇 컨텍스트 및 동기화';

  @override
  String get ng_shared_legacy => '로컬 전용 · 텍스트, 이 기기';

  @override
  String get ng_shared_sync => '기록 및 첨부 공유 · 연결 동기화';

  @override
  String get ng_shared_scope =>
      '공유 턴은 멘션한 메시지까지의 공개 사용자/어시스턴트 기록, 이미지, UTF-8 텍스트, Markdown, CSV 또는 JSON을 받습니다. 각 봇은 자신의 모델과 도구를 사용하며 일반 사용량이 발생합니다. 원본의 자격 증명, 시스템 정책과 도구는 가져오지 않으며 답변은 기본 채팅에 자동 삽입되지 않습니다. 파일 업로드 전에 활성화하세요. 검증되지 않은 이전 파일은 다시 첨부해야 합니다. PDF, 오피스 파일, 오디오와 동영상은 지원하지 않습니다.';

  @override
  String get ng_shared_consent =>
      '선택한 로컬 프로필과 기록 및 지원 첨부 파일을 공유하고, 추가 일반 모델 사용량과 이 서버의 대상 허용 목록 변경에 동의합니다.';

  @override
  String get ng_shared_prerequisite =>
      '호환되는 정식 Hermes 버전이 필요합니다. 호스트 업데이트는 서버의 릴리스 채널을 따르므로 이 미공개 기능 커밋은 설치할 수 없습니다. 기존 유지 관리 검사를 사용하고, 업데이트를 검토 및 확인하고, 재시작이 제공되면 별도로 확인한 다음 다시 연결하여 여기서 재확인하세요.';

  @override
  String get ng_shared_maintenance => '서버 업데이트 및 유지 관리';

  @override
  String get ng_shared_enable => '공유 봇 턴 활성화 및 사용';

  @override
  String get ng_shared_disable => '서버 공유 비활성화';

  @override
  String get ng_shared_recheck => '서버 및 동기화된 턴 재확인';

  @override
  String get ng_shared_targets => '허용된 로컬 대상 프로필(최대 8개)';

  @override
  String get ng_shared_enabled => '서버 공유 활성화됨';

  @override
  String get ng_shared_disabled => '서버 공유 비활성화됨';

  @override
  String get ng_shared_unavailable =>
      '호환되는 서버 업데이트가 필요합니다. 로컬 대체 실행은 시작하지 않았습니다.';

  @override
  String get ng_shared_protocol_error =>
      '서버가 호환되지 않는 공유 응답을 반환했습니다. 로컬 대체 실행은 시작하지 않았습니다.';

  @override
  String get ng_shared_unknown =>
      '공유를 확인할 수 없습니다. 서버를 재확인하세요. 이 기기는 봇 제출을 자동으로 재시도하지 않습니다.';

  @override
  String ng_shared_refused(String reason) {
    return '서버가 공유를 거부했습니다($reason). 로컬 대체 실행은 시작하지 않았습니다.';
  }

  @override
  String get ng_shared_pending =>
      '원본 또는 서버 확인을 기다리는 중입니다. 봇 제출을 자동 재시도하지 않습니다.';

  @override
  String ng_shared_receipt(int rows, int tokens, int attachments) {
    return '원본 스냅샷: 저장 행 $rows개 · 추정 약 $tokens 토큰 · 첨부 $attachments개';
  }

  @override
  String get ng_shared_truncated => '원본 스냅샷 제한에 맞추기 위해 이전 기록이 생략되었습니다.';

  @override
  String ng_shared_omitted(int count) {
    return '컨텍스트 제한으로 생략된 공개 메시지: $count개';
  }

  @override
  String get ng_shared_preview_error =>
      '허가된 첨부 파일을 읽거나 검증할 수 없습니다. 서버 접근 권한을 재확인하세요.';

  @override
  String get whats_new_530_rooms =>
      '대화방이 실시간 에이전트 대화로 열리며 공개 활동, 고정 입력창, 이전 기록, 대화방 에이전트 @ 선택기를 제공합니다.';

  @override
  String get whats_new_530_browser =>
      '에이전트 브라우저로 탐색하고 페이지 주석을 채팅에 추가하며 호스트 브라우저 화면을 로컬에서 확대하세요.';

  @override
  String get whats_new_530_discover =>
      '스킬과 플러그인을 찾고 MCP 서버를 관리하며 더 명확한 재시도 안내로 업데이트를 확인하세요.';

  @override
  String get whats_new_530_workspace =>
      '더 보기와 설정을 검색하고 에이전트 채팅을 정리하며 참조와 타임라인으로 긴 대화를 탐색하세요.';

  @override
  String get whats_new_530_voice =>
      '게이트웨이가 지원하면 스트리밍 받아쓰기와 음성 답변을 사용하고 음성 재생 대체 방식도 이용하세요.';

  @override
  String get whats_new_530_models =>
      '무료 모델을 살펴보고 가용성을 확인하세요. 기기 내 모델은 여전히 기기와 빌드에 따라 달라집니다.';

  @override
  String get whats_new_530_tailnet =>
      '네이티브 구성 요소를 사용할 수 있으면 내장 Tailscale 연결을 설정하세요.';

  @override
  String get attachment_audio_failed =>
      '이 오디오를 재생할 수 없습니다. 형식 또는 코덱이 지원되지 않거나 미리 보기 크기 제한을 초과했을 수 있습니다. 다시 시도하거나 원본 파일을 저장 또는 공유하세요.';

  @override
  String get ng_chat_toolbar_actions => '채팅 도구 모음';

  @override
  String get ng_chat_toolbar_actions_hint =>
      '표시할 아이콘을 선택하세요. 나머지 사용 가능한 도구는 메뉴에 남습니다.';

  @override
  String get ng_shell_toolbar_show_title => '도구 모음에 채팅 제목 표시';

  @override
  String get ng_shell_toolbar_show_title_hint =>
      '도구 아이콘을 추가하기 전에 제목 공간을 확보합니다. 끄면 아이콘이 그 공간을 사용할 수 있습니다.';

  @override
  String get ng_shell_toolbar_customisable => '채팅 도구 모음 사용자 지정';

  @override
  String get ng_shell_toolbar_customisable_hint =>
      '아래에서 아이콘을 선택하세요. 끄면 이전처럼 공간이 허락하는 한 모든 도구가 아이콘으로 표시됩니다.';

  @override
  String get ng_shell_scale_icons => '텍스트 크기에 맞춰 아이콘 크기 조정';

  @override
  String get ng_shell_scale_icons_hint => '텍스트를 키우면 아이콘과 탭 영역도 최대 1.3배까지 커집니다.';

  @override
  String get ng_shell_show_password => '비밀번호 표시';

  @override
  String get ng_shell_hide_password => '비밀번호 숨기기';

  @override
  String get ng_shell_show_token => '토큰 표시';

  @override
  String get ng_shell_hide_token => '토큰 숨기기';

  @override
  String get ng_shell_star_model => '모델에 별표 표시';

  @override
  String get ng_shell_unstar_model => '별표 해제';

  @override
  String get ng_shell_remove_parent_link => '상위 작업 연결 해제';

  @override
  String get ng_shell_gateway_label => '이름';

  @override
  String get ng_shell_gateway_label_hint =>
      '게이트웨이 목록과 전환기에 표시됩니다. 이 휴대폰에서만 사용됩니다.';

  @override
  String get ng_shell_gateway_rename => '게이트웨이 이름 바꾸기';

  @override
  String get ng_shell_gateway_rename_title => '게이트웨이 이름 바꾸기';

  @override
  String get ng_shell_gateway_label_required => '이름을 입력하세요';

  @override
  String get ng_shell_gateway_label_duplicate =>
      '같은 이름의 다른 게이트웨이가 있습니다. 그대로 두어도 되지만 구분하기 어렵습니다.';

  @override
  String get ng_shell_gateway_rename_failed => '새 이름을 저장하지 못했습니다. 다시 시도하세요.';

  @override
  String get attachment_audio_seek => '오디오 재생 위치';

  @override
  String get maintenance_core_verified_awaiting_voice =>
      'Core 업데이트와 검증이 완료되었습니다. Voice는 아직 일시 중지 상태입니다. 명시적으로 복원하여 완료하세요.';

  @override
  String get maintenance_reconcile_voice => '대기 중인 Voice 작업 검증';

  @override
  String get maintenance_reconcile_voice_consent =>
      '대기 중인 Voice 중지 또는 복원을 반복하지 않고 관찰합니다. 서비스를 중지하거나 시작하지 않으며 Core 파일도 변경하지 않습니다. 검증이 불확실하면 작업은 차단된 상태로 유지됩니다.';

  @override
  String get whats_new_531_inline_bots =>
      '일반 채팅에서 봇을 태그하면 각 봇의 자체 모델과 일반 사용량으로 별도 답변을 받습니다. 기본 모델도 계속 응답합니다.';

  @override
  String get whats_new_531_bot_limits =>
      '기존 로컬 전용 모드는 이전 기록이나 첨부 파일을 받지 않습니다. 연결 정보는 이 기기에만 남으며 원본 서버 기록과 내보내기에 포함되지 않습니다.';

  @override
  String get whats_new_531_shared_context =>
      '호환되는 정식 배포 서버와 동의가 있으면 공개 기록, 이미지 및 UTF-8 텍스트/Markdown/CSV/JSON을 선택한 봇과 공유하고 기기 간 연결 정보를 동기화할 수 있습니다. 모델 사용량이 추가되며 PDF, Office, 오디오, 동영상은 거부됩니다.';

  @override
  String get whats_new_531_group_feedback =>
      '그룹 채팅에 사이드바 구역, 서식 있는 텍스트, 통합 입력창, 현재 에이전트 상태를 추가했습니다. 정확한 세션/작업 링크는 호환 서버가 필요합니다. 대화가 멈췄다고 프로젝트가 완료된 것은 아닙니다.';

  @override
  String get whats_new_531_maintenance =>
      '설정에서 검증된 SSH 연결로 호환되는 기존 서버를 업데이트할 수 있습니다. 중지 및 적용, 다시 시작, 롤백에는 각각 명시적인 승인이 필요합니다.';

  @override
  String get whats_new_531_picker_polish =>
      '폴란드어 번역, 카탈로그 캐시 개선, 더 명확하고 접근성이 향상된 모델 선택 컨트롤을 제공합니다.';

  @override
  String get whats_new_531_discover_feedback =>
      'Discover의 카탈로그 응답성을 개선하고 설치/업데이트 진행, 필요한 설정, 불확실한 결과를 표시합니다.';

  @override
  String get ng_inline_bot_text_only => '별도 봇 턴 · 텍스트만';

  @override
  String get workspace_workers => '실행 중인 하위 에이전트';

  @override
  String get workers_unattached =>
      '개수만 표시됩니다. 지시를 보내려면 연결된 상위 채팅에서 ‘실행 중인 하위 에이전트’를 선택하세요.';

  @override
  String get ng_cards_workers_stale =>
      '이 목록을 읽은 뒤 채팅이나 연결이 바뀌었습니다. 새로 고침을 눌러 다시 불러오세요.';

  @override
  String get ng_cards_workers_mismatch =>
      '게이트웨이가 이 채팅에 대해 다른 세션, 프로필 또는 폴더를 보고했습니다. 새로 고침을 누르고, 계속되면 채팅을 다시 여세요.';

  @override
  String get slash_local_arguments =>
      '이 바로 가기는 여기서 인수를 지원하지 않습니다. 앱의 컨트롤을 사용하세요. 초안은 보관되었습니다.';

  @override
  String get fallback_title => '대체 모델';

  @override
  String get fallback_notice =>
      '기본 모델을 사용할 수 없을 때 순서대로 시도합니다. 변경은 이 프로필에만 적용됩니다. 전체 목록을 명시적으로 저장하세요.';

  @override
  String get fallback_unavailable =>
      '대체 설정을 사용할 수 없거나 올바르지 않습니다. 연결, 선택한 프로필 및 호스트 버전을 확인한 후 다시 시도하세요.';

  @override
  String get fallback_discovery_unavailable =>
      '공급자 목록을 불러올 수 없습니다. 기존 항목은 유지됩니다. 공급자와 모델을 선택하려면 다시 시도하세요.';

  @override
  String get fallback_empty => '이 대체 목록에 항목이 없습니다.';

  @override
  String get fallback_incomplete =>
      '저장하기 전에 모든 항목의 공급자와 모델을 선택하거나 미완성 항목을 삭제하세요.';

  @override
  String get fallback_add => '대체 모델 추가';

  @override
  String get fallback_save => '대체 목록 저장';

  @override
  String get fallback_save_failed =>
      '저장된 대체 목록을 확인할 수 없습니다. 초안은 유지됩니다. 다시 저장하거나 새로고침하여 호스트 설정을 불러오세요.';

  @override
  String get fallback_saved => '대체 목록을 저장하고 확인했습니다.';

  @override
  String get fallback_legacy_title => '이전 대체 설정(읽기 전용)';

  @override
  String get fallback_legacy_notice =>
      '호스트는 이 목록 다음에 fallback_model도 사용하며 중복 경로는 건너뜁니다. 위 목록이 비어 있어도 이전 항목은 유지됩니다. 호스트에서 편집하세요.';

  @override
  String fallback_priority(String position) {
    return '우선순위 $position';
  }

  @override
  String get fallback_move_up => '위로 이동';

  @override
  String get fallback_move_down => '아래로 이동';

  @override
  String get fallback_routing_read_only =>
      '라우팅 세부 정보 또는 목록에 없는 공급자가 유지됩니다. 이 공급자/모델은 호스트에서 편집하세요. 여기서는 순서 변경과 삭제가 가능합니다.';

  @override
  String get cron_model_default => '기본값 따르기';

  @override
  String get cron_model_notice =>
      '이 cron 작업에만 적용됩니다. 고정하지 않으면 Hermes는 cron 기본값을 사용한 다음 주 모델을 사용합니다. 사용자 지정 모델은 호스트에서 관리하세요.';

  @override
  String get model_management_unavailable =>
      '모델 설정을 불러오거나 저장하지 못했습니다. 새로고침한 후 다시 시도하세요.';

  @override
  String get model_management_subtitle => '이 프로필의 기본, 대체 및 보조 모델';

  @override
  String get usage => '사용량';

  @override
  String get nous_portal => 'Nous Portal';

  @override
  String get portal_menu_subtitle => '게이트웨이 상태 및 기록된 사용량';

  @override
  String get portal_read_only =>
      '게이트웨이의 읽기 전용 데이터입니다. Hermes 호스트에서 Nous 인증을 관리하세요. 이 엔드포인트는 구독 잔액이나 크레딧을 제공하지 않습니다.';

  @override
  String get portal_status => '게이트웨이 Portal 상태';

  @override
  String get portal_free_tier => '무료 등급 액세스(로그인된 계정 아님)';

  @override
  String get portal_signed_in => '로그인됨';

  @override
  String get portal_signed_out => '로그인되지 않음';

  @override
  String get portal_account_tier => '계정 등급';

  @override
  String get portal_recorded_usage => '기록된 사용량';

  @override
  String get portal_all_providers =>
      '선택한 게이트웨이 프로필의 모든 제공업체입니다. 기록된 비용이 0이어도 모델이 무료라는 뜻은 아닙니다.';

  @override
  String portal_period(String days) {
    return '최근 $days일';
  }

  @override
  String get portal_sessions => '세션';

  @override
  String get portal_input => '입력 토큰';

  @override
  String get portal_output => '출력 토큰';

  @override
  String get portal_estimated => '기록된 예상 비용';

  @override
  String get portal_actual => '기록된 실제 비용';

  @override
  String get portal_recorded_models => '기록된 모델';

  @override
  String get portal_no_models => '기록된 모델이 없습니다.';

  @override
  String get portal_unavailable =>
      '사용할 수 없습니다. 연결, 선택한 프로필 및 게이트웨이 버전을 확인한 후 다시 시도하세요.';

  @override
  String get paste_attachment_failed_text_kept =>
      '붙여넣은 텍스트를 첨부하지 못했습니다. 텍스트는 메시지에 유지됩니다.';

  @override
  String get background_task_report => '백그라운드 작업';

  @override
  String get background_process_report => '백그라운드 프로세스';

  @override
  String get background_report_issues => '문제가 보고되었습니다. 펼쳐서 자세히 확인하세요.';

  @override
  String get background_report_expand => '보고서 펼치기';

  @override
  String get background_report_collapse => '보고서 접기';

  @override
  String get ng_brand_open_chat => '채팅 열기';

  @override
  String get ng_brand_recent => '최근 채팅';

  @override
  String get ng_brand_sidebar_hint => '또는 사이드바에서 채팅을 선택하세요';

  @override
  String get copy_session_id => '세션 ID 복사';

  @override
  String get copy_session_id_failed => '세션 ID를 복사하지 못했습니다.';

  @override
  String get setup_interface_title => '인터페이스 선택';

  @override
  String get setup_interface_classic => 'Classic';

  @override
  String get setup_interface_nextgen => 'NextGen';

  @override
  String get setup_interface_classic_description =>
      '모든 연결 설정과 Classic 설정을 갖춘 기존 Ares 작업 공간입니다.';

  @override
  String get setup_interface_nextgen_description =>
      '한 번의 대시보드 로그인, 실시간 계획, 하위 에이전트, 알림을 제공하는 새로운 인터페이스입니다.';

  @override
  String get setup_interface_switch_later => '설정에서 언제든지 전환할 수 있습니다.';

  @override
  String get ng_confirm_model_switch => '모델을 전환할까요?';

  @override
  String get ng_switch => '전환';

  @override
  String get ng_model_confirmation_required => '이 모델을 선택하려면 확인이 필요합니다.';

  @override
  String ng_model_switches_next_turn(String model) {
    return '다음 턴에 $model(으)로 전환합니다.';
  }

  @override
  String get ng_model_switch_not_connected =>
      '채팅에서 모델을 전환할 준비가 되지 않았습니다. 채팅을 다시 열고 시도하세요.';

  @override
  String ng_gateway_kept_default_model(String model) {
    return '게이트웨이가 이 채팅에서 $model을(를) 유지했습니다. 보내기 전에 모델을 다시 선택하세요.';
  }

  @override
  String get hands_free_title => '핸즈프리';

  @override
  String get hands_free_start => '핸즈프리 시작';

  @override
  String get hands_free_stop => '핸즈프리 중지';

  @override
  String get hands_free_preparing => '음성 준비 중 — 기다려 주세요';

  @override
  String get hands_free_listening => 'Hey Hermes라고 말하세요';

  @override
  String get hands_free_recording => '준비 완료 — 말씀하세요';

  @override
  String get hands_free_waiting => 'Hermes 응답 대기 중';

  @override
  String get hands_free_speaking => '읽는 중 — 마이크 꺼짐';

  @override
  String hands_free_followup(int seconds) {
    return '최대 $seconds초 동안 듣기';
  }

  @override
  String get hands_free_error => '핸즈프리 중지됨';

  @override
  String get hands_free_setup => '핸즈프리 설정';

  @override
  String hands_free_preview(String transcript) {
    return '음성 미리보기: $transcript';
  }

  @override
  String get hands_free_short_disclosure =>
      '이 채팅이 전면에 열려 있을 때만 동작합니다. 호출 감지는 오프라인이며 음성은 네트워크를 사용할 수 있습니다. 배터리를 소모합니다.';

  @override
  String get hands_free_error_action =>
      '마이크 권한, 음성 서비스, 응답 음성 및 연결을 확인한 후 중지하고 다시 시작하세요. 자동 재전송하지 않습니다.';

  @override
  String get hands_free_disclosure =>
      '호출 감지는 CPU에서 오프라인으로 동작합니다. Android 음성 인식, 선택한 음성 및 게이트웨이는 네트워크를 사용할 수 있습니다. 배터리를 소모하고 오작동할 수 있습니다. 채팅이 가려지거나 닫히거나 전면을 떠나면 중지하며 자동 재개하지 않습니다. 수동 받아쓰기는 편집 가능한 초안으로 남습니다.';

  @override
  String get hands_free_ready_cue =>
      '“Hey Hermes”라고 말하고 준비 완료를 기다린 후 말씀하세요. 한 번에 이어 말하기나 사전 녹음은 지원하지 않습니다. 권한 설정으로 앱을 떠난 경우 허용 후 다시 시작하세요.';

  @override
  String get hands_free_settings_title => '핸즈프리 음성';

  @override
  String get hands_free_settings_subtitle =>
      '채팅에 \"Hey Hermes\" 시작 컨트롤을 표시합니다. 끄면 실행 중인 핸즈프리 세션이 중지됩니다.';

  @override
  String get hands_free_timing_limit =>
      '후속 입력 시간은 최댓값이며 최솟값이 아닙니다. Android가 더 일찍 중지할 수 있습니다. 무음이면 인식을 반복하지 않고 로컬 호출 대기로 돌아갑니다.';

  @override
  String get hands_free_followup_off => '후속 입력 꺼짐 — 입력할 때마다 Hey Hermes라고 말하세요';

  @override
  String get hands_free_start_blocked =>
      '빈 초안, 첨부 없음, 작업 중이 아닌 연결된 채팅 및 응답 읽기 켜짐이 필요합니다. 수동 음성 작업을 먼저 마치세요.';

  @override
  String get hands_free_setup_complete => '마이크 설정이 끝났습니다. 다시 시작하세요.';

  @override
  String message_time_recorded(String time) {
    return '서버 기록 시각: $time (현지 시각)';
  }

  @override
  String message_time_sent(String time) {
    return '이 기기에서 전송 감지: $time (현지 시각)';
  }

  @override
  String message_time_received(String time) {
    return '이 기기에서 처음 수신한 시각: $time (현지 시각)';
  }

  @override
  String get stop_and_send => '중지 후 보내기';

  @override
  String get message_queued_for_running_turn => '현재 실행에 메시지를 대기열로 추가했습니다.';

  @override
  String get running_message_not_accepted =>
      'Hermes가 이 메시지를 수락하지 못했습니다. 초안은 유지됩니다. 응답을 중지하거나 기다린 후 다시 보내세요.';

  @override
  String get running_message_delivery_unknown =>
      '메시지 전달을 확인하지 못했습니다. 초안은 유지됩니다. 다시 시도하기 전에 채팅을 확인하세요.';

  @override
  String get attachment_tap_to_preview => '탭하여 미리 보기';

  @override
  String get attachment_save => '저장';

  @override
  String get attachment_share => '공유';

  @override
  String get attachment_saved => '파일을 저장했습니다';

  @override
  String get attachment_save_cancelled => '저장을 취소했습니다';

  @override
  String get attachment_save_failed => '이 파일을 저장하지 못했습니다. 다시 시도해 주세요.';

  @override
  String get attachment_share_failed => '이 파일을 공유하지 못했습니다. 다시 시도해 주세요.';

  @override
  String get attachment_download_failed =>
      '이 파일을 불러오지 못했습니다. 연결을 확인하고 다시 시도해 주세요.';

  @override
  String get attachment_no_inline_preview =>
      '이 파일 형식은 미리 볼 수 없습니다. 원본 파일을 저장하거나 공유하여 다른 앱에서 여세요.';

  @override
  String get attachment_image_failed =>
      '이 이미지를 디코딩하지 못했습니다. 원본 파일은 저장하거나 공유할 수 있습니다.';

  @override
  String get attachment_text_truncated =>
      '미리 보기가 축약되었습니다. 전체 내용을 읽으려면 파일을 저장하거나 공유하세요.';

  @override
  String get attachment_text_unavailable =>
      '이 파일을 텍스트로 표시하지 못했습니다. 원본 파일을 저장하거나 공유하세요.';

  @override
  String get attachment_pdf_failed => '이 PDF를 미리 볼 수 없습니다. 원본 파일을 저장하거나 공유하세요.';

  @override
  String get attachment_pdf_unavailable =>
      '이 플랫폼에서는 PDF 미리 보기를 사용할 수 없습니다. 이 파일은 저장하거나 공유할 수 있습니다.';

  @override
  String attachment_pdf_page(int page, int total) {
    return '$total페이지 중 $page페이지';
  }

  @override
  String get attachment_previous_page => '이전 페이지';

  @override
  String get attachment_next_page => '다음 페이지';

  @override
  String get attachment_loading => '미리 보기 불러오는 중…';

  @override
  String get attachment_document_text_notice =>
      '텍스트 미리 보기입니다. 레이아웃, 이미지 및 서식이 원본과 다를 수 있습니다.';

  @override
  String get attachment_document_failed =>
      '이 문서를 미리 볼 수 없습니다. 원본 파일을 저장하거나 공유하세요.';

  @override
  String get attachment_document_empty => '이 문서에서 읽을 수 있는 텍스트를 찾지 못했습니다.';

  @override
  String get attachment_video_failed =>
      '이 동영상을 재생할 수 없습니다. 형식이나 코덱이 지원되지 않을 수 있습니다. 원본 파일을 저장하거나 공유하세요.';

  @override
  String get attachment_video_play => '재생';

  @override
  String get attachment_video_pause => '일시 정지';

  @override
  String get attachment_video_mute => '음소거';

  @override
  String get attachment_video_unmute => '음소거 해제';

  @override
  String get attachment_video_seek => '동영상 재생 위치';

  @override
  String get attachment_close => '미리 보기 닫기';

  @override
  String get attachment_retry => '다시 시도';

  @override
  String get saved_history_heading => '저장된 기록';

  @override
  String get received_output_heading => '수신한 출력 — 저장된 기록과의 일치 여부 미확인';

  @override
  String get received_output_details => '수신한 출력 정보';

  @override
  String get received_output_explanation =>
      '저장된 기록에도 포함되어 있을 수 있습니다. 앱에서는 일치 여부를 확인할 수 없습니다.';

  @override
  String get local_prompt_context => '로컬 프롬프트 컨텍스트';

  @override
  String get received_output_badge => '수신됨 · 일치 여부 미확인';

  @override
  String get received_output_lifetime =>
      '수신한 출력은 이 앱 세션 동안 임시로 보관되며, 한도에 도달하면 줄어들거나 삭제될 수 있습니다. 앱이나 연결을 종료하면 사용할 수 없을 수도 있습니다.';

  @override
  String get theme_palette => '색상 테마';

  @override
  String get theme_palette_gold => '금색';

  @override
  String get theme_palette_purple => '보라색';

  @override
  String get theme_palette_orange => '주황색';

  @override
  String get theme_palette_green => '초록색';

  @override
  String get theme_palette_blue => '파란색';

  @override
  String get theme_palette_red => '빨간색';

  @override
  String get theme_palette_teal => '청록색';

  @override
  String get theme_palette_pink => '분홍색';

  @override
  String get theme_palette_indigo => '남색';

  @override
  String get theme_palette_cyan => '시안';

  @override
  String get assets_recent_subtitle => '저장된 채팅에서 Hermes가 공유한 파일 찾기';

  @override
  String get assets_scope_notice =>
      '저장된 답변에서 Hermes가 명시적으로 공유한 생성된 파일입니다. 채팅 기록의 일부만 보여 주며, 모든 파일이나 첨부 파일을 망라한 목록은 아닙니다. 참조된 파일이 더 이상 존재하지 않을 수 있습니다.';

  @override
  String get assets_download_limit =>
      '파일은 탭할 때만 불러옵니다. 미리보기와 다운로드는 각각 파일당 25 MiB로 제한됩니다. 더 큰 파일은 대시보드를 이용하세요.';

  @override
  String get assets_search_hint => '찾은 파일이나 원본 채팅 검색';

  @override
  String get assets_all => '전체';

  @override
  String get assets_images => '이미지';

  @override
  String get assets_audio => '오디오';

  @override
  String get assets_video => '동영상';

  @override
  String get assets_documents => '문서 및 기타 파일';

  @override
  String get assets_empty => '살펴본 메시지에서 에셋을 찾지 못했습니다';

  @override
  String get assets_empty_detail =>
      '채팅을 더 살펴보거나 이전 메시지를 살펴보면 더 오래된 기록을 확인할 수 있습니다. 일반 첨부 파일과 링크가 없는 파일은 여기에 색인되지 않습니다.';

  @override
  String get assets_no_matches => '일치하는 에셋 없음';

  @override
  String get assets_load_more_chats => '채팅 더 살펴보기';

  @override
  String get assets_load_older_messages => '이전 메시지 살펴보기';

  @override
  String get assets_load_failed =>
      '일부 기록을 읽지 못했습니다. 결과가 불완전합니다. 대시보드 연결을 확인하고 다시 시도하세요.';

  @override
  String get assets_retry_failed => '읽지 못한 기록 다시 불러오기';

  @override
  String get assets_partial => '서버에서 기록이 불완전하다고 보고했습니다. 대시보드를 확인한 후 새로고침하세요.';

  @override
  String assets_scan_summary(int files, int chats) {
    return '살펴본 채팅 $chats개에서 파일 참조 $files개 발견';
  }

  @override
  String assets_open_chat(String title) {
    return '채팅 열기: $title';
  }

  @override
  String get assets_file_too_large =>
      '이 파일은 다운로드 크기 제한을 초과합니다. 대시보드를 열어 다운로드하세요.';

  @override
  String get a_one_off_question_archives_itself_after_72_hours_anything =>
      '일회성 질문입니다. 72시간 후에 자동으로 보관 처리되며, 보관할 가치가 있는 내용은 기억에 유지됩니다.';

  @override
  String get archive_chat => '채팅 보관';

  @override
  String get unarchive_chat => '채팅 보관 해제';

  @override
  String get chat_archived => '채팅이 보관되었습니다';

  @override
  String get chat_unarchived => '채팅 보관이 해제되었습니다';

  @override
  String could_not_update_chat_archive(Object error) {
    return '채팅 보관 상태를 변경할 수 없습니다: $error';
  }

  @override
  String get quick_chat_description => '일회성 질문입니다.';

  @override
  String get ai_full_text => 'AI + 전문 검색';

  @override
  String get ai_search_model => 'AI 검색 모델';

  @override
  String ai_searched_for(Object aiRewrittenQuery) {
    return 'AI 검색어: $aiRewrittenQuery';
  }

  @override
  String get ai_assisted_filing => 'AI 지원 정리';

  @override
  String get api_key => 'API 키';

  @override
  String get api_server_key_from_hermes_env => '~/.hermes/.env의 API_SERVER_KEY';

  @override
  String get active => '활성';

  @override
  String get activity => '활동';

  @override
  String get activity_reads_the_durable_turn_journal_to_know_what_hermes =>
      '활동 기능은 영구 턴 저널을 읽어 Hermes의 작업 내용을 파악합니다. 게이트웨이 연결 상태를 확인한 후 다시 시도하세요.';

  @override
  String get add => '추가';

  @override
  String get add_connection => '연결 추가';

  @override
  String get add_cron_job => 'Cron 작업 추가';

  @override
  String get add_gateway_connection => '게이트웨이 연결 추가';

  @override
  String get add_and_update_connections_from_the_backup_keep_the_rest =>
      '백업에서 연결을 추가 및 업데이트하고 나머지는 유지합니다.';

  @override
  String get add_attachment => '첨부 파일 추가';

  @override
  String get add_new_cron_job => '새 Cron 작업 추가';

  @override
  String get add_to_chat => '채팅에 추가';

  @override
  String get all_chats => '모든 채팅';

  @override
  String get all_stored_message_content => '저장된 모든 메시지 콘텐츠';

  @override
  String get allow_for_this_session => '이번 세션 동안 허용';

  @override
  String get allow_matching_commands_until_this_hermes_session_ends =>
      '이 Hermes 세션이 끝날 때까지 일치하는 명령을 허용합니다.';

  @override
  String get allow_folder_until_sandbox_off => '샌드박스가 꺼질 때까지 이 폴더를 허용합니다.';

  @override
  String get allow_once => '한 번 허용';

  @override
  String get allow_website_until_sandbox_off => '샌드박스가 꺼질 때까지 이 웹사이트를 허용합니다.';

  @override
  String get always_allow => '항상 허용';

  @override
  String get apply_to_this_chat => '이 채팅에 적용';

  @override
  String get approval_needed => '승인 필요';

  @override
  String get approval_needed_description => '명령이 승인 또는 거부를 기다리고 있습니다.';

  @override
  String get approve => '승인';

  @override
  String get archive => '보관';

  @override
  String get archive_project => '프로젝트 보관';

  @override
  String archive_2(Object projectName) {
    return '$projectName을(를) 보관하시겠습니까?';
  }

  @override
  String archive_3(Object name) {
    return '$name을(를) 보관하시겠습니까?';
  }

  @override
  String get archived => '보관됨';

  @override
  String get archived_conversations_appear_here =>
      '보관한 대화만 여기에 표시됩니다. 이전 채팅은 모든 채팅에 남아 있습니다.';

  @override
  String get archived_quick_chats => '보관된 빠른 채팅';

  @override
  String get artifacts_attachments_and_generated_media =>
      '아티팩트, 첨부 파일, 생성된 미디어';

  @override
  String get ask_ai_to_find_a_conversation => 'AI에게 대화 찾기 요청';

  @override
  String get assets => '에셋';

  @override
  String get assets_need_a_server_authoritative_assets_index_in_the_hermes =>
      '에셋을 프로젝트별로 표시하려면 Hermes 게이트웨이에 서버 권한 에셋 색인이 필요합니다.';

  @override
  String get assets_unavailable => '에셋을 사용할 수 없음';

  @override
  String get attach_image_or_file => '이미지 또는 파일 첨부';

  @override
  String get attachment_drafts => '첨부 파일 초안';

  @override
  String get recover_text_draft => '텍스트 초안 복구';

  @override
  String get undo_draft_recovery => '실행 취소';

  @override
  String get draft_session_exists => '이 채팅은 아직 존재합니다. 채팅을 열어 초안을 이어서 작성하세요.';

  @override
  String get draft_recovery_unavailable => '초안을 확인할 수 없습니다. 변경된 내용이 없습니다.';

  @override
  String attachment_of(Object index, Object total) {
    return '첨부 파일 $index/$total';
  }

  @override
  String get auto_device_default => '자동 (기기 기본값)';

  @override
  String get agent => '에이전트';

  @override
  String get autonomous_agents => '자율 에이전트';

  @override
  String get background_recovery_unavailable_legacy_transport =>
      '백그라운드 복구를 사용할 수 없음 — 레거시 전송';

  @override
  String get background_task_completed => '백그라운드 작업 완료';

  @override
  String get background_task_completed_description => '백그라운드 터미널 명령이 완료되었습니다.';

  @override
  String get backup_restore => '백업 및 복원';

  @override
  String backup_exported(Object destination) {
    return '백업 내보내기 완료 — $destination';
  }

  @override
  String get base_url => '기본 URL';

  @override
  String get binary_preview_is_unavailable_download_the_file_to_open_it =>
      '이진 미리보기를 사용할 수 없습니다. 파일을 다운로드하여 여세요.';

  @override
  String get branch => '분기';

  @override
  String get branch_chat => '채팅 분기';

  @override
  String get branch_created_in_hermes_history => 'Hermes 기록에 분기가 생성되었습니다.';

  @override
  String get browse_and_manage_your_hermes_agent_sessions_from_your_phone =>
      '휴대전화에서 Hermes Agent 세션을 탐색하고 관리하세요. 로컬 네트워크에서 실행 중인 Hermes 대시보드에 연결합니다.';

  @override
  String get browse_server_files => '서버 파일 찾아보기';

  @override
  String get browse_the_miniserver_folders_behind_your_projects =>
      '프로젝트 뒤에 있는 miniserver 폴더 찾아보기';

  @override
  String get cancel => '취소';

  @override
  String get cancel_voice_input => '음성 입력 취소';

  @override
  String cannot_reach(Object host, Object port) {
    return '$host:$port에 연결할 수 없습니다.';
  }

  @override
  String cannot_reach_check_the_host_and_port(Object host, Object port) {
    return '$host:$port에 연결할 수 없습니다. 호스트와 포트를 확인하세요.';
  }

  @override
  String get change_ai_search_model => 'AI 검색 모델 변경';

  @override
  String changes_the_default_for_use_the_selector_in_a_chat(Object label) {
    return '$label의 기본값을 변경합니다. 해당 대화에서만 재정의하려면 채팅 내 선택기를 사용하세요.';
  }

  @override
  String get chat_actions => '채팅 작업';

  @override
  String get chats => '채팅';

  @override
  String get chats_from_this_gateway_are_not_grouped_yet_grouping_stays =>
      '이 게이트웨이의 채팅은 아직 그룹화되지 않았습니다. 그룹화는 게이트웨이가 프로젝트를 호스팅할 수 있을 때까지 이 휴대전화에 유지됩니다.';

  @override
  String chats_from_this_gateway_are_not_grouped_yet_grouping_stays_desktop(
    String device,
  ) {
    return '이 게이트웨이의 채팅은 아직 그룹화되지 않았습니다. 그룹화는 게이트웨이가 프로젝트를 호스팅할 수 있을 때까지 이 $device에 유지됩니다.';
  }

  @override
  String get chats_in_this_project_will_show_their_state_and_last =>
      '이 프로젝트의 채팅은 여기에 상태와 마지막 활동을 표시합니다.';

  @override
  String get chats_that_are_not_assigned_to_a_project => '프로젝트에 할당되지 않은 채팅';

  @override
  String get chats_you_start_in_this_project_will_appear_here_on =>
      '이 프로젝트에서 시작한 채팅은 이 Hermes에 로그인된 모든 기기에 여기에 표시됩니다.';

  @override
  String get check_that_the_gateway_is_running_and_reachable_then_try =>
      '게이트웨이가 실행 중이고 도달 가능한지 확인한 후 다시 시도하세요.';

  @override
  String get check_the_dashboard_connection_and_try_again =>
      '대시보드 연결을 확인하고 다시 시도하세요.';

  @override
  String get check_the_connection_and_try_again => '연결을 확인하고 다시 시도하세요.';

  @override
  String get choose_a_small_model_to_rewrite_queries => '쿼리를 재작성할 소형 모델을 선택하세요';

  @override
  String get choose_an_ai_search_model_before_using_ai_search =>
      'AI 검색을 사용하기 전에 AI 검색 모델을 선택하세요.';

  @override
  String get choose_an_active_project_next => '다음으로 활성 프로젝트 선택';

  @override
  String get choose_chat_model => '채팅 모델 선택';

  @override
  String get choose_files => '파일 선택';

  @override
  String get choose_image => '이미지 선택';

  @override
  String get choose_images => '이미지 선택';

  @override
  String get choose_its_destination_space => '대상 스페이스 선택';

  @override
  String get clear_search => '검색 지우기';

  @override
  String get close => '닫기';

  @override
  String get code_copied => '코드가 복사되었습니다';

  @override
  String get code_format => '코드';

  @override
  String get coming_next => '예정된 기능';

  @override
  String get command => '명령';

  @override
  String get command_palette => '명령 팔레트';

  @override
  String get command_palette_hint => '명령 입력';

  @override
  String get command_palette_no_results => '명령을 찾을 수 없습니다';

  @override
  String get command_palette_new_chat => '새 채팅';

  @override
  String get command_palette_search_chats => '채팅 검색';

  @override
  String get command_palette_toggle_theme => '테마 전환';

  @override
  String get command_palette_copy_last_code => '마지막 코드 블록 복사';

  @override
  String get command_line_chats => '명령줄 채팅';

  @override
  String get compatibility_mode => '호환성 모드';

  @override
  String get configure_a_valid_desktop_gateway_url_before_attaching_files =>
      '파일을 첨부하기 전에 올바른 Desktop Gateway URL을 설정하세요.';

  @override
  String get confirm_always_allow => '항상 허용 확인';

  @override
  String get confirm_passphrase => '패스프레이즈 확인';

  @override
  String connecting_to(Object baseUrl) {
    return '$baseUrl에 연결 중...';
  }

  @override
  String get connection_issue => '연결 문제';

  @override
  String
  get connection_switched_the_running_reply_continues_on_the_server_and =>
      '연결이 전환되었습니다. 실행 중인 응답은 서버에서 계속 진행되며 자동으로 다시 연결됩니다.';

  @override
  String get connection_appearance_and_device_preferences => '연결, 외관 및 기기 환경설정';

  @override
  String context_tokens(Object effectiveContextLength) {
    return '컨텍스트: $effectiveContextLength 토큰';
  }

  @override
  String get continue_label => '계속';

  @override
  String get continue_working => '작업 계속하기';

  @override
  String get conversations_in_this_project => '이 프로젝트의 대화';

  @override
  String get copy_code => '코드 복사';

  @override
  String get copy_message => '메시지 복사';

  @override
  String could_not_branch_chat(Object error) {
    return '채팅을 분기할 수 없습니다: $error';
  }

  @override
  String could_not_delete_session(Object error) {
    return '세션을 삭제할 수 없습니다: $error';
  }

  @override
  String could_not_deny_the_command(Object error) {
    return '명령을 거부할 수 없습니다: $error';
  }

  @override
  String could_not_load_ai_search_models(Object error) {
    return 'AI 검색 모델을 불러올 수 없습니다: $error';
  }

  @override
  String get could_not_load_conversations => '대화를 불러올 수 없습니다';

  @override
  String get could_not_load_files => '파일을 불러올 수 없습니다';

  @override
  String could_not_load_models_for_this_profile(Object error) {
    return '이 프로필의 모델을 불러올 수 없습니다: $error';
  }

  @override
  String could_not_load_more_chats(Object error) {
    return '채팅을 더 불러올 수 없습니다: $error';
  }

  @override
  String get could_not_open_link => '이 링크를 열 수 없습니다.';

  @override
  String get could_not_open_the_hermes_dashboard => 'Hermes 대시보드를 열 수 없습니다.';

  @override
  String get could_not_open_this_project => '이 프로젝트를 열 수 없습니다';

  @override
  String get could_not_preview_file => '파일을 미리 볼 수 없습니다';

  @override
  String get could_not_reach_hermes => 'Hermes에 연결할 수 없습니다';

  @override
  String could_not_reach_authenticate_the_dashboard_at_check_the_port(
    Object dashboardPort,
    Object host,
  ) {
    return '$host:$dashboardPort의 대시보드에 연결하거나 인증할 수 없습니다. 포트와 자격 증명을 확인하세요.';
  }

  @override
  String get could_not_read_activity => '활동을 읽을 수 없습니다';

  @override
  String could_not_rename_chat(Object error) {
    return '채팅 이름을 변경할 수 없습니다: $error';
  }

  @override
  String could_not_send_the_approval(Object error) {
    return '승인을 보낼 수 없습니다: $error';
  }

  @override
  String get could_not_skip_the_hermes_question => 'Hermes 질문을 건너뛸 수 없습니다.';

  @override
  String could_not_the_project(Object action, Object error) {
    return '프로젝트를 $action할 수 없습니다: $error';
  }

  @override
  String get couldn_t_delete_project => '프로젝트를 삭제할 수 없습니다';

  @override
  String couldn_t_load_runs(Object error) {
    return '실행 기록을 불러올 수 없습니다: $error';
  }

  @override
  String get couldn_t_move_conversation => '대화를 이동할 수 없습니다';

  @override
  String couldn_t_move_to(Object label, Object reason) {
    return '$label(으)로 이동할 수 없습니다: $reason';
  }

  @override
  String get couldn_t_prepare_the_shared_files => '공유 파일을 준비할 수 없습니다.';

  @override
  String get couldn_t_promote_conversation => '대화를 승격할 수 없습니다';

  @override
  String couldn_t_project(Object action) {
    return '프로젝트를 $action할 수 없습니다';
  }

  @override
  String get create => '만들기';

  @override
  String get create_a_project => '프로젝트 만들기';

  @override
  String get create_a_project_first_then_chats_can_live_inside_it =>
      '프로젝트를 먼저 만들면 그 안에 채팅을 보관할 수 있습니다.';

  @override
  String get create_a_space_to_separate_related_conversations =>
      '관련 대화를 분리할 스페이스를 만드세요.';

  @override
  String get create_branch => '분기 만들기';

  @override
  String get credit_notifications => '크레딧 알림';

  @override
  String get credit_notifications_description => '크레딧 사용이 중지되거나 복구되었습니다.';

  @override
  String get cron => 'Cron';

  @override
  String get crons => 'Cron 작업';

  @override
  String get cron_conversations_empty => '이전 실행을 포함한 예약 작업의 대화가 여기에 표시됩니다.';

  @override
  String get search_cron_conversations => 'Cron 대화 검색';

  @override
  String get cron_jobs => 'Cron 작업';

  @override
  String cron_schedule_timezone(Object zone) {
    return '일정 시간대: $zone';
  }

  @override
  String get crons_upcoming => '예정';

  @override
  String get crons_history => '기록';

  @override
  String cron_time_with_zone(Object time, Object zone) {
    return '$time($zone)';
  }

  @override
  String cron_time_zone_unknown(Object time) {
    return '$time(시간대 알 수 없음)';
  }

  @override
  String get cron_no_next_run => '예정된 다음 실행 없음';

  @override
  String get cron_status_scheduled => '예정됨';

  @override
  String get cron_status_paused => '일시중지';

  @override
  String cron_delivers_to(Object target) {
    return '$target(으)로 전달';
  }

  @override
  String get cron_upcoming_empty_title => '예정된 작업 없음';

  @override
  String get cron_upcoming_empty_message =>
      '실행 예정인 작업이 없습니다. Cron 작업에서 만들거나 에이전트에게 일정을 요청하세요.';

  @override
  String get cron_upcoming_unavailable => '예정된 작업을 사용할 수 없음';

  @override
  String get cron_upcoming_needs_dashboard =>
      '예정된 작업에는 대시보드 연결이 필요합니다. 이 주소는 Cron 일정을 제공하지 않습니다. 대시보드 주소와 호스트의 지원 여부를 확인하세요.';

  @override
  String get cron_upcoming_needs_dashboard_auth =>
      '예정된 작업에는 대심부드 인증이 필요합니다. 이 연결에 대심부드 사용자 이름과 바밀번호를 추가하거나 프록시 모드를 사용하세요.';

  @override
  String get cron_upcoming_dashboard_unreachable =>
      '대심부드에 연결할 수 없어요. 호스트, 대심부드 포트, 네트워크를 확인하고 다시 시도하세요.';

  @override
  String get cron_upcoming_load_failed =>
      '예정된 작업을 불러올 수 없습니다. 대심부드 연결을 확인하고 다시 시도하세요.';

  @override
  String get cron_upcoming_refresh_failed =>
      '일정을 새로 고칠 수 없습니다. 마지막으로 성공한 조회 결과를 표시합니다.';

  @override
  String get cron_job_added => 'Cron 작업이 추가되었습니다';

  @override
  String get cron_job_updated => 'Cron 작업이 업데이트되었습니다';

  @override
  String get cron_run => 'Cron 실행';

  @override
  String get cross_device_ordering_and_reversible_bulk_organization =>
      '기기 간 정렬 및 되돌리기 가능한 일괄 정리';

  @override
  String get current_profile_default => '현재 프로필 기본값';

  @override
  String get custom_proxy_and_dashboard_details => '사용자 정의 프록시 및 대시보드 세부 정보';

  @override
  String get dark => '다크';

  @override
  String get dashboard_proxy_settings => '대시보드 / 프록시 설정';

  @override
  String get dashboard_password_optional => '대시보드 비밀번호 (선택 사항)';

  @override
  String get dashboard_port => '대시보드 포트';

  @override
  String get dashboard_username_optional => '대시보드 사용자 이름 (선택 사항)';

  @override
  String get dashboard_behind_proxy => '프록시 뒤의 대시보드';

  @override
  String get dashboard_path_prefix => '대시보드 경로 접두사';

  @override
  String delegated_task(Object goal) {
    return '위임된 작업: $goal';
  }

  @override
  String get delete => '삭제';

  @override
  String delete_2(Object name) {
    return '\"$name\"을(를) 삭제하시겠습니까?';
  }

  @override
  String delete_from_the_remote_hermes_history_this_cannot_be_undone(
    Object title,
  ) {
    return '원격 Hermes 기록에서 \"$title\"을(를) 삭제하시겠습니까? 이 작업은 되돌릴 수 없습니다.';
  }

  @override
  String get delete_cron_job => 'Cron 작업 삭제';

  @override
  String get delete_connections_that_are_not_in_the_backup =>
      '백업에 없는 연결을 삭제합니다.';

  @override
  String delete_failed(Object error) {
    return '삭제 실패: $error';
  }

  @override
  String get delete_project => '프로젝트 삭제';

  @override
  String get delete_session => '세션을 삭제하시겠습니까?';

  @override
  String delete_3(Object projectName) {
    return '$projectName을(를) 삭제하시겠습니까?';
  }

  @override
  String deleted(Object name) {
    return '\"$name\"이(가) 삭제되었습니다';
  }

  @override
  String get delivery_is_uncertain_recovering_without_resending =>
      '전송 상태가 불확실합니다. 재전송하지 않고 복구하는 중…';

  @override
  String get desktop_gateway_url_optional => 'Desktop Gateway URL (선택 사항)';

  @override
  String get desktop_gateway_is_not_configured_for_this_connection =>
      '이 연결에는 Desktop Gateway가 구성되어 있지 않습니다.';

  @override
  String get desktop_app => '데스크톱 앱';

  @override
  String get developer_tool_calls => '개발자 도구 호출';

  @override
  String get discord_chats => 'Discord 채팅';

  @override
  String get dismiss => '닫기';

  @override
  String get do_not_run_this_command => '이 명령을 실행하지 마세요.';

  @override
  String get documents_archives_audio_video_or_data =>
      '문서, 아카이브, 오디오, 비디오 또는 데이터';

  @override
  String get download => '다운로드';

  @override
  String download_failed(Object error) {
    return '다운로드 실패: $error';
  }

  @override
  String get durable_facts_hermes_keeps_about_you => 'Hermes가 기억하는 지속적인 정보';

  @override
  String get durable_work_inside_one_of_your_projects_shared_with_desktop =>
      'Desktop과 공유되는 프로젝트 내의 지속적인 작업입니다.';

  @override
  String get edit => '편집';

  @override
  String get edit_connection => '연결 편집';

  @override
  String get edit_cron_job => 'Cron 작업 편집';

  @override
  String get edit_gateway_connection => '게이트웨이 연결 편집';

  @override
  String get edit_and_resend => '편집 후 다시 보내기';

  @override
  String get enable_notifications => '알림 사용';

  @override
  String get enable_notifications_description => '끄면 아래의 모든 알림이 비활성화됩니다.';

  @override
  String get enables_file_attachments_through_the_desktop_remote_gateway =>
      'Desktop 원격 게이트웨이를 통한 파일 첨부를 활성화합니다.';

  @override
  String get enter_a_name => '이름을 입력하세요';

  @override
  String get enter_a_passphrase => '패스프레이즈를 입력하세요.';

  @override
  String get enter_the_passphrase_for_this_backup => '이 백업의 패스프레이즈를 입력하세요.';

  @override
  String get every_conversation_is_already_assigned_to_a_project =>
      '모든 대화가 이미 프로젝트에 할당되어 있습니다.';

  @override
  String get everything_not_yet_native_in_the_authenticated_web_dashboard =>
      '아직 네이티브로 구현되지 않은 모든 기능은 인증된 웹 대시보드에서 확인하세요.';

  @override
  String get explain_the_attached_content_clearly => '첨부된 내용을 명확하게 설명하세요.';

  @override
  String explain_this_content_clearly(Object text) {
    return '이 내용을 명확하게 설명하세요:\n\n$text';
  }

  @override
  String
  get explicit_choices_adjust_android_accessibility_text_size_system_leaves_it =>
      '직접 선택하여 Android 접근성 텍스트 크기를 조정하거나, 시스템 설정을 따르세요.';

  @override
  String get export_label => '내보내기';

  @override
  String get export_share => '내보내기 / 공유';

  @override
  String get external_api_clients => '외부 API 클라이언트';

  @override
  String get extra_high => '매우 높음';

  @override
  String get extract_tasks => '작업 추출';

  @override
  String
  get extract_the_decisions_deadlines_owners_and_actionable_action_items_from =>
      '첨부된 내용에서 결정 사항, 마감 기한, 담당자 및 실행 가능한 작업 항목을 추출하세요.';

  @override
  String
  extract_the_decisions_deadlines_owners_and_actionable_action_items_from_2(
    Object text,
  ) {
    return '이 내용에서 결정 사항, 마감 기한, 담당자 및 실행 가능한 작업 항목을 추출하세요:\n\n$text';
  }

  @override
  String failed_to_add_job(Object error) {
    return '작업 추가 실패: $error';
  }

  @override
  String get failed_to_load_cron_jobs => 'Cron 작업 불러오기 실패';

  @override
  String get failed_to_load_memory => '메모리 불러오기 실패';

  @override
  String get failed_to_load_messages => '메시지 불러오기 실패';

  @override
  String get failed_to_load_settings => '설정 불러오기 실패';

  @override
  String get failed_to_load_skills => '스킬 불러오기 실패';

  @override
  String failed_to_update_job(Object error) {
    return '작업 업데이트 실패: $error';
  }

  @override
  String failed(Object error) {
    return '실패: $error';
  }

  @override
  String get file_attached_document_catalog_registration_is_pending =>
      '파일이 첨부되었습니다. 문서 카탈로그 등록이 진행 중입니다.';

  @override
  String get file_reference_added_to_chat => '채팅에 파일 참조가 추가되었습니다';

  @override
  String get files => '파일';

  @override
  String get fill_from_document => '문서에서 채우기';

  @override
  String get folder_is_empty => '폴더가 비어 있습니다';

  @override
  String get folders => '폴더';

  @override
  String get full_text => '전체 텍스트';

  @override
  String get gateway_api_access => '게이트웨이 API 액세스';

  @override
  String get gateway_connected_but_the_dashboard_could_not_be_reached_or =>
      '게이트웨이에 연결되었으나 대시보드에 도달할 수 없거나 인증되지 않았습니다. 대시보드 세부 정보를 확인하거나, 건너뛰려면 지우세요.';

  @override
  String get gateway_path_prefix => '게이트웨이 경로 접두사';

  @override
  String get go_to_end => '끝으로 이동';

  @override
  String get hermes_agent => 'Ares - formerly Hermes Android';

  @override
  String get hermes_agent_for_android => 'Ares - formerly Hermes Android';

  @override
  String get hermes_could_not_accept_the_answer_please_try_again =>
      'Hermes가 답변을 수락하지 못했습니다. 다시 시도해 주세요.';

  @override
  String get hermes_could_not_load_your_saved_connections =>
      'Hermes가 저장된 연결을 불러올 수 없습니다';

  @override
  String get hermes_did_not_accept_the_response_please_try_again =>
      'Hermes가 응답을 수락하지 않았습니다. 다시 시도해 주세요.';

  @override
  String get hermes_is_responding => 'Hermes가 응답 중입니다…';

  @override
  String get hermes_is_waiting_for_input => 'Hermes가 입력을 기다리는 중입니다…';

  @override
  String get hermes_keeps_android_accessibility_text_scaling_active =>
      'Ares는 Android 접근성 텍스트 크기 조정을 활성 상태로 유지합니다.';

  @override
  String get hermes_needs_your_input => 'Hermes에 입력이 필요합니다';

  @override
  String get hermes_profile_optional => 'Hermes 프로필 (선택 사항)';

  @override
  String get hermes_profile_must_be_a_plain_profile_name_such_as =>
      'Hermes 프로필은 경로가 아닌 \"sol\"과 같은 일반적인 프로필 이름이어야 합니다.';

  @override
  String get hermes_reasoning_details => 'Hermes 추론 세부 정보';

  @override
  String hermes_recovery_is_unavailable(Object error) {
    return 'Hermes 복구를 사용할 수 없습니다: $error';
  }

  @override
  String get hermes_stopped_recovery_safely_no_prompt_was_resent =>
      'Hermes가 안전하게 복구를 중단했습니다. 프롬프트가 다시 전송되지 않았습니다.';

  @override
  String get hide_passphrase => '패스프레이즈 숨기기';

  @override
  String get home_needs_your_recent_chats_to_know_what_deserves_your =>
      '홈 화면에서 주의가 필요한 항목을 파악하려면 최근 채팅이 필요합니다. 게이트웨이에 연결할 수 있는지 확인한 후 다시 시도하세요.';

  @override
  String get host => '호스트';

  @override
  String get image_selection_was_interrupted_try_again =>
      '이미지 선택이 중단되었습니다. 다시 시도하세요.';

  @override
  String get import_label => '가져오기';

  @override
  String get inbox => '받은편지함';

  @override
  String get inbox_is_clear => '받은편지함이 비어 있습니다';

  @override
  String get input_needed => '입력 필요';

  @override
  String get input_needed_description => 'Hermes가 질문했거나 비밀번호 또는 시크릿이 필요합니다.';

  @override
  String get insert_a_remote_file_reference => '원격 @file 참조 삽입';

  @override
  String get invalid_port_number => '유효하지 않은 포트 번호입니다.';

  @override
  String get job_paused => '작업 일시 중지됨';

  @override
  String get job_resumed => '작업 재개됨';

  @override
  String get job_triggered => '작업 트리거됨';

  @override
  String get label => '라벨';

  @override
  String last_activity(Object day, Object month, Object year) {
    return '최근 활동 $year/$month/$day';
  }

  @override
  String last(Object lastRun) {
    return '마지막: $lastRun';
  }

  @override
  String get leave_blank_for_default_8642_443_with_https =>
      '기본값(8642; https 사용 시 443)을 사용하려면 비워 두세요';

  @override
  String get leave_blank_for_default_9119 => '기본값(9119)을 사용하려면 비워 두세요';

  @override
  String get light => '라이트';

  @override
  String listening(Object elapsed) {
    return '듣는 중 • $elapsed';
  }

  @override
  String listening_elapsed(Object elapsed) {
    return '듣는 중, 경과 시간 $elapsed';
  }

  @override
  String get load_more => '더 불러오기…';

  @override
  String get loading => '불러오는 중';

  @override
  String get location => '위치';

  @override
  String get make_sure_the_gateway_api_server_is_running_hermes_gateway =>
      '게이트웨이 API 서버가 실행 중인지 확인하세요\n(hermes gateway status)';

  @override
  String matches(Object assigned, Object name) {
    return '$name · $assigned 일치';
  }

  @override
  String get memory => '메모리';

  @override
  String get memory_about_you => '사용자 정보';

  @override
  String get memory_agent_notes => '에이전트 메모';

  @override
  String get memory_builtin_scope =>
      '이 프로필의 USER.md 및 MEMORY.md에 저장된 정보입니다. MemPalace를 포함한 외부 메모리 제공업체의 정보는 표시되지 않습니다.';

  @override
  String get memory_read_only =>
      '읽기 전용입니다. 채팅에서 Hermes에게 정보를 수정하거나 잊어 달라고 요청하세요.';

  @override
  String get memory_unavailable =>
      '이 게이트웨이 또는 프로필에서 저장된 정보를 가져올 수 없습니다. 선택한 프로필을 확인하고 필요한 경우 Hermes를 업데이트하세요.';

  @override
  String get memory_load_error => '대시보드 연결과 인증을 확인한 후 다시 시도하세요.';

  @override
  String get memory_read_full_fact => '전체 정보 읽기';

  @override
  String get memory_full_fact_requires_update =>
      '전체 정보를 보려면 더 최신 Hermes 게이트웨이가 필요합니다. Hermes를 업데이트하고 새로고침하세요.';

  @override
  String get memory_fact_detail_error =>
      '전체 정보를 불러올 수 없습니다. 정보가 변경되었을 수 있습니다. 목록을 새로고침하고 다시 시도하세요.';

  @override
  String get memory_entries_are_cross_session_facts_the_agent_remembers_they =>
      'Hermes가 기억한 정보가 여기에 표시됩니다.';

  @override
  String get merge => '병합';

  @override
  String get message => '메시지';

  @override
  String get message_hermes => 'Hermes에게 메시지 보내기…';

  @override
  String get message_actions => '메시지 작업';

  @override
  String get message_copied => '메시지가 복사되었습니다';

  @override
  String get migrating => '마이그레이션 중…';

  @override
  String get migration_complete => '마이그레이션 완료';

  @override
  String get migration_failed_local_spaces_were_kept_unchanged =>
      '마이그레이션에 실패했습니다. 로컬 스페이스는 변경되지 않았습니다.';

  @override
  String get migration_incomplete => '마이그레이션이 완료되지 않았습니다';

  @override
  String get migration_preview => '마이그레이션 미리보기';

  @override
  String get model => '모델';

  @override
  String get model_and_thinking_for_this_chat => '이 채팅을 위한 모델 및 추론';

  @override
  String model_was_not_changed(Object error) {
    return '모델이 변경되지 않았습니다: $error';
  }

  @override
  String get move_attachment_next => '첨부 파일을 다음으로 이동';

  @override
  String get move_attachment_previous => '첨부 파일을 이전으로 이동';

  @override
  String get move_chat => '채팅 이동';

  @override
  String get move_conversation => '대화 이동';

  @override
  String get move_to_project => '프로젝트로 이동';

  @override
  String get move_to_space => '스페이스로 이동';

  @override
  String get moved_to_a_project => '프로젝트로 이동됨';

  @override
  String moved_to(Object label) {
    return '$label(으)로 이동됨';
  }

  @override
  String get name => '이름';

  @override
  String get name_prompt_and_schedule_are_required => '이름, 프롬프트, 스케줄은 필수 항목입니다';

  @override
  String get nav_activity => '활동';

  @override
  String get nav_projects => '프로젝트';

  @override
  String get needs_a_correction_aware_filing_contract_in_the_hermes_gateway =>
      'Hermes 게이트웨이에 수정 인식 파일링 계약이 필요합니다.';

  @override
  String get needs_a_reachable_hermes_dashboard_check_the_host_port_and =>
      '연결 가능한 Hermes 대시보드가 필요합니다. 이 연결의 호스트, 포트 및 자격 증명을 확인하세요.';

  @override
  String get needs_a_server_authoritative_assets_index_in_the_hermes_gateway =>
      'Hermes 게이트웨이에 서버 권한 자산 인덱스가 필요합니다.';

  @override
  String get needs_durable_pin_ordering_batch_mutation_and_undo_contracts_in =>
      'Hermes 게이트웨이에 영구 고정 순서 지정, 일괄 변경 및 실행 취소 계약이 필요합니다.';

  @override
  String get needs_you => '확인 필요';

  @override
  String get new_label => '신규';

  @override
  String get new_chat => '새 채팅';

  @override
  String get new_chat_2 => '새 채팅';

  @override
  String new_chat_3(Object projectName) {
    return '새 채팅 · $projectName';
  }

  @override
  String get new_project => '새 프로젝트';

  @override
  String get new_space => '새 스페이스';

  @override
  String next(Object nextRun) {
    return '다음: $nextRun';
  }

  @override
  String get nginx_injects_auth_app_sends_clean_requests =>
      'Nginx가 인증을 주입합니다 — 앱은 깔끔한 요청을 보냅니다';

  @override
  String get no_tts_voices_found_ninstall_google_text_to_speech_and =>
      '사용 가능한 TTS 음성이 없습니다.\nGoogle Text-to-Speech를 설치하고 음성 데이터를 다운로드하세요.';

  @override
  String get no_active_projects_on_this_gateway => '이 게이트웨이에 활성 프로젝트가 없습니다';

  @override
  String get no_activity_yet => '아직 활동이 없습니다';

  @override
  String get no_chat_is_blocked_running_or_waiting_to_be_resumed =>
      '차단되었거나 실행 중이거나 재개 대기 중인 채팅이 없습니다. 준비되면 언제든 새 채팅을 시작하세요.';

  @override
  String no_chats_in_this_project_match(Object searchQuery) {
    return '이 프로젝트에서 “$searchQuery”와(과) 일치하는 채팅이 없습니다.';
  }

  @override
  String get no_chats_in_this_space_yet_tap_to_start_one =>
      '이 스페이스에 아직 채팅이 없습니다. +를 눌러 시작하세요.';

  @override
  String get no_chats_yet => '아직 채팅이 없습니다';

  @override
  String get no_connections => '연결 없음';

  @override
  String get no_conversation_matches_this_view => '이 보기와 일치하는 대화가 없습니다.';

  @override
  String get no_cron_jobs => 'Cron 작업 없음';

  @override
  String get no_folders_yet => '아직 폴더가 없습니다';

  @override
  String get no_local_spaces_were_found_for_this_connection_so_projects =>
      '이 연결에서 로컬 스페이스를 찾지 못했으므로 프로젝트가 이미 여기서 사용되는 유일한 정리 방식입니다.';

  @override
  String get no_matches => '일치하는 항목 없음';

  @override
  String get no_memory_entries => '메모리 항목 없음';

  @override
  String get no_message_content_matches => '메시지 내용과 일치하는 항목 없음';

  @override
  String get no_new_messages => '새 메시지 없음';

  @override
  String get no_projects_yet => '아직 프로젝트가 없습니다';

  @override
  String get no_runs_yet => '아직 실행 기록이 없습니다.';

  @override
  String no_server_project_matches_this_name(Object assigned) {
    return '이 이름과 일치하는 서버 프로젝트가 없습니다 · $assigned';
  }

  @override
  String get no_sessions_yet => '아직 세션이 없습니다';

  @override
  String get no_skills_found => '스킬을 찾을 수 없습니다';

  @override
  String get no_spaces_on_this_device => '이 기기에 스페이스가 없습니다';

  @override
  String get no_text_shared => '공유된 텍스트 없음';

  @override
  String get no_turn_is_blocked_in_flight_or_recently_finished_work =>
      '차단되었거나, 진행 중이거나, 최근에 완료된 턴이 없습니다. 작업을 시작하면 여기에 표시됩니다.';

  @override
  String get no_turn_needs_your_input_or_has_failed => '입력이 필요하거나 실패한 턴이 없습니다.';

  @override
  String get no_unassigned_chats => '할당되지 않은 채팅이 없습니다.';

  @override
  String get nothing_changed_in_the_last_seven_days => '지난 7일 동안 변경된 내용이 없습니다.';

  @override
  String get nothing_has_moved_yet_this_is_only_what_a_migration =>
      '아직 이동된 항목이 없습니다 — 마이그레이션이 수행할 작업의 미리보기입니다.';

  @override
  String get nothing_here => '항목이 없습니다';

  @override
  String get nothing_is_running => '실행 중인 작업이 없습니다';

  @override
  String get nothing_needs_you => '조치가 필요한 항목이 없습니다';

  @override
  String get nothing_to_migrate => '마이그레이션할 항목이 없습니다';

  @override
  String get notifications => '알림';

  @override
  String get windows_notifications_blocked =>
      '알림을 사용할 수 없습니다. 설치된 Ares 앱을 사용하고 Windows의 설정 → 시스템 → 알림을 확인하세요.';

  @override
  String get windows_notification_diagnostics => 'Ares가 Windows에 전달한 내용';

  @override
  String get chat_activity_share => '채팅 활동 공유';

  @override
  String get chat_activity_share_hint =>
      '이 채팅을 사용 중임을 호환되는 연결된 게이트웨이에 알려 휴대전화 알림 플러그인의 중복 알림을 방지합니다. 키나 메시지 본문은 전송되지 않습니다.';

  @override
  String get completion_sound => '완료 소리';

  @override
  String get completion_sound_system => '시스템 기본값';

  @override
  String get completion_sound_mail => '메일';

  @override
  String get completion_sound_reminder => '미리 알림';

  @override
  String get completion_sound_silent => '무음';

  @override
  String get completion_sound_scope =>
      '응답 완료, 테스트 알림 및 앱 내에서 재생됩니다. 승인 및 기타 알림은 기존 소리를 유지합니다.';

  @override
  String get completion_sound_scope_android =>
      '응답 완료, 테스트 알림 및 앱 내에서 재생됩니다. 승인, 기타 알림, 서버의 백그라운드 알림 및 Android Auto 메시지는 기존 소리를 유지합니다.';

  @override
  String get notification_open_action => '열기';

  @override
  String get app_sounds_mute => '앱 소리 음소거';

  @override
  String get app_sounds_mute_hint =>
      'Ares가 열려 있는 동안 재생하는 완료 소리를 끕니다. 알림은 각각의 소리를 유지합니다.';

  @override
  String get notifications_permission_denied =>
      'OS 수준에서 알림이 차단되어 있습니다. Android 설정에서 이 앱의 알림을 허용하세요.';

  @override
  String get off_no_thinking => '끔 (추론 없음)';

  @override
  String get offline_showing_the_last_known_activity =>
      '오프라인 — 마지막으로 확인된 활동을 표시하는 중입니다.';

  @override
  String get offline_showing_the_last_known_chats =>
      '오프라인 — 마지막으로 확인된 채팅을 표시하는 중입니다';

  @override
  String get offline_showing_the_last_known_projects =>
      '오프라인 — 마지막으로 확인된 프로젝트를 표시합니다.';

  @override
  String get on_this_device => '이 기기';

  @override
  String get on_device => '온디바이스';

  @override
  String get open_inbox => '받은편지함 열기';

  @override
  String open_inbox_2(Object count) {
    return '받은편지함 열기 ($count)';
  }

  @override
  String get open_the_hermes_dashboard => 'Hermes 대시보드 열기';

  @override
  String get optional_for_the_memory_cron_skills_settings_tabs_leave_blank =>
      '선택 사항입니다. 메모리/Cron/스킬/설정 탭에 사용됩니다. 기본 대시보드 포트(9119)를 로그인 없이 사용하려면 비워 두세요.';

  @override
  String get organization => '조직';

  @override
  String get other_answer => '다른 답변';

  @override
  String get overview => '개요';

  @override
  String get passphrase => '패스프레이즈';

  @override
  String get password_optional => '비밀번호 (선택 사항)';

  @override
  String get phone_or_tablet => '휴대전화 또는 태블릿';

  @override
  String get pin_batch_and_undo => '고정, 일괄 처리 및 실행 취소';

  @override
  String get plugin_notifications => '플러그인 알림';

  @override
  String get plugin_notifications_description =>
      '앱이 백그라운드일 때 게이트웨이가 알림을 보냈습니다.';

  @override
  String get port => '포트';

  @override
  String get preparing_attachments => '첨부 파일 준비 중…';

  @override
  String get preview_truncated => '미리보기가 잘렸습니다';

  @override
  String get preview_unavailable => '미리보기를 사용할 수 없습니다';

  @override
  String get profile => '프로필';

  @override
  String get profile_default_model => '프로필 기본 모델';

  @override
  String profile_default_set_to_chats_with_their_own_model_keep(
    Object selectedModel,
  ) {
    return '프로필 기본값이 $selectedModel(으)로 설정되었습니다. 자체 모델을 사용하는 채팅은 해당 설정을 유지합니다.';
  }

  @override
  String
  get profile_this_connection_chats_as_when_the_dashboard_serves_several =>
      '대시보드가 여러 프로필을 제공할 때 이 연결이 채팅할 프로필입니다. 프로필별로 분리된 대시보드를 사용하려면 비워 두세요.';

  @override
  String get project => '프로젝트';

  @override
  String get project_actions => '프로젝트 작업';

  @override
  String get project_chat => '프로젝트 채팅';

  @override
  String get project_chats_unavailable => '프로젝트 채팅을 사용할 수 없습니다';

  @override
  String get projects => '프로젝트';

  @override
  String get projects_group_related_chats_files_and_activity_and_stay_in =>
      '프로젝트는 관련 채팅, 파일, 활동을 그룹화하며 컴퓨터의 Hermes와 동기화 상태를 유지합니다.';

  @override
  String
  get projects_need_a_desktop_gateway_connection_add_the_desktop_gateway =>
      '프로젝트를 사용하려면 Desktop Gateway 연결이 필요합니다. 기기 간 채팅을 정리하려면 이 연결에 Desktop Gateway URL을 추가하세요.';

  @override
  String get projects_unavailable => '프로젝트를 사용할 수 없습니다';

  @override
  String get projects_activity_new_navigation => '프로젝트, 활동 — 새로운 탐색';

  @override
  String get promote_to_project => '프로젝트로 승격';

  @override
  String get prompt => '프롬프트';

  @override
  String get protect_this_backup => '이 백업 보호하기';

  @override
  String get provider => '제공자';

  @override
  String get proxy_injects_auth_app_sends_clean_requests =>
      '프록시가 인증을 주입하며, 앱은 정리된 요청을 보냅니다';

  @override
  String get quick_chat => '빠른 채팅';

  @override
  String get quick_chats_appear_here_after_their_retention_period =>
      '빠른 채팅은 보관 기간이 지나면 여기에 나타납니다.';

  @override
  String get read_aloud => '소리 내어 읽기';

  @override
  String get read_aloud_is_unavailable_on_this_device =>
      '이 기기에서는 소리 내어 읽기를 사용할 수 없습니다';

  @override
  String get reading_response_aloud => '응답을 소리 내어 읽는 중';

  @override
  String get ready_to_upload => '업로드 준비 완료';

  @override
  String get reasoning => '추론';

  @override
  String get recently_completed => '최근 완료됨';

  @override
  String get recently_active => '최근 활동';

  @override
  String get recovering_hermes => 'Hermes 복구 중…';

  @override
  String get refresh => '새로고침';

  @override
  String get regenerate_response => '응답 재생성';

  @override
  String get remove_attachment => '첨부 파일 제거';

  @override
  String get rename => '이름 바꾸기';

  @override
  String get rename_chat => '채팅 이름 바꾸기';

  @override
  String get rename_project => '프로젝트 이름 바꾸기';

  @override
  String get rename_space => '스페이스 이름 바꾸기';

  @override
  String rename_2(Object projectName) {
    return '$projectName 이름 바꾸기';
  }

  @override
  String rename_3(Object name) {
    return '$name 이름 바꾸기';
  }

  @override
  String get replace => '바꾸기';

  @override
  String get repositories => '저장소';

  @override
  String
  get research_the_attached_content_verify_the_important_claims_and_cite =>
      '첨부된 콘텐츠를 조사하고, 중요한 주장을 검증한 뒤 출처를 인용하세요.';

  @override
  String research_this_content_verify_the_important_claims_and_cite_sources(
    Object text,
  ) {
    return '이 콘텐츠를 조사하고, 중요한 주장을 검증한 뒤 출처를 인용하세요:\n\n$text';
  }

  @override
  String reset_failed_the_secure_storage_may_need_reinstall(Object retryError) {
    return '재설정 실패: $retryError. 보안 저장소를 재설치해야 할 수도 있습니다.';
  }

  @override
  String get reset_saved_connections => '저장된 연결 재설정';

  @override
  String get responding => '응답 중…';

  @override
  String response_closed_locally_gateway_stop_failed(Object error) {
    return '로컬에서 응답이 종료되었습니다. 게이트웨이 중지 실패: $error';
  }

  @override
  String get response_closed_locally_no_active_gateway_turn_was_found =>
      '로컬에서 응답이 종료되었습니다. 활성 게이트웨이 턴을 찾을 수 없습니다.';

  @override
  String get response_complete => '응답 완료';

  @override
  String get response_complete_description => '앱이 백그라운드일 때 턴이 완료되었습니다.';

  @override
  String get response_ready => '응답 준비 완료';

  @override
  String get response_stopped => '응답이 중단되었습니다.';

  @override
  String get restore => '복원';

  @override
  String get restore_configuration => '구성 복원';

  @override
  String get restore_project => '프로젝트 복원';

  @override
  String get retry => '재시도';

  @override
  String retry_failed_for_the_draft_and_prompt_were_kept(Object name) {
    return '$name 재시도에 실패했습니다. 초안과 프롬프트는 유지되었습니다.';
  }

  @override
  String get retry_upload => '업로드 재시도';

  @override
  String retrying(Object name) {
    return '$name 재시도 중…';
  }

  @override
  String get review_local_spaces => '로컬 스페이스 검토';

  @override
  String get review_or_promote_quick_chats_past_their_retention_period =>
      '보존 기간이 지난 빠른 채팅을 검토하거나 승격하세요';

  @override
  String get review_the_attached_content => '첨부된 콘텐츠를 검토하세요.';

  @override
  String get run_only_this_command => '이 명령만 실행하세요.';

  @override
  String get running_now => '실행 중';

  @override
  String get save => '저장';

  @override
  String get save_changes => '변경 사항 저장';

  @override
  String get save_a_permanent_rule_in_the_hermes_configuration =>
      'Hermes 구성에 영구 규칙을 저장하세요.';

  @override
  String get save_the_durable_facts_from_the_attached_content_to_memory =>
      '첨부된 콘텐츠에서 지속적인 사실을 메모리에 저장한 다음, 무엇이 보존되었는지 확인하세요.';

  @override
  String save_the_durable_facts_from_this_content_to_memory_then(Object text) {
    return '이 콘텐츠에서 지속적인 사실을 메모리에 저장한 다음, 무엇이 보존되었는지 확인하세요:\n\n$text';
  }

  @override
  String get save_your_connections_and_settings_to_an_encrypted_file_then =>
      '연결 및 설정을 암호화된 파일로 저장한 후, 재설치 시 또는 다른 기기에서 복원하세요.';

  @override
  String save_2(Object filename) {
    return '$filename 저장';
  }

  @override
  String get schedule => '일정';

  @override
  String get scheduled_jobs_and_their_last_runs => '예약된 작업 및 마지막 실행 기록';

  @override
  String get scheduled_tasks => '예약된 작업';

  @override
  String get script_only_no_agent => '스크립트 전용 (에이전트 없음)';

  @override
  String get scroll_horizontally => '가로로 스크롤';

  @override
  String get search_all_chats => '모든 채팅 검색';

  @override
  String get search_all_message_content => '모든 메시지 내용 검색';

  @override
  String get search_chats => '채팅 검색';

  @override
  String get search_conversations => '대화 검색';

  @override
  String get search_loaded_chats => '불러온 채팅 검색';

  @override
  String get search_mode => '검색 모드';

  @override
  String get select_one_option_or_enter_another_answer =>
      '옵션 중 하나를 선택하거나 다른 답변을 입력하세요.';

  @override
  String get select_one_or_more_options_then_continue =>
      '하나 이상의 옵션을 선택한 후 계속하세요.';

  @override
  String get select_text => '텍스트 선택';

  @override
  String get send => '보내기';

  @override
  String send_failed(Object error) {
    return '전송 실패: $error';
  }

  @override
  String send_failed_api_only_permission_denied(Object error) {
    return '전송 실패: $error. 서버가 API 키 주체의 이 쓰기를 거부했습니다. 이 채팅이 Dashboard 소유라면 이 연결에 Dashboard 사용자 이름과 비밀번호를 추가하면 전송될 수 있습니다. 서버가 의도적으로 거부하는 것일 수도 있습니다.';
  }

  @override
  String get send_message => '메시지 보내기';

  @override
  String get send_test_notification => '테스트 알림 보내기';

  @override
  String get session_sources => '세션 소스';

  @override
  String get session_deleted_from_remote_hermes => '원격 Hermes에서 세션이 삭제되었습니다.';

  @override
  String session_search_failed(Object error) {
    return '세션 검색 실패: $error';
  }

  @override
  String get set_profile_default => '프로필 기본값으로 설정';

  @override
  String get settings => '설정';

  @override
  String get share_to_hermes => 'Hermes에 공유';

  @override
  String get show_passphrase => '패스프레이즈 표시';

  @override
  String get show_tool_calls_thinking_and_message_metadata =>
      '도구 호출, 추론 및 메시지 메타데이터 표시';

  @override
  String get signal_messages => 'Signal 메시지';

  @override
  String get skills => '스킬';

  @override
  String skills_2(Object count) {
    return '스킬 ($count)';
  }

  @override
  String get skills_and_tools => '스킬 및 도구';

  @override
  String get skip => '건너뛰기';

  @override
  String get slack_chats => 'Slack 채팅';

  @override
  String source(Object source) {
    return '소스: $source';
  }

  @override
  String get space_actions => '스페이스 작업';

  @override
  String get spaces => '스페이스';

  @override
  String get speak_to_hermes => 'Hermes에게 말하기';

  @override
  String get speech_recognition_is_unavailable => '음성 인식 기능을 사용할 수 없습니다';

  @override
  String get spoken_replies => '음성 응답';

  @override
  String get spoken_replies_off => '음성 답변 끄기';

  @override
  String get spoken_replies_on => '음성 답변 켜기';

  @override
  String get stalled_no_update_from_hermes => '지연됨 — Hermes에서 업데이트가 없습니다';

  @override
  String get start_something_new => '새로운 작업 시작하기';

  @override
  String get start_voice_input => '음성 입력 시작';

  @override
  String get starting_hermes => 'Hermes 시작 중…';

  @override
  String get media_card_download => '파일 다운로드';

  @override
  String get media_card_tap_to_download => '탭하여 다운로드';

  @override
  String get still_loading_your_projects => '프로젝트를 불러오는 중입니다.';

  @override
  String get stop => '중지';

  @override
  String get stop_response => '응답 중지';

  @override
  String get stop_voice_input => '음성 입력 중지';

  @override
  String get submitted_waiting_for_hermes => '전송됨, Hermes 대기 중';

  @override
  String get suggest_projects_and_learn_from_your_corrections =>
      '프로젝트 제안 및 수정 사항 학습';

  @override
  String get summarize_the_attached_content => '첨부된 콘텐츠 요약하기';

  @override
  String summarize_this_content(Object text) {
    return '다음 콘텐츠 요약:\n\n$text';
  }

  @override
  String get switch_profile => '프로필 전환';

  @override
  String get system => '시스템';

  @override
  String get take_photo => '사진 촬영';

  @override
  String get tap_to_add_a_remote_hermes_gateway_api_server_port =>
      '+를 눌러 원격 Hermes 게이트웨이 추가\n(API 서버, 포트 8642)';

  @override
  String get tap_the_button_to_start_a_new_chat => '+ 버튼을 눌러 새 채팅 시작하기';

  @override
  String get telegram_messages => 'Telegram 메시지';

  @override
  String get terminal_sessions => '터미널 세션';

  @override
  String get test_notification_body => '이 알림이 보이면 알림 기능이 정상입니다.';

  @override
  String get test_notification_sent => '테스트 알림을 보냈습니다.';

  @override
  String get test_notification_title => 'Hermes 알림 테스트';

  @override
  String get test_notification_unsupported =>
      '알림을 보낼 수 없습니다. OS에서 알림이 허용되어 있는지 확인하세요.';

  @override
  String get text_size => '텍스트 크기';

  @override
  String get text_size_preview => '텍스트 크기 미리보기';

  @override
  String text_size_2(Object label) {
    return '텍스트 크기: $label';
  }

  @override
  String get the_api_key_could_not_be_stored_securely =>
      'API 키를 안전하게 저장할 수 없습니다.';

  @override
  String get the_project_will_move_to_archived_its_chats_and_files =>
      '프로젝트가 \'보관됨\'으로 이동합니다. 채팅과 파일은 그대로 유지되며 언제든지 복원할 수 있습니다.';

  @override
  String get the_project_will_move_to_archived_its_chats_and_files_2 =>
      '프로젝트가 \'보관됨\'으로 이동합니다. 채팅과 파일은 그대로 유지되며 나중에 복원할 수 있습니다.';

  @override
  String get the_active_profile_did_not_return_any_selectable_models =>
      '활성 프로필에서 선택 가능한 모델을 찾을 수 없습니다.';

  @override
  String get the_backup_could_not_be_exported => '백업을 내보낼 수 없습니다.';

  @override
  String get the_backup_could_not_be_restored => '백업을 복원할 수 없습니다.';

  @override
  String get the_connection_could_not_be_deleted_safely =>
      '연결을 안전하게 삭제할 수 없습니다.';

  @override
  String get the_connection_could_not_be_stored_securely =>
      '연결 정보를 안전하게 저장할 수 없습니다.';

  @override
  String get the_dashboard_credentials_could_not_be_stored_securely =>
      '대시보드 자격 증명을 안전하게 저장할 수 없습니다.';

  @override
  String get the_detached_reply_failed => '분리된 응답에 실패했습니다.';

  @override
  String the_detached_reply_failed_2(Object error) {
    return '분리된 응답에 실패했습니다: $error';
  }

  @override
  String get the_file_contains_your_api_keys_and_dashboard_password_so =>
      '이 파일에는 API 키와 대시보드 비밀번호가 포함되어 있어 암호화되어 있습니다. 이 패스프레이즈 없이는 백업을 복원할 수 없습니다.';

  @override
  String get the_last_turn_failed => '마지막 턴이 실패했습니다';

  @override
  String the_local_connection_store_looks_damaged_you_can_reset_the(
    Object errorType,
  ) {
    return '로컬 연결 저장소가 손상된 것으로 보입니다 ($errorType). 저장된 연결을 초기화하고 새로 시작할 수 있습니다. 게이트웨이의 채팅은 영향을 받지 않습니다.';
  }

  @override
  String get the_model_only_rewrites_your_question_into_a_short_full =>
      '모델이 질문을 짧은 전체 텍스트 쿼리로 다시 작성하기만 합니다. Hermes는 호스트에 이미 구성된 제공자 자격 증명을 사용합니다.';

  @override
  String get the_server_has_not_reported_folders_for_this_project_yet =>
      '서버가 아직 이 프로젝트의 폴더를 보고하지 않았습니다. \'더 보기\'에서 전체 파일을 계속 사용할 수 있습니다.';

  @override
  String get the_turn_failed => '턴이 실패했습니다';

  @override
  String get the_two_passphrases_do_not_match => '두 패스프레이즈가 일치하지 않습니다.';

  @override
  String get the_value_is_sent_directly_to_the_active_hermes_gateway =>
      '이 값은 활성 Hermes 게이트웨이로 직접 전송되며 이 Android 앱에는 저장되지 않습니다.';

  @override
  String get there_are_no_visible_files_in_this_server_folder =>
      '이 서버 폴더에 표시되는 파일이 없습니다.';

  @override
  String get thinking_effort => '추론 수준';

  @override
  String get this_hermes_gateway_does_not_support_opening_a_project_yet =>
      '이 Hermes 게이트웨이는 아직 프로젝트 열기를 지원하지 않습니다. 휴대폰에서 프로젝트를 탐색하려면 서버의 Hermes를 업데이트하세요.';

  @override
  String this_hermes_gateway_does_not_support_opening_a_project_yet_desktop(
    String device,
  ) {
    return '이 Hermes 게이트웨이는 아직 프로젝트 열기를 지원하지 않습니다. 이 $device에서 프로젝트를 탐색하려면 서버의 Hermes를 업데이트하세요.';
  }

  @override
  String get this_hermes_gateway_is_older_than_server_side_projects_so =>
      '이 Hermes 게이트웨이는 서버 측 프로젝트보다 구버전이므로 채팅이 이 기기에만 그룹화됩니다. 기기 간에 동일한 프로젝트를 공유하려면 Hermes를 업데이트하세요.';

  @override
  String get this_project_has_no_folder_to_open_the_chat_in =>
      '이 프로젝트에서 채팅을 시작하려면 폴더가 필요합니다. 폴더를 추가한 후 다시 시도하세요.';

  @override
  String get this_chat_has_no_messages_available_in_the_desktop_session =>
      '이 채팅에는 아직 Desktop 세션에서 사용할 수 있는 메시지가 없습니다.';

  @override
  String get this_creates_a_permanent_rule_in_hermes_review_the_full =>
      '이 작업은 Hermes에 영구적인 규칙을 생성합니다. 확인하기 전에 전체 명령을 검토하세요.';

  @override
  String get this_gateway_does_not_host_projects_yet_update_the_gateway =>
      '이 게이트웨이는 아직 프로젝트를 호스팅하지 않습니다. 기기 간에 채팅을 정리하려면 게이트웨이를 업데이트하세요.';

  @override
  String get this_permanently_deletes_the_project_chats_will_not_be_deleted =>
      '이 프로젝트를 영구적으로 삭제합니다. 채팅은 삭제되지 않으며 미할당 상태로 돌아갑니다.';

  @override
  String get this_server_doesn_t_offer_background_recovery_chats_run_live =>
      '이 서버는 백그라운드 복구를 제공하지 않습니다 — 채팅이 실시간으로 실행됩니다';

  @override
  String get this_week => '이번 주';

  @override
  String get titles_previews_and_models => '제목, 미리보기 및 모델';

  @override
  String get tool_activity => '도구 활동';

  @override
  String get trigger_now => '지금 트리거';

  @override
  String get received_outcome_unknown => '턴 종료 — 결과 미확인';

  @override
  String get turn_completed => '턴 완료';

  @override
  String get turn_failed => '턴 실패';

  @override
  String get turn_failed_description => '백그라운드 턴이 오류로 종료되었습니다.';

  @override
  String get turn_recovery_failed => '턴 복구 실패';

  @override
  String get unable_to_prepare_this_file_try_another_one =>
      '이 파일을 준비할 수 없습니다. 다른 파일을 시도하세요.';

  @override
  String get unable_to_prepare_this_image_try_another_one =>
      '이 이미지를 준비할 수 없습니다. 다른 이미지를 시도하세요.';

  @override
  String unable_to_prepare(Object name) {
    return '$name을(를) 준비할 수 없습니다.';
  }

  @override
  String get unable_to_read_the_selected_image_the_selection_was_kept =>
      '선택한 이미지를 읽을 수 없습니다. 선택 항목은 유지되었습니다.';

  @override
  String get unassigned => '미할당';

  @override
  String get unassigned_chats => '미할당 채팅';

  @override
  String get untitled_chat => '제목 없는 채팅';

  @override
  String get untitled_session => '제목 없는 세션';

  @override
  String get update_api_key => 'API 키 업데이트';

  @override
  String get upload_failed => '업로드 실패';

  @override
  String get upload_failed_tap_retry => '업로드 실패 • 탭하여 재시도';

  @override
  String uploading(Object index, Object name, Object total) {
    return '업로드 중 $index/$total: $name';
  }

  @override
  String get use_as_is => '있는 그대로 사용';

  @override
  String get use_at_least_8_characters => '8자 이상 사용하세요.';

  @override
  String get use_for_cron_jobs_backed_by_scripts => '스크립트 기반 Cron 작업에 사용하세요.';

  @override
  String get use_on_device => '기기 내 사용';

  @override
  String get use_the_attached_content_to_identify_and_fill_the_relevant =>
      '첨부된 콘텐츠를 사용하여 관련 문서 또는 양식 필드를 식별하고 채우세요. 제출하기 전에 확인하세요.';

  @override
  String use_this_content_to_identify_and_fill_the_relevant_document(
    Object text,
  ) {
    return '이 콘텐츠를 사용하여 관련 문서 또는 양식 필드를 식별하고 채우세요. 제출하기 전에 확인하세요:\n\n$text';
  }

  @override
  String get used_for_hosted_path_prefixes_and_for_the_settings_memory =>
      '호스팅된 경로 접두사와 설정, 메모리, 스킬 및 Cron 탭에 사용됩니다. 대시보드를 공개하려면 사용자 이름/비밀번호를 비워두거나, 리버스 프록시가 대시보드 인증을 주입할 때 프록시 모드를 활성화하세요.';

  @override
  String get username_optional => '사용자 이름 (선택 사항)';

  @override
  String using(Object displayName) {
    return '$displayName 사용 중…';
  }

  @override
  String get verbose_mode => '상세 모드';

  @override
  String get message_metadata => '메시지 세부 정보';

  @override
  String get voice => '음성';

  @override
  String voice_setup_failed(Object error) {
    return '음성 설정 실패: $error';
  }

  @override
  String get waiting_for_your_input => '입력을 기다리는 중';

  @override
  String get what_hermes_knows_how_to_do => 'Hermes가 할 수 있는 작업';

  @override
  String get what_should_the_agent_do => '에이전트가 무엇을 해야 하나요?';

  @override
  String get whatsapp_messages => 'WhatsApp 메시지';

  @override
  String get which_project => '어떤 프로젝트인가요?';

  @override
  String get workspace => '워크스페이스';

  @override
  String get wrap_lines => '줄 바꿈';

  @override
  String you_can_attach_up_to_items(Object maxRemoteAttachmentDrafts) {
    return '최대 $maxRemoteAttachmentDrafts개까지 첨부할 수 있습니다.';
  }

  @override
  String get your_answer => '답변';

  @override
  String get e_g_dashboard => '예: /dashboard';

  @override
  String get e_g_dashboard_proxy_path_before_api =>
      '예: /dashboard (/api/ 이전의 프록시 경로)';

  @override
  String get e_g_profile_peter => '예: /profile/peter';

  @override
  String get e_g_sol => '예: sol';

  @override
  String get e_g_0_9_or_every_2h => '예: 0 9 * * * 또는 every 2h';

  @override
  String get e_g_daily_backup => '예: 일일 백업';

  @override
  String downloaded(Object filename) {
    return '$filename 다운로드 완료';
  }

  @override
  String activity_name_status(Object displayName, Object statusLabel) {
    return '$displayName: $statusLabel';
  }

  @override
  String connection_status_label(Object connectionLabel, Object label) {
    return '$connectionLabel $label';
  }

  @override
  String get example_host_hint =>
      '192.168.1.50, 100.x.y.z 또는 hermes-machine.tailnet.ts.net';

  @override
  String get example_profile_prefix_hint_full =>
      '예: /profile/peter (/api/ 및 /v1/ 이전의 프록시 경로)';

  @override
  String and_more(Object count) {
    return '외 $count개';
  }

  @override
  String chats_count(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '채팅 $count개',
    );
    return '$_temp0';
  }

  @override
  String on_this_device_only(Object chats) {
    return '$chats · 이 기기에서만';
  }

  @override
  String spaces_count(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '스페이스 $count개',
    );
    return '$_temp0';
  }

  @override
  String get no_new_projects_needed => '새 프로젝트 불필요';

  @override
  String projects_to_create(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '생성할 프로젝트 $count개',
    );
    return '$_temp0';
  }

  @override
  String chats_migrated_projects_created(
    Object createdProjects,
    Object linkedSessions,
  ) {
    return '채팅 $linkedSessions개 마이그레이션됨 · 프로젝트 $createdProjects개 생성됨';
  }

  @override
  String chats_stayed_in_local_spaces(Object unlinkedSessions) {
    return '채팅 $unlinkedSessions개가 로컬 스페이스에 유지되었으며 안전하게 재시도할 수 있습니다.';
  }

  @override
  String model_recommended(Object provider) {
    return '$provider • 추천: 작고 저렴함';
  }

  @override
  String session_meta(Object count, Object model, Object time) {
    return '메시지 $count개 • $model • $time';
  }

  @override
  String model_scope_label(Object model, Object scope) {
    return '$model • $scope';
  }

  @override
  String get this_chat => '현재 채팅';

  @override
  String get profile_default => '프로필 기본값';

  @override
  String minutes_ago(Object count) {
    return '$count분 전';
  }

  @override
  String hours_ago(Object count) {
    return '$count시간 전';
  }

  @override
  String days_ago(Object count) {
    return '$count일 전';
  }

  @override
  String get now_label => '지금';

  @override
  String get latest_label => '최신';

  @override
  String new_count_indicator(Object count) {
    return '새 항목 $count개';
  }

  @override
  String new_messages(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '새 메시지 $count개',
    );
    return '$_temp0';
  }

  @override
  String activity_failed_summary(Object failures, Object total) {
    return '$failures개 실패 • 총 $total개';
  }

  @override
  String activity_completed_summary(Object count) {
    return '$count개 완료';
  }

  @override
  String tool_start_observed(Object time) {
    return '시작 관측 $time (현지 시간)';
  }

  @override
  String tool_last_observed(Object time) {
    return '마지막 관측 $time (현지 시간)';
  }

  @override
  String tool_result_recorded(Object time) {
    return '결과 기록 $time (현지 시간)';
  }

  @override
  String get tool_time_unavailable => '시간 정보 없음';

  @override
  String get hermes_is_using_a_tool => 'Hermes가 도구를 사용 중입니다';

  @override
  String hermes_is_using_tools(Object count) {
    return 'Hermes가 $count개의 도구를 사용 중입니다';
  }

  @override
  String delegated_tasks_completed(Object count) {
    return '위임된 작업 $count개 완료';
  }

  @override
  String delegated_tasks_active(Object count) {
    return '위임된 작업 $count개 진행 중';
  }

  @override
  String branch_main(Object label) {
    return '$label · main';
  }

  @override
  String get you_heading => '## 사용자';

  @override
  String get hermes_heading => '## Hermes';

  @override
  String get action_label => '작업';

  @override
  String get destination_label => '대상';

  @override
  String get markdown_source => '원문';

  @override
  String get preview_label => '미리보기';

  @override
  String get share_action_summarize => '요약';

  @override
  String get share_action_explain => '설명';

  @override
  String get share_action_research => '조사';

  @override
  String get share_action_remember => '기억';

  @override
  String get text_size_small => '작게';

  @override
  String get text_size_default => '기본';

  @override
  String get text_size_large => '크게';

  @override
  String get text_size_extra_large => '아주 크게';

  @override
  String get text_size_use_system_description =>
      'Android 접근성 텍스트 크기를 그대로 사용합니다.';

  @override
  String text_size_percent_description(Object percent) {
    return 'Android 텍스트 크기의 $percent%.';
  }

  @override
  String text_size_label_description(Object description, Object label) {
    return '$label — $description';
  }

  @override
  String files_skipped(Object count) {
    return '파일 $count개를 건너뛰었습니다: 제한 초과, 크기, 읽을 수 없음 또는 민감한 파일명.';
  }

  @override
  String model_scope_applied(Object effort, Object model) {
    return '$model • $effort 이 채팅에만 적용됩니다.';
  }

  @override
  String get reasoning_minimal => '최소';

  @override
  String get reasoning_low => '낮음';

  @override
  String get reasoning_medium => '보통';

  @override
  String get reasoning_high => '높음';

  @override
  String get reasoning_max => '최대';

  @override
  String get reasoning_ultra => '울트라';

  @override
  String get status_running => '실행 중';

  @override
  String get status_failed => '실패';

  @override
  String get status_done => '완료';

  @override
  String get status_idle => '대기 중';

  @override
  String get upload_status_uploading => '업로드 중';

  @override
  String get upload_status_uploaded => '업로드 완료';

  @override
  String attachment_count(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '첨부 파일 $count개',
    );
    return '$_temp0';
  }

  @override
  String get action_create => '생성';

  @override
  String get action_rename => '이름 변경';

  @override
  String get action_archive => '보관';

  @override
  String get action_restore => '복원';

  @override
  String get action_delete => '삭제';

  @override
  String get migrate => '마이그레이션';

  @override
  String assigned_chats(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '할당된 채팅 $count개',
    );
    return '$_temp0';
  }

  @override
  String get date_today => '오늘';

  @override
  String get date_yesterday => '어제';

  @override
  String get date_earlier => '이전';

  @override
  String get nav_home => '홈';

  @override
  String get nav_more => '더 보기';

  @override
  String get status_completed => '완료됨';

  @override
  String get filter_all => '전체';

  @override
  String get filter_recent => '최근';

  @override
  String connection_address_key(Object address, Object status) {
    return '$address  •  키: $status';
  }

  @override
  String model_via_provider(Object model, Object provider) {
    return '$model  \n`$provider` 경유';
  }

  @override
  String get deny => '거부';

  @override
  String get connect => '연결';

  @override
  String get appearance => '모양';

  @override
  String get connection_section => '연결';

  @override
  String get about => '정보';

  @override
  String version_label(Object version) {
    return '버전 $version';
  }

  @override
  String get matched => '일치함';

  @override
  String get search => '검색';

  @override
  String get on => '켜짐';

  @override
  String get off => '꺼짐';

  @override
  String get reasoning_off => '꺼짐';

  @override
  String get hermes_response_ready => 'Hermes 응답 준비 완료';

  @override
  String get admin_password_needed => '관리자 비밀번호 필요';

  @override
  String get hermes_needs_a_sudo_password_for_the_pending_terminal_command =>
      '대기 중인 터미널 명령을 실행하려면 Hermes에 sudo 비밀번호가 필요합니다.';

  @override
  String get sudo_password => 'sudo 비밀번호';

  @override
  String get secret_needed => '시크릿 필요';

  @override
  String get hermes_needs_a_secret_for_the_pending_skill =>
      'Hermes가 보류 중인 스킬을 위해 시크릿이 필요합니다.';

  @override
  String get secret_value => '시크릿 값';

  @override
  String get attached_file => '첨부 파일';

  @override
  String get pin_chat => '채팅 고정';

  @override
  String get unpin_chat => '채팅 고정 해제';

  @override
  String get pinned_chats => '고정됨';

  @override
  String could_not_update_chat_pin(Object error) {
    return '채팅 고정을 변경할 수 없습니다: $error';
  }

  @override
  String get could_not_save_chat_spaces => '이 기기에 채팅 공간을 저장할 수 없습니다';

  @override
  String get chat_density => '채팅 밀도';

  @override
  String chat_density_2(Object label) {
    return '채팅 밀도: $label';
  }

  @override
  String get chat_density_comfortable => '여유';

  @override
  String get chat_density_compact => '컴팩트';

  @override
  String get chat_density_comfortable_description =>
      '각 메시지 위에 발신자 라벨이 있는 넉넉한 말풍선.';

  @override
  String get chat_density_compact_description =>
      '라벨이 없는 촘촘한 말풍선으로 더 많은 메시지를 볼 수 있습니다.';

  @override
  String chat_density_label_description(Object description, Object label) {
    return '$label — $description';
  }

  @override
  String
  get compact_removes_the_you_and_hermes_labels_and_trims_bubble_padding_spacing_and_side_margins =>
      '컴팩트는 You 및 Hermes 라벨을 없애고 말풍선 여백, 간격, 좌우 여백을 줄입니다.';

  @override
  String get client_certificate_mtls => '클라이언트 인증서 (mTLS)';

  @override
  String get tailnet_title => '내장 Tailscale';

  @override
  String get tailnet_subtitle =>
      '저장된 이 Hermes 호스트와 포트만 앱 내 노드를 통해 라우팅합니다. Android VPN은 사용하지 않습니다.';

  @override
  String get tailnet_enable => '이 연결에 내장 Tailscale 사용';

  @override
  String get tailnet_unavailable =>
      '이 빌드에는 네이티브 Tailscale 지원이 포함되어 있지 않습니다. 연결은 변경되지 않습니다.';

  @override
  String get tailnet_auth_key => 'Tailscale 인증 키';

  @override
  String get tailnet_auth_key_hint => '최초 등록 시 필요하며 성공 후 삭제됩니다';

  @override
  String get tailnet_auth_key_masked => '안전하게 저장된 인증 키: ';

  @override
  String get tailnet_control_url => '제어 URL(선택 사항, Headscale용)';

  @override
  String get tailnet_control_url_hint => 'https://headscale.example';

  @override
  String get tailnet_hostname => 'Tailnet 호스트 이름';

  @override
  String get tailnet_ephemeral => '임시 노드';

  @override
  String get tailnet_ephemeral_hint => '오프라인 상태가 되면 이 노드를 자동으로 제거합니다.';

  @override
  String get tailnet_status => '노드 상태';

  @override
  String get tailnet_retry => '시작 다시 시도';

  @override
  String get tailnet_forget => '노드 지우기';

  @override
  String get tailnet_forget_title => '이 Tailscale 노드를 지울까요?';

  @override
  String get tailnet_forget_body =>
      'Ares가 노드에서 로그아웃하고 프록시를 닫으며 이 연결의 사용 설정을 끄고 저장된 인증 키를 삭제합니다. 로그아웃이 완료되면 재사용 가능한 노드 상태는 복원할 수 없습니다.';

  @override
  String get tailnet_forget_confirm => '노드 지우기';

  @override
  String get tailnet_cancel => '취소';

  @override
  String get tailnet_acl_guidance =>
      '이 기기로 제한된 태그가 지정된 재사용 가능 인증 키를 사용하세요. tailnet ACL은 이 노드가 Hermes 호스트와 포트에만 접근하도록 허용해야 합니다. 외부 URL, 브라우저 로그인, WebRTC 및 라디오는 라우팅되지 않습니다.';

  @override
  String get tailnet_validation =>
      '호스트 이름, 제어 URL 및 tskey- 인증 키를 확인하세요. 제어 URL에는 자격 증명, 쿼리 또는 프래그먼트를 포함할 수 없습니다.';

  @override
  String get tailnet_save_first => '내장 Tailscale을 구성하기 전에 이 연결을 저장하세요.';

  @override
  String get tailnet_operation_failed =>
      'Tailscale 설정을 변경하지 못했습니다. 직접 네트워크 폴백은 활성화되지 않았습니다.';

  @override
  String get tailnet_registration_failed =>
      'Tailscale이 이 휴대전화를 받아들이지 않았습니다. 인증 키가 이미 사용되었거나 만료 또는 취소되었을 수 있습니다. Tailscale 관리 콘솔에서 새 키를 만든 후 다시 시도하세요.';

  @override
  String get client_certificate_mtls_description =>
      'HTTPS 프록시에서 상호 TLS를 요구할 때 인증서를 제시합니다.';

  @override
  String get client_certificate_https_only => '클라이언트 인증서는 HTTPS 연결에서만 사용됩니다.';

  @override
  String get choose_certificate => '인증서 선택';

  @override
  String get certificate_password => '인증서 비밀번호';

  @override
  String get this_certificate_is_password_protected =>
      '이 인증서는 비밀번호로 보호되어 있습니다. 입력하면 열립니다.';

  @override
  String get enter_the_certificate_password_to_finish_loading_it =>
      '선택한 인증서를 모두 불러오려면 인증서 비밀번호를 입력하세요.';

  @override
  String get client_certificate_required =>
      '클라이언트 인증서를 불러오거나 클라이언트 인증서 옵션을 끄세요.';

  @override
  String client_certificate_loaded(String label) {
    return '불러옴: $label';
  }

  @override
  String get remove_certificate => '인증서 제거';

  @override
  String get certificate_import_failed => '해당 인증서를 불러올 수 없습니다.';

  @override
  String get background_work => '백그라운드 작업';

  @override
  String get keep_chats_active_in_background => '백그라운드에서 채팅 연결 유지';

  @override
  String get background_work_description =>
      '앱이 백그라운드에 있는 동안 사용자가 시작한 채팅의 연결을 유지합니다. 유휴 연결은 끊어질 수 있습니다. 배터리와 데이터 사용량이 늘어납니다. 꺼도 서버의 작업은 중단되지 않습니다.';

  @override
  String get background_work_limits =>
      'Android는 Doze 모드에서 연결을 일시 중지하거나 앱 프로세스를 종료할 수 있습니다. 프로세스 종료 후 알림을 받으려면 별도로 푸시를 설정해야 합니다. 강제 종료는 지원하지 않습니다.';

  @override
  String get background_work_disclosure =>
      '백그라운드 보호가 활성화된 동안에는 선택적 채팅 알림을 꺼도 필수 서비스 알림이 표시됩니다.';

  @override
  String get battery_optimisation_settings => '배터리 최적화 설정';

  @override
  String get battery_optimisation_description =>
      'Android 설정을 열어 배터리 제한을 확인합니다. 최적화 예외를 자동으로 요청하지 않으며 설정 변경이 알림 전달을 보장하지는 않습니다.';

  @override
  String get battery_settings_unavailable => '이 기기에서 배터리 설정을 열 수 없습니다.';

  @override
  String get background_work_save_failed => '백그라운드 작업 설정을 저장하지 못했습니다.';

  @override
  String get ongoing_chat_channel_name => '진행 중인 채팅';

  @override
  String get ongoing_chat_channel_description => '사용자가 시작한 미완료 채팅의 조용한 상태 알림';

  @override
  String get task_timeline => 'Task timeline';

  @override
  String get task_refresh_history => 'Refresh task history';

  @override
  String get task_live_preview => 'Live preview from parent events';

  @override
  String get task_preview_explanation =>
      'Latest exposed preview only; not a recorded transcript row.';

  @override
  String get task_preview => 'Preview';

  @override
  String get task_recorded_history => 'Recorded task history';

  @override
  String get task_loading_history => 'Loading task history…';

  @override
  String get task_empty_history =>
      'No recorded messages yet. The task may not have flushed its history; this does not mean it produced no work.';

  @override
  String get task_load_older => 'Load older';

  @override
  String get task_default_goal => 'Delegated task';

  @override
  String task_status(Object status) {
    return 'Status: $status';
  }

  @override
  String task_identity(Object id) {
    return 'Task: $id';
  }

  @override
  String task_stored_session(Object id) {
    return 'Stored session: $id';
  }

  @override
  String task_delegation(Object id) {
    return 'Delegation: $id';
  }

  @override
  String get task_read_only_notice =>
      'Read-only · recorded history may appear after the task flushes. Refresh to check again.';

  @override
  String task_row_label(Object id, Object role) {
    return '$role · row $id';
  }

  @override
  String get task_role_assistant => 'Assistant';

  @override
  String get task_role_user => 'User';

  @override
  String get task_role_tool => 'Tool';

  @override
  String task_tool_call(Object name) {
    return 'Tool call · $name';
  }

  @override
  String task_tool_result(Object name) {
    return 'Tool result · $name';
  }

  @override
  String task_call_details(Object arguments, Object id) {
    return 'Call ID: $id\nArguments\n$arguments';
  }

  @override
  String task_result_details(Object id, Object result) {
    return 'Call ID: $id\nResult\n$result';
  }

  @override
  String get task_not_supplied => 'Not supplied';

  @override
  String get task_missing_arguments => 'Arguments not retained by the server.';

  @override
  String get task_image_placeholder => '[image]';

  @override
  String get task_invalid_reference =>
      'Task transcript unavailable: invalid stored session reference.';

  @override
  String get task_auth_required =>
      'Task transcript unavailable: configure Dashboard authentication for this gateway. The API-server key cannot read task reasoning.';

  @override
  String get task_auth_rejected =>
      'Task transcript unavailable: Dashboard authentication was rejected. Check this gateway’s Dashboard settings.';

  @override
  String get task_incompatible_history =>
      'Task transcript unavailable: this Dashboard does not provide compatible bounded raw history for the selected profile.';

  @override
  String get task_identity_unproven =>
      'Task transcript unavailable: the Dashboard could not prove the exact stored session or its compression lineage. No transcript from another session is shown.';

  @override
  String get task_partial_compression =>
      'Partial history: this task continued after compression, but this gateway has not exposed a verifiable newer reference. The final reply may be missing. Automatic refresh is paused; use Refresh to retry.';

  @override
  String get task_partial_ancestors =>
      'Partial history: this gateway omits compression ancestors for this task. Earlier task segments may be missing. Known rows are retained; use Refresh to retry.';

  @override
  String get task_missing_reference =>
      'Task transcript unavailable: this server did not retain its session reference.';

  @override
  String get task_missing_row_identity =>
      'Task transcript unavailable: this server did not supply durable message row identities.';

  @override
  String get task_history_not_ready =>
      'Task history is not available yet (HTTP 404). The task may not have flushed, or this Dashboard may not support task history. Retry to check again.';

  @override
  String get task_refresh_failed =>
      'Could not refresh task history. Check the connection and retry.';

  @override
  String get task_status_interrupted => 'Interrupted';

  @override
  String get task_status_cancelled => 'Cancelled';

  @override
  String get task_status_requested => 'Requested';

  @override
  String get task_status_thinking => 'Thinking';

  @override
  String get task_status_tool => 'Using a tool';

  @override
  String get task_status_pending => 'Pending';

  @override
  String get task_status_dispatched => 'Dispatched';

  @override
  String task_status_unknown(Object status) {
    return 'Unknown status: $status';
  }

  @override
  String task_tasks_finished(Object count) {
    return '$count delegated task(s) finished';
  }

  @override
  String get activity_status_unconfirmed => '상태 미확인';

  @override
  String get activity_recently_updated => '최근 업데이트됨';

  @override
  String get activity_reconnecting => '다시 연결 중 — 턴 상태 확인 중';

  @override
  String get activity_outcome_unknown => '턴의 결과를 확인할 수 없었습니다. 채팅을 열어 확인하세요.';

  @override
  String get activity_chat_updated_detail =>
      '게이트웨이에 기록된 채팅 활동입니다. 턴의 실시간 상태는 확인할 수 없습니다.';

  @override
  String get activity_updated => '업데이트됨';

  @override
  String get activity_empty_title => '최근 활동 없음';

  @override
  String get activity_empty_detail =>
      '이 앱에서 시작한 턴과 지난 7일 동안 업데이트된 게이트웨이 채팅이 여기에 표시됩니다.';

  @override
  String get activity_read_error =>
      '활동에서 턴 기록이나 게이트웨이 채팅을 읽을 수 없었습니다. 연결을 확인한 후 다시 시도하세요.';

  @override
  String get activity_chat_unavailable =>
      '이 채팅은 더 이상 사용할 수 없거나 게이트웨이에 연결할 수 없습니다.';

  @override
  String get activity_partial_title => '활동이 일부만 로드됨';

  @override
  String get activity_partial_detail =>
      '게이트웨이 활동의 제한된 범위가 표시됩니다. 다른 채팅이 더 있을 수 있습니다. 아래로 당겨 새로고침하세요.';

  @override
  String get provider_usage => '기록된 사용량';

  @override
  String get provider_usage_notice =>
      '최근 30일간의 Hermes 사용량이며 계정 잔액이나 모델 가격이 아닙니다. 인증 정보는 Hermes 서버에서 설정하세요. 이 앱은 공급자 API 키를 저장하지 않습니다.';

  @override
  String get provider_usage_failed => '기록된 사용량을 불러올 수 없습니다.';

  @override
  String get provider_usage_empty => '이 공급자의 사용 기록이 없습니다.';

  @override
  String provider_usage_counts(String sessions, String input, String output) {
    return '세션 $sessions개 · 입력: $input · 출력: $output';
  }

  @override
  String provider_usage_costs(String estimated, String actual) {
    return '예상: $estimated · 보고: $actual';
  }

  @override
  String get provider_quota_codex => 'OpenAI Codex 구독';

  @override
  String get provider_quota_claude => 'Claude 구독';

  @override
  String get provider_quota_openai_api => 'OpenAI API 기록된 사용량';

  @override
  String get provider_quota_notice =>
      '제공업체가 보고한 구독 사용 구간으로, Hermes에 기록된 사용량 및 API 청구와는 별개입니다. 계정은 개별적으로 표시되며, 모델 한도에 도달했다고 해서 계정 전체의 할당량을 소진한 것은 아닙니다.';

  @override
  String get provider_quota_windows_notice =>
      'Codex 및 Claude 구독에는 5시간 세션별 한도와 주간 한도가 있습니다. 제공업체가 보고한 구간만 표시되며, 보고되지 않은 한도와 초기화 시간은 확인할 수 없습니다. 주간 한도는 계정 전체 또는 특정 모델에 적용될 수 있습니다.';

  @override
  String get provider_quota_five_hour_session => '5시간 세션';

  @override
  String get provider_quota_unavailable => '구독 할당량을 확인할 수 없습니다.';

  @override
  String get provider_quota_failed =>
      '구독 할당량을 새로고침하지 못했습니다. 유지된 값은 이전 조회 결과입니다.';

  @override
  String get provider_quota_account => '계정';

  @override
  String get provider_quota_unknown => '알 수 없음';

  @override
  String provider_quota_state(String state) {
    return '계정 상태: $state';
  }

  @override
  String provider_quota_scope(String scope) {
    return '적용 범위: $scope';
  }

  @override
  String provider_quota_percent(String used, String remaining) {
    return '$used% 사용 · $remaining% 남음';
  }

  @override
  String provider_quota_reset(String reset) {
    return '초기화: $reset';
  }

  @override
  String get provider_quota_reset_unknown => '초기화 시간을 확인할 수 없습니다.';

  @override
  String get auxiliary_models => '보조 모델';

  @override
  String get auxiliary_notice =>
      '작업별 모델을 선택합니다. 사용자 지정 엔드포인트는 서버에서 관리하세요. 자동은 작업의 상속 규칙을 따릅니다.';

  @override
  String get auxiliary_inherit => '자동 (상속)';

  @override
  String get auxiliary_unavailable => '보조 설정을 사용할 수 없습니다.';

  @override
  String get provider_oauth_title => '제공업체 로그인';

  @override
  String get provider_oauth_more_subtitle => 'Hermes 호스트에서 제공업체 로그인 관리';

  @override
  String get provider_oauth_settings_subtitle =>
      'Hermes 호스트에 로그인합니다. 제공업체 토큰은 이 기기에 저장되지 않습니다';

  @override
  String get provider_oauth_intro =>
      '외부 브라우저에서 제공업체에 로그인하세요. 토큰은 이 기기가 아닌 Hermes 호스트에만 저장됩니다. 로그인해도 이 앱의 채팅 모델은 선택되지 않습니다.';

  @override
  String provider_oauth_browser_instruction(String provider) {
    return '브라우저에서 $provider를 인증하세요. Ares가 자동으로 다시 열리지 않으면 전체 리디렉션 URL 또는 인증 코드를 복사해 아래에 붙여 넣으세요.';
  }

  @override
  String get provider_oauth_anthropic_instruction =>
      '인증 후 Anthropic에 표시된 전체 코드(#과 그 뒤의 모든 텍스트 포함)를 복사해 아래에 붙여 넣으세요.';

  @override
  String get provider_oauth_paste_label => '리디렉션 URL 또는 인증 코드';

  @override
  String get provider_oauth_submit_code => '로그인 완료';

  @override
  String get provider_oauth_connected => '연결되었습니다. 모델 목록을 새로 고쳤습니다.';

  @override
  String get provider_oauth_model_refresh_failed =>
      '연결되었지만 모델 목록을 새로 고치지 못했습니다. 다시 시도하세요.';

  @override
  String get provider_oauth_code_required => '먼저 리디렉션 URL 또는 인증 코드를 붙여 넣으세요.';

  @override
  String get provider_oauth_done => '완료';

  @override
  String provider_oauth_computer_required(String command) {
    return '이 공급자는 컴퓨터에서 해당 CLI가 필요합니다: $command';
  }

  @override
  String get provider_oauth_qwen_discontinued =>
      'Qwen 레거시 CLI OAuth 로그인은 중단되었습니다. 이 휴대폰에서 클라우드 공급자 → API 키에 Qwen API 키를 추가한 다음 Qwen 모델을 선택하세요.';

  @override
  String provider_oauth_qwen_discontinued_desktop(String device) {
    return 'Qwen 레거시 CLI OAuth 로그인은 중단되었습니다. 이 $device에서 클라우드 공급자 → API 키에 Qwen API 키를 추가한 다음 Qwen 모델을 선택하세요.';
  }

  @override
  String get provider_oauth_claude_code_required =>
      '이 카드는 컴퓨터의 Claude Code CLI가 필요합니다. 해당 컴퓨터에서 claude setup-token을 실행해 자격 증명을 만드세요. 휴대폰 브라우저로 로그인하려면 대신 Anthropic Account를 사용하세요.';

  @override
  String get provider_oauth_defaults_notice =>
      'Nous 무료 계정 교체를 비롯한 일부 호스트 절차는 호스트 기본값을 변경할 수 있습니다. 로그인 후 호스트 설정을 확인하세요.';

  @override
  String get provider_oauth_transport_init_failed =>
      '선택한 보안 대시보드 연결을 초기화할 수 없습니다. TLS ID와 연결 설정을 확인하세요.';

  @override
  String get provider_oauth_https_required =>
      '제공업체 로그인에는 Hermes 대시보드에 대한 HTTPS 연결이 필요합니다.';

  @override
  String get provider_oauth_auth_required =>
      '로그인하기 전에 대시보드 비밀번호 인증 또는 신뢰할 수 있는 프록시를 설정하세요.';

  @override
  String get provider_oauth_catalog_failed =>
      '이 호스트에서는 제공업체 로그인을 사용할 수 없습니다. 대시보드 인증을 확인하고 제공업체 OAuth를 지원하지 않는 경우 호스트를 업데이트하세요.';

  @override
  String get provider_oauth_expired => '로그인이 만료되었습니다. 다시 시작하세요.';

  @override
  String get provider_oauth_start_failed =>
      '보안 제공업체 로그인을 시작할 수 없습니다. 다시 시도하세요.';

  @override
  String get provider_oauth_denied => '로그인이 거부되었습니다. 다시 시작하세요.';

  @override
  String get provider_oauth_cancelled => '로그인이 취소되었습니다.';

  @override
  String get provider_oauth_host_failed => '호스트가 로그인을 완료하지 못했습니다. 다시 시작하세요.';

  @override
  String get provider_oauth_poll_failed => '로그인 상태를 확인할 수 없습니다. 다시 시작하세요.';

  @override
  String provider_oauth_cancellation_unconfirmed(String message) {
    return '$message 취소를 확인할 수 없습니다. 호스트 세션은 만료될 때까지 계속될 수 있습니다.';
  }

  @override
  String get provider_oauth_browser_failed =>
      '외부 브라우저를 열 수 없습니다. 다시 시도하거나 로그인을 취소하세요.';

  @override
  String get provider_oauth_retry => '다시 시도';

  @override
  String provider_oauth_complete(String provider) {
    return '$provider 로그인 완료';
  }

  @override
  String get provider_oauth_code_instruction => '제공업체 페이지에 다음 임시 코드를 입력하세요:';

  @override
  String get provider_oauth_waiting => '승인을 기다리는 중입니다. 이 세션은 자동으로 만료됩니다.';

  @override
  String get provider_oauth_open_browser => '브라우저에서 제공업체 열기';

  @override
  String get provider_oauth_cancel => '로그인 취소';

  @override
  String get provider_oauth_signed_out => '호스트에 로그인되지 않음';

  @override
  String get provider_oauth_sign_in_again => '다시 로그인';

  @override
  String get provider_oauth_sign_in => '로그인';

  @override
  String get provider_oauth_cli_required =>
      'Hermes 호스트에서 제공업체 CLI를 사용하여 로그인하세요. 이 호스트는 이 제공업체의 앱 내 로그인을 지원하지 않습니다.';

  @override
  String get provider_oauth_checking_account => '승인을 받았습니다. 호스트 계정 확인 중…';

  @override
  String get provider_oauth_verification_unavailable =>
      '승인을 받았지만 계정을 검증할 수 없습니다. 사용량을 열어 계정 사용량을 새로고침하세요.';

  @override
  String provider_oauth_verified_account(String email) {
    return 'Hermes 호스트에 $email 계정으로 로그인했습니다. 사용량을 열어 계정 사용량을 새로고침하세요.';
  }

  @override
  String get provider_oauth_credentials_unverified =>
      '호스트에서 인증 정보를 사용할 수 있다고 보고했지만 계정 신원은 검증되지 않았습니다.';

  @override
  String get provider_oauth_account_status_unknown => '호스트 계정 상태를 확인할 수 없습니다.';

  @override
  String get app_language => '앱 언어';

  @override
  String get app_language_system => '휴대전화와 동일';

  @override
  String get auto_archives_after_72_hours => '72시간 후 자동 보관';

  @override
  String get automation => '자동화';

  @override
  String get voice_recording_start => '음성 메시지 녹음';

  @override
  String get voice_recording_pause => '녹음 일시 정지';

  @override
  String get voice_recording_preview => '녹음 재생';

  @override
  String get voice_recording_resume => '녹음 계속하기';

  @override
  String get voice_recording_send => '음성 메시지 보내기';

  @override
  String get voice_recording_discard => '녹음 폐기';

  @override
  String get voice_recording_processing => '음성 메시지 준비 중…';

  @override
  String voice_recording_elapsed(String time) {
    return '녹음 중 $time';
  }

  @override
  String voice_recording_draft(String time) {
    return '음성 메시지 $time';
  }

  @override
  String get voice_recording_permission => '음성 메시지를 녹음하려면 마이크 접근을 허용하세요.';

  @override
  String get voice_recording_limit => '녹음이 최대 길이인 10분에 도달했습니다.';

  @override
  String get voice_recording_empty => '녹음된 소리가 없습니다. 다시 시도하세요.';

  @override
  String get voice_recording_failed =>
      '녹음을 처리할 수 없습니다. 저장된 녹음 조각은 모두 보관되어 있습니다.';

  @override
  String get voice_recording_unconfirmed =>
      '전달 여부가 확인되지 않았습니다. 녹음은 저장되어 있습니다. 다시 시도하기 전에 채팅을 확인하세요.';

  @override
  String get voice_recording_submit_failed =>
      '음성 메시지를 보낼 수 없습니다. 녹음은 저장되어 있습니다. 연결, 대시보드 접근 및 서버의 음성 텍스트 변환 설정을 확인하세요.';

  @override
  String get voice_recording_pause_playback => '재생 일시 정지';

  @override
  String get projects_root_title => '서버의 프로젝트 폴더';

  @override
  String get projects_root_more_subtitle => '서버에서 새 프로젝트 폴더가 생성되는 위치';

  @override
  String get projects_root_description =>
      '이 휴대폰에서 만든 프로젝트의 폴더가 여기에 생성됩니다. Hermes가 직접 사용하는 폴더로 지정하면 휴대폰과 서버가 같은 프로젝트를 공유합니다.';

  @override
  String projects_root_description_desktop(String device) {
    return '이 $device에서 만든 프로젝트의 폴더가 여기에 생성됩니다. Hermes가 직접 사용하는 폴더로 지정하면 이 $device 및 서버가 같은 프로젝트를 공유합니다.';
  }

  @override
  String get projects_root_label => '프로젝트 루트 경로';

  @override
  String projects_root_default_hint(String path) {
    return '서버 기본값: $path';
  }

  @override
  String get projects_root_locked_title => '서버에서 설정됨';

  @override
  String get projects_root_locked_explanation =>
      '이 서버는 파일 접근을 하나의 루트로 제한하므로 앱에서 프로젝트 폴더를 변경할 수 없습니다.';

  @override
  String get projects_root_saved => '프로젝트 폴더를 저장했습니다.';

  @override
  String get projects_root_reset => '서버 기본값 사용';

  @override
  String get projects_root_invalid_empty => '폴더 경로를 입력하세요.';

  @override
  String get projects_root_invalid_absolute => '슬래시로 시작하는 절대 경로를 입력하세요.';

  @override
  String get projects_root_invalid_segments => '경로에서 점 세그먼트와 제어 문자를 제거하세요.';

  @override
  String get projects_root_unsupported =>
      '이 연결에서는 지원되지 않습니다. 서버의 프로젝트 폴더를 읽거나 변경하려면 대시보드에 접근할 수 있는 Desktop Gateway 연결이 필요합니다.';

  @override
  String get projects_root_unavailable =>
      '서버의 프로젝트 폴더를 읽을 수 없습니다. 대시보드 연결을 확인한 후 다시 시도하세요.';

  @override
  String get adopt_folder_action => '기존 폴더 추가';

  @override
  String adopt_folder_description(String root) {
    return '$root 아래에 있으며 아직 프로젝트로 등록되지 않은 폴더입니다.';
  }

  @override
  String adopt_folder_registered(String name) {
    return '이미 프로젝트입니다: $name';
  }

  @override
  String get adopt_folder_none => '이 경로 아래의 모든 폴더가 이미 프로젝트입니다.';

  @override
  String get adopt_folder_unsupported =>
      '이 연결에서는 서버 폴더를 나열할 수 없습니다. 대신 기존 폴더의 절대 경로를 입력하세요.';

  @override
  String adopt_folder_failed(String error) {
    return '서버 폴더를 나열할 수 없습니다: $error';
  }

  @override
  String get adopt_folder_manual_label => '기존 폴더 경로';

  @override
  String get adopt_folder_name_label => '프로젝트 이름';

  @override
  String get adopt_folder_add => '프로젝트로 추가';

  @override
  String adopt_folder_added(String name, String path) {
    return '$name이(가) 이제 $path을(를) 사용합니다';
  }

  @override
  String adopt_folder_error(String error) {
    return '폴더를 추가할 수 없습니다: $error';
  }

  @override
  String adopt_folder_folderless(String name) {
    return '$name이(가) 생성되었지만 폴더가 연결되지 않았습니다. 서버의 Hermes에서 폴더를 연결하세요.';
  }

  @override
  String get slash_commands => 'Slash commands';

  @override
  String get slash_commands_loading => 'Loading commands…';

  @override
  String get slash_commands_empty => 'No matching commands';

  @override
  String slash_command_info_alias(String alias, String command) {
    return '$alias은(는) $command의 별칭입니다';
  }

  @override
  String get slash_command_info_no_description => '설명이 없습니다.';

  @override
  String get slash_command_info_arguments_options => '정해진 옵션 중 하나를 받습니다.';

  @override
  String get slash_command_info_arguments_text => '명령 뒤에 텍스트를 받습니다.';

  @override
  String get slash_command_info_arguments_mixed => '명령 뒤에 옵션이나 텍스트를 받습니다.';

  @override
  String get slash_command_output => 'Command output';

  @override
  String get slash_command_no_output => 'The command completed with no output.';

  @override
  String get slash_command_delivery_unknown =>
      'The command was sent but its reply never arrived. It may still be running on the gateway, so your draft was kept. Check the gateway before retrying.';

  @override
  String get slash_command_failed => 'The command could not be run.';

  @override
  String get slash_command_unsupported => '이 명령은 이 서버에서 사용할 수 없습니다.';

  @override
  String get slash_sessions_inline => '세션 목록을 열어 채팅을 선택하세요. 초안은 보관되었습니다.';

  @override
  String get composer_snippets => '프롬프트 스니펫';

  @override
  String get composer_snippets_description => '입력란에 넣을 시작 프롬프트를 선택하세요.';

  @override
  String get composer_snippet_review => '코드 검토';

  @override
  String get composer_snippet_review_body =>
      '현재 변경 사항에 회귀 오류, 놓친 경계 사례 및 누락된 테스트가 있는지 점검합니다.';

  @override
  String get composer_snippet_review_text =>
      '버그, 회귀 오류 및 누락된 테스트가 있는지 검토해 주세요.';

  @override
  String get composer_snippet_plan => '구현 계획';

  @override
  String get composer_snippet_plan_body =>
      '변경 범위를 집중시키도록 코드를 수정하기 전에 접근 방식을 정리합니다.';

  @override
  String get composer_snippet_plan_text => '코드를 변경하기 전에 간결한 구현 계획을 세워 주세요.';

  @override
  String get composer_snippet_explain => '설명 요청';

  @override
  String get composer_snippet_explain_body =>
      '선택한 코드가 어떻게 동작하는지 차례로 설명하고 핵심 파일을 알려 줍니다.';

  @override
  String get composer_snippet_explain_text =>
      '이것이 어떻게 동작하는지 설명하고 핵심 파일을 알려 주세요.';

  @override
  String get composer_status => '상태';

  @override
  String get composer_status_context => '컨텍스트';

  @override
  String get composer_status_cache => '캐시 적중';

  @override
  String get composer_status_throughput => '초당 출력 토큰';

  @override
  String get composer_status_running => '실행 중';

  @override
  String get composer_status_session => '세션';

  @override
  String get composer_status_not_reported => '보고되지 않음';

  @override
  String get composer_status_empty => '컨텍스트 세부 내역이 보고되지 않았습니다.';

  @override
  String get composer_status_loading => '컨텍스트 세부 내역 불러오는 중';

  @override
  String get composer_status_reset => '상태 표시줄 초기화';

  @override
  String get composer_resume_title => '채팅 재개';

  @override
  String get composer_resume_search => '제목 및 ID 검색';

  @override
  String get composer_resume_empty => '일치하는 채팅이 없습니다.';

  @override
  String get composer_resume_unavailable => '이 창에는 검색할 채팅 목록이 없습니다.';

  @override
  String get composer_failure_retry => '다시 시도';

  @override
  String composer_failure_retry_at(String time) {
    return '$time에 다시 시도';
  }

  @override
  String get composer_failure_compress => '압축';

  @override
  String get composer_failure_switch_model => '모델 전환';

  @override
  String composer_failure_switch_to(String model) {
    return '$model(으)로 전환';
  }

  @override
  String get composer_failure_new_chat => '새 채팅';

  @override
  String get composer_failure_edit => '메시지 편집';

  @override
  String get composer_failure_details => '세부 정보';

  @override
  String get composer_failure_hide_details => '세부 정보 숨기기';

  @override
  String get composer_failure_copy => '진단 정보 복사';

  @override
  String get composer_failure_account =>
      '다른 해결 방법은 게이트웨이 계정에서 조치하는 것입니다. 이 채팅에서는 처리할 수 없습니다.';

  @override
  String get composer_failure_account_only =>
      '게이트웨이 계정에서 해결해야 합니다. 이 채팅에서는 처리할 수 없습니다.';

  @override
  String get composer_failure_confirm_compress =>
      '이 채팅을 압축할까요? 게이트웨이가 대화 기록을 줄입니다.';

  @override
  String composer_failure_confirm_model(String model) {
    return '이 채팅을 $model(으)로 전환할까요?';
  }

  @override
  String get composer_drop_attach => '놓아서 첨부';

  @override
  String get composer_drop_folder_unsupported => '폴더는 첨부할 수 없습니다. 대신 파일을 놓으세요.';

  @override
  String get composer_drop_reference => '놓아서 참조 추가';

  @override
  String get composer_reference_copy => '참조 복사';

  @override
  String get composer_reference_remove => '참조 제거';

  @override
  String get composer_btw_usage =>
      '사용법: /btw <question> — 이 대화를 중단하지 않고 대화의 스냅샷을 바탕으로 답합니다.';

  @override
  String get composer_background_usage =>
      '사용법: /background <prompt> — 작업을 별도로 실행하고 결과를 여기로 돌려줍니다.';

  @override
  String get composer_handoff_usage =>
      '사용법: /handoff <platform> — 이 채팅을 해당 메시징 플랫폼으로 넘깁니다.';

  @override
  String get composer_command_needs_session => '이 명령에는 열려 있는 채팅이 필요합니다.';

  @override
  String get composer_retry_not_found =>
      '이 턴은 저장된 기록에 없어 다시 시도로 대체할 수 없습니다. 아무것도 재전송되지 않았습니다. 다시 시도하려면 메시지를 편집하여 보내세요.';

  @override
  String get composer_retry_unavailable =>
      '이 연결에서는 다시 시도로 턴을 대체할 수 없어 아무것도 재전송되지 않았습니다. 다시 시도하려면 메시지를 편집하여 보내세요.';

  @override
  String get composer_failure_switch_no_retry =>
      '전환하면 모델만 바뀝니다. 이 연결에서는 실패한 턴을 다시 실행할 수 없습니다. 전환한 뒤 다시 보내세요.';

  @override
  String get composer_command_needs_gateway_session =>
      '이 채팅에는 아직 게이트웨이 세션이 없습니다. 먼저 메시지를 보낸 다음 명령을 다시 실행하세요.';

  @override
  String get composer_side_question => 'btw — 대화 스냅샷을 바탕으로 답변 중';

  @override
  String composer_side_question_id(String id) {
    return 'btw $id — 대화 스냅샷을 바탕으로 답변 중';
  }

  @override
  String get composer_background_started =>
      '백그라운드 작업이 시작되었습니다. 채팅을 계속할 수 있습니다. 결과가 여기에 표시됩니다.';

  @override
  String composer_background_started_id(String id) {
    return '백그라운드 작업 $id이(가) 시작되었습니다. 채팅을 계속할 수 있습니다. 결과가 여기에 표시됩니다.';
  }

  @override
  String composer_handoff_requested(String platform) {
    return '$platform(으)로 넘기기를 요청했습니다.';
  }

  @override
  String composer_handoff_done(String platform) {
    return '이 채팅을 $platform(으)로 넘겼습니다.';
  }

  @override
  String get composer_handoff_failed => '넘기기에 실패했습니다.';

  @override
  String get composer_handoff_timeout =>
      '넘기기가 완료되지 않았습니다. 게이트웨이에서 아직 실행 중일 수 있습니다.';

  @override
  String get composer_compress_done => '이 채팅을 압축했습니다.';

  @override
  String get composer_file_missing => '해당 파일이 이 기기에 없습니다.';

  @override
  String get composer_attach_busy => '이 응답이 완료되면 첨부 파일을 추가할 수 있습니다.';

  @override
  String get nextgen_toggle => 'NextGen 인터페이스';

  @override
  String get nextgen_toggle_subtitle =>
      '한 번의 로그인, 실시간 채팅, 네트워크 검색을 갖춘 새로운 디자인입니다. 게이트웨이와 채팅은 이 인터페이스와 공유됩니다.';

  @override
  String get nextgen_single_login => '하나의 로그인으로 연결';

  @override
  String get nextgen_single_login_subtitle =>
      '대시보드 주소와 한 번의 로그인만으로 게이트웨이를 추가합니다.';

  @override
  String get ng_allow_this_command => '이 명령을 허용할까요?';

  @override
  String ng_hermes_wants_to_run_this_with(Object tool) {
    return 'Hermes가 $tool로 실행하려고 합니다.';
  }

  @override
  String get ng_hermes_wants_to_run_this => 'Hermes가 실행하려고 합니다.';

  @override
  String get ng_hermes_has_a_question => 'Hermes가 질문이 있습니다';

  @override
  String get ng_hermes_has_questions => 'Hermes가 질문이 있습니다';

  @override
  String get ng_password_for_sudo => 'sudo 비밀번호';

  @override
  String get ng_hermes_needs_your_sudo_password_to =>
      '이 명령을 실행하려면 sudo 비밀번호가 필요합니다.';

  @override
  String get ng_a_secret_value => '비밀 값';

  @override
  String ng_value_for(Object variable) {
    return '$variable 값';
  }

  @override
  String get ng_your_password_manager => '비밀번호 관리자';

  @override
  String ng_unlock(Object name) {
    return '$name 잠금 해제';
  }

  @override
  String ng_hermes_needs_unlocked_to_sign_in(Object name) {
    return '대신 로그인하려면 $name의 잠금을 해제해야 합니다.';
  }

  @override
  String get ng_sign_in_code => '로그인 코드';

  @override
  String get ng_enter_the_sign_in_code => '로그인 코드를 입력하세요.';

  @override
  String ng_enter_the_sign_in_code_for(Object site) {
    return '$site의 로그인 코드를 입력하세요.';
  }

  @override
  String get ng_save_a_login => '로그인 정보를 저장할까요?';

  @override
  String ng_save_your_login(Object site) {
    return '$site 로그인 정보를 저장할까요?';
  }

  @override
  String ng_couldn_t_load_this_chat(Object error) {
    return '이 채팅을 불러오지 못했습니다: $error';
  }

  @override
  String ng_live_updates_are_unavailable(Object error) {
    return '실시간 업데이트를 사용할 수 없습니다: $error';
  }

  @override
  String ng_preparing(Object name) {
    return '$name 준비 중…';
  }

  @override
  String get ng_the_turn_failed => '응답 생성에 실패했습니다.';

  @override
  String get ng_turn_changed => '해당 응답이 이미 끝났거나 새 응답이 시작되었습니다';

  @override
  String get ng_steer_rejected => '진행 중인 응답이 받아들이지 않았습니다';

  @override
  String get ng_turn_not_known_yet => '진행 중인 응답을 아직 확인할 수 없습니다. 잠시 후 다시 시도하세요';

  @override
  String ng_couldn_t_stop(Object error) {
    return '중지하지 못했습니다: $error';
  }

  @override
  String get ng_server_access => '서버 액세스';

  @override
  String get ng_sign_in => '로그인';

  @override
  String get ng_live_connection => '실시간 연결';

  @override
  String get ng_check_that_tailscale_is_on_on =>
      '이 휴대폰과 서버에서 Tailscale이 켜져 있는지 확인하세요.';

  @override
  String ng_check_that_tailscale_is_on_on_desktop(String device) {
    return '이 $device 및 서버에서 Tailscale이 켜져 있는지 확인하세요.';
  }

  @override
  String get ng_check_the_address_and_that_the =>
      '주소가 올바른지, 프록시가 대시보드로 연결되도록 설정되어 있는지 확인하세요.';

  @override
  String get ng_use_the_same_network_as_the =>
      '서버와 같은 네트워크를 사용하고, 다른 기기에서 접속할 수 있도록 대시보드를 --host 0.0.0.0으로 실행하세요.';

  @override
  String get ng_check_the_address_vpn_or_tailscale =>
      '주소, VPN 또는 Tailscale 연결을 확인하세요.';

  @override
  String get ng_misc_tailnet_not_running =>
      '이 연결의 내장 Tailscale이 실행 중이 아니어서 Ares가 일반 네트워크를 시도하지 않았습니다. 설정 → 연결에서 다시 시작하세요.';

  @override
  String get ng_not_checked_yet => '아직 확인하지 않았습니다.';

  @override
  String get ng_checking => '확인 중…';

  @override
  String ng_hermes_answers_at(Object version, Object address) {
    return 'Hermes $version가 $address에서 응답합니다.';
  }

  @override
  String get ng_something_answered_but_not_a_hermes =>
      '응답은 있지만 Hermes 대시보드가 아닙니다.';

  @override
  String ng_something_answered_http_but_not_a(Object status) {
    return '응답은 있지만 Hermes 대시보드가 아닙니다(HTTP $status).';
  }

  @override
  String get ng_use_the_dashboard_s_address_and =>
      'API 서버 주소가 아닌 대시보드 주소와 포트를 사용하세요(기본값 9119).';

  @override
  String get ng_cloudflare_access_turned_the_service_token =>
      'Cloudflare Access에서 서비스 토큰을 거부했습니다.';

  @override
  String get ng_cloudflare_access_is_in_front_of =>
      '이 주소 앞에 Cloudflare Access가 있습니다.';

  @override
  String get ng_check_the_service_token_and_its =>
      '서비스 토큰과 Service Auth 정책을 확인하세요.';

  @override
  String get ng_add_a_cloudflare_access_service_token =>
      '이 주소에 Cloudflare Access 서비스 토큰을 추가하세요.';

  @override
  String get ng_the_server_asks_for_a_client => '서버에서 클라이언트 인증서를 요청합니다.';

  @override
  String get ng_pick_the_client_certificate_for_this =>
      '이 게이트웨이에 사용할 클라이언트 인증서를 선택한 다음 다시 테스트하세요.';

  @override
  String get ng_needs_server_access_first => '먼저 서버에 연결해야 합니다.';

  @override
  String get ng_needs_a_sign_in_first => '먼저 로그인해야 합니다.';

  @override
  String ng_signed_in_as(Object name) {
    return '$name(으)로 로그인했습니다.';
  }

  @override
  String get ng_this_dashboard_doesn_t_need_a => '이 대시보드에는 로그인이 필요하지 않습니다.';

  @override
  String get ng_the_saved_sign_in_has_expired => '저장된 로그인 정보가 만료되었습니다.';

  @override
  String get ng_sign_in_again => '다시 로그인하세요.';

  @override
  String get ng_too_many_sign_in_attempts => '로그인 시도가 너무 많습니다.';

  @override
  String get ng_wait_a_minute_then_check_again => '잠시 기다린 후 다시 확인하세요.';

  @override
  String ng_the_gateway_answered(Object message) {
    return '게이트웨이 응답: $message.';
  }

  @override
  String get ng_sign_in_again_or_update_hermes => '다시 로그인하거나 Hermes를 업데이트하세요.';

  @override
  String ng_couldn_t_check_the_sign_in(Object error) {
    return '로그인 상태를 확인하지 못했습니다: $error';
  }

  @override
  String ng_the_gateway_wouldn_t_issue_a(Object message) {
    return '게이트웨이에서 채팅 티켓을 발급하지 않았습니다($message).';
  }

  @override
  String get ng_the_chat_connection_opened_and_the =>
      '채팅 연결이 열렸고 게이트웨이가 준비되었다고 알렸습니다.';

  @override
  String get ng_the_gateway_never_said_it_was => '게이트웨이에서 준비되었다는 응답이 없습니다.';

  @override
  String get ng_check_that_the_agent_is_running => '서버에서 에이전트가 실행 중인지 확인하세요.';

  @override
  String get ng_the_gateway_refused_the_chat_connection =>
      '게이트웨이에서 채팅 연결을 거부했습니다(HTTP 403).';

  @override
  String get ng_this_dashboard_has_no_chat_endpoint =>
      '이 대시보드에는 채팅 엔드포인트(/api/ws)가 없습니다.';

  @override
  String ng_the_chat_connection_failed(Object detail) {
    return '채팅 연결에 실패했습니다: $detail';
  }

  @override
  String get ng_use_the_exact_address_the_dashboard =>
      '대시보드에 설정된 정확한 주소를 사용하세요.';

  @override
  String get ng_update_hermes => 'Hermes를 업데이트하세요.';

  @override
  String get ng_make_sure_the_proxy_allows_websocket =>
      '프록시에서 /api/ws의 WebSocket 업그레이드를 허용하는지 확인하세요.';

  @override
  String get ng_offline => '오프라인';

  @override
  String get ng_connecting => '연결 중…';

  @override
  String get ng_connected => '연결됨';

  @override
  String get ng_reconnecting => '다시 연결 중…';

  @override
  String get ng_signed_out => '로그아웃됨';

  @override
  String get ng_connection_failed => '연결 실패';

  @override
  String get ng_rate_limited_by_gateway => '게이트웨이에서 요청이 제한됨';

  @override
  String ng_couldn_t_open_the_chat_connection(Object message) {
    return '채팅 연결을 열 수 없습니다: $message';
  }

  @override
  String get ng_the_gateway_returned_no_websocket_ticket =>
      '게이트웨이가 WebSocket 티켓을 반환하지 않았습니다.';

  @override
  String get ng_connection_lost => '연결 끊김';

  @override
  String get ng_this_dashboard_has_no_chat_endpoint_2 =>
      '이 대시보드에 채팅 엔드포인트(/api/ws)가 없습니다. Hermes를 업데이트하세요.';

  @override
  String get ng_the_gateway_refused_the_chat_connection_2 =>
      '게이트웨이가 채팅 연결을 거부했습니다. 주소가 대시보드에 설정된 호스트와 일치하는지, 임베디드 채팅이 활성화되어 있는지 확인하세요.';

  @override
  String ng_the_gateway_refused(Object method) {
    return '게이트웨이가 $method 요청을 거부했습니다.';
  }

  @override
  String ng_couldn_t_read_your_saved_gateways(Object error) {
    return '저장된 게이트웨이를 읽을 수 없습니다: $error';
  }

  @override
  String get ng_applies_to_new_chats => '새 채팅부터 적용';

  @override
  String ng_couldn_t_change(Object label, Object error) {
    return '$label을(를) 변경할 수 없습니다: $error';
  }

  @override
  String get ng_capabilities => '기능';

  @override
  String get ng_skills => '스킬';

  @override
  String get ng_toolsets => '도구 모음';

  @override
  String get ng_search => '검색';

  @override
  String get ng_couldn_t_load => '불러오지 못했습니다';

  @override
  String get ng_try_again => '다시 시도';

  @override
  String get ng_no_skills => '스킬 없음';

  @override
  String get ng_no_toolsets => '도구 모음 없음';

  @override
  String get ng_no_mcp_servers => 'MCP 서버 없음';

  @override
  String get ng_that_file_is_too_large_to => '인증서 파일로 사용하기에는 너무 큽니다.';

  @override
  String ng_the_certificate_couldn_t_be_imported(Object error) {
    return '인증서를 가져오지 못했습니다: $error';
  }

  @override
  String get ng_now_pick_its_private_key => '이제 개인 키를 선택하세요.';

  @override
  String get ng_now_pick_its_certificate => '이제 인증서를 선택하세요.';

  @override
  String get ng_that_file_isn_t_a_certificate => '인증서 또는 개인 키 파일이 아닙니다.';

  @override
  String get ng_if_a_proxy_in_front_of =>
      '이 주소 앞의 프록시가 클라이언트 인증서를 요청하면, 테스트와 로그인, 채팅에서 인증서를 사용할 수 있도록 여기서 선택하세요.';

  @override
  String get ng_client_certificates_are_only_used_with =>
      '클라이언트 인증서는 https:// 주소에서만 사용됩니다.';

  @override
  String get ng_remove => '삭제';

  @override
  String get ng_certificate_password => '인증서 비밀번호';

  @override
  String get ng_importing => '가져오는 중…';

  @override
  String get ng_pick_certificate => '인증서 선택';

  @override
  String get ng_pick_a_different_certificate => '다른 인증서 선택';

  @override
  String get ng_accepts_p12_pfx_or_pem_certificate =>
      '.p12/.pfx 파일 또는 PEM 인증서와 키 파일을 지원합니다. 키는 이 앱의 비공개 저장소에 보관됩니다.';

  @override
  String get ng_photos => '사진';

  @override
  String get ng_camera => '카메라';

  @override
  String get ng_files => '파일';

  @override
  String ng_you_can_attach_up_to_files(Object count) {
    return '파일을 최대 $count개 첨부할 수 있습니다.';
  }

  @override
  String ng_couldn_t_read(Object name) {
    return '$name을(를) 읽을 수 없습니다.';
  }

  @override
  String ng_couldn_t_prepare_that_file(Object error) {
    return '파일을 준비할 수 없습니다: $error';
  }

  @override
  String get ng_hermes_is_still_working => 'Hermes가 아직 작업 중입니다';

  @override
  String get ng_steer => '지시';

  @override
  String get ng_adds_this_to_the_running_turn => '진행 중인 작업의 다음 단계에 추가합니다';

  @override
  String get ng_queue => '대기열';

  @override
  String get ng_sends_it_when_the_turn_finishes => '작업이 끝나면 전송합니다';

  @override
  String get ng_stop_and_send => '중단 후 보내기';

  @override
  String get ng_stops_the_turn_then_sends_this => '작업을 중단한 뒤 전송합니다';

  @override
  String ng_dictation_stopped(Object message) {
    return '받아쓰기가 중지되었습니다: $message';
  }

  @override
  String get ng_speech_recognition_isn_t_available => '음성 인식을 사용할 수 없습니다.';

  @override
  String get ng_working => '작업 중';

  @override
  String get ng_ready => '준비됨';

  @override
  String get ng_chats => '채팅';

  @override
  String get ng_new_chat => '새 채팅';

  @override
  String get ng_usage => '사용량';

  @override
  String get ng_rename_chat => '채팅 이름 변경';

  @override
  String ng_couldn_t_rename(Object error) {
    return '이름을 변경할 수 없습니다: $error';
  }

  @override
  String get ng_this_chat => '이 채팅';

  @override
  String get ng_input_tokens => '입력 토큰';

  @override
  String get ng_output_tokens => '출력 토큰';

  @override
  String get ng_reasoning_tokens => '추론 토큰';

  @override
  String get ng_cache_reads => '캐시 읽기';

  @override
  String get ng_api_calls => 'API 호출';

  @override
  String get ng_cost => '비용';

  @override
  String get ng_context => '컨텍스트';

  @override
  String get ng_your_sign_in_expired => '로그인이 만료됐어요.';

  @override
  String get ng_sign_in_2 => '로그인';

  @override
  String get ng_retry => '다시 시도';

  @override
  String get ng_project_home => '홈';

  @override
  String get ng_choose_project => '프로젝트 선택';

  @override
  String ng_project_cwd_fallback(String path) {
    return '프로젝트 폴더를 사용할 수 없어 이 채팅은 $path에서 실행됩니다.';
  }

  @override
  String get ng_project_create_uncertain =>
      '게이트웨이가 채팅을 만들었을 수 있지만 확인하지 못했습니다. 새 채팅을 시작하기 전에 채팅 목록을 확인하세요. 이 요청은 자동으로 재시도되지 않습니다.';

  @override
  String get ng_what_should_we_work_on => '무엇을 해볼까요?';

  @override
  String get ng_ask_hermes_anything_it_can_run =>
      'Hermes에 무엇이든 물어보세요. 도구를 실행하고, 웹을 탐색하고, 서버의 파일을 다룰 수 있어요.';

  @override
  String ng_working_2(Object frame) {
    return '작업 중 · $frame';
  }

  @override
  String get ng_default_model => '기본 모델';

  @override
  String get ng_listening => '듣는 중…';

  @override
  String get ng_steer_or_queue_a_message => '메시지를 지시하거나 대기열에 추가하세요';

  @override
  String get ng_message_hermes => 'Hermes에 메시지 보내기';

  @override
  String get ng_attach => '첨부';

  @override
  String get ng_stop_dictation => '받아쓰기 중지';

  @override
  String get ng_dictate => '받아쓰기';

  @override
  String get ng_stop => '중지';

  @override
  String get ng_send => '보내기';

  @override
  String ng_slash_command_alias(String alias, String command) {
    return '$alias은(는) $command의 별칭입니다';
  }

  @override
  String get ng_slash_command_no_description => '설명이 없습니다.';

  @override
  String get ng_slash_command_arguments_options => '정해진 옵션 중 하나를 받습니다.';

  @override
  String get ng_slash_command_arguments_text => '명령 뒤에 텍스트를 받습니다.';

  @override
  String get ng_slash_command_arguments_mixed => '명령 뒤에 옵션이나 텍스트를 받습니다.';

  @override
  String get ng_slash_command_sent_as_message =>
      'NextGen에서는 이 내용이 일반 메시지로 Hermes에 전송되며, 명령 자체는 실행되지 않습니다.';

  @override
  String get ng_slash_command_output => '명령 출력';

  @override
  String get ng_slash_command_running => '명령 실행 중…';

  @override
  String get ng_slash_command_done => '완료되었습니다.';

  @override
  String ng_slash_command_failed(Object error) {
    return '명령을 실행하지 못했습니다: $error';
  }

  @override
  String get ng_slash_command_refused => 'Hermes는 여기에서 이 명령을 실행할 수 없습니다.';

  @override
  String get ng_slash_command_delivery_unknown =>
      '명령을 보냈지만 응답이 오지 않았습니다. 게이트웨이에서 아직 실행 중일 수 있으므로 다시 보내지 않았고 초안은 그대로 두었습니다.';

  @override
  String get ng_slash_command_nothing_running => '실행 중인 작업이 없습니다.';

  @override
  String get ng_slash_discard => 'Hermes가 재시작될 때 손실된 턴을 버려 대기 중인 메시지를 계속 처리합니다';

  @override
  String get ng_slash_queue_usage => '/queue 뒤에 대기열에 추가할 메시지를 입력하세요.';

  @override
  String get ng_slash_discard_nothing => '버릴 손실된 턴이 없습니다.';

  @override
  String ng_slash_discard_done(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '손실된 턴 $count개를 다시 실행하지 않고 버렸습니다. 대기 중인 메시지를 계속할 수 있습니다.',
      one: '손실된 턴 1개를 다시 실행하지 않고 버렸습니다. 대기 중인 메시지를 계속할 수 있습니다.',
    );
    return '$_temp0';
  }

  @override
  String get ng_steered => '지시 반영됨';

  @override
  String get ng_copied => '복사됨';

  @override
  String ng_not_sent(Object reason) {
    return '전송되지 않음: $reason';
  }

  @override
  String get ng_thinking => '생각 중…';

  @override
  String get ng_thought => '생각';

  @override
  String ng_used(Object name) {
    return '$name 사용함';
  }

  @override
  String ng_used_tools(Object count) {
    return '도구 $count개 사용함';
  }

  @override
  String get ng_copy => '복사';

  @override
  String get ng_read_aloud => '소리 내어 읽기';

  @override
  String get ng_the_gateway_connection_dropped_try_again =>
      '게이트웨이 연결이 끊겼어요. 다시 시도해 주세요.';

  @override
  String get ng_allow_once => '한 번 허용';

  @override
  String get ng_allow_until_sandbox_off => '샌드박스가 꺼질 때까지';

  @override
  String get ng_folder_access => '폴더 접근';

  @override
  String get ng_folder_access_unspecified =>
      '게이트웨이가 읽기 전용인지 읽기 및 쓰기인지 알려 주지 않았습니다.';

  @override
  String get ng_folder_read_only => '읽기 전용';

  @override
  String get ng_folder_read_write => '읽기 및 쓰기';

  @override
  String get ng_website_access => '웹사이트 접근';

  @override
  String get ng_allow_for_this_chat => '이 채팅에서 허용';

  @override
  String get ng_always_allow => '항상 허용';

  @override
  String get ng_deny => '거부';

  @override
  String get ng_your_answer => '내 답변';

  @override
  String get ng_or_type_an_answer => '또는 답변 입력';

  @override
  String get ng_skip => '건너뛰기';

  @override
  String get ng_answer => '답변';

  @override
  String get ng_cancel => '취소';

  @override
  String get ng_username_or_email => '사용자 이름 또는 이메일';

  @override
  String get ng_password => '비밀번호';

  @override
  String get ng_not_now => '나중에';

  @override
  String get ng_save => '저장';

  @override
  String get ng_enter_both_the_client_id_and =>
      'Client ID와 Client Secret을 모두 입력하거나, 둘 다 입력하지 마세요.';

  @override
  String get ng_enter_your_username_and_password => '사용자 이름과 비밀번호를 입력하세요.';

  @override
  String ng_couldn_t_save_the_sign_in(Object error) {
    return '로그인 정보를 저장하지 못했어요: $error';
  }

  @override
  String get ng_wrong_username_or_password => '사용자 이름 또는 비밀번호가 올바르지 않아요.';

  @override
  String get ng_too_many_attempts_wait_a_moment =>
      '시도 횟수가 너무 많아요. 잠시 후 다시 시도하세요.';

  @override
  String get ng_welcome_to_hermes => 'Ares에 오신 것을 환영해요';

  @override
  String get ng_add_a_gateway => '게이트웨이 추가';

  @override
  String get ng_connect_to_your_hermes_agent_dashboard =>
      'Hermes Agent 대시보드에 연결하세요. 주소 하나와 로그인 한 번으로 채팅, 도구, 설정을 이용할 수 있어요. 로그인하기 전에는 아무것도 전송되지 않아요.';

  @override
  String get ng_connect_to_another_hermes_agent_dashboard =>
      '다른 Hermes Agent 대시보드에 연결하세요. 저장한 대시보드에는 계속 로그인된 상태로 유지돼요.';

  @override
  String get ng_dashboard_address => '대시보드 주소';

  @override
  String get ng_testing => '테스트 중…';

  @override
  String get ng_test => '테스트';

  @override
  String get ng_where_your_hermes_dashboard_runs_lan =>
      'Hermes 대시보드가 실행되는 주소예요. LAN, Tailscale 또는 HTTPS를 사용하세요.';

  @override
  String get ng_find_on_my_network => '내 네트워크에서 찾기';

  @override
  String get ng_which_address_do_i_use => '어떤 주소를 사용해야 하나요?';

  @override
  String get ng_behind_cloudflare_access => 'Cloudflare Access를 사용 중인가요?';

  @override
  String get ng_need_a_client_certificate => '클라이언트 인증서가 필요한가요?';

  @override
  String get ng_this_address_isn_t_private_and =>
      '이 주소는 비공개가 아니고 https://도 사용하지 않아 비밀번호와 채팅 내용이 암호화되지 않은 채 인터넷을 통해 전송돼요. https://, Tailscale 또는 자체 네트워크를 사용하세요.';

  @override
  String get ng_continue_to_sign_in => '로그인 계속하기';

  @override
  String get ng_use_the_classic_interface_instead => '대신 클래식 인터페이스 사용';

  @override
  String get ng_if_cloudflare_access_protects_this_address =>
      '이 주소가 Cloudflare Access로 보호되는 경우, Cloudflare Zero Trust에서 서비스 토큰(Access, Service credentials)을 만들고 Access 애플리케이션에 해당 토큰용 Service Auth 정책을 추가하세요.';

  @override
  String get ng_a_service_token_is_saved_for => '이 주소의 서비스 토큰이 저장되어 있어요';

  @override
  String get ng_forget => '삭제';

  @override
  String get ng_client_id => 'Client ID';

  @override
  String get ng_client_secret => 'Client Secret';

  @override
  String get ng_stored_encrypted_on_this_phone_and =>
      '이 휴대폰에 암호화되어 저장되며, 이 주소로만 전송돼요.';

  @override
  String ng_stored_encrypted_on_this_phone_and_desktop(String device) {
    return '이 $device에 암호화되어 저장되며, 이 주소로만 전송돼요.';
  }

  @override
  String get ng_hermes_is_reachable => 'Hermes에 연결할 수 있어요';

  @override
  String ng_hermes_is_reachable_2(Object version) {
    return 'Hermes $version에 연결할 수 있어요';
  }

  @override
  String get ng_sign_in_is_tested_next_then => '먼저 로그인 테스트를 진행한 다음 채팅합니다';

  @override
  String get ng_agent_gateway => '에이전트 게이트웨이';

  @override
  String get ng_running => '실행 중';

  @override
  String get ng_stopped => '중지됨';

  @override
  String get ng_username_password => '사용자 이름 및 비밀번호';

  @override
  String get ng_browser => '브라우저';

  @override
  String get ng_in_the_browser_sso => '브라우저에서 (SSO)';

  @override
  String get ng_profiles => '프로필';

  @override
  String get ng_this_dashboard_offers_neither_a_username =>
      '이 대시보드는 사용자 이름/비밀번호 로그인과 브라우저 로그인을 모두 지원하지 않습니다. Hermes를 업데이트하거나 서버에서 사용자 이름/비밀번호 로그인을 설정하세요.';

  @override
  String get ng_the_auth_gate_is_off_on =>
      '이 대시보드의 인증이 꺼져 있습니다. 대시보드에 접속할 수 있는 누구나 에이전트를 사용할 수 있습니다.';

  @override
  String get ng_couldn_t_reach_the_dashboard => '대시보드에 연결할 수 없습니다';

  @override
  String ng_check_the_address_and_port_9119(Object reason) {
    return '$reason\n\n주소와 포트를 확인하세요 (기본값: 9119). 대시보드가 아직 실행 중이 아니라면 서버에서 다음 명령을 실행하세요:\nhermes dashboard --host 0.0.0.0';
  }

  @override
  String get ng_that_isn_t_a_hermes_dashboard => 'Hermes 대시보드가 아닙니다';

  @override
  String get ng_something_answered_but_not_a_hermes_2 =>
      '응답은 있었지만 Hermes 대시보드가 아닙니다. API 서버 주소(포트 8642)가 아닌 대시보드 주소를 사용하세요.';

  @override
  String ng_something_answered_http_but_not_a_2(Object status) {
    return '응답은 있었지만 (HTTP $status) Hermes 대시보드가 아닙니다. API 서버 주소(포트 8642)가 아닌 대시보드 주소를 사용하세요.';
  }

  @override
  String get ng_cloudflare_access_stopped_the_request =>
      'Cloudflare Access가 요청을 차단했습니다';

  @override
  String ng_cloudflare_access_turned_down_the_service(Object status) {
    return 'Cloudflare Access에서 서비스 토큰을 거부했습니다 (HTTP $status). Client ID와 Secret, Service Auth 정책을 확인하세요.';
  }

  @override
  String get ng_add_a_cloudflare_access_service_token_2 =>
      '아래에 Cloudflare Access 서비스 토큰을 추가한 뒤 다시 테스트하세요.';

  @override
  String get ng_a_client_certificate_is_needed => '클라이언트 인증서가 필요합니다';

  @override
  String get ng_this_server_asks_for_a_client =>
      '이 서버는 통신 전에 클라이언트 인증서를 요구합니다. 아래에서 발급받은 인증서를 선택한 뒤 다시 테스트하세요.';

  @override
  String get ng_this_dashboard_doesn_t_ask_for => '이 대시보드는 로그인을 요구하지 않습니다.';

  @override
  String ng_use_the_dashboard_username_and_password(Object address) {
    return '$address에 설정된 대시보드 사용자 이름과 비밀번호를 사용하거나 브라우저에서 로그인하세요.';
  }

  @override
  String ng_use_the_dashboard_username_and_password_2(Object address) {
    return '$address에 설정된 대시보드 사용자 이름과 비밀번호를 사용하세요.';
  }

  @override
  String ng_sign_in_to_in_your_browser(Object address) {
    return '브라우저에서 $address에 접속해 대시보드 계정으로 로그인하세요.';
  }

  @override
  String ng_gateway(Object address) {
    return '게이트웨이 $address';
  }

  @override
  String get ng_profile => '프로필';

  @override
  String get ng_server_default => '서버 기본값';

  @override
  String get ng_continue => '계속';

  @override
  String get ng_username => '사용자 이름';

  @override
  String get ng_signing_in => '로그인 중…';

  @override
  String get ng_waiting_for_the_browser => '브라우저를 기다리는 중…';

  @override
  String get ng_sign_in_with_browser => '브라우저로 로그인';

  @override
  String get ng_sign_in_use_default_browser => '대신 기본 브라우저 사용';

  @override
  String get ng_finish_signing_in_on_the_page =>
      '열린 페이지에서 로그인을 완료하세요. 완료되면 Hermes가 자동으로 돌아옵니다.';

  @override
  String get ng_use_a_different_gateway => '다른 게이트웨이 사용';

  @override
  String get ng_same_wi_fi_or_local_network => '같은 Wi-Fi 또는 로컬 네트워크';

  @override
  String get ng_use_the_server_s_local_address =>
      '서버의 로컬 주소와 포트를 입력하세요. 예: 192.168.1.20:9119. 다른 기기에서 접속할 수 있도록 --host 0.0.0.0 옵션으로 대시보드를 시작하세요.';

  @override
  String get ng_tailscale => 'Tailscale';

  @override
  String get ng_turn_on_tailscale_on_this_phone =>
      '이 휴대폰에서 Tailscale을 켜고 서버의 Tailscale 주소를 사용하세요. 예: 100.64.0.1:9119 또는 .ts.net 이름. 집 밖에서도 사용할 수 있습니다.';

  @override
  String ng_turn_on_tailscale_on_this_phone_desktop(String device) {
    return '이 $device에서 Tailscale을 켜고 서버의 Tailscale 주소를 사용하세요. 예: 100.64.0.1:9119 또는 .ts.net 이름. 집 밖에서도 사용할 수 있습니다.';
  }

  @override
  String get ng_use_your_https_address_when_the =>
      '인증서가 있는 프록시 뒤에서 대시보드를 실행한다면 https:// 주소를 사용하세요. 프록시는 /api/ws의 WebSocket 업그레이드도 전달해야 합니다.';

  @override
  String get ng_start_the_dashboard_on_the_server => '서버에서 대시보드를 시작하세요:';

  @override
  String get ng_enter_a_port_from_1_to => '1~65535 사이의 포트를 입력하세요.';

  @override
  String get ng_looks_for_hermes_dashboards_on_port =>
      '이 Wi-Fi 네트워크에서 포트 9119의 Hermes 대시보드를 찾고, 저장된 컴퓨터도 확인합니다.';

  @override
  String ng_looks_for_hermes_dashboards_on_ports(Object port) {
    return '이 Wi-Fi 네트워크에서 포트 9119 및 $port의 Hermes 대시보드를 찾고, 저장된 컴퓨터도 확인합니다.';
  }

  @override
  String get ng_other_port_optional => '다른 포트 (선택사항)';

  @override
  String get ng_no_dashboards_answered_start_one_with =>
      '응답한 대시보드가 없습니다. hermes dashboard --host 0.0.0.0으로 시작하거나 주소를 입력하세요.';

  @override
  String get ng_using_tailscale_or_a_vpn_those =>
      'Tailscale 또는 VPN을 사용 중인가요? 해당 네트워크는 검색할 수 없습니다. 컴퓨터의 100.x 주소나 .ts.net 이름을 입력하세요.';

  @override
  String get ng_search_again => '다시 검색';

  @override
  String get ng_insights => '인사이트';

  @override
  String get ng_couldn_t_load_insights => '인사이트를 불러올 수 없습니다';

  @override
  String get ng_sessions => '세션';

  @override
  String get ng_tokens => '토큰';

  @override
  String get ng_est_cost => '예상 비용';

  @override
  String get ng_daily_tokens => '일일 토큰';

  @override
  String get ng_models => '모델';

  @override
  String get ng_tools => '도구';

  @override
  String get ng_hermes_is_waiting_for_you => 'Hermes가 기다리고 있습니다.';

  @override
  String get ng_hermes_replied => 'Hermes가 답변했습니다';

  @override
  String get ng_the_turn_finished => '응답이 완료되었습니다.';

  @override
  String get ng_off => '끔';

  @override
  String get ng_minimal => '최소';

  @override
  String get ng_low => '낮음';

  @override
  String get ng_medium => '보통';

  @override
  String get ng_high => '높음';

  @override
  String get ng_extra_high => '매우 높음';

  @override
  String get ng_max => '최대';

  @override
  String get ng_ultra => '울트라';

  @override
  String get ng_default => '기본값';

  @override
  String ng_couldn_t_switch_model(Object error) {
    return '모델을 전환할 수 없어요: $error';
  }

  @override
  String get ng_model => '모델';

  @override
  String get ng_thinking_2 => '생각 중';

  @override
  String get ng_wheel_providers_hint => 'Swipe sideways · Tap a provider';

  @override
  String get ng_wheel_models_hint => 'Swipe sideways · Tap a model to select';

  @override
  String get ng_highlight_replies => '답장이 있는 채팅 강조';

  @override
  String get ng_highlight_replies_hint =>
      '읽지 않은 답장과 업데이트를 강조합니다. 입력이나 승인 요청, 실행 중 표시는 계속 보입니다.';

  @override
  String get ng_render_typeset_maths => '수식 조판(LaTeX)';

  @override
  String get ng_render_typeset_maths_hint =>
      '답장의 \$…\$ 및 \$\$…\$\$를 서식 있는 수식으로 표시합니다. 끄면 원본을 그대로 표시합니다.';

  @override
  String get ng_render_session_links => '채팅에서 세션 링크 열기';

  @override
  String get ng_render_session_links_hint =>
      '답장의 @session: 멘션과 세션 링크를 탭할 수 있게 합니다. 이 게이트웨이와 프로필에서만 열립니다.';

  @override
  String ng_render_session_other_profile(String profile) {
    return '이 세션은 $profile 프로필에 있습니다. 열려면 해당 프로필로 전환하세요.';
  }

  @override
  String get ng_render_session_not_available =>
      '이 세션은 아직 사용할 수 없습니다. 아직 실행 중이면 끝난 뒤 다시 시도하세요.';

  @override
  String get ng_scroll_reply_start_title => '새 답장의 시작 부분을 화면에 유지';

  @override
  String get ng_scroll_reply_start_hint =>
      '답장이 들어오는 동안 첫 줄이 위쪽에 닿으면 따라가기를 멈춰 처음부터 읽을 수 있게 합니다. 끄면 답장 끝까지 따라갑니다.';

  @override
  String get ng_bubbles_title => '에이전트 버블';

  @override
  String get ng_bubbles_subtitle =>
      'Ares를 최소화하면 고정한 에이전트를 떠 있는 버블로 보여 줍니다. 버블을 탭하면 다른 앱 위에서 간단한 채팅이 열립니다.';

  @override
  String get ng_bubbles_none_pinned =>
      '아직 고정한 에이전트가 없습니다. 에이전트 메뉴에서 고정하면 버블로 표시됩니다.';

  @override
  String ng_bubbles_pinned_count(int count, int max) {
    return '고정한 버블 ($count/$max)';
  }

  @override
  String get ng_bubbles_android_allowed => 'Ares에 Android 버블이 허용되어 있습니다.';

  @override
  String get ng_bubbles_android_allow =>
      '고정한 에이전트가 다른 앱 위에 뜨도록 Android 알림 설정에서 버블을 허용하세요.';

  @override
  String get ng_bubbles_android_settings => '버블 설정';

  @override
  String get ng_bubbles_hide => '버블 숨기기';

  @override
  String get ng_bubbles_working => '작업 중…';

  @override
  String get ng_bubbles_open_in_ares => 'Ares에서 열기';

  @override
  String get ng_bubbles_collapse => '접기';

  @override
  String ng_bubbles_start_chat(String name) {
    return '$name와(과) 간단한 채팅 시작';
  }

  @override
  String ng_bubbles_message_hint(String name) {
    return '$name에게 메시지…';
  }

  @override
  String get ng_bubbles_send => '보내기';

  @override
  String get ng_bubbles_pin => '버블로 고정';

  @override
  String get ng_bubbles_unpin => '버블 고정 해제';

  @override
  String ng_bubbles_pin_limit(int max) {
    return '에이전트 버블은 최대 $max개까지 고정할 수 있습니다.';
  }

  @override
  String ng_bubbles_pinned_toast(String name) {
    return '$name을(를) 에이전트 버블에 고정했습니다';
  }

  @override
  String ng_bubbles_unpinned_toast(String name) {
    return '$name을(를) 에이전트 버블에서 해제했습니다';
  }

  @override
  String get ng_bubbles_not_connected => 'Hermes 게이트웨이에 연결되어 있지 않습니다.';

  @override
  String get ng_bubbles_turn_failed => '턴이 실패했습니다';

  @override
  String get ng_wheel_model_picker => 'Wheel model picker';

  @override
  String get ng_wheel_model_picker_summary =>
      'Spin through connected providers and their models. Turn off for the classic list.';

  @override
  String get ng_search_models => '모델 검색';

  @override
  String get ng_no_models_match => '이 필터와 일치하는 모델이 없습니다.';

  @override
  String get privacy_policy => '개인정보 처리방침';

  @override
  String get report_ai_output => 'AI 응답 신고';

  @override
  String ng_couldn_t_load_models(Object error) {
    return '모델을 불러올 수 없어요: $error';
  }

  @override
  String get ng_no_providers_are_set_up_on => '이 게이트웨이에 설정된 제공업체가 아직 없어요.';

  @override
  String get ng_starred => '즐겨찾기';

  @override
  String get ng_recent => '최근 항목';

  @override
  String get ng_more => '더 보기';

  @override
  String get ng_more_search => '더보기 검색';

  @override
  String get ng_more_search_empty => '일치하는 항목이 없습니다';

  @override
  String get ng_history_line => '기록 표시줄';

  @override
  String get ng_history_line_right => '오른쪽';

  @override
  String get ng_history_line_left => '왼쪽';

  @override
  String get ng_archived_chats => '보관된 채팅';

  @override
  String get ng_projects => '프로젝트';

  @override
  String get ng_chats_grouped_by_project_and_workspace => '프로젝트 및 워크스페이스별 채팅';

  @override
  String get ng_agent => '에이전트';

  @override
  String get ng_memory => '메모리';

  @override
  String get ng_what_hermes_remembers_about_you => 'Hermes가 기억하는 내용';

  @override
  String get ng_skills_library => '스킬 라이브러리';

  @override
  String get ng_browse_and_read_installed_skills => '설치된 스킬 둘러보기 및 읽기';

  @override
  String get ng_cron_editor => '크론 편집기';

  @override
  String get ng_edit_schedules_prompts_and_delivery => '일정, 프롬프트 및 전달 설정 편집';

  @override
  String get ng_config_file => '설정 파일';

  @override
  String get ng_edit_config_yaml_on_the_gateway => '게이트웨이의 config.yaml 편집';

  @override
  String get ng_models_and_providers => '모델 및 제공업체';

  @override
  String get ng_model_management => '모델 관리';

  @override
  String get ng_default_fallback_and_auxiliary_models => '기본, 대체 및 보조 모델';

  @override
  String get ng_provider_sign_in => '제공업체 로그인';

  @override
  String get ng_connect_provider_accounts_with_oauth => 'OAuth로 제공업체 계정 연결';

  @override
  String get ng_nous_portal => 'Nous Portal';

  @override
  String get ng_subscription_credits_and_usage => '구독, 크레딧 및 사용량';

  @override
  String get ng_interface => '인터페이스';

  @override
  String get ng_switch_to_the_classic_interface => '클래식 인터페이스로 전환';

  @override
  String get ng_turns_nextgen_off_you_can_turn =>
      'NextGen을 끕니다. 설정에서 다시 켤 수 있어요.';

  @override
  String get ng_restored => '복원됨';

  @override
  String get ng_archived => '보관됨';

  @override
  String get ng_couldn_t_load_archived_chats => '보관된 채팅을 불러올 수 없어요';

  @override
  String get ng_nothing_archived => '보관된 항목이 없어요';

  @override
  String get ng_restore => '복원';

  @override
  String get ng_saved_new_chats_use_it => '저장했어요. 새 채팅부터 적용돼요.';

  @override
  String ng_couldn_t_save(Object error) {
    return '저장할 수 없어요: $error';
  }

  @override
  String get ng_saving => '저장 중…';

  @override
  String ng_today(Object time) {
    return '오늘 $time';
  }

  @override
  String get ng_mon => '월';

  @override
  String get ng_tue => '화';

  @override
  String get ng_wed => '수';

  @override
  String get ng_thu => '목';

  @override
  String get ng_fri => '금';

  @override
  String get ng_sat => '토';

  @override
  String get ng_sun => '일';

  @override
  String get ng_scheduled => '예약됨';

  @override
  String get ng_new_job => '새 작업';

  @override
  String get ng_couldn_t_load_scheduled_jobs => '예약된 작업을 불러올 수 없어요';

  @override
  String get ng_nothing_scheduled => '예약된 작업이 없어요';

  @override
  String get ng_ask_hermes_to_do_something_on =>
      'Hermes에게 정기 작업을 요청하거나 여기서 작업을 추가하세요.';

  @override
  String get ng_active => '활성';

  @override
  String get ng_paused => '일시 정지됨';

  @override
  String ng_next(Object when) {
    return '다음 $when';
  }

  @override
  String ng_last(Object when) {
    return '마지막 $when';
  }

  @override
  String ng_last_2(Object when, Object result) {
    return '마지막 $when · $result';
  }

  @override
  String ng_job(Object id) {
    return '작업 $id';
  }

  @override
  String get ng_delete => '삭제';

  @override
  String get ng_delete_this_job => '이 작업을 삭제할까요?';

  @override
  String get ng_it_stops_running_past_runs_stay =>
      '작업 실행이 중지돼요. 이전 실행 기록은 채팅에 남아요.';

  @override
  String ng_next_run(Object when) {
    return '다음 실행 $when';
  }

  @override
  String ng_delivers_to(Object target) {
    return '$target에 전달';
  }

  @override
  String get ng_run_now => '지금 실행';

  @override
  String get ng_started => '시작됨';

  @override
  String get ng_pause => '일시중지';

  @override
  String get ng_resume => '재개';

  @override
  String get ng_resumed => '재개됨';

  @override
  String get ng_prompt => '프롬프트';

  @override
  String get ng_runs => '실행 기록';

  @override
  String get ng_no_runs_yet => '아직 실행 기록이 없습니다.';

  @override
  String get ng_enter_a_schedule_and_a_prompt => '일정과 프롬프트를 입력하세요.';

  @override
  String get ng_name_optional => '이름 (선택 사항)';

  @override
  String get ng_schedule => '일정';

  @override
  String get ng_every_1h_0_9_or_30m => 'every 1h, 0 9 * * *, or 30m';

  @override
  String get ng_create => '만들기';

  @override
  String get ng_unpin => '고정 해제';

  @override
  String get ng_pin => '고정';

  @override
  String get ng_rename => '이름 변경';

  @override
  String get ng_archive => '보관';

  @override
  String get ng_delete_this_chat => '이 채팅을 삭제할까요?';

  @override
  String get ng_it_is_removed_from_the_gateway => '모든 기기의 게이트웨이에서 삭제됩니다.';

  @override
  String get ng_search_chats => '채팅 검색';

  @override
  String get ng_pinned => '고정됨';

  @override
  String get ng_no_chats_match => '일치하는 채팅이 없습니다.';

  @override
  String get ng_no_chats_yet => '아직 채팅이 없습니다.';

  @override
  String get ng_nothing_is_running => '실행 중인 항목이 없습니다.';

  @override
  String get ng_nothing_is_waiting_on_you => '확인할 항목이 없습니다.';

  @override
  String get ng_settings => '설정';

  @override
  String get ng_all => '전체';

  @override
  String ng_needs_you(Object count) {
    return '확인 필요 · $count';
  }

  @override
  String get ng_needs_you_2 => '확인 필요';

  @override
  String get ng_gateways => '게이트웨이';

  @override
  String ng_classic_connection(Object address) {
    return '$address · 클래식 연결';
  }

  @override
  String get ng_gateway_2 => '게이트웨이';

  @override
  String get ng_signed_in => '로그인됨';

  @override
  String get ng_classic_connection_2 => '클래식 연결';

  @override
  String get ng_in_the_browser => '브라우저에서';

  @override
  String ng_in_the_browser_as(Object name) {
    return '브라우저에서 $name(으)로';
  }

  @override
  String get ng_not_required => '필요 없음';

  @override
  String get ng_test_connection => '연결 테스트';

  @override
  String get ng_sign_in_again_2 => '다시 로그인';

  @override
  String get ng_sign_out => '로그아웃';

  @override
  String get ng_saved_gateways => '저장된 게이트웨이';

  @override
  String get ng_in_use => '사용 중';

  @override
  String get ng_appearance => '모양';

  @override
  String get ng_theme => '테마';

  @override
  String get ng_system => '시스템';

  @override
  String get ng_light => '라이트';

  @override
  String get ng_dark => '다크';

  @override
  String get ng_accent => '강조색';

  @override
  String get ng_misc_accent_match_system => '시스템과 일치';

  @override
  String get ng_misc_accent_match_system_unavailable =>
      '여기서는 \'시스템과 일치\'를 사용할 수 없습니다. 이 기기는 시스템 색상을 제공하지 않으므로 기본 강조색을 사용합니다.';

  @override
  String get ng_pure_black => '순수 검정';

  @override
  String get ng_dark_theme_uses_true_black_oled =>
      '다크 테마에서 OLED용 완전한 검은색을 사용합니다.';

  @override
  String get ng_glow => '글로우';

  @override
  String get ng_soft_accent_light_behind_each_screen =>
      '화면 뒤에 은은한 강조색 조명을 표시합니다.';

  @override
  String get ng_the_new_interface_turn_off_to =>
      '새 인터페이스입니다. 끄면 클래식 인터페이스로 돌아갑니다. 게이트웨이와 채팅은 두 인터페이스에서 공유됩니다.';

  @override
  String get ng_more_settings => '추가 설정';

  @override
  String get ng_voice_notifications_language_backups_and_the =>
      '음성, 알림, 언어, 백업 및 게이트웨이 설정';

  @override
  String get ng_licences => '라이선스';

  @override
  String ng_sign_out_of(Object name) {
    return '$name에서 로그아웃할까요?';
  }

  @override
  String get ng_this_gateway_and_its_saved_sign =>
      '이 게이트웨이와 저장된 로그인 정보가 두 인터페이스 모두에서 이 휴대폰에서 삭제됩니다. 채팅은 게이트웨이에 남아 있습니다.';

  @override
  String ng_this_gateway_and_its_saved_sign_desktop(String device) {
    return '이 게이트웨이와 저장된 로그인 정보가 두 인터페이스 모두에서 이 $device에서 삭제됩니다. 채팅은 게이트웨이에 남아 있습니다.';
  }

  @override
  String get ng_password_or_browser => '비밀번호 또는 브라우저';

  @override
  String get ng_unsupported => '지원되지 않음';

  @override
  String get ng_background_task_finished => '백그라운드 작업 완료';

  @override
  String get ng_background_process_finished => '백그라운드 프로세스 완료';

  @override
  String get ng_system_message => '시스템 메시지';

  @override
  String get ng_summary => '요약';

  @override
  String get classic_interface_only => '클래식 인터페이스 전용';

  @override
  String get classic_only_settings_hint =>
      '클래식 인터페이스 전용으로 표시된 섹션은 클래식 화면과 채팅만 변경하며 NextGen에는 적용되지 않습니다. NextGen에는 설정에 별도의 화면 옵션이 있습니다.';

  @override
  String get attachment_preview_too_large =>
      '여기에서 미리보기에는 파일이 너무 큽니다. 저장 또는 공유를 누르면 휴대폰에 다운로드됩니다(최대 1GB).';

  @override
  String attachment_preview_too_large_desktop(String device) {
    return '여기에서 미리보기에는 파일이 너무 큽니다. 저장 또는 공유를 누르면 이 $device에 다운로드됩니다(최대 1GB).';
  }

  @override
  String get attachment_over_phone_limit =>
      '이 파일은 1GB를 초과하여 다운로드할 수 없습니다. 대시보드를 열어 다운로드하세요.';

  @override
  String attachment_downloading_percent(int percent) {
    return '다운로드 중… $percent%';
  }

  @override
  String attachment_downloading_mb(int megabytes) {
    return '다운로드 중… ${megabytes}MB';
  }

  @override
  String ng_attachment_too_large_for_gateway(String name) {
    return '$name 파일은 이 게이트웨이의 최대 용량인 12MB를 초과합니다. Hermes를 업데이트하면 최대 100MB의 파일을 전송할 수 있습니다.';
  }

  @override
  String ng_couldn_t_upload(String name) {
    return '$name 파일을 업로드할 수 없습니다.';
  }

  @override
  String ng_uploading_percent(int percent) {
    return '업로드 중… $percent%';
  }

  @override
  String get ng_show_tasks => '작업 표시';

  @override
  String get ng_hide_tasks => '작업 숨기기';

  @override
  String get ng_goal => '목표';

  @override
  String get ng_loop => '반복';

  @override
  String get ng_heartbeat => '하트비트';

  @override
  String get ng_goal_working => '진행 중';

  @override
  String get ng_goal_waiting => '대기 중';

  @override
  String get ng_goal_blocked => '차단됨';

  @override
  String get ng_goal_done => '완료';

  @override
  String ng_goal_turns_of(int used, int max) {
    return '$used/$max턴';
  }

  @override
  String ng_goal_turn(int used) {
    return '$used번째 턴';
  }

  @override
  String get ng_loop_held => '목표 진행 중 보류';

  @override
  String get ng_loop_finished => '완료됨';

  @override
  String get ng_loop_running => '실행 중';

  @override
  String ng_loop_runs_of(int fired, int times) {
    return '$fired/$times회 실행';
  }

  @override
  String ng_loop_runs(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count회 실행',
      one: '1회 실행',
    );
    return '$_temp0';
  }

  @override
  String ng_loop_next(String time) {
    return '다음 $time';
  }

  @override
  String get ng_loop_due_now => '지금 실행 예정';

  @override
  String ng_every_seconds(int seconds) {
    return '$seconds초마다';
  }

  @override
  String ng_every_minutes(int minutes) {
    return '$minutes분마다';
  }

  @override
  String ng_every_hours(int hours) {
    return '$hours시간마다';
  }

  @override
  String ng_every_hours_minutes(int hours, int minutes) {
    return '$hours시간 $minutes분마다';
  }

  @override
  String ng_heartbeat_fired(int count) {
    return '$count회 실행됨';
  }

  @override
  String ng_heartbeat_last_fired(String time) {
    return '마지막 실행 시각: $time';
  }

  @override
  String ng_wait_until(String time) {
    return '$time까지 대기 중';
  }

  @override
  String get ng_wait_resume => '재개 대기 중';

  @override
  String get ng_wait_other_chat => '다른 채팅 대기 중';

  @override
  String ng_wait_process(String pid) {
    return '프로세스 $pid 대기 중';
  }

  @override
  String get ng_control_open => '목표 및 자동화 열기';

  @override
  String get ng_control_title => '목표 및 자동화';

  @override
  String get ng_control_subtitle => '이 채팅이 이루려는 목표와 자동으로 실행되는 작업입니다.';

  @override
  String get ng_contract_outcome => '결과';

  @override
  String get ng_contract_verification => '검증';

  @override
  String get ng_contract_constraints => '제약 조건';

  @override
  String get ng_contract_boundaries => '경계';

  @override
  String get ng_contract_stop_when => '중단 조건';

  @override
  String get ng_subgoals => '하위 목표';

  @override
  String get ng_subgoal_add_placeholder => '하위 목표 추가';

  @override
  String get ng_add => '추가';

  @override
  String get ng_subgoal_remove => '하위 목표 삭제';

  @override
  String get ng_goal_checks => '검증 항목';

  @override
  String get ng_gate_not_run => '아직 실행되지 않음';

  @override
  String ng_gate_attempts(int attempts, int tries) {
    return '$attempts/$tries회 시도';
  }

  @override
  String ng_gate_exit(int code) {
    return '종료 코드 $code';
  }

  @override
  String get ng_resume_now => '지금 재개';

  @override
  String get ng_goal_clear => '목표 지우기';

  @override
  String get ng_goal_clear_title => '이 목표를 지울까요?';

  @override
  String get ng_goal_clear_message =>
      '에이전트가 이 목표를 향한 작업을 중단합니다. 하위 목표와 검증 항목도 함께 삭제됩니다.';

  @override
  String get ng_subgoal_remove_title => '이 하위 목표를 삭제할까요?';

  @override
  String ng_subgoal_remove_message(String text) {
    return '\"$text\" 항목이 목표에서 삭제됩니다.';
  }

  @override
  String get ng_subgoals_clear_title => '하위 목표를 모두 지울까요?';

  @override
  String get ng_subgoals_clear_message => '목표 제목은 유지되고 하위 목표만 모두 삭제됩니다.';

  @override
  String get ng_clear_all => '모두 지우기';

  @override
  String get ng_clear => '지우기';

  @override
  String get ng_dismiss => '닫기';

  @override
  String get ng_loop_stop_title => '이 반복을 중지할까요?';

  @override
  String get ng_heartbeat_clear_title => '이 하트비트를 지울까요?';

  @override
  String get ng_wont_fire_again => '다시 실행되지 않습니다.';

  @override
  String get ng_loop_self_paced => '자율 실행';

  @override
  String ng_loop_until(String condition) {
    return '종료 조건: $condition';
  }

  @override
  String get ng_loop_waits_for_goal => '목표 진행 중에는 대기합니다.';

  @override
  String get ng_loop_awaiting_reply => '에이전트의 답변을 기다리는 중입니다.';

  @override
  String ng_loop_stopped_reason(String reason) {
    return '중지됨: $reason';
  }

  @override
  String get ng_hide_subagents => '하위 에이전트 숨기기';

  @override
  String get ng_show_subagents => '하위 에이전트 표시';

  @override
  String get ng_subagent => '하위 에이전트';

  @override
  String get ng_subagent_queued => '대기 중';

  @override
  String get ng_subagent_starting => '시작 중…';

  @override
  String get ng_cards_subagent_status_unverified =>
      '완료 · 상태 미확인, 실시간 상태를 사용할 수 없음';

  @override
  String get ng_subagent_running => '실행 중';

  @override
  String get ng_subagent_done => '완료';

  @override
  String get ng_subagent_failed => '실패';

  @override
  String get ng_subagent_stopped => '중지됨';

  @override
  String get ng_subagent_stop => '하위 에이전트 중지';

  @override
  String ng_subagent_tools(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '도구 $count개',
      one: '도구 1개',
    );
    return '$_temp0';
  }

  @override
  String get ng_mark_as_read => '읽음으로 표시';

  @override
  String get ng_mark_as_unread => '읽지 않음으로 표시';

  @override
  String ng_chats_unread(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '채팅, 읽지 않은 대화 $count개',
      one: '채팅, 읽지 않은 대화 1개',
    );
    return '$_temp0';
  }

  @override
  String get ng_unread_finished => '완료됨, 읽지 않은 답변';

  @override
  String get ng_unread_updates => '실행 중, 읽지 않은 업데이트';

  @override
  String get ng_notifications => '알림';

  @override
  String get ng_notifications_hint => 'Ares가 백그라운드에 있을 때 응답과 요청을 알려줍니다';

  @override
  String get ng_notify_replies => '응답';

  @override
  String get ng_notify_replies_hint => '열려 있는 채팅에서 응답이 완료되거나 실패하면 알립니다';

  @override
  String get ng_notify_requests => '승인 및 질문';

  @override
  String get ng_notify_requests_hint =>
      '에이전트가 사용자의 응답을 기다리면 한 번 허용 또는 거부할 수 있도록 알립니다';

  @override
  String get ng_keep_running => '응답이 진행되는 동안 연결 유지';

  @override
  String get ng_keep_running_hint =>
      '응답이 완료될 때까지 백그라운드에서 연결을 유지하며 조용한 알림을 표시합니다';

  @override
  String get ng_misc_push_shortcut_title => 'Ares가 닫혀 있을 때 알림';

  @override
  String get ng_misc_push_shortcut_hint =>
      '위 스위치는 시작한 답장이 계속 진행되도록만 합니다. Ares를 닫은 뒤에도 알림을 받으려면 알림에서 서버 푸시를 설정하세요.';

  @override
  String get ng_battery_settings => '배터리 최적화';

  @override
  String get ng_battery_settings_hint =>
      '알림을 제때 받을 수 있도록 Ares가 백그라운드에서 실행되게 합니다';

  @override
  String get ng_send_test_notification => '테스트 알림 보내기';

  @override
  String get ng_test_notification_title => 'Ares 알림이 작동합니다';

  @override
  String get ng_test_notification_body => '응답과 요청이 이런 방식으로 표시됩니다.';

  @override
  String get ng_test_notification_sent => '테스트 알림을 보냈습니다';

  @override
  String get ng_notifications_blocked => '알림이 차단되어 있습니다. Android 설정에서 허용하세요.';

  @override
  String get ng_notifications_off_hint =>
      '알림이 꺼져 있어 Ares가 백그라운드에 있을 때 알림이 표시되지 않습니다.';

  @override
  String get ng_insights_building =>
      '보고서를 생성하고 있습니다. 처음 생성할 때는 기간이 길면 최대 1분까지 걸릴 수 있습니다.';

  @override
  String get ng_insights_timed_out =>
      '게이트웨이에서 보고서를 생성하는 데 시간이 너무 오래 걸렸습니다. 다시 시도하거나 더 짧은 기간을 선택하세요.';

  @override
  String get ng_dock_goal_active => '목표 진행 중';

  @override
  String get ng_dock_goal_paused => '목표 일시 중지';

  @override
  String get ng_dock_goal_waiting => '목표 대기 중';

  @override
  String get ng_dock_goal_blocked => '목표 차단됨';

  @override
  String get ng_dock_goal_done => '목표 완료';

  @override
  String ng_dock_turn_of(int used, int max) {
    return '턴 $used/$max';
  }

  @override
  String ng_dock_turn(int used) {
    return '턴 $used';
  }

  @override
  String ng_dock_subagents(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '하위 에이전트 $count개',
      one: '하위 에이전트 1개',
    );
    return '$_temp0';
  }

  @override
  String ng_dock_subagents_done(int count) {
    return '$count개 완료';
  }

  @override
  String ng_dock_tasks(int done, int total) {
    return '작업 $done/$total';
  }

  @override
  String ng_dock_previous_tasks(int done, int total) {
    return '이전 작업 $done/$total';
  }

  @override
  String get ng_dock_manage => '관리';

  @override
  String get ng_recent_notifications => '최근 알림';

  @override
  String get ng_recent_notifications_hint =>
      'Ares가 게시하려 한 내용과 Android에 표시되었는지 여부';

  @override
  String get ng_recent_notifications_empty =>
      '아직 없습니다. 답변, 질문 또는 실패로 알림이 발생하면 시도가 여기에 표시됩니다.';

  @override
  String get ng_notify_permission_granted => '권한 허용됨';

  @override
  String get ng_notify_permission_denied => '권한 거부됨';

  @override
  String get ng_notify_master_on => '알림 켜짐';

  @override
  String get ng_notify_master_off => '알림 꺼짐';

  @override
  String get ng_models_default => '기본 모델';

  @override
  String get ng_models_change => '변경';

  @override
  String get ng_models_custom_endpoint => '사용자 지정 엔드포인트를 사용합니다. 게이트웨이에서 변경하세요.';

  @override
  String get ng_models_context_window => '컨텍스트 창';

  @override
  String ng_models_token_count(String count) {
    return '$count 토큰';
  }

  @override
  String ng_models_context_override(String count) {
    return '게이트웨이에서 설정되었습니다. 자동 감지: $count 토큰.';
  }

  @override
  String get ng_models_max_output => '최대 출력';

  @override
  String get ng_models_input_price => '입력 요금';

  @override
  String get ng_models_output_price => '출력 요금';

  @override
  String get ng_models_cache_price => '캐시된 입력 요금';

  @override
  String ng_models_per_million(String price) {
    return '100만 토큰당 $price';
  }

  @override
  String ng_models_price_pair(String input, String output) {
    return '100만 토큰당 입력 $input · 출력 $output';
  }

  @override
  String get ng_models_free => '무료';

  @override
  String get ng_models_vision => '이미지 인식';

  @override
  String get ng_models_reasoning => '추론';

  @override
  String get ng_models_fast => '빠른 모드';

  @override
  String get ng_models_in_use => '사용 중';

  @override
  String ng_models_count(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '모델 $count개',
    );
    return '$_temp0';
  }

  @override
  String get ng_models_rate_limited => '사용량 제한됨';

  @override
  String get ng_models_plan_locked => '현재 요금제에서 사용 불가';

  @override
  String get ng_models_unsaved => '저장되지 않은 변경 사항';

  @override
  String get ng_models_discard => '되돌리기';

  @override
  String get ng_models_aux_hint => '보조 작업은 별도로 모델을 지정하지 않으면 기본 모델을 사용합니다.';

  @override
  String get ng_models_uses_default => '기본 모델 사용';

  @override
  String get ng_models_thinking_level => '사고 수준';

  @override
  String get ng_models_providers => '제공자';

  @override
  String get ng_models_saved => '저장했어요';

  @override
  String get ng_aux_vision => '비전';

  @override
  String get ng_aux_vision_hint => '이미지와 스크린샷을 읽습니다';

  @override
  String get ng_aux_compression => '압축';

  @override
  String get ng_aux_compression_hint => '긴 채팅을 컨텍스트 창에 맞게 줄입니다';

  @override
  String get ng_aux_approval => '승인';

  @override
  String get ng_aux_approval_hint => '명령을 묻지 않고 실행해도 안전한지 판단합니다';

  @override
  String get ng_aux_mcp => 'MCP';

  @override
  String get ng_aux_mcp_hint => '사용할 MCP 도구를 선택합니다';

  @override
  String get ng_aux_title_generation => '채팅 제목';

  @override
  String get ng_aux_title_generation_hint => '새 채팅의 이름을 정합니다';

  @override
  String get ng_aux_review => '검토';

  @override
  String get ng_aux_review_hint => '/review 실행 시 작업을 검토합니다';

  @override
  String get ng_aux_voice_chat => '음성 채팅';

  @override
  String get ng_aux_voice_chat_hint => '음성 모드에서 응답합니다';

  @override
  String get ng_aux_triage_specifier => '분류';

  @override
  String get ng_aux_triage_specifier_hint => '한 줄짜리 칸반 카드를 명세로 확장합니다';

  @override
  String get ng_aux_kanban_decomposer => '칸반 분해';

  @override
  String get ng_aux_kanban_decomposer_hint => '칸반 카드를 더 작은 작업으로 나눕니다';

  @override
  String get ng_aux_profile_describer => '프로필 설명';

  @override
  String get ng_aux_profile_describer_hint => '각 프로필의 짧은 설명을 작성합니다';

  @override
  String get ng_aux_curator => '큐레이터';

  @override
  String get ng_aux_curator_hint => '스킬 사용 현황을 검토합니다';

  @override
  String get appearance_save_failed => '이 변경 사항을 저장할 수 없습니다.';

  @override
  String get appearance_keep_which_theme => '어떤 테마를 유지할까요?';

  @override
  String get appearance_tour_back => '뒤로';

  @override
  String get appearance_tour_finish => '완료';

  @override
  String get appearance_tour_next => '다음';

  @override
  String get appearance_tour_close => '둘러보기 닫기';

  @override
  String get appearance_dismiss_tip => '팁 닫기';

  @override
  String get appearance_search_settings => '설정 검색';

  @override
  String get appearance_search_show => '표시';

  @override
  String get appearance_no_matching_setting => '일치하는 설정이 없습니다.';

  @override
  String get appearance_replay_tour => '둘러보기 다시 시작';

  @override
  String get appearance_show_tips_again => '팁 다시 표시';

  @override
  String get appearance_window_translucency_unavailable =>
      '이 호스트에서는 창 반투명 효과를 사용할 수 없습니다. Linux에서는 지원하지 않으며, Apple 및 Windows 러너는 불투명한 Flutter 뷰를 그립니다.';

  @override
  String get appearance_imported_themes => '가져온 테마';

  @override
  String get appearance_import_theme_file => '테마 파일 가져오기';

  @override
  String get appearance_remove_theme => '테마 제거';

  @override
  String get appearance_chat_font => '채팅 글꼴';

  @override
  String get appearance_terminal_font => '터미널 글꼴';

  @override
  String get appearance_font_platform => '플랫폼';

  @override
  String get appearance_automatic => '자동';

  @override
  String get appearance_force_left_to_right => '왼쪽에서 오른쪽으로 고정';

  @override
  String get appearance_force_right_to_left => '오른쪽에서 왼쪽으로 고정';

  @override
  String get appearance_user_bubble_opacity => '사용자 말풍선 불투명도';

  @override
  String get appearance_inline_embeds => '인라인 임베드';

  @override
  String get appearance_inline_embeds_hint =>
      '풍부한 미리보기는 외부 사이트(YouTube, X 등)에서 불러옵니다. ‘묻기’는 하나씩 허용할 때까지 자리표시자를 보여 주고, ‘항상’은 자동으로 불러오며, ‘끄기’는 일반 링크로 둡니다.';

  @override
  String get appearance_embeds_ask => '묻기';

  @override
  String get appearance_embeds_always => '항상';

  @override
  String get appearance_embeds_off => '끄기';

  @override
  String appearance_embeds_reset(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '허용된 서비스 $count개 초기화',
      one: '허용된 서비스 1개 초기화',
    );
    return '$_temp0';
  }

  @override
  String get appearance_embed_load => '불러오기';

  @override
  String appearance_embed_always_allow(String service) {
    return '$service 항상 허용';
  }

  @override
  String get appearance_embed_loading => '미리보기 불러오는 중…';

  @override
  String appearance_embed_image_failed(String host) {
    return '$host에서 이미지를 불러오지 못했습니다. 탭하여 여세요.';
  }

  @override
  String get appearance_embed_preview_unavailable => '미리보기를 사용할 수 없음';

  @override
  String get appearance_emoji_reactions => '이모지 반응';

  @override
  String get appearance_celebration_hearts => '축하 하트';

  @override
  String get appearance_celebration_hearts_hint =>
      '자리를 비운 동안 응답이 도착하면 하트 애니메이션이 재생됩니다.';

  @override
  String get appearance_pop_out_companion => '친구를 별도 창으로 열기';

  @override
  String get appearance_mosskip => 'Mosskip';

  @override
  String get appearance_emberbun => 'Emberbun';

  @override
  String get appearance_tideling => 'Tideling';

  @override
  String get appearance_my_hatchling => '내 아기 펫';

  @override
  String get appearance_at_rest => '쉬는 중';

  @override
  String get appearance_working => '작업 중';

  @override
  String get appearance_thinking => '생각 중';

  @override
  String get appearance_waiting_for_you => '기다리고 있어요';

  @override
  String get appearance_reply_ready => '응답 준비 완료';

  @override
  String get appearance_turn_failed => '턴 실패';

  @override
  String get appearance_small => '작게';

  @override
  String get appearance_medium => '중간';

  @override
  String get appearance_large => '크게';

  @override
  String get appearance_hello => '안녕하세요!';

  @override
  String get appearance_unread_reply => '읽지 않은 응답';

  @override
  String get appearance_compose => '작성';

  @override
  String get appearance_say_hello => '인사하기';

  @override
  String get appearance_pet_image_failed =>
      '해당 이미지를 열 수 없습니다. 더 작은 PNG 또는 JPEG를 선택하세요.';

  @override
  String get appearance_pet_companion => '펫 친구';

  @override
  String get appearance_pet_companion_hint => '채팅하는 동안 친구를 표시합니다.';

  @override
  String get appearance_adopt_a_companion => '친구 입양하기';

  @override
  String get appearance_roam_when_idle => '대기 중 돌아다니기';

  @override
  String get appearance_pet_size => '펫 크기';

  @override
  String get appearance_hatch_from_a_local_picture => '기기의 사진에서 부화시키기';

  @override
  String get appearance_pet_image_limits =>
      'PNG 또는 JPEG를 선택하세요(최대 4 MiB, 한 변 4096 px, 8 MP). 먼저 미리 보세요. 부화시키면 24 × 24픽셀 초상화 한 장을 저장하고 이전 아기 펫을 대체합니다.';

  @override
  String get appearance_choose_picture => '사진 선택';

  @override
  String get appearance_hatchling_preview => '아기 펫 미리보기';

  @override
  String get appearance_hatch_and_adopt => '부화시켜 입양하기';

  @override
  String get appearance_discard_draft => '초안 폐기';

  @override
  String get appearance_forget_saved_hatchling => '저장된 아기 펫 삭제';

  @override
  String get appearance_radio => '라디오';

  @override
  String appearance_radio_hint(String stations) {
    return '스트림은 $stations에서 직접 전달되며 재생을 눌러야 시작됩니다. 방송국 검색은 이 기기 안에서만 이루어집니다.';
  }

  @override
  String get appearance_radio_save_failed => '라디오 설정을 저장할 수 없습니다.';

  @override
  String get appearance_choose_a_station => '방송국 선택';

  @override
  String get appearance_pause_radio => '라디오 일시 정지';

  @override
  String get appearance_play_radio => '라디오 재생';

  @override
  String get appearance_next_station => '다음 방송국';

  @override
  String get appearance_radio_trace_semantics =>
      '스트림 활동. 오디오 레벨을 알 수 없어 이 선은 평평하게 유지됩니다.';

  @override
  String get appearance_radio_is_off => '라디오가 꺼져 있습니다';

  @override
  String get appearance_paused => '일시 정지됨';

  @override
  String get appearance_connecting => '연결 중…';

  @override
  String get appearance_live => '실시간';

  @override
  String get appearance_stream_unavailable => '스트림을 사용할 수 없습니다';

  @override
  String appearance_now_playing(String credit) {
    return '현재 재생 중: $credit';
  }

  @override
  String get appearance_audio_only_waveform_unavailable => '오디오만 제공 · 파형 사용 불가';

  @override
  String get appearance_volume => '음량';

  @override
  String get appearance_search_presets => '프리셋 검색';

  @override
  String get appearance_no_stations_found => '방송국을 찾을 수 없습니다';

  @override
  String appearance_unpin_station(String station) {
    return '방송국 고정 해제: $station';
  }

  @override
  String appearance_pin_station(String station) {
    return '방송국 고정: $station';
  }

  @override
  String get appearance_radio_picker_metadata_notice =>
      '이 선택 창이 열려 있는 동안 재생 중인 방송국에서 곡 정보를 직접 제공할 수 있습니다.';

  @override
  String get appearance_message_from_your_companion => '친구가 보내는 메시지';

  @override
  String get appearance_send_to_the_open_chat => '열려 있는 채팅으로 보내기';

  @override
  String get appearance_tour_theme_body =>
      '이 기기의 파일에서 VS Code 색 테마를 가져온 다음 유지할 변형을 선택하세요.';

  @override
  String get appearance_tour_fonts_title => '읽기용 글꼴';

  @override
  String get appearance_tour_fonts_body =>
      '채팅의 본문과 터미널의 코드는 Ares에 포함된 서로 다른 글꼴을 사용합니다.';

  @override
  String get appearance_tour_direction_title => '대화 기록 방향';

  @override
  String get appearance_tour_direction_body =>
      '자동으로 두거나 대화 기록을 왼쪽에서 오른쪽 또는 오른쪽에서 왼쪽으로 고정하세요.';

  @override
  String get appearance_tour_pet_title => '친구';

  @override
  String get appearance_tour_pet_body =>
      '친구는 입양하기 전까지 꺼져 있습니다. 별도 창으로 열면 작은 입력란이 추가됩니다.';

  @override
  String get appearance_tour_radio_body =>
      '라디오는 활성화하기 전까지 꺼져 있습니다. 재생을 눌러야 스트림이 열립니다.';

  @override
  String get appearance_tip_theme =>
      '선택을 해제할 때까지 가져온 테마가 기본 팔레트를 대체합니다. 색상만 유지됩니다.';

  @override
  String get appearance_tip_pet =>
      '친구는 이 기기에 작은 초상화 한 장을 저장합니다. 부화에 사용한 사진은 업로드하지 않습니다.';

  @override
  String get appearance_theme_import_failed =>
      '해당 테마를 가져올 수 없습니다. .vsix, .json 또는 .jsonc 파일로 저장된 VS Code 색 테마를 선택하세요.';

  @override
  String get render_widget_file_truncated =>
      '이 파일의 앞부분만 읽었으므로 위젯이 불완전할 수 있습니다.';

  @override
  String get setup_beat_title => '설정';

  @override
  String setup_beat_use_name(String name) {
    return '$name 사용';
  }

  @override
  String get setup_beat_name_hint => 'Hermes가 어떻게 불러 드릴까요?';

  @override
  String get setup_beat_on_computer =>
      '이 단계는 Hermes가 실행 중인 컴퓨터에서 진행합니다. 계속하면 그곳에 설정된 내용이 유지됩니다.';

  @override
  String get setup_beat_not_waiting => '이 설정 카드는 더 이상 응답을 기다리지 않습니다.';

  @override
  String get catalog_kind_plugin => '플러그인';

  @override
  String get catalog_kind_skill => '스킬';

  @override
  String get catalog_kind_mcp => 'MCP 서버';

  @override
  String get catalog_tier_official => '공식';

  @override
  String get catalog_tier_verified => '검증됨';

  @override
  String get catalog_tier_community => '커뮤니티';

  @override
  String get catalog_install => '설치';

  @override
  String get catalog_waiting => '선택을 기다리는 중';

  @override
  String get catalog_installed => '설치됨';

  @override
  String get catalog_installed_off => '설치됨, 켜지지 않음';

  @override
  String get catalog_skipped => '건너뜀';

  @override
  String get catalog_not_installed => '설치되지 않음';

  @override
  String catalog_target_profile(String profile) {
    return '$profile 프로필에 설치됩니다';
  }

  @override
  String catalog_source(String repo, String sha) {
    return '$repo ($sha)';
  }

  @override
  String catalog_scan(String status, String summary) {
    return '보안 검사: $status. $summary';
  }

  @override
  String catalog_requires_hermes(String range) {
    return 'Hermes $range 필요';
  }

  @override
  String catalog_skill_ready(String name) {
    return '스킬 $name을(를) 사용할 수 있습니다';
  }

  @override
  String catalog_missing_env(String names) {
    return '아직 필요: $names';
  }

  @override
  String catalog_server_error(String name, String error) {
    return '$name 연결 실패: $error';
  }

  @override
  String get catalog_send_failed => '선택이 전송되지 않았습니다. 다시 시도하세요.';

  @override
  String get attachment_video_speed => '재생 속도';

  @override
  String get catalog_installing => '설치 중…';

  @override
  String get catalog_phase_downloading => '다운로드 중…';

  @override
  String get catalog_phase_python_packages => 'Python 패키지 설치 중…';

  @override
  String get catalog_phase_loading_tools => '도구를 불러오는 중…';

  @override
  String get setup_beat_send_failed => '답변이 전송되지 않았습니다. 다시 시도하세요.';

  @override
  String catalog_tool_count(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '도구 $count개',
      one: '도구 1개',
    );
    return '$_temp0';
  }

  @override
  String get render_svg_not_drawn => '이 SVG는 그려지지 않았습니다.';

  @override
  String get render_notes_directive => '메모 지시문';

  @override
  String get render_maths_source => '수식 원문';

  @override
  String get render_inline_maths_source => '인라인 수식 원문';

  @override
  String get render_sequence_outline => '시퀀스 개요';

  @override
  String get render_diagram_outline => '다이어그램 개요';

  @override
  String render_revision_of(int index, int count) {
    return '리비전 $index/$count';
  }

  @override
  String get render_previous_revision => '이전 리비전';

  @override
  String get render_next_revision => '다음 리비전';

  @override
  String get render_show_rendered => '렌더링';

  @override
  String get render_show_source => '소스';

  @override
  String render_copied_file(String name) {
    return '$name을(를) 복사했습니다';
  }

  @override
  String render_copy_file(String name) {
    return '$name 복사';
  }

  @override
  String get render_artifact_too_long => '이 결과물은 너무 길어 여기서 페이지로 표시할 수 없습니다.';

  @override
  String get render_active_content_removed => '스크립트, 프레임, 외부 주소가 제거되었습니다.';

  @override
  String render_widget_file(String file) {
    return '위젯 $file';
  }

  @override
  String get render_widget_runs_as_text =>
      '이 채팅에서 텍스트로 실행됩니다. 스크립트와 외부 프레임은 제거됩니다.';

  @override
  String get render_load_widget => '위젯 불러오기';

  @override
  String get render_widget_open_browser => '브라우저에서 열기';

  @override
  String get render_widget_browser_failed => '브라우저를 열 수 없습니다.';

  @override
  String get render_not_html_widget => '이 파일은 HTML 위젯이 아닙니다.';

  @override
  String get render_widget_sent => '이 채팅으로 보냈습니다';

  @override
  String get render_widget_not_sent => '이 채팅으로 보내지 않았습니다';

  @override
  String get render_widget_throttled => '잠시 후 다시 보내세요';

  @override
  String get render_widget_too_long => '이 요청은 너무 길어 보낼 수 없습니다';

  @override
  String get render_widget_no_gesture => '보내려면 위젯의 컨트롤을 탭하세요';

  @override
  String get render_widget_invalid => '이 요청을 보낼 수 없습니다';

  @override
  String get render_inspected_image => '검사한 이미지';

  @override
  String get render_contributions => '기여 항목';

  @override
  String get render_contributions_intro =>
      'Ares에 포함된 기여 항목만 답장에 내용을 추가할 수 있습니다. 채팅 텍스트로는 등록할 수 없으며, 허용은 이 연결에만 적용됩니다.';

  @override
  String render_grant_plugin(String name) {
    return '$name 허용';
  }

  @override
  String render_revoke_plugin(String name) {
    return '$name 허용 취소';
  }

  @override
  String render_plugin_slots(String directive) {
    return '::$directive 답장 카드';
  }

  @override
  String get render_plugin_notes => '메모';

  @override
  String get catalog_scan_passed => '통과';

  @override
  String get catalog_scan_warnings => '경고 발견';

  @override
  String get catalog_scan_failed => '실패';

  @override
  String get deployment_token_label => '배포 토큰(선택 사항)';

  @override
  String get deployment_token_helper =>
      'X-Hermes-Session-Token으로 전송되는 Hermes Dashboard 세션 토큰용입니다. 일반 텍스트 환경설정에 저장되지 않습니다.';

  @override
  String get deployment_token_hint => '대시보드 세션 토큰';

  @override
  String get custom_headers_label => '사용자 지정 헤더(선택 사항)';

  @override
  String get custom_headers_helper =>
      '한 줄에 하나씩, 예: X-Custom: 값. 금지된 헤더는 거부됩니다.';

  @override
  String get custom_headers_hint => '예: X-Custom-Header: 값';

  @override
  String get desktop_tray_open => 'Ares 열기';

  @override
  String get desktop_tray_new_chat => '새 채팅';

  @override
  String get desktop_tray_quick_entry => '빠른 입력…';

  @override
  String get desktop_tray_pause_notifications => '알림 일시 중지';

  @override
  String get desktop_tray_quit => 'Ares 종료';

  @override
  String get desktop_integration_title => '데스크톱 통합';

  @override
  String get desktop_tray_setting => '시스템 트레이 또는 메뉴 막대에 Ares 표시';

  @override
  String get desktop_tray_setting_help =>
      '아이콘에서 Ares 열기, 채팅 시작, 빠른 입력 열기, 알림 일시 중지 또는 종료를 할 수 있습니다.';

  @override
  String get desktop_close_to_tray_setting => '창을 닫아도 트레이에서 계속 실행';

  @override
  String get desktop_tray_unsupported =>
      '이 데스크톱에는 Ares가 사용할 수 있는 시스템 트레이가 없습니다.';

  @override
  String get quick_entry_title => '빠른 입력';

  @override
  String get quick_entry_hint => 'Ares에 보낼 프롬프트 입력…';

  @override
  String get quick_entry_submit => '입력란에 넣기';

  @override
  String get quick_entry_never_sends =>
      'Enter를 누르면 텍스트가 채팅 입력란에 들어갑니다. 보내기를 누르기 전에는 아무것도 전송되지 않습니다.';

  @override
  String get quick_entry_unavailable => '빠른 입력을 열 수 없습니다. 다시 시도하세요.';

  @override
  String get desktop_hotkey_setting => '빠른 입력 단축키';

  @override
  String desktop_hotkey_help(String shortcut) {
    return '어디서나 $shortcut을(를) 누르면 빠른 입력이 열립니다.';
  }

  @override
  String desktop_hotkey_conflict(String shortcut) {
    return '다른 앱이 이미 $shortcut을(를) 사용 중입니다. 다른 단축키를 선택하세요.';
  }

  @override
  String get desktop_hotkey_unsupported =>
      '이 데스크톱에서는 앱이 전역 단축키를 등록할 수 없습니다(예: Wayland).';

  @override
  String get desktop_hotkey_no_modifier => 'Cmd, Ctrl 또는 Alt를 포함하세요.';

  @override
  String get desktop_hotkey_super_key =>
      'Windows 키 또는 Super 키는 시스템용으로 예약되어 있습니다.';

  @override
  String get desktop_hotkey_reserved => '시스템에서 이미 이 단축키를 사용합니다.';

  @override
  String desktop_hotkey_in_app(String action) {
    return 'Ares에서 이미 $action에 이 단축키를 사용합니다.';
  }

  @override
  String get desktop_hotkey_change => '변경';

  @override
  String get desktop_hotkey_reset => '기본값 사용';

  @override
  String get capture_screen_action => '화면 캡처';

  @override
  String get capture_screen_help =>
      '스크린샷을 메시지에 초안으로 추가합니다. 보내기를 누르기 전에는 아무것도 전송되지 않습니다.';

  @override
  String get capture_screen_unavailable => '이 데스크톱에서는 화면 캡처를 사용할 수 없습니다.';

  @override
  String get capture_screen_failed => '화면을 캡처할 수 없습니다. 다시 시도하세요.';

  @override
  String get capture_permission_title => '화면 기록 허용';

  @override
  String get capture_permission_body =>
      '창을 캡처하려면 Ares에 화면 기록 권한이 필요합니다. 시스템 설정 > 개인정보 보호 및 보안 > 화면 기록에서 Ares를 켠 다음 다시 시도하세요.';

  @override
  String get capture_open_settings => '시스템 설정 열기';

  @override
  String get keep_awake_title => '컴퓨터 깨어 있게 유지';

  @override
  String get keep_awake_title_mobile => '화면 켜 두기';

  @override
  String get keep_awake_mode_off => '끔';

  @override
  String get keep_awake_mode_while_working => '작업 중';

  @override
  String get keep_awake_mode_always => '항상';

  @override
  String get keep_awake_off_help => '시스템 절전을 막지 않습니다(기본값).';

  @override
  String get keep_awake_while_working_help => '에이전트 턴이 실행 중일 때만 유휴 절전을 막습니다.';

  @override
  String get keep_awake_always_help => '이 기기에서 Ares가 열려 있는 동안 유휴 절전을 막습니다.';

  @override
  String get keep_awake_off_help_mobile => '평소처럼 화면이 꺼지도록 둡니다(기본값).';

  @override
  String get keep_awake_while_working_help_mobile =>
      '에이전트 턴이 실행 중이고 Ares가 열려 있는 동안 화면을 켜 둡니다.';

  @override
  String get keep_awake_always_help_mobile => 'Ares가 열려 있는 동안 화면을 켜 둡니다.';

  @override
  String get ng_token_gateway_has_no_sign_in =>
      '이 게이트웨이에는 로그인이 없어 배포 토큰을 확인할 수 없습니다. 호스트에서 대시보드 인증을 켜거나 Hermes를 업데이트한 뒤 다시 시도하세요.';

  @override
  String get palette_open => '앱 명령 팔레트';

  @override
  String get palette_no_matches => '일치하는 작업이 없습니다';

  @override
  String get palette_filter_hint => '입력하여 작업 필터링…';

  @override
  String get palette_keys_move => '↑↓ 이동';

  @override
  String get palette_keys_run => 'Enter 실행';

  @override
  String get palette_keys_close => 'Esc 닫기';

  @override
  String get palette_search_sessions => '세션 검색';

  @override
  String get palette_scheduled_crons => '예약됨 / Cron';

  @override
  String get palette_capabilities_skills => '기능 및 스킬';

  @override
  String get palette_insights_usage => '인사이트 및 사용량';

  @override
  String get palette_more_projects => '더 보기 및 프로젝트';

  @override
  String get deeplink_chat_not_found =>
      '목록에서 채팅을 찾을 수 없습니다. 아직 로드되지 않았을 수 있습니다.';

  @override
  String get keyboard_shortcuts_title => '키보드 단축키';

  @override
  String get shortcuts_reset_all => '모두 재설정';

  @override
  String get shortcuts_reset_to_default => '기본값으로 재설정';

  @override
  String get composer_enter_newline_title => 'Enter로 줄 바꿈';

  @override
  String composer_enter_newline_subtitle(String shortcut) {
    return '대신 $shortcut(으)로 보냅니다. Shift+Enter는 항상 줄을 바꿉니다.';
  }

  @override
  String get shortcut_action_command_palette => '명령 팔레트';

  @override
  String get shortcut_action_new_chat => '새 채팅';

  @override
  String get shortcut_action_search => '검색';

  @override
  String get shortcut_action_settings => '설정';

  @override
  String shortcut_action_go_to_tab(int number) {
    return '탭 $number(으)로 이동';
  }

  @override
  String shortcuts_conflict(String first, String second, String chord) {
    return '충돌: \"$first\"와 \"$second\"가 모두 $chord을(를) 사용합니다. 둘 중 하나를 바꿀 때까지 사용자 지정 단축키는 기본값을 유지합니다.';
  }

  @override
  String shortcuts_editor_title(String action) {
    return '단축키: $action';
  }

  @override
  String get shortcuts_editor_help => '키 조합을 누르거나 아래에서 보조 키와 키를 선택하세요:';

  @override
  String get shortcuts_editor_needs_modifier =>
      '입력란의 타이핑에 영향이 없도록 Cmd/Meta, Ctrl, Alt 중 하나 이상을 선택하세요.';

  @override
  String shortcuts_text_editing_warning(String chord) {
    return '$chord은(는) 텍스트 편집 단축키입니다(복사, 붙여넣기, 잘라내기, 실행 취소, 다시 실행, 모두 선택). 여기에 지정하면 텍스트 필드에서 사용할 수 없습니다.';
  }

  @override
  String shortcuts_text_editing_in_use(String action, String chord) {
    return '\"$action\"이(가) 텍스트 편집 단축키 $chord을(를) 사용합니다. 여기에 지정되어 있는 동안 텍스트 필드에서 사용할 수 없습니다.';
  }

  @override
  String custom_headers_problem_format(int line) {
    return '$line번째 줄: \"이름: 값\" 형식이어야 합니다';
  }

  @override
  String custom_headers_problem_missing_name(int line) {
    return '$line번째 줄: 헤더 이름이 없습니다';
  }

  @override
  String custom_headers_problem_invalid_name(int line, String name) {
    return '$line번째 줄: 잘못된 헤더 이름 \"$name\"';
  }

  @override
  String custom_headers_problem_reserved(int line, String name) {
    return '$line번째 줄: \"$name\"은(는) 예약되어 전달할 수 없습니다';
  }

  @override
  String custom_headers_problem_empty_value(int line) {
    return '$line번째 줄: 헤더 값이 비어 있습니다';
  }

  @override
  String get ng_enter_a_deployment_token => '배포 세션 토큰을 입력하세요.';

  @override
  String get ng_custom_headers => '사용자 지정 헤더';

  @override
  String get ng_custom_headers_help =>
      '이 게이트웨이의 추가 HTTP 헤더(이름: 값, 한 줄에 하나)로, REST 및 WebSocket 호출에 전송됩니다. 보안 자격 증명 저장소에 보관됩니다. 인증 헤더와 홉별 헤더는 거부됩니다.';

  @override
  String get ng_use_a_deployment_token => '배포 세션 토큰 사용';

  @override
  String get ng_sign_in_with_deployment_token => '배포 토큰으로 로그인';

  @override
  String get ng_signed_in_with_deployment_token => '배포 토큰으로 로그인했습니다.';

  @override
  String get auto_speak_replies_title => '답변을 자동으로 읽기';

  @override
  String get auto_speak_replies_subtitle =>
      '턴이 완료될 때마다 새 답변을 읽어줍니다. 기본적으로 꺼짐; 채팅 내 말하기 토글이 계속 적용됩니다.';

  @override
  String get ng_auto_read_replies_title => '답변 자동 읽기';

  @override
  String get ng_auto_read_replies_subtitle =>
      '턴이 완료될 때마다 새 답변을 읽어줍니다. 기본적으로 꺼짐.';

  @override
  String get barge_in_title => '말 끊기';

  @override
  String get barge_in_subtitle =>
      '답변을 읽는 중에 말하면 멈출 수 있습니다. 답변을 소리 내어 읽는 동안 마이크가 켜져 있습니다.';

  @override
  String get barge_in_mic_live => '마이크 켜짐: 말하면 답변 읽기가 멈춥니다';

  @override
  String get ng_barge_in_title => '말 끊기';

  @override
  String get ng_barge_in_subtitle =>
      '답변을 읽는 중에 말하면 멈출 수 있습니다. 답변을 소리 내어 읽는 동안 마이크가 켜져 있습니다.';

  @override
  String get ng_barge_in_mic_live => '마이크 켜짐: 말하면 답변 읽기가 멈춥니다';

  @override
  String get wake_word_title => '호출어';

  @override
  String get wake_word_subtitle =>
      '게이트웨이의 핸즈프리 호출어 감지입니다. 기본값은 꺼짐이며 클라이언트 캡처가 활성화된 경우에만 마이크 오디오를 전송합니다.';

  @override
  String wake_word_listening(String phrase) {
    return '호출어 \"$phrase\" 듣는 중';
  }

  @override
  String wake_word_paused(String phrase) {
    return '호출어 \"$phrase\" — 일시 중지됨';
  }

  @override
  String wake_word_off(String phrase) {
    return '호출어 \"$phrase\" — 꺼짐';
  }

  @override
  String get wake_word_arming => '호출어 준비 중…';

  @override
  String get wake_word_stop => '호출어 중지';

  @override
  String get wake_word_rearm => '다시 대기';

  @override
  String get wake_word_capture_mode => '캡처 모드';

  @override
  String get wake_word_capture_auto => '자동';

  @override
  String get wake_word_capture_client => '이 기기의 마이크';

  @override
  String get wake_word_capture_local => '게이트웨이 호스트 마이크';

  @override
  String get wake_word_capture_unavailable =>
      '이 게이트웨이에서는 앱이 캡처 모드를 변경할 수 없습니다. 게이트웨이 호스트의 Hermes 설정에서 wake_word.capture를 지정하세요.';

  @override
  String get wake_word_input_device => '입력 마이크';

  @override
  String get wake_word_default_device => '시스템 기본값';

  @override
  String get ng_wake_word_title => '호출어';

  @override
  String get ng_wake_word_subtitle => '게이트웨이의 핸즈프리 호출어 감지입니다. 기본값은 꺼짐입니다.';

  @override
  String get voice_engine_title => '음성 대화 엔진';

  @override
  String get voice_engine_subtitle =>
      '이 게이트웨이 프로필에서 핸즈프리 음성 대화를 실행할 방식을 선택하세요.';

  @override
  String get voice_engine_chained => '연결형 (음성 인식 → Hermes → 음성 합성)';

  @override
  String get voice_engine_chained_short => '연결형';

  @override
  String get voice_engine_live => 'GPT-Live (실시간 음성)';

  @override
  String get voice_engine_live_short => 'GPT-Live';

  @override
  String get voice_engine_live_needs_key =>
      'GPT-Live를 사용하려면 게이트웨이 호스트에 OpenAI API 키를 설정하세요.';

  @override
  String voice_engine_fallback_chained(String reason) {
    return 'GPT-Live를 사용할 수 없음($reason) — 연결형 음성을 사용합니다.';
  }

  @override
  String get voice_live_start => '음성 대화 시작';

  @override
  String get voice_live_stop => '음성 대화 종료';

  @override
  String get voice_live_mute => '마이크 음소거';

  @override
  String get voice_live_unmute => '마이크 음소거 해제';

  @override
  String get voice_live_interrupt => '끼어들기 또는 지금 응답';

  @override
  String get voice_live_listening => '듣는 중';

  @override
  String get voice_live_speaking => '말하는 중';

  @override
  String get voice_live_thinking => '생각하는 중';

  @override
  String get voice_live_muted => '음소거됨';

  @override
  String get voice_live_ended_connection_lost => '실시간 음성 세션의 연결이 끊어졌습니다.';

  @override
  String get voice_live_ended_closed => '서비스에서 실시간 음성 세션을 종료했습니다.';

  @override
  String wake_word_other_profile(String profile) {
    return '이 호출어는 프로필 \"$profile\"의 것입니다. 응답하려면 해당 프로필에 대한 연결을 여세요.';
  }

  @override
  String get wake_word_reason_disabled => '꺼짐 — 탭하여 켜기';

  @override
  String get wake_word_reason_surface => '다른 화면으로 제한됨(설정 wake_word.surface)';

  @override
  String get wake_word_reason_owned => '다른 화면이 호출어 수신을 맡고 있습니다';

  @override
  String wake_word_reason_owned_by(String surface) {
    return '다른 화면($surface)이 호출어 수신을 맡고 있습니다';
  }

  @override
  String get wake_word_reason_unavailable => '이 게이트웨이에서는 호출어를 사용할 수 없습니다';

  @override
  String get wake_word_reason_permission_denied => '마이크 권한이 거부되었습니다';

  @override
  String get wake_word_reason_permission_required => '마이크 권한이 필요합니다 — 탭하여 켜기';

  @override
  String get voice_live_not_enabled => '이 프로필에서 GPT-Live가 켜져 있지 않습니다.';

  @override
  String get voice_live_not_available => 'GPT-Live를 사용할 수 없습니다';

  @override
  String voice_live_start_failed(String error) {
    return 'GPT-Live를 시작할 수 없습니다: $error';
  }

  @override
  String voice_direct_stt_timeout(String seconds, String provider) {
    return '$seconds초 후 받아쓰기 시간이 초과되었습니다($provider 응답 없음)';
  }

  @override
  String voice_direct_stt_error(String provider, String status) {
    return '$provider STT 오류(HTTP $status)';
  }

  @override
  String voice_direct_tts_failed(String provider) {
    return '$provider TTS 요청 실패';
  }

  @override
  String voice_direct_tts_error(String provider, String status) {
    return '$provider TTS 오류(HTTP $status)';
  }

  @override
  String ng_voice_tts_timeout(String provider, String seconds) {
    return '$provider이(가) $seconds초 안에 응답하지 않아 소리 내어 읽기를 중지했습니다';
  }

  @override
  String ng_voice_tts_unreachable(String provider) {
    return '소리 내어 읽기를 위해 $provider에 연결할 수 없습니다. 이 기기의 연결을 확인하세요.';
  }

  @override
  String ng_voice_tts_key_rejected(String provider, String status) {
    return '$provider이(가) 음성 API 키를 거부했습니다(HTTP $status). Hermes 서버의 키를 확인하세요.';
  }

  @override
  String ng_voice_tts_rate_limited(String provider) {
    return '$provider이(가) 음성 요청을 제한하고 있습니다(HTTP 429). 잠시 후 다시 시도하세요.';
  }

  @override
  String get ng_voice_stream_segments_title => '더 빨리 말하기 시작';

  @override
  String get ng_voice_stream_segments_subtitle =>
      '긴 답변을 구간별로 읽어 나머지를 준비하는 동안 재생을 시작합니다';

  @override
  String get ng_voice_highlight_title => '읽고 있는 문장 강조 표시';

  @override
  String get ng_voice_highlight_subtitle =>
      '긴 답변을 소리 내어 읽는 동안 읽고 있는 부분을 그 아래에 표시합니다';

  @override
  String ng_voice_segment_progress(String current, String total) {
    return '$total개 중 $current번째';
  }

  @override
  String ng_wake_status_listening(String phrase) {
    return '듣는 중(\"$phrase\")';
  }

  @override
  String ng_wake_status_off(String phrase) {
    return '꺼짐(\"$phrase\")';
  }

  @override
  String ng_wire_setting_unavailable(Object setting) {
    return '$setting 변경은 공유 게이트웨이에서 아직 사용할 수 없습니다';
  }

  @override
  String ng_wire_method_unavailable(Object method) {
    return '$method 요청은 공유 게이트웨이에서 아직 사용할 수 없습니다';
  }

  @override
  String ng_wire_session_options_unsupported(Object options) {
    return '표준 게이트웨이는 다음 명시적 세션 옵션을 지원하지 않습니다: $options';
  }

  @override
  String get ng_wire_prompt_stale => '요청이 오래되었거나 사용할 수 없습니다. 다시 연결한 후 응답하세요';

  @override
  String get ng_wire_revision_unavailable =>
      '세션 리비전을 확인할 수 없습니다. 세션을 다시 연 후 메타데이터를 편집하세요';

  @override
  String get ng_wire_generation_unavailable =>
      '세션 실행 ID를 확인할 수 없습니다. 다시 연결한 후 이 명령을 사용하세요';

  @override
  String get ng_wire_message_not_saved =>
      '이 메시지는 아직 저장되지 않았습니다. 완료될 때까지 기다린 후 다시 분기하세요';

  @override
  String get ng_wire_not_available => '공유 게이트웨이에서 아직 사용할 수 없습니다';

  @override
  String get edit_turn_title => '이 프롬프트를 편집할까요?';

  @override
  String get edit_turn_body => '여기서부터 프롬프트를 다시 실행합니다. 이후 대화 차례는 보관됩니다.';

  @override
  String get edit_turn_send => '보내기';

  @override
  String get restore_turn_title => '이 체크포인트로 복원할까요?';

  @override
  String get restore_turn_body => '이 프롬프트 이후의 대화 내용을 제거하고 여기서부터 다시 실행합니다.';

  @override
  String get restore_turn_confirm => '복원 및 다시 실행';

  @override
  String get edit_turn_later_turns_body => '이후 대화 차례가 보관 처리됩니다. 계속할까요?';

  @override
  String get session_history => '세션 기록';

  @override
  String get import_claude_or_codex => 'Claude 또는 Codex 가져오기';

  @override
  String get ng_session_history => '세션 기록';

  @override
  String get ng_import_claude_or_codex => 'Claude 또는 Codex 가져오기';

  @override
  String get ng_edit_and_resend => '편집 후 다시 보내기';

  @override
  String get ng_restore_turn_confirm => '복원 및 다시 실행';

  @override
  String get rewind_target_unsaved =>
      '이 메시지는 아직 저장되지 않았습니다. 완료될 때까지 기다린 후 다시 편집하세요.';

  @override
  String get rewind_turn_busy =>
      '현재 응답이 아직 중지되지 않아 아무것도 전송되지 않았습니다. 잠시 후 다시 시도하세요.';

  @override
  String get rewind_session_changed =>
      '이 채팅은 여기에서 연 이후 변경되어 아무것도 삭제되거나 전송되지 않았습니다. 다시 연 후 다시 시도하세요.';

  @override
  String get history_lineage => '관련 채팅';

  @override
  String get history_lineage_none => '이 채팅에는 분기나 형제 브랜치가 없습니다.';

  @override
  String get history_lineage_unavailable => '이 게이트웨이에서 관련 채팅을 읽을 수 없습니다.';

  @override
  String get history_lineage_parent => '상위';

  @override
  String get history_lineage_sibling => '형제';

  @override
  String get history_lineage_fork => '분기';

  @override
  String get history_messages => '메시지';

  @override
  String get history_messages_hint => '저장된 메시지를 선택하면 그 지점에서 분기하거나 되감을 수 있습니다.';

  @override
  String get history_messages_none => '저장된 메시지가 아직 없습니다.';

  @override
  String get history_messages_unavailable =>
      '저장된 메시지를 읽을 수 없습니다. 이 채팅을 연 후 새로 고치세요.';

  @override
  String get history_role_user => '나';

  @override
  String get history_role_assistant => 'Hermes';

  @override
  String get history_branch_here => '여기서 분기';

  @override
  String get history_rewind_here => '여기까지 되감기';

  @override
  String get history_branch_title => '이 메시지에서 분기';

  @override
  String get history_branch_body =>
      '선택한 메시지까지의 기록을 담은 새 채팅을 만듭니다. 현재 채팅은 그대로 유지됩니다.';

  @override
  String get history_rewind_title => '이 메시지까지 되감기';

  @override
  String get history_rewind_body =>
      '선택한 메시지부터 이후 메시지가 이 채팅에서 삭제됩니다. 컴퓨터의 파일은 변경되지 않습니다. 파일 복원은 체크포인트에서 따로 합니다.';

  @override
  String history_branched(String id) {
    return '$id(으)로 분기됨';
  }

  @override
  String get history_open_chat => '채팅 열기';

  @override
  String get history_mutate_unsupported =>
      '분기와 되감기는 이 게이트웨이에 Hermes 0.23 이상이 필요합니다.';

  @override
  String get history_checkpoints => '체크포인트';

  @override
  String get history_checkpoints_none => '이 세션에는 파일 체크포인트가 없습니다.';

  @override
  String get history_checkpoints_unavailable => '이 게이트웨이에서는 체크포인트를 사용할 수 없습니다.';

  @override
  String get history_diff_none => '차이가 없습니다.';

  @override
  String get history_diff_loading => '변경 사항을 불러오는 중…';

  @override
  String get history_diff_failed => '변경 사항을 불러오지 못해 이 체크포인트를 아직 복원할 수 없습니다.';

  @override
  String get history_restore_checkpoint => '체크포인트 복원';

  @override
  String get history_restore_title => '이 체크포인트 복원';

  @override
  String get history_restore_body =>
      '이 체크포인트 이후 에이전트가 변경한 파일이 당시 상태로 돌아갑니다. 직접 변경한 내용은 유지됩니다. 이후 채팅 메시지도 삭제될 수 있습니다. 대화는 분기되지 않습니다.';

  @override
  String get history_restore_body_all =>
      '세션 폴더의 모든 파일이 직접 변경한 내용까지 포함해 이 체크포인트로 돌아갑니다. 이후 채팅 메시지도 삭제될 수 있습니다. 대화는 분기되지 않습니다.';

  @override
  String get history_restore_own_edits => '내가 편집한 내용도 되돌리기';

  @override
  String get history_restored => '체크포인트를 복원했습니다.';

  @override
  String history_restored_removed(int count) {
    return '체크포인트를 복원했습니다. 채팅 메시지 $count개가 삭제되었습니다.';
  }

  @override
  String get history_export => '내보내기';

  @override
  String get history_export_redact => '토큰 가리기';

  @override
  String get history_export_action => '대화 기록 내보내기';

  @override
  String get history_export_saved => '대화 기록을 저장했습니다.';

  @override
  String get history_export_unsupported =>
      '내보내기는 이 게이트웨이에 Hermes 0.23 이상이 필요합니다.';

  @override
  String get history_import_unsupported =>
      '이 게이트웨이는 Claude 및 Codex 가져오기를 지원하지 않습니다.';

  @override
  String history_import_destination(String profile) {
    return '대상 프로필: $profile.';
  }

  @override
  String history_import_reading(String host, String profile, int count) {
    return '$host에서 읽는 중 · 대상 프로필: $profile. 읽지 못한 로그: $count개.';
  }

  @override
  String get history_import_all => '전체';

  @override
  String history_import_scan_failed(String reason) {
    return '호스트 세션을 검색할 수 없습니다: $reason';
  }

  @override
  String get history_import_none =>
      '이 호스트에서 Claude Code 또는 Codex 세션을 찾지 못했습니다.';

  @override
  String get history_import_no_match => '일치하는 호스트 세션이 없습니다.';

  @override
  String history_import_preview_failed(String reason) {
    return '세션을 미리 볼 수 없습니다: $reason';
  }

  @override
  String get history_import_open => '가져온 세션 열기';

  @override
  String get history_import_action => '선택한 세션 가져오기';

  @override
  String get history_import_title => '이 세션 가져오기';

  @override
  String history_import_body(String profile) {
    return '이 Claude 또는 Codex 세션을 이 게이트웨이의 프로필 \"$profile\"(으)로 복사합니다.';
  }

  @override
  String history_import_body_existing(String profile) {
    return '이 세션은 이미 \"$profile\"(으)로 가져왔습니다. 기존 사본으로 계속합니다.';
  }

  @override
  String history_imported(String id) {
    return '$id(으)로 가져옴';
  }

  @override
  String history_imported_already(String id) {
    return '이미 $id(으)로 가져옴';
  }

  @override
  String history_import_directory(String path) {
    return '디렉터리: $path';
  }

  @override
  String history_import_preview_partial(int shown, int total) {
    return '미리보기는 $total개 중 $shown개를 표시합니다.';
  }

  @override
  String history_failed(String reason) {
    return '완료할 수 없습니다: $reason';
  }

  @override
  String get history_error_unavailable =>
      '게이트웨이가 지금 이 작업을 수행할 수 없습니다. 다시 시도하세요.';

  @override
  String get history_error_unsupported => '이 게이트웨이는 이 작업을 지원하지 않습니다.';

  @override
  String get history_error_denied => '이 게이트웨이가 요청을 거부했습니다.';

  @override
  String get history_error_changed =>
      '이 페이지가 열려 있는 동안 채팅이 변경되었습니다. 새로 고친 후 다시 시도하세요.';

  @override
  String get history_error_unbound => '이 채팅이 게이트웨이에서 열려 있지 않습니다. 연 후 다시 시도하세요.';

  @override
  String get history_error_invalid => '게이트웨이가 이 앱에서 읽을 수 없는 응답을 보냈습니다.';

  @override
  String ng_dock_kanban(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '칸반 카드 $count개',
      one: '칸반 카드 1개',
    );
    return '$_temp0';
  }

  @override
  String ng_dock_kanban_done(int count) {
    return '$count개 완료';
  }

  @override
  String get ng_show_kanban => '칸반 카드 표시';

  @override
  String get ng_hide_kanban => '칸반 카드 숨기기';

  @override
  String get ng_kanban_status_triage => '분류';

  @override
  String get ng_kanban_status_todo => '할 일';

  @override
  String get ng_kanban_status_scheduled => '예약됨';

  @override
  String get ng_kanban_status_ready => '준비됨';

  @override
  String get ng_kanban_status_running => '실행 중';

  @override
  String get ng_kanban_status_blocked => '차단됨';

  @override
  String get ng_kanban_status_review => '검토 중';

  @override
  String get ng_kanban_status_done => '완료';

  @override
  String get ng_kanban_status_archived => '보관됨';

  @override
  String ng_kanban_open_card(String title) {
    return '칸반에서 $title 열기';
  }

  @override
  String ng_kanban_show_all(int count) {
    return '$count개 모두 표시';
  }

  @override
  String ng_kanban_this_chat(int count) {
    return '이 채팅($count)';
  }

  @override
  String get ng_kanban_close => '칸반 닫기';

  @override
  String get ng_kanban_block_no_dashboard =>
      '이 연결에는 대시보드 접근 권한이 없어 카드 상태가 실시간으로 표시되지 않으며 보드를 열 수 없습니다.';

  @override
  String get ng_kanban_block_unsupported =>
      '이 게이트웨이에서 칸반이 켜져 있지 않습니다. 칸반 플러그인을 사용 설정하면 실시간 상태를 보고 보드를 열 수 있습니다.';

  @override
  String get ng_kanban_block_denied => '카드의 실시간 상태를 보고 보드를 열려면 대시보드에 로그인하세요.';

  @override
  String get ng_kanban_block_insecure =>
      '칸반에는 HTTPS 또는 로컬 연결이 필요하므로 카드 상태가 실시간으로 표시되지 않으며 보드를 열 수 없습니다.';

  @override
  String get ng_kanban_block_unreachable =>
      '이 게이트웨이의 칸반에 연결할 수 없습니다. 카드 상태가 최신이 아닐 수 있습니다.';

  @override
  String get ng_kanban_block_stale =>
      '연결이 변경되었습니다. 카드의 실시간 상태를 보려면 이 채팅을 다시 여세요.';

  @override
  String get ng_cards_kanban_notice_dismiss => '이 채팅에서 이 알림 숨기기';

  @override
  String get ng_cards_kanban_notice_setting_title => 'Kanban을 사용할 수 없을 때 경고';

  @override
  String get ng_cards_kanban_notice_setting_subtitle =>
      'Kanban 카드 상태가 실시간이 아닌 이유를 채팅에 한 줄로 표시합니다.';

  @override
  String get ng_sidebar_attention_first_title => '내 확인이 필요한 채팅 먼저 표시';

  @override
  String get ng_sidebar_attention_first_subtitle =>
      '사이드바에서 승인이나 답변을 기다리는 채팅을 먼저 표시하고 각 채팅에 무엇이 필요한지 알려 줍니다.';

  @override
  String get ng_bots_tab_roster => '봇 목록';

  @override
  String get ng_bots_tab_rooms => '룸';

  @override
  String get ng_bots_tab_screen => '화면';

  @override
  String get ng_bots_tab_routines => '루틴';

  @override
  String ng_bots_rooms_load_failed(String error) {
    return '룸을 불러올 수 없습니다: $error';
  }

  @override
  String ng_bots_routines_load_failed(String error) {
    return '루틴을 불러올 수 없습니다: $error';
  }

  @override
  String ng_bots_desktop_failed(String error) {
    return 'Bot Desktop: $error';
  }

  @override
  String get ng_bots_install_not_started => '게이트웨이가 설치를 시작하지 않았습니다.';

  @override
  String ng_bots_install_failed_error(String error) {
    return '설치 실패: $error';
  }

  @override
  String get ng_bots_install_cancelled => '설치가 취소되었습니다.';

  @override
  String get ng_bots_install_no_sudo =>
      '게이트웨이 호스트에서 sudo를 사용할 수 없습니다. 위 명령을 해당 호스트에서 실행한 다음 새로 고침하세요.';

  @override
  String ng_bots_install_exit_code(String code) {
    return '설치에 실패했습니다(종료 코드 $code).';
  }

  @override
  String ng_bots_install_done(String bot) {
    return '$bot에 Bot Desktop을 설치했습니다';
  }

  @override
  String get ng_bots_start_failed => '시작 실패';

  @override
  String ng_bots_stop_title(String bot) {
    return '$bot의 Bot Desktop을 중지할까요?';
  }

  @override
  String get ng_bots_stop_human_held =>
      '누군가 이 화면을 제어하고 있습니다. 중지하면 해당 세션이 종료되고 화면에 열려 있는 모든 항목이 닫힙니다.';

  @override
  String get ng_bots_stop_body => '봇 화면에 열려 있는 모든 항목이 닫힙니다.';

  @override
  String get ng_bots_stop_refused => '중지가 거부되었습니다';

  @override
  String get ng_bots_take_over_reason => 'Ares에서 제어권 가져오기';

  @override
  String ng_bots_take_over_failed(String error) {
    return '제어권 가져오기 실패: $error';
  }

  @override
  String ng_bots_force_hand_back_title(String bot) {
    return '$bot의 화면을 봇에게 돌려줄까요?';
  }

  @override
  String get ng_bots_force_hand_back_body =>
      '사람이 이 화면을 제어하고 있습니다. 아직 사용 중이라면 제어권을 잃게 됩니다.';

  @override
  String get ng_bots_hand_back => '제어권 돌려주기';

  @override
  String get ng_bots_hand_back_failed => '제어권 반환 실패';

  @override
  String get ng_bots_adopt_title => '새 샌드박스 이미지를 적용할까요?';

  @override
  String ng_bots_adopt_body(String bot, String current, String target) {
    return '$bot의 이미지가 $current에서 $target(으)로 변경됩니다. 다음 터미널 호출 시 컨테이너가 다시 생성되며, 현재 컨테이너에만 보관된 항목은 손실됩니다.';
  }

  @override
  String get ng_bots_adopt_image => '이미지 적용';

  @override
  String get ng_bots_image_switch_failed => '이미지 전환 실패';

  @override
  String get ng_bots_keep_refused => '유지가 거부되었습니다';

  @override
  String ng_bots_chat_open_failed(String error) {
    return 'Bot Chat을 열 수 없습니다: $error';
  }

  @override
  String ng_bots_title(String connection) {
    return '봇 · $connection';
  }

  @override
  String get ng_bots_protocol_tooltip =>
      '게이트웨이가 팀원 메시징 프로토콜을 직접 주입합니다 — 추가 SOUL.md 프로토콜은 전송되지 않습니다.';

  @override
  String ng_bots_unavailable(String reason) {
    return '봇을 사용할 수 없습니다($reason)';
  }

  @override
  String get ng_bots_account_changed => '계정이 변경되었습니다. 다시 연결하거나 새로 고침하세요.';

  @override
  String get ng_bots_try_refresh =>
      '새로 고침해 보세요. 문제가 계속되면 게이트웨이가 봇을 지원하지 않을 수 있습니다.';

  @override
  String get ng_bots_search => '봇 검색';

  @override
  String get ng_bots_none_found => '봇을 찾을 수 없습니다.';

  @override
  String get ng_bots_no_model => '모델 없음';

  @override
  String ng_bots_skill_count(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '스킬 $count개',
      one: '스킬 $count개',
    );
    return '$_temp0';
  }

  @override
  String get ng_bots_bot_chat => 'Bot Chat';

  @override
  String ng_bots_install_id(String id, String protocol) {
    return '게이트웨이가 보고한 설치 ID: $id · bot_mode_protocol: $protocol';
  }

  @override
  String get ng_bots_protocol_note =>
      'bot_mode_protocol이 설정되면 게이트웨이가 팀원 메시징 프로토콜을 주입합니다. 핸들: default→hermes, 그 외에는 프로필 이름입니다.';

  @override
  String get ng_bots_no_rooms => '아직 룸이 없습니다. 봇 목록에서 만드세요.';

  @override
  String ng_bots_member_count(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '멤버 $count명',
      one: '멤버 $count명',
    );
    return '$_temp0';
  }

  @override
  String get ng_bots_room_disbanded => '해산됨';

  @override
  String get ng_bots_room_adopted => '채택됨';

  @override
  String get ng_bots_rooms_gateway => '게이트웨이 룸';

  @override
  String get ng_bots_rooms_desktop => '데스크톱 주도 룸';

  @override
  String ng_bots_rooms_gateway_body(String methods) {
    return '룸은 게이트웨이가 소유합니다. 메서드: $methods.';
  }

  @override
  String get ng_bots_rooms_no_seat =>
      '이 게이트웨이에서는 룸을 운영하지 못할 수 있습니다(상주 프로세스 필요).';

  @override
  String get ng_bots_rooms_fallback =>
      '기존 폴백: 데스크톱이 그룹 라운드를 진행합니다(여기서 새로 만들지 않음).';

  @override
  String get ng_bots_create_room => '룸 만들기';

  @override
  String get ng_bots_refresh_rooms => '룸 새로 고침';

  @override
  String get ng_bots_room_created => '룸을 만들었습니다';

  @override
  String ng_bots_room_refused(String reason) {
    return '룸 만들기가 거부되었습니다($reason)';
  }

  @override
  String ng_bots_room_failed(String error) {
    return '룸 만들기 실패: $error';
  }

  @override
  String get ng_bots_bot => '봇';

  @override
  String get ng_bots_screen_unavailable => '화면 상태를 사용할 수 없음';

  @override
  String get ng_bots_screen_unavailable_body =>
      '봇 화면을 시작하면 썸네일을 볼 수 있고, 직접 사용하려면 제어권을 가져오세요.';

  @override
  String get ng_bots_take_over_note =>
      '제어권 가져오기를 누르면 실시간 화면이 열리고 화면 제어권이 사용자에게 넘어옵니다. 실시간 화면을 닫거나, 이 페이지를 나가거나, 앱을 백그라운드로 보내면 제어권이 봇에게 돌아갑니다.';

  @override
  String get ng_bots_not_installed => '설치되지 않음';

  @override
  String get ng_bots_unsupported_host => '지원되지 않는 호스트';

  @override
  String ng_bots_pid(String pid) {
    return 'pid $pid';
  }

  @override
  String ng_bots_missing(String items) {
    return '누락: $items';
  }

  @override
  String ng_bots_blocked(String reason) {
    return '차단됨: $reason';
  }

  @override
  String get ng_bots_no_switch => '대기 중인 샌드박스 이미지 전환이 없습니다.';

  @override
  String ng_bots_switch_image(String current, String target) {
    return '이미지 전환: $current → $target';
  }

  @override
  String get ng_bots_bot_in_control => '봇이 제어 중';

  @override
  String get ng_bots_person_in_control => '사람이 제어 중';

  @override
  String get ng_bots_installing => '게이트웨이 호스트에 Bot Desktop을 설치하는 중…';

  @override
  String get ng_bots_install_unfinished => '설치가 완료되지 않았습니다';

  @override
  String get ng_bots_install => '설치';

  @override
  String get ng_bots_start => '시작';

  @override
  String get ng_bots_take_over => '제어권 가져오기';

  @override
  String get ng_bots_keep_image => '현재 이미지 유지';

  @override
  String ng_bots_missing_pieces(String items) {
    return '게이트웨이에서 누락된 구성 요소를 보고했습니다: $items';
  }

  @override
  String get ng_bots_install_missing => '누락된 구성 요소 설치';

  @override
  String get ng_bots_thumbnail_unavailable => '썸네일을 사용할 수 없음';

  @override
  String get ng_bots_thumbnail_title => '화면 썸네일(실시간)';

  @override
  String get ng_bots_thumbnail_suppressed =>
      '사람이 화면을 제어하는 동안에는 썸네일이 표시되지 않습니다.';

  @override
  String get ng_bots_thumbnail_pending => '썸네일을 아직 사용할 수 없습니다.';

  @override
  String ng_bots_routines_of(String bot) {
    return '$bot · 루틴';
  }

  @override
  String get ng_bots_add_routine => '루틴 추가';

  @override
  String get ng_bots_no_routines => '이 봇에는 루틴이 없습니다.';

  @override
  String get ng_bots_routines_note =>
      '루틴은 봇의 프로필 저장소가 소유하는 [bot:<name>] 태그가 지정된 작업입니다. 기존 위임 루틴은 로드 시 강제로 일시 중지됩니다.';

  @override
  String ng_bots_routine_last(String status) {
    return '마지막: $status';
  }

  @override
  String ng_bots_routine_next(String time) {
    return '다음: $time';
  }

  @override
  String ng_bots_routine_error(String error) {
    return '오류: $error';
  }

  @override
  String ng_bots_remove_routine_title(String routine) {
    return '루틴 $routine을(를) 삭제할까요?';
  }

  @override
  String ng_bots_remove_routine_body(String bot) {
    return '이 루틴이 $bot의 일정에서 삭제됩니다. 이 작업은 되돌릴 수 없습니다.';
  }

  @override
  String ng_bots_routine_action_failed(String action, String error) {
    return '$action 실패: $error';
  }

  @override
  String get ng_bots_not_connected => '연결되지 않았습니다.';

  @override
  String ng_bots_add_failed(String error) {
    return '추가 실패: $error';
  }

  @override
  String get ng_bots_routine_added => '루틴을 추가했습니다';

  @override
  String get ng_bots_routine_enabled => '사용 중';

  @override
  String get ng_bots_routine_paused => '일시 중지됨';

  @override
  String ng_bots_path(String path) {
    return '경로: $path';
  }

  @override
  String get ng_bots_chat_present => 'Bot Chat 있음';

  @override
  String get ng_bots_chat_missing => 'Bot Chat 없음';

  @override
  String ng_bots_last_session(String preview) {
    return '마지막 세션: $preview';
  }

  @override
  String get ng_bots_open_chat => 'Bot Chat 열기';

  @override
  String get ng_bots_desktop => 'Bot Desktop';

  @override
  String get ng_bots_room_name => '룸 이름';

  @override
  String get ng_bots_select_member => '멤버를 한 명 이상 선택하세요.';

  @override
  String get ng_bots_sudo_title => '관리자 암호';

  @override
  String ng_bots_sudo_body(String bot) {
    return '$bot에 Bot Desktop을 설치하려면 게이트웨이 호스트에서 sudo가 필요합니다. 암호는 이번 설치를 위해 해당 게이트웨이에만 전송되며 저장되지 않습니다.';
  }

  @override
  String get ng_bots_sudo_password => 'sudo 암호';

  @override
  String get ng_bots_new_routine => '새 루틴';

  @override
  String get ng_bots_routine_title => '제목';

  @override
  String get ng_bots_routine_instruction => '지시 사항';

  @override
  String get ng_bots_cron => 'cron 표현식';

  @override
  String get ng_bots_interval => '간격';

  @override
  String get ng_bots_cron_help => '0 9 * * *: 매일 09:00에 실행됩니다';

  @override
  String get ng_bots_every => '반복 주기';

  @override
  String get ng_bots_unit_minutes => '분';

  @override
  String get ng_bots_unit_hours => '시간';

  @override
  String get ng_bots_unit_days => '일';

  @override
  String get ng_bots_stop_after => '중지 전 실행 횟수';

  @override
  String get ng_bots_stop_after_help => '계속 실행하려면 비워 두세요';

  @override
  String get ng_bots_send_results => '결과 보낼 곳';

  @override
  String get ng_bots_run_history => '실행 기록만';

  @override
  String get ng_bots_continuity => '이전 실행에서 이어서 진행';

  @override
  String get ng_bots_account_changed_refresh =>
      '계정이 변경되었습니다. 계속하기 전에 새로 고침하세요.';

  @override
  String ng_bots_room_load_failed(String error) {
    return '룸을 불러올 수 없습니다: $error';
  }

  @override
  String ng_bots_send_failed(String error) {
    return '전송 실패: $error';
  }

  @override
  String ng_bots_stop_failed(String error) {
    return '중지 실패: $error';
  }

  @override
  String get ng_bots_stop_room => '룸 중지';

  @override
  String get ng_bots_send_message => '메시지 보내기';

  @override
  String get ng_bots_room_hint => '룸에 메시지 보내기(@handle로 멤버 멘션)';

  @override
  String get ng_bots_history => '기록';

  @override
  String ng_bots_revision(String revision) {
    return '리비전 $revision';
  }

  @override
  String ng_bots_last_error(String error) {
    return '마지막 오류: $error';
  }

  @override
  String get ng_bots_members => '멤버';

  @override
  String get ng_bots_room_context => '룸 컨텍스트';

  @override
  String ng_bots_purpose(String purpose) {
    return '목적: $purpose';
  }

  @override
  String ng_bots_notes(String notes) {
    return '메모: $notes';
  }

  @override
  String ng_bots_routing(String routing) {
    return '라우팅: $routing';
  }

  @override
  String ng_bots_lead(String member) {
    return '리더 $member';
  }

  @override
  String get ng_bots_viewer_you_control =>
      '이 화면을 직접 제어하고 있습니다. 제어권을 돌려줄 때까지 봇은 대기합니다.';

  @override
  String get ng_bots_viewer_handed_back => '제어권이 봇에게 돌아갔습니다.';

  @override
  String get ng_bots_viewer_background => '앱이 포그라운드를 벗어나 제어권이 봇에게 돌아갔습니다.';

  @override
  String get ng_bots_viewer_taken => '다른 사람이 이 화면의 제어권을 가져갔습니다.';

  @override
  String get ng_bots_viewer_lost => '실시간 보기 연결이 끊어져 제어권이 봇에게 돌아갔습니다.';

  @override
  String ng_bots_viewer_title(String bot) {
    return 'Bot Desktop · $bot';
  }

  @override
  String get ng_bots_viewer_type_hint => '봇 화면에 입력';

  @override
  String get ng_bots_viewer_type => '입력';

  @override
  String get ng_bots_viewer_enter => 'Enter';

  @override
  String get ng_bots_viewer_backspace => 'Backspace';

  @override
  String get ng_more_kanban => '칸반';

  @override
  String get ng_more_kanban_subtitle => '보드, 작업 종속성, 워커 할당 및 로그';

  @override
  String get ng_agents => '에이전트';

  @override
  String ng_agents_title(String connection) {
    return '에이전트 · $connection';
  }

  @override
  String get ng_pantheon_change => '아바타 변경';

  @override
  String get ng_pantheon_tone_theme => '내 테마';

  @override
  String get ng_pantheon_tone_mono => '모노';

  @override
  String get ng_pantheon_suggested => '추천';

  @override
  String get ng_pantheon_publish => '다른 앱용 사진으로도 저장';

  @override
  String get ng_pantheon_saved_local =>
      '이 기기에만 저장했습니다. 이 게이트웨이는 아바타를 저장할 수 없습니다.';

  @override
  String get ng_pantheon_save_failed => '아바타를 저장하지 못했습니다.';

  @override
  String ng_agents_count(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '에이전트 $count개',
    );
    return '$_temp0';
  }

  @override
  String get ng_agents_pick => '에이전트를 선택하면 채팅이 열립니다.';

  @override
  String get ng_agents_details => '에이전트 세부 정보';

  @override
  String get ng_more_bots => '봇';

  @override
  String get ng_more_bots_subtitle => '봇 목록, 룸, 루틴 및 Bot Desktop';

  @override
  String get ng_slash_kanban => '칸반 보드 열기';

  @override
  String get ng_slash_bots => '봇 열기';

  @override
  String ng_board_card_count(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '카드 $count개',
      one: '카드 $count개',
    );
    return '$_temp0';
  }

  @override
  String ng_board_event_toast(String task, String event) {
    return '칸반 $task: $event';
  }

  @override
  String get ng_board_task => '작업';

  @override
  String ng_board_refused_http(String status) {
    return '작업이 거부되었습니다(HTTP $status).';
  }

  @override
  String get ng_board_err_unsupported => '이 게이트웨이에서 칸반 플러그인이 활성화되어 있지 않습니다.';

  @override
  String get ng_board_err_denied => '이 게이트웨이에서 로그인 또는 권한이 필요합니다.';

  @override
  String get ng_board_err_stale => '게이트웨이 소유자가 변경되었습니다. 계속하기 전에 새로 고침하세요.';

  @override
  String get ng_board_err_insecure => '칸반 작업 공간 작업에는 HTTPS(또는 루프백)가 필요합니다.';

  @override
  String get ng_board_err_unreachable => '이 게이트웨이의 칸반 서비스에 연결할 수 없습니다.';

  @override
  String get ng_board_err_failed => '작업에 실패했습니다. 새로 고침한 후 다시 시도하세요.';

  @override
  String ng_board_block_title(String task) {
    return '$task 차단';
  }

  @override
  String get ng_board_block_reason => '차단 사유';

  @override
  String get ng_board_block_hint => '이 카드를 막고 있는 것은 무엇인가요?';

  @override
  String ng_board_review_title(String task) {
    return '$task 검토 요청';
  }

  @override
  String get ng_board_review_summary => '검토 요약';

  @override
  String get ng_board_review_hint => '무엇을 구현하고 검증했나요?';

  @override
  String ng_board_move_title(String cards, String column) {
    return '$cards를 $column(으)로 이동할까요?';
  }

  @override
  String ng_board_move_body(String board) {
    return '$board에서 선택한 모든 카드의 열이 변경됩니다. 실행 중인 카드는 실행이 중지됩니다.';
  }

  @override
  String get ng_board_move => '이동';

  @override
  String ng_board_moved(String column) {
    return '카드를 $column(으)로 이동했습니다';
  }

  @override
  String ng_board_unassign_title(String cards) {
    return '$cards의 할당을 해제할까요?';
  }

  @override
  String ng_board_assign_title(String cards, String profile) {
    return '$cards를 @$profile에게 할당할까요?';
  }

  @override
  String get ng_board_assign_body => '실행 중인 카드는 먼저 회수되며, 해당 워커는 중지됩니다.';

  @override
  String get ng_board_unassign => '할당 해제';

  @override
  String get ng_board_assign => '할당';

  @override
  String get ng_board_unassigned_done => '선택한 카드의 할당을 해제했습니다';

  @override
  String ng_board_assigned_done(String profile) {
    return '@$profile에게 할당했습니다';
  }

  @override
  String ng_board_archive_title(String cards) {
    return '$cards를 보관할까요?';
  }

  @override
  String ng_board_archive_body(String board) {
    return '보관된 카드는 $board에서 제외됩니다. 다시 보려면 보관됨을 켜세요.';
  }

  @override
  String get ng_board_archived_done => '선택한 카드를 보관했습니다';

  @override
  String ng_board_delete_title(String cards) {
    return '$cards를 삭제할까요?';
  }

  @override
  String ng_board_delete_body(String board) {
    return '선택한 카드가 $board에서 영구적으로 삭제됩니다.';
  }

  @override
  String ng_board_deleted(String cards) {
    return '$cards를 삭제했습니다.';
  }

  @override
  String ng_board_partial_failure(String failed, String total, String reason) {
    return '$total개 중 $failed개 실패: $reason';
  }

  @override
  String get ng_board_refused => '거부됨';

  @override
  String ng_board_dispatched(
    String spawned,
    String promoted,
    String reclaimed,
  ) {
    return '디스패치 완료: $spawned개 생성, $promoted개 승격, $reclaimed개 회수.';
  }

  @override
  String ng_board_board_archived(String board) {
    return '$board 보드를 보관했습니다';
  }

  @override
  String ng_board_board_archived_to(String path) {
    return '$path에 보관했습니다';
  }

  @override
  String ng_board_exported(String board, String archive) {
    return '$board 보드를 $archive(으)로 내보냈습니다';
  }

  @override
  String ng_board_imported(String board, String warnings) {
    return '$board 보드를 가져왔습니다$warnings';
  }

  @override
  String ng_board_created(String task) {
    return '$task을(를) 만들었습니다';
  }

  @override
  String get ng_board_orchestration_saved => '칸반 오케스트레이션을 저장했습니다';

  @override
  String get ng_board_auto_describe_unavailable => '자동 설명을 사용할 수 없음';

  @override
  String ng_board_description_updated(String profile) {
    return '@$profile 설명을 업데이트했습니다';
  }

  @override
  String ng_board_title(String board) {
    return '칸반 · $board';
  }

  @override
  String ng_board_active(String count) {
    return '$count개 활성';
  }

  @override
  String get ng_board_dispatch => '준비된 작업 지금 디스패치';

  @override
  String get ng_board_orchestration => '오케스트레이션 및 워커';

  @override
  String get ng_board_new_task => '새 작업';

  @override
  String get ng_board_enable_plugin =>
      '보드 라우터를 활성화하려면 이 게이트웨이의 기능 → 플러그인에서 번들 \"kanban\" 플러그인을 사용 설정하세요.';

  @override
  String get ng_board_filter => '작업 필터…';

  @override
  String get ng_board_all_assignees => '모든 담당자';

  @override
  String get ng_board_unassigned => '미할당';

  @override
  String get ng_board_running_by_profile => '프로필별 실행 중';

  @override
  String get ng_board_select => '선택';

  @override
  String ng_board_selected_chip(String count) {
    return '선택됨($count)';
  }

  @override
  String get ng_board_locked_column => '관리되는 열 — 끌어서 놓기 비활성화됨';

  @override
  String ng_board_add_to(String column) {
    return '$column에 추가';
  }

  @override
  String ng_board_collapse(String column) {
    return '$column 접기';
  }

  @override
  String ng_board_column_empty(String column) {
    return '$column 작업 없음';
  }

  @override
  String get ng_board_drop_here => '놓기 또는 + 작업';

  @override
  String get ng_board_card_actions => '카드 작업';

  @override
  String get ng_board_open_details => '세부 정보 열기';

  @override
  String get ng_board_select_card => '카드 선택';

  @override
  String ng_board_move_to(String column) {
    return '$column(으)로 이동';
  }

  @override
  String get ng_board_parked => '보류됨';

  @override
  String ng_board_blocked_by(String count) {
    return '$count개 항목에 의해 차단됨';
  }

  @override
  String get ng_board_goal_loop => '목표 루프';

  @override
  String ng_board_selected(String count) {
    return '$count개 선택됨';
  }

  @override
  String get ng_board_move_menu => '이동…';

  @override
  String get ng_board_assign_menu => '할당…';

  @override
  String get ng_board_new_board_title => '새 칸반 보드';

  @override
  String get ng_board_slug => '슬러그(소문자, 예: release-v5)';

  @override
  String get ng_board_display_name => '표시 이름';

  @override
  String get ng_board_linked_project => '연결된 프로젝트(선택 사항)';

  @override
  String get ng_board_none => '없음';

  @override
  String get ng_board_default_workdir => '호스트의 기본 작업 디렉터리(선택 사항)';

  @override
  String get ng_board_import_title => '보드 아카이브 가져오기';

  @override
  String get ng_board_import_path => '호스트의 .tar.gz 아카이브 경로';

  @override
  String get ng_board_import => '가져오기';

  @override
  String ng_board_edit_board(String board) {
    return '$board 편집';
  }

  @override
  String get ng_board_name => '이름';

  @override
  String get ng_board_description => '설명';

  @override
  String get ng_board_workdir_clear => '기본 작업 디렉터리(비워 두면 지워짐)';

  @override
  String get ng_board_boards => '칸반 보드';

  @override
  String get ng_board_new_board => '새 보드';

  @override
  String get ng_board_search_boards => '보드 검색…';

  @override
  String get ng_board_unpin => '탭 고정 해제';

  @override
  String get ng_board_pin => '탭 고정';

  @override
  String ng_board_archive_board_title(String board) {
    return '$board 보드를 보관할까요?';
  }

  @override
  String ng_board_archive_board_body(String cards) {
    return '보드와 해당 $cards가 보드 목록에서 제외됩니다. 게이트웨이는 호스트에 아카이브를 보관합니다.';
  }

  @override
  String get ng_board_edit_metadata => '메타데이터 편집';

  @override
  String get ng_board_export => '호스트에 .tar.gz 내보내기';

  @override
  String get ng_board_move_pin_left => '고정 탭을 왼쪽으로 이동';

  @override
  String get ng_board_archive_board => '보드 보관';

  @override
  String get ng_board_new_task_title => '새 칸반 작업';

  @override
  String get ng_board_title_required => '제목 *';

  @override
  String get ng_board_spec => '사양 및 인수 기준';

  @override
  String get ng_board_estimate => '추정';

  @override
  String ng_board_estimate_draft(String complexity, String tokens) {
    return '복잡도 $complexity(~$tokens 토큰 — 토큰 추정치일 뿐이며 달러 비용 산정이 아닙니다)';
  }

  @override
  String get ng_board_estimate_unavailable => '추정을 사용할 수 없음';

  @override
  String get ng_board_initial_column => '초기 열';

  @override
  String get ng_board_worker_assignee => '담당 워커';

  @override
  String get ng_board_parked_unassigned => '보류됨(미할당)';

  @override
  String get ng_board_priority => '우선순위';

  @override
  String get ng_board_workspace => '작업 공간';

  @override
  String get ng_board_scratch => '스크래치';

  @override
  String get ng_board_worktree => 'Git 워크트리';

  @override
  String get ng_board_shared_dir => '공유 디렉터리';

  @override
  String get ng_board_workspace_path => '호스트 작업 공간 경로';

  @override
  String get ng_board_parent => '상위 종속성(선택 사항)';

  @override
  String get ng_board_skills => '고정 스킬(쉼표로 구분, 선택 사항)';

  @override
  String get ng_board_provider_override => '제공자 재정의';

  @override
  String get ng_board_model_override => '모델 재정의';

  @override
  String get ng_board_reasoning => '추론 강도';

  @override
  String get ng_board_profile_default => '프로필 기본값';

  @override
  String get ng_board_xhigh => '매우 높음';

  @override
  String get ng_board_goal_mode => '목표 루프 모드';

  @override
  String get ng_board_goal_turns => '목표 최대 턴 수(빈칸 = 기본값)';

  @override
  String get ng_board_create_task => '작업 만들기';

  @override
  String get ng_board_orchestration_title => '오케스트레이션 및 워커 프로필';

  @override
  String ng_board_orchestrator(String profile) {
    return '오케스트레이터 프로필(확인됨: $profile)';
  }

  @override
  String get ng_board_inherit_default => '활성 기본값 상속';

  @override
  String ng_board_default_assignee(String profile) {
    return '기본 담당자(확인됨: $profile)';
  }

  @override
  String get ng_board_auto_decompose => '분류 카드 자동 분해';

  @override
  String get ng_board_auto_decompose_help =>
      '분류 작업에 설정된 kanban_decomposer 모델을 사용합니다';

  @override
  String get ng_board_save_orchestration => '오케스트레이션 저장';

  @override
  String get ng_board_worker_descriptions => '워커 전문 분야 설명';

  @override
  String ng_board_worker_label(String profile, String model, String skills) {
    return '@$profile($model · $skills)';
  }

  @override
  String get ng_board_default_model => '기본 모델';

  @override
  String get ng_board_save_description => '설명 저장';

  @override
  String get ng_board_auto_describe => '스킬 및 페르소나에서 자동 설명';

  @override
  String get ng_board_manual_block => '운영자 수동 차단';

  @override
  String get ng_board_requested_review => '검토 요청됨';

  @override
  String ng_board_requeue_title(String task) {
    return '$task을(를) 다시 대기열에 넣을까요?';
  }

  @override
  String get ng_board_requeue_body => '이 카드를 실행 중인 워커가 중지되고 카드는 대기열로 돌아갑니다.';

  @override
  String get ng_board_requeue => '다시 대기열에 추가';

  @override
  String ng_board_reassign_title(String task, String profile) {
    return '$task을(를) @$profile에게 재할당할까요?';
  }

  @override
  String get ng_board_reassign_body => '이 카드는 실행 중이므로 먼저 해당 워커가 중지됩니다.';

  @override
  String get ng_board_reassign => '재할당';

  @override
  String ng_board_saved_task(String task) {
    return '작업 $task을(를) 저장했습니다';
  }

  @override
  String get ng_board_commented_requeued => '댓글을 게시하고 작업을 다시 대기열에 추가했습니다';

  @override
  String get ng_board_commented => '댓글을 게시했습니다';

  @override
  String ng_board_requeued(String task) {
    return '$task을(를) 다시 대기열에 추가했습니다';
  }

  @override
  String get ng_board_decompose_failed => '분해에 실패했습니다.';

  @override
  String ng_board_decompose_failed_reason(String reason) {
    return '분해 실패: $reason';
  }

  @override
  String ng_board_decomposed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '하위 작업 $count개로 분해했습니다',
      one: '하위 작업 $count개로 분해했습니다',
    );
    return '$_temp0';
  }

  @override
  String get ng_board_no_children => '하위 작업이 생성되지 않았습니다.';

  @override
  String ng_board_no_children_reason(String reason) {
    return '하위 작업이 생성되지 않았습니다: $reason';
  }

  @override
  String ng_board_uploaded(String file) {
    return '$file을(를) 업로드했습니다';
  }

  @override
  String ng_board_linked_parent(String task) {
    return '상위 작업 $task을(를) 연결했습니다';
  }

  @override
  String ng_board_unlinked_parent(String task) {
    return '상위 작업 $task 연결을 제거했습니다';
  }

  @override
  String get ng_board_task_load_failed => '작업을 불러올 수 없습니다';

  @override
  String get ng_board_refresh_task => '작업 새로 고침';

  @override
  String get ng_board_tab_overview => '개요';

  @override
  String get ng_board_tab_comments => '댓글 및 링크';

  @override
  String get ng_board_tab_runs => '실행 및 로그';

  @override
  String get ng_board_tab_events => '이벤트';

  @override
  String get ng_board_decompose => '분해';

  @override
  String get ng_board_attach => '파일 첨부';

  @override
  String ng_board_estimate_task(
    String complexity,
    String tokens,
    String rationale,
  ) {
    return '추정: $complexity · ~$tokens 토큰($rationale) — 달러 비용 산정이 아닙니다.';
  }

  @override
  String get ng_board_no_rationale => '근거 없음';

  @override
  String get ng_board_status => '상태';

  @override
  String get ng_board_assignee => '담당자';

  @override
  String get ng_board_title_label => '제목';

  @override
  String get ng_board_body => '본문 / 사양';

  @override
  String get ng_board_save_changes => '변경 사항 저장';

  @override
  String get ng_board_clear_model => '모델 재정의 지우기';

  @override
  String ng_board_blocked_reason(String reason) {
    return '차단 사유: $reason';
  }

  @override
  String ng_board_result(String result) {
    return '결과: $result';
  }

  @override
  String ng_board_parents(String count) {
    return '차단 원인(상위 · $count)';
  }

  @override
  String get ng_board_add_parent => '+ 상위 작업 추가';

  @override
  String ng_board_children(String count) {
    return '차단 대상(하위 · $count)';
  }

  @override
  String ng_board_attachments(String count) {
    return '첨부 파일($count)';
  }

  @override
  String get ng_board_worker => '워커';

  @override
  String ng_board_comments(String count) {
    return '댓글($count)';
  }

  @override
  String get ng_board_comment_hint => '댓글 / 워커 지침 추가';

  @override
  String get ng_board_post_comment => '댓글 게시';

  @override
  String get ng_board_comment_requeue => '댓글 달고 다시 대기열에 추가';

  @override
  String ng_board_runs(String count) {
    return '실행($count)';
  }

  @override
  String get ng_board_no_runs => '아직 기록된 워커 실행이 없습니다.';

  @override
  String ng_board_run_error(String error) {
    return '오류: $error';
  }

  @override
  String ng_board_log_tail_truncated(String bytes) {
    return '워커 로그 끝부분($bytes B, 잘림)';
  }

  @override
  String ng_board_log_tail(String bytes) {
    return '워커 로그 끝부분($bytes B)';
  }

  @override
  String get ng_board_refresh_log => '로그 새로 고침';

  @override
  String get ng_board_no_log => '워커 로그 출력이 없습니다.';

  @override
  String get ng_board_no_events => '기록된 이벤트가 없습니다.';

  @override
  String get ng_bots_room_unknown => '알 수 없음';

  @override
  String get ng_bots_room_blocked => '차단됨';

  @override
  String get ng_bots_room_working => '작업 중';

  @override
  String get ng_bots_room_running => '실행 중';

  @override
  String get ng_bots_room_idle => '대기 중';

  @override
  String ng_board_run_title(String id, String profile, String outcome) {
    return '실행 #$id · @$profile · $outcome';
  }

  @override
  String get ng_bots_new_bot => '새 봇';

  @override
  String get ng_bots_new_bot_hint =>
      '자체 메모리, 스킬, 채팅을 가진 이름 있는 팀원입니다. 다른 에이전트에게 메시지를 보낼 수 있습니다.';

  @override
  String get ng_bots_field_name => '이름';

  @override
  String get ng_bots_field_title => '제목';

  @override
  String get ng_bots_field_description => '설명';

  @override
  String get ng_bots_description_hint => '이 봇이 무엇을 도와야 하나요?';

  @override
  String get ng_bots_name_invalid =>
      '소문자, 숫자, 하이픈, 밑줄을 사용하고 문자나 숫자로 시작하세요(최대 64자).';

  @override
  String ng_bots_name_taken(String name) {
    return '“$name”이라는 에이전트가 이미 있습니다.';
  }

  @override
  String ng_bots_profile_id(String id) {
    return '프로필 ID: $id';
  }

  @override
  String get ng_bots_advanced => '고급 — 모델, 스킬, 도구 세트, SOUL.md';

  @override
  String get ng_bots_clone_from => '복제할 프로필';

  @override
  String get ng_bots_clone_main => '기본 프로필(default)';

  @override
  String get ng_bots_fresh_profile => '새 프로필(기본 제공 스킬)';

  @override
  String get ng_bots_create_empty => '비어 있는 상태로 만들기(기본 제공 스킬 건너뛰기)';

  @override
  String get ng_bots_share_keys => '키와 계정을 기본 프로필과 공유';

  @override
  String get ng_bots_provider => '공급자';

  @override
  String get ng_bots_model => '모델';

  @override
  String get ng_bots_model_pair => '공급자와 모델을 모두 입력하세요.';

  @override
  String get ng_bots_fallback_hint => '이 에이전트의 모델을 사용할 수 없을 때 순서대로 시도합니다.';

  @override
  String ng_bots_fallback_create_failed(String name) {
    return '$name을(를) 만들었지만 대체 모델은 저장되지 않았습니다. 프로필 편집에서 추가하세요.';
  }

  @override
  String get ng_bots_soul => 'SOUL.md(선택 — 생성된 페르소나를 대체)';

  @override
  String get ng_bots_soul_edit => 'SOUL.md';

  @override
  String get ng_bots_creating => '만드는 중…';

  @override
  String get ng_bots_create_bot => '봇 만들기';

  @override
  String ng_bots_created(String name) {
    return '봇 “$name”을(를) 만들었습니다';
  }

  @override
  String get ng_bots_look_failed => '모양이 게이트웨이에 저장되지 않았습니다. 프로필 편집에서 설정하세요.';

  @override
  String ng_bots_request_failed(String reason) {
    return '게이트웨이가 받아들이지 않았습니다($reason).';
  }

  @override
  String get ng_bots_avatar_shape => '모양';

  @override
  String ng_bots_avatar_shape_n(int n) {
    return '모양 $n';
  }

  @override
  String get ng_bots_avatar_colour => '색상';

  @override
  String ng_bots_avatar_colour_n(int n) {
    return '색상 $n';
  }

  @override
  String get ng_bots_avatar_match_name => '이름에 맞추기';

  @override
  String get ng_bots_avatar_upload => '이미지 선택…';

  @override
  String get ng_bots_avatar_remove => '이미지 제거 — 모양 사용';

  @override
  String get ng_bots_avatar_too_large => '이미지가 너무 큽니다(최대 15MB).';

  @override
  String get ng_bots_avatar_unreadable => '이미지를 읽을 수 없습니다.';

  @override
  String get ng_bots_edit_profile => '프로필 편집';

  @override
  String ng_bots_edit_description(String name, String profile) {
    return '$name($profile)의 모양과 역할.';
  }

  @override
  String ng_bots_advanced_failed(String reason) {
    return '프로필 설정을 불러오지 못했습니다($reason).';
  }

  @override
  String get ng_bots_skills => '스킬';

  @override
  String get ng_bots_toolsets => '도구 세트';

  @override
  String get ng_bots_toolsets_hint => '모두(또는 하나도) 선택하지 않으면 기본 도구 세트 동작이 유지됩니다.';

  @override
  String get ng_bots_mcp_servers => 'MCP 서버';

  @override
  String get ng_bots_saving => '저장 중…';

  @override
  String get ng_bots_confirm_changes_title => '이 변경 사항을 저장할까요?';

  @override
  String get ng_bots_change_remove_image => '봇 이미지 제거';

  @override
  String get ng_bots_change_soul => 'SOUL.md 교체';

  @override
  String ng_bots_change_turn_off(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '스킬, 도구 세트 또는 MCP 서버 $count개 끄기',
    );
    return '$_temp0';
  }

  @override
  String ng_bots_updated(String name) {
    return '$name을(를) 업데이트했습니다';
  }

  @override
  String ng_bots_sections_failed(String sections) {
    return '일부 항목이 실패했습니다: $sections';
  }

  @override
  String get ng_bots_model_confirm_title => '모델을 전환할까요?';

  @override
  String get ng_bots_model_confirm_ok => '전환';

  @override
  String get ng_bots_model_not_switched => '모델이 전환되지 않았습니다.';

  @override
  String get ng_bots_section_new => '새 섹션';

  @override
  String get ng_bots_section_new_ellipsis => '새 섹션…';

  @override
  String get ng_bots_section_name => '섹션 이름';

  @override
  String get ng_bots_section_name_hint => '예: 고객';

  @override
  String get ng_bots_section_create => '만들기';

  @override
  String get ng_bots_section_rename => '섹션 이름 바꾸기';

  @override
  String get ng_bots_section_delete => '섹션 삭제';

  @override
  String get ng_bots_section_move_up => '위로 이동';

  @override
  String get ng_bots_section_move_down => '아래로 이동';

  @override
  String get ng_bots_section_unassigned => '미지정';

  @override
  String ng_bots_section_options(String name) {
    return '$name 섹션 옵션';
  }

  @override
  String get ng_bots_section_empty => '아직 봇이 없습니다. 봇에서 섹션으로 이동을 사용하세요.';

  @override
  String get ng_bots_section_move_to => '섹션으로 이동';

  @override
  String get ng_bots_section_remove => '섹션에서 제거';

  @override
  String ng_bots_section_deleted(String name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '“$name” 삭제됨 — 봇 $count개를 미지정으로 이동',
      zero: '“$name” 삭제됨',
    );
    return '$_temp0';
  }

  @override
  String get ng_bots_undo => '실행 취소';

  @override
  String ng_bots_section_move_failed(String reason) {
    return '봇을 이동하지 못했습니다($reason).';
  }

  @override
  String ng_bots_bot_actions(String name) {
    return '$name 작업';
  }

  @override
  String ng_bots_section_toggle(String name) {
    return '$name 표시 또는 숨기기';
  }

  @override
  String
  get release_core_transcript_reader_this_passage_is_no_longer_in_the_loaded =>
      '이 구절은 더 이상 불러온 범위에 포함되어 있지 않습니다.';

  @override
  String get release_core_transcript_reader_loaded_prompts => '불러온 프롬프트';

  @override
  String get release_core_transcript_reader_jump_to_latest => '최신으로 이동';

  @override
  String get release_core_transcript_reader_no_prompts_loaded =>
      '불러온 프롬프트가 없습니다';

  @override
  String get release_core_transcript_reader_find_in_loaded_messages =>
      '불러온 메시지에서 찾기';

  @override
  String get release_core_transcript_reader_previous_match => '이전 일치 항목';

  @override
  String get release_core_transcript_reader_next_match => '다음 일치 항목';

  @override
  String get release_core_transcript_reader_prompt_timeline => '프롬프트 타임라인';

  @override
  String get release_core_transcript_reader_close_find => '찾기 닫기';

  @override
  String get release_core_session_organisation_organise_chats => '채팅 정리';

  @override
  String get release_core_session_organisation_show_model_and_usage =>
      '모델 및 사용량 표시';

  @override
  String
  get release_core_session_files_view_connection_changed_reopen_files_on_the_new_connection =>
      '연결이 변경되었습니다. 새 연결에서 파일을 다시 여세요.';

  @override
  String
  get release_core_session_files_view_the_connection_or_session_changed_reopen_this_pane =>
      '연결 또는 세션이 변경되었습니다. 이 패널을 다시 여세요.';

  @override
  String
  get release_core_session_files_view_no_verified_host_working_directory_for_this_session =>
      '이 세션에 대해 확인된 호스트 작업 디렉터리가 없습니다.';

  @override
  String
  get release_core_session_files_view_the_gateway_denied_this_operation =>
      '게이트웨이가 이 작업을 거부했습니다.';

  @override
  String
  get release_core_session_files_view_this_gateway_does_not_support_this_operation =>
      '이 게이트웨이는 이 작업을 지원하지 않습니다.';

  @override
  String
  get release_core_session_files_view_the_file_owner_or_working_directory_changed_reload =>
      '파일, 소유자 또는 작업 디렉터리가 변경되었습니다. 다시 불러와 검토하세요.';

  @override
  String
  get release_core_session_files_view_the_gateway_returned_an_unsafe_path_or_invalid =>
      '게이트웨이가 안전하지 않은 경로 또는 잘못된 파일 응답을 반환했습니다.';

  @override
  String
  get release_core_session_files_view_workspace_access_requires_a_secure_gateway_connection =>
      '워크스페이스에 액세스하려면 보안 게이트웨이 연결이 필요합니다.';

  @override
  String
  get release_core_session_files_view_gateway_unavailable_refresh_to_check_the_current_state =>
      '게이트웨이를 사용할 수 없습니다. 새로고침하여 현재 상태를 확인하세요.';

  @override
  String
  get release_core_session_files_view_gateway_operation_could_not_be_confirmed =>
      '게이트웨이 작업을 확인할 수 없습니다.';

  @override
  String get release_core_session_files_view_git_status_unavailable =>
      'Git 상태를 확인할 수 없습니다.';

  @override
  String
  get release_core_session_files_view_change_this_chat_s_working_directory =>
      '이 채팅의 작업 디렉터리를 변경하시겠습니까?';

  @override
  String get release_core_session_files_view_absolute_gateway_directory =>
      '게이트웨이 디렉터리의 절대 경로';

  @override
  String get release_core_session_files_view_change_directory => '디렉터리 변경';

  @override
  String get release_core_session_files_view_replace_gateway_file =>
      '게이트웨이 파일을 교체하시겠습니까?';

  @override
  String
  release_core_session_files_view_only_if_the_file_still_matches_the_version(
    String path,
  ) {
    return '$path\n\n파일이 검토한 버전과 여전히 일치할 때만 교체합니다. 호환되는 호스트는 교체 전 파일을 복구용으로 보관합니다.';
  }

  @override
  String get release_core_session_files_view_save_changes => '변경 사항 저장';

  @override
  String
  get release_core_session_files_view_saved_and_verified_on_the_gateway =>
      '게이트웨이에 저장하고 확인했습니다.';

  @override
  String
  get release_core_session_files_view_guarded_saving_is_unavailable_on_this_gateway_your =>
      '이 게이트웨이에서는 충돌 방지 저장을 사용할 수 없습니다. 초안은 여전히 여기에 있습니다.';

  @override
  String
  release_core_session_files_view_save_was_not_confirmed_your_draft_is_still(
    String reason,
  ) {
    return '$reason 저장을 확인할 수 없습니다. 초안은 여전히 여기에 있습니다.';
  }

  @override
  String get release_core_session_files_view_review_current_gateway_version =>
      '현재 게이트웨이 버전 검토';

  @override
  String get release_core_session_files_view_discard_draft_and_reload =>
      '초안 버리고 다시 불러오기';

  @override
  String get release_core_session_files_view_keep_draft_against_this_version =>
      '이 버전을 기준으로 초안 유지';

  @override
  String get release_core_session_files_view_discard_unsaved_edits =>
      '저장하지 않은 편집 내용을 버리시겠습니까?';

  @override
  String get release_core_session_files_view_keep_editing => '계속 편집';

  @override
  String get release_core_session_files_view_discard_edits => '편집 내용 버리기';

  @override
  String get release_core_session_files_view_remote_working_directory =>
      '원격 작업 디렉터리';

  @override
  String get release_core_session_files_view_change_working_directory =>
      '작업 디렉터리 변경';

  @override
  String get release_core_session_files_view_show_ignored_files => '무시된 파일 표시';

  @override
  String
  get release_core_session_files_view_gateway_does_not_report_ignored_status =>
      '게이트웨이가 무시 상태를 보고하지 않습니다.';

  @override
  String get release_core_session_files_view_no_visible_entries =>
      '표시할 항목이 없습니다';

  @override
  String get release_core_session_files_view_changed => '변경됨';

  @override
  String get release_core_session_files_view_ignored => '무시됨';

  @override
  String release_core_session_files_view_actions_for(String name) {
    return '$name 작업';
  }

  @override
  String get release_core_session_files_view_copy_relative_path => '상대 경로 복사';

  @override
  String get release_core_session_files_view_copy_gateway_path => '게이트웨이 경로 복사';

  @override
  String get release_core_session_files_view_attach_folder_reference =>
      '폴더 참조 첨부';

  @override
  String get release_core_session_files_view_attach_file_reference =>
      '파일 참조 첨부';

  @override
  String
  get release_core_session_files_view_preview_truncated_editing_disabled =>
      '미리보기가 잘려 편집할 수 없습니다.';

  @override
  String get release_core_session_files_view_select_lines => '줄 선택';

  @override
  String get release_core_session_files_view_review_gateway_version =>
      '게이트웨이 버전 검토';

  @override
  String get release_core_session_files_view_attach_selected_lines =>
      '선택한 줄 첨부';

  @override
  String get release_core_session_files_view_binary_file_no_text_preview =>
      '바이너리 파일이므로 텍스트 미리보기가 없습니다.';

  @override
  String get release_core_session_files_view_file_source => '파일 소스';

  @override
  String get release_core_session_files_view_close_session_files => '세션 파일 닫기';

  @override
  String get release_core_session_files_view_back_to_tree => '트리로 돌아가기';

  @override
  String get release_core_session_files_view_session_files => '세션 파일';

  @override
  String get release_core_session_files_view_git_review => 'Git 검토';

  @override
  String get release_core_session_files_view_refresh_tree => '트리 새로고침';

  @override
  String
  get release_core_gateway_queue_screen_this_connection_changed_reopen_its_chat =>
      '이 연결이 변경되었습니다. 해당 채팅을 다시 여세요.';

  @override
  String
  get release_core_gateway_queue_screen_disconnected_reconnect_the_chat_then_refresh =>
      '연결이 끊어졌습니다. 채팅에 다시 연결한 후 새로고침하세요.';

  @override
  String release_core_gateway_queue_screen_gateway_queue_unavailable(
    String reason,
  ) {
    return '게이트웨이 대기열을 사용할 수 없습니다: $reason.';
  }

  @override
  String release_core_gateway_queue_screen_not_confirmed_nothing_was_resent(
    String reason,
  ) {
    return '확인되지 않았습니다($reason). 아무것도 다시 보내지 않았습니다.';
  }

  @override
  String get release_core_gateway_queue_screen_gateway_confirmed_admission =>
      '게이트웨이가 접수를 확인했습니다.';

  @override
  String
  get release_core_gateway_queue_screen_edited_entry_admitted_at_the_end_of_the =>
      '편집한 항목이 대기열 끝에 접수되었습니다.';

  @override
  String get release_core_gateway_queue_screen_discard_unknown_outcome =>
      '결과를 알 수 없는 항목을 버리시겠습니까?';

  @override
  String get release_core_gateway_queue_screen_remove_this_entry =>
      '이 항목을 제거하시겠습니까?';

  @override
  String
  get release_core_gateway_queue_screen_the_lost_turn_will_not_be_retried_waiting =>
      '결과를 확인하지 못한 턴은 재시도하지 않습니다. 이제 대기 중인 턴이 실행될 수 있습니다.';

  @override
  String
  get release_core_gateway_queue_screen_if_the_gateway_has_just_started_this_entry =>
      '게이트웨이가 이 항목을 막 시작했다면 항목을 제거할 때 해당 턴이 중지될 수 있습니다.';

  @override
  String get release_core_gateway_queue_screen_keep => '유지';

  @override
  String get release_core_gateway_queue_screen_discard_and_resume => '버리고 재개';

  @override
  String get release_core_gateway_queue_screen_remove_entry => '항목 제거';

  @override
  String
  get release_core_gateway_queue_screen_lost_admission_resolved_it_was_not_resent =>
      '접수 결과가 불명확했던 항목이 해결되었습니다. 다시 보내지 않았습니다.';

  @override
  String get release_core_gateway_queue_screen_gateway_acknowledged_removal =>
      '게이트웨이가 제거 요청을 수락했습니다.';

  @override
  String get release_core_gateway_queue_screen_gateway_queue => '게이트웨이 대기열';

  @override
  String get release_core_gateway_queue_screen_refresh_queue => '대기열 새로고침';

  @override
  String get release_core_gateway_queue_screen_queue_paused_unknown_outcome =>
      '대기열 일시 중지: 결과 알 수 없음';

  @override
  String
  get release_core_gateway_queue_screen_review_the_lost_admission_before_resuming_nothing_is =>
      '재개하기 전에 접수 결과가 불명확한 항목을 검토하세요. 아무것도 다시 보내지 않습니다.';

  @override
  String get release_core_gateway_queue_screen_no_pending_admissions =>
      '접수 대기 중인 항목이 없습니다';

  @override
  String get release_core_gateway_queue_screen_discard => '버리기…';

  @override
  String
  get release_core_gateway_queue_screen_gateway_acknowledged_the_steering_request =>
      '게이트웨이가 추가 지시 요청을 수락했습니다.';

  @override
  String get release_core_gateway_queue_screen_steer_running_turn =>
      '실행 중인 턴에 추가 지시';

  @override
  String get release_core_gateway_queue_screen_remove => '제거…';

  @override
  String get release_core_gateway_queue_screen_next_prompt => '다음 프롬프트';

  @override
  String get release_core_gateway_queue_screen_edit_queued_prompt =>
      '대기 중인 프롬프트 편집';

  @override
  String get release_core_gateway_queue_screen_submit_to_gateway_queue =>
      '게이트웨이 대기열에 제출';

  @override
  String get release_core_gateway_queue_screen_save_at_queue_end => '대기열 끝에 저장';

  @override
  String get release_core_gateway_queue_screen_cancel_edit => '편집 취소';

  @override
  String get release_core_git_review_pane_the_git_operation_did_not_complete =>
      'Git 작업이 완료되지 않았습니다.';

  @override
  String get release_core_git_review_pane_close_git_review => 'Git 검토 닫기';

  @override
  String get release_core_git_review_pane_pin_lane => '레인 고정';

  @override
  String get release_core_git_review_pane_refresh_git_review => 'Git 검토 새로고침';

  @override
  String get release_core_git_review_pane_uncommitted => '커밋되지 않음';

  @override
  String get release_core_git_review_pane_last_turn => '마지막 턴';

  @override
  String
  get release_core_git_review_pane_branch_and_last_turn_views_are_read_only =>
      '브랜치 및 마지막 턴 보기는 읽기 전용입니다.';

  @override
  String get release_core_git_review_pane_mark_head_as_the_turn_baseline =>
      'HEAD를 턴 기준점으로 설정';

  @override
  String get release_core_git_review_pane_stage_all => '모두 스테이징';

  @override
  String get release_core_git_review_pane_discard_every_uncommitted_change =>
      '커밋하지 않은 변경 사항을 모두 버리시겠습니까?';

  @override
  String
  get release_core_git_review_pane_tracked_files_return_to_head_and_untracked_files =>
      '추적 중인 파일을 HEAD로 되돌리고 이 세션 디렉터리의 추적되지 않은 파일을 제거합니다.';

  @override
  String get release_core_git_review_pane_discard => '버리기';

  @override
  String get release_core_git_review_pane_discard_all => '모두 버리기';

  @override
  String get release_core_git_review_pane_unstage => '스테이징 해제';

  @override
  String get release_core_git_review_pane_stage => '스테이징';

  @override
  String get release_core_git_review_pane_discard_file => '파일 변경 사항 버리기';

  @override
  String release_core_git_review_pane_discard_2(String path) {
    return '$path의 변경 사항을 버리시겠습니까?';
  }

  @override
  String
  get release_core_git_review_pane_this_restores_the_committed_copy_or_removes_the =>
      '커밋된 사본을 복원하거나 추적되지 않은 파일을 제거합니다.';

  @override
  String get release_core_git_review_pane_commit_message => '커밋 메시지';

  @override
  String get release_core_git_review_pane_nothing_in_the_diff_to_summarise =>
      '차이 내역에 요약할 내용이 없습니다.';

  @override
  String get release_core_git_review_pane_generate_message => '메시지 생성';

  @override
  String get release_core_git_review_pane_commit => '커밋';

  @override
  String get release_core_git_review_pane_commit_and_push => '커밋 후 푸시';

  @override
  String get release_core_git_review_pane_push => '푸시';

  @override
  String get release_core_git_review_pane_create_pull_request => '풀 리퀘스트 만들기';

  @override
  String get release_core_git_review_pane_pull_request_ready => '풀 리퀘스트 준비 완료';

  @override
  String get release_core_git_review_pane_ask_hermes_to_ship => 'Hermes에 배포 요청';

  @override
  String get release_core_git_review_pane_gh_is_authenticated_on_this_gateway =>
      '이 게이트웨이에서 gh가 인증되어 있습니다.';

  @override
  String
  get release_core_git_review_pane_install_the_github_cli_gh_and_sign_in =>
      'PR을 열려면 GitHub CLI(gh)를 설치하고 로그인하세요';

  @override
  String get release_core_git_review_pane_worktrees => '워크트리';

  @override
  String get release_core_git_review_pane_main => '메인';

  @override
  String release_core_git_review_pane_follow(String branch) {
    return '$branch을(를) 따라가시겠습니까?';
  }

  @override
  String
  get release_core_git_review_pane_the_session_working_directory_becomes_this_worktree_unless =>
      '레인이 고정되어 있지 않으면 세션 작업 디렉터리가 이 워크트리로 바뀝니다.';

  @override
  String get release_core_git_review_pane_follow_2 => '따라가기';

  @override
  String release_core_git_review_pane_remove(String branch) {
    return '$branch을(를) 제거하시겠습니까?';
  }

  @override
  String get release_core_git_review_pane_the_worktree_directory_is_removed =>
      '워크트리 디렉터리가 제거됩니다.';

  @override
  String get release_core_git_review_pane_remove_2 => '제거';

  @override
  String get release_core_git_review_pane_new_worktree_name => '새 워크트리 이름';

  @override
  String get release_core_git_review_pane_new_branch => '새 브랜치';

  @override
  String get release_core_git_review_pane_base_branch => '기준 브랜치';

  @override
  String get release_core_git_review_pane_create_worktree => '워크트리 만들기';

  @override
  String get release_core_git_review_pane_existing_branch => '기존 브랜치';

  @override
  String get release_core_git_review_pane_convert_branch_to_worktree =>
      '브랜치를 워크트리로 변환';

  @override
  String get release_core_git_review_pane_switch_branch => '브랜치 전환';

  @override
  String
  get release_core_git_review_pane_this_gateway_does_not_support_that_git_operation =>
      '이 게이트웨이는 해당 Git 작업을 지원하지 않습니다.';

  @override
  String
  get release_core_git_review_pane_git_needs_the_session_directory_on_the_local =>
      'Git을 사용하려면 로컬 터미널 백엔드에 세션 디렉터리가 있어야 합니다.';

  @override
  String
  get release_core_git_review_pane_the_gateway_refused_the_git_operation =>
      '게이트웨이가 Git 작업을 거부했습니다.';

  @override
  String
  get release_core_git_review_pane_the_session_changed_refresh_and_try_again =>
      '세션이 변경되었습니다. 새로고침한 후 다시 시도하세요.';

  @override
  String
  get release_core_git_review_pane_this_review_is_no_longer_the_selected_session =>
      '이 검토는 더 이상 선택된 세션의 검토가 아닙니다.';

  @override
  String
  get release_core_git_review_pane_the_gateway_returned_an_unexpected_git_result =>
      '게이트웨이가 예상하지 못한 Git 결과를 반환했습니다.';

  @override
  String
  get release_core_git_review_pane_git_review_requires_the_gateway_transport =>
      'Git 검토에는 게이트웨이 전송 방식이 필요합니다.';

  @override
  String get release_core_client_held_queue_bar_resume => '재개';

  @override
  String get release_core_client_held_queue_bar_send_queued_prompt =>
      '대기 중인 프롬프트 보내기';

  @override
  String get release_core_client_held_queue_bar_edit_unsent_prompt =>
      '보내지 않은 프롬프트 편집';

  @override
  String get release_core_client_held_queue_bar_remove_unsent_prompt =>
      '보내지 않은 프롬프트 제거';

  @override
  String get release_core_workspace_discovery_view_repository_discovery =>
      '저장소 검색';

  @override
  String get release_core_workspace_discovery_view_refresh_results => '결과 새로고침';

  @override
  String release_core_workspace_discovery_view_hide(String path) {
    return '$path 숨기기';
  }

  @override
  String
  get release_core_workspace_discovery_view_invalid_path_or_discovery_data_use_absolute_server =>
      '경로 또는 검색 데이터가 잘못되었습니다. . 또는 .. 구성 요소가 없는 서버 절대 경로를 사용하세요.';

  @override
  String
  get release_core_workspace_discovery_view_this_gateway_does_not_support_repository_discovery =>
      '이 게이트웨이는 저장소 검색을 지원하지 않습니다.';

  @override
  String
  get release_core_workspace_discovery_view_the_gateway_denied_access_to_repository_discovery =>
      '게이트웨이가 저장소 검색에 대한 액세스를 거부했습니다.';

  @override
  String
  get release_core_workspace_discovery_view_the_connection_changed_reopen_discovery_on_the_current =>
      '연결이 변경되었습니다. 현재 게이트웨이에서 검색 화면을 다시 여세요.';

  @override
  String
  get release_core_workspace_discovery_view_the_displayed_settings_have_changed_refresh_before_trying =>
      '표시된 설정이 변경되었습니다. 다시 시도하기 전에 새로고침하세요.';

  @override
  String
  get release_core_workspace_discovery_view_could_not_load_or_verify_discovery_settings_refresh =>
      '검색 설정을 불러오거나 확인할 수 없습니다. 새로고침하여 다시 시도하세요.';

  @override
  String release_core_workspace_discovery_view_repositories_shown_of(
    int visible,
    int total,
  ) {
    return '표시된 저장소: $total개 중 $visible개';
  }

  @override
  String
  get release_core_workspace_discovery_view_the_gateway_returned_no_repositories =>
      '게이트웨이가 저장소를 반환하지 않았습니다.';

  @override
  String
  get release_core_workspace_discovery_view_no_repositories_match_your_device_filters =>
      '기기 필터와 일치하는 저장소가 없습니다.';

  @override
  String get release_core_workspace_discovery_view_gateway_scan_policy =>
      '게이트웨이 스캔 정책';

  @override
  String
  get release_core_workspace_discovery_view_this_gateway_did_not_report_a_scan_policy =>
      '이 게이트웨이가 스캔 정책을 보고하지 않았습니다.';

  @override
  String
  get release_core_workspace_discovery_view_to_scan_folders_configure_repository_scanning_in_the =>
      '폴더를 스캔하려면 게이트웨이 프로필의 Desktop 설정에서 저장소 스캔을 구성하세요.';

  @override
  String
  get release_core_workspace_discovery_view_results_can_include_cached_repositories_and_repositories_with =>
      '결과에는 캐시된 저장소와 세션이 있는 저장소가 포함될 수 있습니다. 스캔이 모든 폴더에 도달했음을 보장하지는 않습니다.';

  @override
  String get release_core_workspace_discovery_view_scan_gateway_roots =>
      '게이트웨이 루트 스캔';

  @override
  String
  get release_core_workspace_discovery_view_filter_results_on_this_device =>
      '이 기기에서 결과 필터링';

  @override
  String
  get release_core_workspace_discovery_view_only_this_discovery_list_changes_not_the_gateway =>
      '이 검색 목록만 변경되며 게이트웨이 스캔은 변경되지 않습니다.';

  @override
  String get release_core_workspace_discovery_view_include_subtrees_empty_all =>
      '포함할 하위 트리(비워 두면 모두 포함)';

  @override
  String get release_core_workspace_discovery_view_exclude_subtrees =>
      '제외할 하위 트리';

  @override
  String get release_core_workspace_discovery_view_apply_filters => '필터 적용';

  @override
  String release_core_workspace_discovery_view_hidden_repositories(int count) {
    return '숨긴 저장소($count)';
  }

  @override
  String get release_core_workspace_discovery_view_undo_hide => '숨기기 취소';

  @override
  String
  get release_core_workspace_discovery_view_one_absolute_server_path_per_line =>
      '한 줄에 서버 절대 경로 하나씩 입력';

  @override
  String get release_core_project_settings_view_project_settings => '프로젝트 설정';

  @override
  String
  get release_core_project_settings_view_the_gateway_did_not_confirm_the_selected_project =>
      '게이트웨이가 선택한 프로젝트 또는 변경 사항을 확인하지 않았습니다. 다시 시도하기 전에 설정을 검토하세요.';

  @override
  String
  get release_core_project_settings_view_could_not_verify_these_settings_use_one_absolute =>
      '이 설정을 확인할 수 없습니다. . 또는 .. 구성 요소가 없는 서버 폴더 절대 경로를 한 줄에 하나씩 입력하세요.';

  @override
  String get release_core_project_settings_view_set_active => '활성으로 설정';

  @override
  String get release_core_project_settings_view_icon => '아이콘';

  @override
  String get release_core_project_settings_view_folder => '폴더';

  @override
  String get release_core_project_settings_view_repository => '저장소';

  @override
  String get release_core_project_settings_view_rocket => '로켓';

  @override
  String get release_core_project_settings_view_star => '별';

  @override
  String get release_core_project_settings_view_book => '책';

  @override
  String get release_core_project_settings_view_terminal => '터미널';

  @override
  String get release_core_project_settings_view_colour => '색상';

  @override
  String get release_core_project_settings_view_primary_folder => '기본 폴더';

  @override
  String get release_core_project_settings_view_server_folder_paths =>
      '서버 폴더 경로';

  @override
  String
  get release_core_project_settings_view_one_absolute_path_per_line_existing_folders_are =>
      '한 줄에 절대 경로 하나씩 입력하세요. 기존 폴더는 유지됩니다.';

  @override
  String get release_core_project_settings_view_add_folders => '폴더 추가';

  @override
  String release_core_project_settings_view_choose(String label) {
    return '$label 선택';
  }

  @override
  String
  get release_core_prepared_image_recovery_wait_for_an_empty_draft_before_restoring =>
      '초안이 비워진 후 복원하세요.';

  @override
  String
  get release_core_prepared_image_recovery_no_unacknowledged_image_drafts_in_this_chat =>
      '이 채팅에는 수신이 확인되지 않은 이미지 초안이 없습니다.';

  @override
  String get release_core_prepared_image_recovery_unacknowledged_image_drafts =>
      '수신이 확인되지 않은 이미지 초안';

  @override
  String
  get release_core_prepared_image_recovery_the_gateway_may_already_have_received_these_restore =>
      '게이트웨이가 이미 수신했을 수 있습니다. 복원하여 검토하세요. 아무것도 전송되지 않습니다.';

  @override
  String get release_core_prepared_image_recovery_image_draft => '이미지 초안';

  @override
  String get release_core_prepared_image_recovery_discard_local_copy =>
      '로컬 사본 버리기';

  @override
  String
  get release_core_prepared_image_recovery_discard_this_local_image_draft =>
      '이 로컬 이미지 초안을 버리시겠습니까?';

  @override
  String
  get release_core_prepared_image_recovery_image_draft_recovery_is_unavailable =>
      '이미지 초안 복구를 사용할 수 없습니다.';

  @override
  String get release_core_prepared_image_recovery_recover_image_draft =>
      '이미지 초안 복구…';

  @override
  String get release_core_session_search_mode_menu_could_not_save_search_mode =>
      '검색 모드를 저장할 수 없습니다.';

  @override
  String get release_core_projects_pane_discover_repositories => '저장소 검색';

  @override
  String
  get release_core_projects_pane_project_created_but_the_gateway_did_not_confirm =>
      '프로젝트가 생성되었지만 게이트웨이가 프로젝트 아이디어를 확인하지 않았습니다.';

  @override
  String get release_core_projects_pane_project_idea_optional =>
      '프로젝트 아이디어(선택 사항)';

  @override
  String
  get release_core_projects_pane_saved_in_the_project_description_not_a_file =>
      '파일이 아닌 프로젝트 설명에 저장됩니다.';

  @override
  String get release_core_project_detail_screen_new_chat_in_this_lane =>
      '이 레인에서 새 채팅';

  @override
  String get release_core_project_detail_screen_review_git => 'Git 검토';

  @override
  String get release_core_more_pane_gateway_fleet => '게이트웨이 플릿';

  @override
  String
  get release_core_more_pane_connected_sessions_hermes_cloud_and_desktop_webapp =>
      '연결된 세션, Hermes Cloud 및 Desktop 웹 앱';

  @override
  String get release_core_more_pane_use_dashboard_sign_in_for_a_named_profile =>
      '이름이 지정된 프로필에는 대시보드 로그인을 사용하세요. 이 레거시 API는 어떤 프로필이 채팅 기록을 소유하는지 확인할 수 없습니다.';

  @override
  String get release_core_more_pane_capabilities => '기능';

  @override
  String
  get release_core_more_pane_install_and_govern_skills_plugins_connectors_and_tool =>
      '스킬, 플러그인, 커넥터 및 도구 백엔드 설치와 관리';

  @override
  String get release_core_more_pane_browser_vault => '브라우저 보관함';

  @override
  String
  get release_core_more_pane_site_logins_addresses_cards_and_credential_sources =>
      '사이트 로그인, 주소, 카드 및 자격 증명 소스';

  @override
  String get release_core_more_pane_agent_policy => '에이전트 정책';

  @override
  String
  get release_core_more_pane_approvals_checkpoints_browser_access_and_shared_metrics =>
      '승인, 체크포인트, 브라우저 액세스 및 공유 지표';

  @override
  String get release_core_more_pane_remote_logs_health_maintenance_and_update =>
      '원격 로그, 상태, 유지보수 및 업데이트';

  @override
  String get release_core_more_pane_schedules => '일정';

  @override
  String get release_core_more_pane_all_profiles_blueprints_catch_up_and_stop =>
      '모든 프로필, 블루프린트, 누락 실행 및 중지';

  @override
  String get release_core_more_pane_memory_graph => '메모리 그래프';

  @override
  String get release_core_more_pane_timeline_edits_and_memory_providers =>
      '타임라인, 편집 및 메모리 제공업체';

  @override
  String get release_core_more_pane_providers_and_routes => '제공업체 및 경로';

  @override
  String get release_core_more_pane_keys_endpoints_delegation_and_mixtures =>
      '키, 엔드포인트, 위임 및 모델 조합';

  @override
  String get release_core_more_pane_credits_and_plans => '크레딧 및 요금제';

  @override
  String
  get release_core_more_pane_consented_nous_billing_when_the_account_allows_it =>
      '계정이 허용하는 경우 동의에 따른 Nous 결제';

  @override
  String
  get release_core_fleet_screen_this_gateway_does_not_offer_this_service =>
      '이 게이트웨이는 이 서비스를 제공하지 않습니다.';

  @override
  String
  get release_core_fleet_screen_sign_in_or_permission_required_on_this_gateway =>
      '이 게이트웨이에서 로그인 또는 권한이 필요합니다.';

  @override
  String get release_core_fleet_screen_a_secure_gateway_address_is_required =>
      '보안 게이트웨이 주소가 필요합니다.';

  @override
  String
  get release_core_fleet_screen_the_owner_changed_refresh_before_continuing =>
      '소유자가 변경되었습니다. 계속하기 전에 새로고침하세요.';

  @override
  String
  get release_core_fleet_screen_could_not_verify_the_operation_check_the_gateway =>
      '작업을 확인할 수 없습니다. 게이트웨이를 확인하고 새로고침하세요.';

  @override
  String get release_core_fleet_screen_verified_ssh => '검증된 SSH';

  @override
  String
  get release_core_fleet_screen_confirm_a_host_key_inspect_a_remote_service =>
      '호스트 키 확인, 원격 서비스 점검 또는 셸 열기';

  @override
  String get release_core_fleet_screen_cloud_and_desktop_webapp =>
      '클라우드 및 Desktop 웹 앱';

  @override
  String get release_core_fleet_screen_register_an_existing_gateway_or_webapp =>
      '기존 게이트웨이 또는 웹 앱 등록';

  @override
  String
  get release_core_fleet_screen_sign_in_to_its_address_nothing_is_hosted =>
      '해당 주소에 로그인하세요. 이 기기에서는 아무것도 호스팅하지 않습니다.';

  @override
  String get release_core_fleet_screen_fleet_updates => '플릿 업데이트';

  @override
  String get release_core_fleet_screen_refresh_roster => '등록 목록 새로고침';

  @override
  String release_core_fleet_screen_disconnect(String gateway) {
    return '$gateway 연결 해제';
  }

  @override
  String get release_core_fleet_screen_open_this_gateway_on_launch =>
      '시작 시 이 게이트웨이 열기';

  @override
  String
  get release_core_fleet_screen_primary_for_ares_does_not_change_the_last =>
      'Ares의 기본 게이트웨이로 사용하며, 마지막으로 사용한 게이트웨이는 변경하지 않습니다.';

  @override
  String get release_core_fleet_screen_reconnect_in_fleet_on_launch =>
      '시작 시 플릿에서 다시 연결';

  @override
  String get release_core_fleet_screen_no_sessions_for_this_profile =>
      '이 프로필에 세션이 없습니다.';

  @override
  String get release_core_fleet_screen_more_sessions => '세션 더 보기';

  @override
  String get release_core_fleet_screen_this_gateway_was_disconnected =>
      '이 게이트웨이의 연결이 해제되었습니다.';

  @override
  String
  get release_core_fleet_screen_some_conversation_data_could_not_be_loaded =>
      '일부 대화 데이터를 불러올 수 없습니다.';

  @override
  String get release_core_fleet_screen_message_this_session => '이 세션에 메시지 보내기';

  @override
  String get release_core_fleet_screen_send_to_this_session => '이 세션으로 보내기';

  @override
  String get release_core_fleet_updates_screen_update_these_remote_gateways =>
      '이 원격 게이트웨이들을 업데이트하시겠습니까?';

  @override
  String
  release_core_fleet_updates_screen_this_can_restart_the_backend_and_interrupt_other(
    String gateways,
  ) {
    return '백엔드가 다시 시작되어 다른 사용자의 작업이 중단될 수 있습니다. Ares는 업데이트되지 않습니다.\n\n$gateways';
  }

  @override
  String get release_core_fleet_updates_screen_update_listed_gateways =>
      '나열된 게이트웨이 업데이트';

  @override
  String
  get release_core_fleet_updates_screen_checks_connected_gateways_cloud_is_platform_managed_entries =>
      '연결된 게이트웨이를 확인합니다. 클라우드는 플랫폼에서 관리하며, 등록 출처를 확인할 수 없는 항목은 제외됩니다.';

  @override
  String get release_core_fleet_updates_screen_check_connected_gateways =>
      '연결된 게이트웨이 확인';

  @override
  String get release_core_fleet_updates_screen_read_update_receipt =>
      '업데이트 처리 기록 읽기';

  @override
  String get release_core_fleet_updates_screen_review_eligible_updates =>
      '업데이트 가능한 항목 검토';

  @override
  String
  get release_core_fleet_webapp_screen_account_changed_reopen_this_page =>
      '계정이 변경되었습니다. 이 페이지를 다시 여세요.';

  @override
  String
  get release_core_fleet_webapp_screen_set_the_webapp_s_primary_gateway =>
      '웹 앱의 기본 게이트웨이를 설정하시겠습니까?';

  @override
  String
  release_core_fleet_webapp_screen_this_changes_the_shared_registry_not_the_last(
    String webapp,
    String gateway,
    String id,
  ) {
    return '$webapp → $gateway ($id)\n공유 레지스트리가 변경되며, 마지막으로 사용한 게이트웨이는 변경되지 않습니다.';
  }

  @override
  String get release_core_fleet_webapp_screen_set_primary => '기본으로 설정';

  @override
  String get release_core_fleet_webapp_screen_serving_profile => '서비스 중인 프로필';

  @override
  String get release_core_fleet_webapp_screen_hermes_cloud => 'Hermes Cloud';

  @override
  String get release_core_fleet_webapp_screen_discover_signed_in_agents =>
      '로그인한 에이전트 검색';

  @override
  String release_core_fleet_webapp_screen_organisation(String organisation) {
    return '조직: $organisation';
  }

  @override
  String get release_core_fleet_webapp_screen_no_agents_available =>
      '사용 가능한 에이전트가 없습니다.';

  @override
  String get release_core_fleet_webapp_screen_existing_desktop_webapp =>
      '기존 Desktop 웹 앱';

  @override
  String
  get release_core_fleet_webapp_screen_check_gateway_and_web_access_status =>
      '게이트웨이 및 웹 액세스 상태 확인';

  @override
  String
  get release_core_fleet_webapp_screen_these_settings_belong_to_the_machine_serving_this =>
      '이 설정은 이 웹 앱을 제공하는 컴퓨터의 설정입니다. 게시 및 다시 시작은 원격 작업이 아닙니다.';

  @override
  String get release_core_fleet_webapp_screen_read_webapp_gateway_registry =>
      '웹 앱 게이트웨이 레지스트리 읽기';

  @override
  String get release_core_fleet_webapp_screen_last_used => '마지막 사용';

  @override
  String get release_core_fleet_webapp_screen_primary => '기본';

  @override
  String release_core_fleet_webapp_screen_set_primary_2(String gateway) {
    return '기본으로 설정: $gateway';
  }

  @override
  String get release_core_fleet_webapp_screen_read_shared_display_preferences =>
      '공유 표시 환경설정 읽기';

  @override
  String
  get release_core_fleet_webapp_screen_chat_text_direction_on_this_webapp_and_desktop =>
      '이 웹 앱 및 Desktop의 채팅 텍스트 방향';

  @override
  String release_core_schedule_desk_screen_created_on(
    String job,
    String profile,
  ) {
    return '$profile에 $job을(를) 만들었습니다.';
  }

  @override
  String
  get release_core_schedule_desk_screen_the_list_covers_every_profile_on_this_gateway =>
      '목록에는 이 게이트웨이의 모든 프로필이 포함됩니다. 중지, 일시 중지, 누락 실행, 전달 및 블루프린트 작업은 해당 작업을 소유한 프로필로 전송됩니다.';

  @override
  String get release_core_schedule_desk_screen_a_run_is_in_progress =>
      '실행 중입니다';

  @override
  String get release_core_schedule_desk_screen_no_current_run =>
      '현재 실행 중인 항목이 없습니다';

  @override
  String release_core_schedule_desk_screen_stop_requested_for(String job) {
    return '$job의 중지를 요청했습니다.';
  }

  @override
  String release_core_schedule_desk_screen_no_run_was_in_flight_for(
    String job,
  ) {
    return '$job에 진행 중인 실행이 없었습니다.';
  }

  @override
  String get release_core_schedule_desk_screen_stop_current_run => '현재 실행 중지';

  @override
  String get release_core_schedule_desk_screen_pause_future_runs =>
      '향후 실행 일시 중지';

  @override
  String get release_core_schedule_desk_screen_resume_future_runs => '향후 실행 재개';

  @override
  String get release_core_schedule_desk_screen_catch_up_default => '누락 실행 기본값';

  @override
  String get release_core_schedule_desk_screen_run_one_missed =>
      '누락된 실행 한 번 수행';

  @override
  String get release_core_schedule_desk_screen_skip_missed => '누락된 실행 건너뛰기';

  @override
  String get release_core_schedule_desk_screen_blueprint_recipes => '블루프린트 레시피';

  @override
  String get release_core_schedule_desk_screen_profile_for_the_new_job =>
      '새 작업의 프로필';

  @override
  String release_core_schedule_desk_screen_create(String blueprint) {
    return '$blueprint 만들기';
  }

  @override
  String get release_core_schedule_desk_screen_loading_delivery_targets =>
      '전달 대상 불러오는 중';

  @override
  String release_core_schedule_desk_screen_no_home_channel(String target) {
    return '$target(홈 채널 없음)';
  }

  @override
  String release_core_memory_graph_screen_edit(String label) {
    return '$label 편집';
  }

  @override
  String get release_core_memory_graph_screen_content => '내용';

  @override
  String get release_core_memory_graph_screen_archive_skill => '스킬 보관';

  @override
  String get release_core_memory_graph_screen_delete_memory => '메모리 삭제';

  @override
  String release_core_memory_graph_screen_archive_on_it_can_be_restored_on_the(
    String label,
    String profile,
  ) {
    return '$profile의 $label을(를) 보관하시겠습니까? 호스트의 Curator로 복원할 수 있습니다.';
  }

  @override
  String release_core_memory_graph_screen_delete_from_this_removes_that_memory(
    String label,
    String profile,
  ) {
    return '$profile에서 $label을(를) 삭제하시겠습니까? 해당 메모리가 제거됩니다.';
  }

  @override
  String get release_core_memory_graph_screen_filter => '필터';

  @override
  String get release_core_memory_graph_screen_timeline => '타임라인';

  @override
  String get release_core_memory_graph_screen_play_timeline => '타임라인 재생';

  @override
  String get release_core_memory_graph_screen_layout_code => '레이아웃 코드';

  @override
  String get release_core_memory_graph_screen_external_memory_providers =>
      '외부 메모리 제공업체';

  @override
  String
  get release_core_memory_graph_screen_a_value_is_stored_leave_blank_to_keep =>
      '저장된 값이 있습니다. 유지하려면 비워 두세요.';

  @override
  String get release_core_memory_graph_screen_save_provider => '제공업체 저장';

  @override
  String release_core_workspace_profiles_screen_applies_to(String profile) {
    return '적용 대상: $profile';
  }

  @override
  String get release_core_workspace_profiles_screen_choose_another_profile =>
      '다른 프로필 선택';

  @override
  String
  get release_core_workspace_profiles_screen_could_not_verify_the_selected_profile_on_this =>
      '이 게이트웨이에서 선택한 프로필을 확인할 수 없습니다.';

  @override
  String get release_core_workspace_profiles_screen_create_profile => '프로필 만들기';

  @override
  String get release_core_workspace_profiles_screen_new_profile_id =>
      '새 프로필 ID';

  @override
  String get release_core_assets_screen_links => '링크';

  @override
  String get release_core_workspace_picker_no_matching_items =>
      '일치하는 항목이 없습니다.';

  @override
  String get release_core_workspace_picker_save_layout => '레이아웃 저장';

  @override
  String get release_core_workspace_picker_layout_name => '레이아웃 이름';

  @override
  String
  get release_core_workspace_popout_this_chat_already_has_a_pop_out_window =>
      '이 채팅에는 이미 팝아웃 창이 있습니다.';

  @override
  String
  get release_core_workspace_popout_could_not_open_this_saved_chat_check_the =>
      '이 저장된 채팅을 열 수 없습니다. 연결을 확인하고 다시 시도하세요.';

  @override
  String
  get release_core_popout_bootstrap_use_the_main_window_to_change_your_connection =>
      '연결을 변경하려면 기본 창을 사용하세요.';

  @override
  String get release_core_guarded_save_refused => '이 파일은 게이트웨이에서 저장할 수 없습니다';

  @override
  String get release_core_guarded_save_unavailable =>
      '이 게이트웨이에서는 충돌 방지 저장을 사용할 수 없습니다';

  @override
  String release_core_git_files_changed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '이 턴에서 파일 $count개 변경됨',
      one: '이 턴에서 파일 1개 변경됨',
    );
    return '$_temp0';
  }

  @override
  String release_core_git_entries_omitted(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '안전하게 표시할 수 없어 Git 항목 $count개를 제외했습니다.',
      one: '안전하게 표시할 수 없어 Git 항목 1개를 제외했습니다.',
    );
    return '$_temp0';
  }

  @override
  String get release_core_git_staged => '스테이징됨';

  @override
  String get release_core_session_sort_recent => '최근 활동';

  @override
  String get release_core_session_sort_created => '최근 생성순';

  @override
  String get release_core_session_sort_status => '실행 중인 항목 우선';

  @override
  String get release_core_session_sort_tokens => '토큰 수 많은 순';

  @override
  String get release_core_session_sort_cost => '비용 높은 순';

  @override
  String get release_core_session_group_standard => '기본 그룹화';

  @override
  String get release_core_session_group_status => '상태별 그룹화';

  @override
  String get release_core_session_group_project => '프로젝트별 그룹화';

  @override
  String release_core_session_tokens(int count) {
    return '토큰 $count개';
  }

  @override
  String release_core_search_gateway_mode(String mode) {
    return '$mode(게이트웨이)';
  }

  @override
  String release_core_search_mode_tooltip(String label, String mode) {
    return '$label: $mode';
  }

  @override
  String get release_core_image_recovery_new_turn => '보내면 새 턴이 생성됩니다';

  @override
  String release_core_image_recovery_metadata(int count, String date) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '이미지 $count개 · $date',
      one: '이미지 1개 · $date',
    );
    return '$_temp0';
  }

  @override
  String release_core_discovery_scanning(String state) {
    return '스캔: $state';
  }

  @override
  String get release_core_discovery_enabled => '활성화됨';

  @override
  String get release_core_discovery_disabled => '비활성화됨';

  @override
  String get release_core_discovery_none => '없음';

  @override
  String release_core_discovery_roots(String paths) {
    return '스캔 루트: $paths';
  }

  @override
  String release_core_discovery_excluded(String paths) {
    return '제외할 하위 트리: $paths';
  }

  @override
  String release_core_discovery_repository_sessions(String path, int count) {
    return '$path\n세션: $count';
  }

  @override
  String get release_core_projects_local_only =>
      '이 Hermes 게이트웨이는 서버 측 프로젝트보다 구버전이므로 채팅 그룹화가 이 기기에만 유지됩니다. 기기 간에 동일한 프로젝트를 공유하려면 Hermes를 업데이트하세요.';

  @override
  String get release_core_fleet_no_address => '아직 게이트웨이 주소가 없습니다';

  @override
  String release_core_fleet_diagnostics(String version, String access) {
    return '게이트웨이 $version · $access';
  }

  @override
  String get release_core_schedule_builtin => '기본 제공';

  @override
  String get release_core_memory_gateway_profile => '게이트웨이';

  @override
  String release_core_memory_profile_summary(String profile, String gateway) {
    return '$gateway의 프로필 $profile. 공유 코드에는 확대/축소, 시간 및 필터만 저장됩니다.';
  }

  @override
  String release_core_memory_layers_summary(
    int memoryBytes,
    int userBytes,
    String provider,
  ) {
    return '기본 제공 메모리 $memoryBytes바이트, 사용자 메모리 $userBytes바이트. 활성 제공업체: $provider.';
  }

  @override
  String get release_core_memory_kind_all => '모두';

  @override
  String get release_core_memory_kind_skill => '스킬';

  @override
  String get release_core_memory_kind_memory => '메모리';

  @override
  String get release_core_workspace_failure_stale => '연결 변경됨';

  @override
  String get release_core_workspace_failure_unbound => '확인된 작업 디렉터리 없음';

  @override
  String get release_core_workspace_failure_denied => '권한 거부됨';

  @override
  String get release_core_workspace_failure_ineligible => '이 파일에 허용되지 않는 작업';

  @override
  String get release_core_workspace_failure_unsupported => '이 게이트웨이에서 지원하지 않음';

  @override
  String get release_core_workspace_failure_mismatch => '원격 상태 변경됨';

  @override
  String get release_core_workspace_failure_invalid => '잘못된 게이트웨이 응답';

  @override
  String get release_core_workspace_failure_insecure => '보안 연결 필요';

  @override
  String get release_core_workspace_failure_unavailable => '게이트웨이 사용 불가';

  @override
  String get release_core_queue_state_queued => '대기 중';

  @override
  String get release_core_queue_state_started => '시작됨';

  @override
  String get release_core_queue_state_unknown => '결과 알 수 없음';

  @override
  String get release_core_unknown_state => '알 수 없음';

  @override
  String get release_core_fleet_state_idle => '오프라인';

  @override
  String get release_core_fleet_state_connected => '연결됨';

  @override
  String get release_core_fleet_state_reconnecting => '다시 연결 중…';

  @override
  String get release_core_fleet_state_sessionExpired => '로그아웃됨';

  @override
  String get release_core_fleet_state_failed => '연결 실패';

  @override
  String release_core_workspace_operation_failed(String reason) {
    return '게이트웨이 작업을 확인할 수 없습니다: $reason.';
  }

  @override
  String get release_core_workspace_invalid_data =>
      '데이터 또는 입력을 확인할 수 없습니다. 검토한 후 다시 시도하세요.';

  @override
  String
  get release_core_parallel_workspace_layout_changed_in_this_window_but_could_not =>
      '이 창의 레이아웃이 변경되었지만 저장할 수 없습니다.';

  @override
  String get release_core_parallel_workspace_first_pane => '첫 번째 패널';

  @override
  String get release_core_parallel_workspace_second_pane => '두 번째 패널';

  @override
  String get release_core_parallel_workspace_unavailable_page => '사용할 수 없는 페이지';

  @override
  String release_core_parallel_workspace_close_a_tab_first_maximum(
    String maximum,
  ) {
    return '먼저 탭을 닫으세요(최대 $maximum개).';
  }

  @override
  String get release_core_parallel_workspace_dock_beside_current_pane =>
      '현재 패널 옆에 도킹';

  @override
  String get release_core_parallel_workspace_add_chat => '채팅 추가';

  @override
  String
  get release_core_parallel_workspace_action_failed_check_the_connection_and_try_again =>
      '작업에 실패했습니다. 연결을 확인하고 다시 시도하세요.';

  @override
  String
  get release_core_parallel_workspace_close_a_tab_before_reopening_another =>
      '다른 탭을 다시 열기 전에 탭을 닫으세요.';

  @override
  String release_core_parallel_workspace_replace_layout(String name) {
    return '레이아웃 “$name”을(를) 교체하시겠습니까?';
  }

  @override
  String
  get release_core_parallel_workspace_layout_limit_reached_replace_an_existing_layout =>
      '레이아웃 개수 한도에 도달했습니다. 기존 레이아웃을 교체하세요.';

  @override
  String get release_core_parallel_workspace_restore_layout => '레이아웃 복원';

  @override
  String get release_core_parallel_workspace_workspace_options => '워크스페이스 옵션';

  @override
  String get release_core_parallel_workspace_dock_another_pane => '다른 패널 도킹';

  @override
  String get release_core_parallel_workspace_swap_panes => '패널 맞바꾸기';

  @override
  String get release_core_parallel_workspace_undock_second_pane =>
      '두 번째 패널 도킹 해제';

  @override
  String get release_core_parallel_workspace_arrange_side_by_side => '좌우로 배치';

  @override
  String get release_core_parallel_workspace_arrange_top_to_bottom => '위아래로 배치';

  @override
  String release_core_parallel_workspace_change_split_size(String percent) {
    return '분할 크기 변경($percent%)';
  }

  @override
  String get release_core_parallel_workspace_focus_pane_full_screen =>
      '패널을 전체 화면으로 표시';

  @override
  String get release_core_parallel_workspace_open_chat_in_new_window =>
      '새 창에서 채팅 열기';

  @override
  String get release_core_parallel_workspace_hide_pane_keep_running =>
      '패널 숨기기(실행 유지)';

  @override
  String get release_core_parallel_workspace_previous_tab => '이전 탭';

  @override
  String get release_core_parallel_workspace_next_tab => '다음 탭';

  @override
  String get release_core_parallel_workspace_move_tab_left => '탭을 왼쪽으로 이동';

  @override
  String get release_core_parallel_workspace_move_tab_right => '탭을 오른쪽으로 이동';

  @override
  String get release_core_parallel_workspace_reload_current_tab =>
      '현재 탭 다시 불러오기';

  @override
  String get release_core_parallel_workspace_close_tab => '탭 닫기';

  @override
  String get release_core_parallel_workspace_close_other_tabs => '다른 탭 닫기';

  @override
  String get release_core_parallel_workspace_close_tabs_to_the_right =>
      '오른쪽 탭 닫기';

  @override
  String get release_core_parallel_workspace_close_all_tabs => '모든 탭 닫기';

  @override
  String get release_core_parallel_workspace_reopen_closed_tab => '닫은 탭 다시 열기';

  @override
  String get release_core_parallel_workspace_save_named_layout =>
      '이름을 지정하여 레이아웃 저장';

  @override
  String get release_core_parallel_workspace_restore_named_layout =>
      '이름이 지정된 레이아웃 복원';

  @override
  String get release_core_parallel_workspace_refresh_chat_list => '채팅 목록 새로고침';

  @override
  String get release_core_parallel_workspace_workspace_tools => '워크스페이스 도구';

  @override
  String get release_core_parallel_workspace_choose_a_chat_for_this_pane =>
      '이 패널의 채팅 선택';

  @override
  String release_core_parallel_workspace_choose_chat_for(String pane) {
    return '$pane의 채팅 선택';
  }

  @override
  String get release_core_parallel_workspace_add_a_chat_to_start_a_workspace =>
      '워크스페이스를 시작하려면 채팅을 추가하세요.';

  @override
  String get release_core_parallel_workspace_select_a_tab_to_show_its_pane =>
      '탭을 선택하면 해당 패널이 표시됩니다.';

  @override
  String get release_core_parallel_workspace_parallel_workspace => '병렬 워크스페이스';

  @override
  String get release_core_parallel_workspace_show_workspace => '워크스페이스 표시';

  @override
  String get release_core_parallel_workspace_could_not_load_chats_retry =>
      '채팅을 불러올 수 없습니다. 다시 시도';

  @override
  String release_core_parallel_workspace_close(String pane) {
    return '$pane 닫기';
  }

  @override
  String release_core_parallel_workspace_switch_pane(String pane) {
    return '패널 전환: $pane';
  }

  @override
  String get release_core_workspace_registry_session_id_copied =>
      '세션 ID를 복사했습니다.';

  @override
  String get release_core_workspace_registry_chat_details => '채팅 세부 정보';

  @override
  String get release_core_workspace_registry_server_default => '서버 기본값';

  @override
  String get release_core_workspace_registry_session_id => '세션 ID';

  @override
  String get release_core_workspace_registry_title => '제목';

  @override
  String get release_core_workspace_label_terminals => '터미널';

  @override
  String get release_core_workspace_label_copy_id => '세션 ID 복사';

  @override
  String get release_core_workspace_label_contributions => '기여 항목';

  @override
  String get release_core_workspace_owner_inactive =>
      '이 워크스페이스의 소유자가 더 이상 활성 상태가 아닙니다.';

  @override
  String get release_core_workspace_select_chat => '먼저 채팅을 선택하세요.';

  @override
  String get release_core_workspace_chat_unavailable =>
      '이 연결에서는 이 채팅을 사용할 수 없습니다.';

  @override
  String get release_core_workspace_page_unavailable =>
      '이 연결에서는 이 페이지를 사용할 수 없습니다.';

  @override
  String release_core_client_queue_count(int count) {
    return '$count개 대기 중';
  }

  @override
  String release_core_client_queue_paused_count(int count) {
    return '$count개 대기 중 — 일시 중지됨';
  }

  @override
  String release_core_git_diff_truncated(String diff) {
    return '$diff\n… 잘림';
  }

  @override
  String get release_core_search_no_models =>
      'Hermes가 구성된 선택 가능 모델을 반환하지 않았습니다.';

  @override
  String get release_core_chat_archive_unavailable => '채팅 보관 작업을 사용할 수 없습니다.';

  @override
  String get release_core_chat_pin_unconfirmed => '고정 상태가 확인되지 않았습니다.';

  @override
  String get release_core_chat_archive_unconfirmed => '보관 상태가 확인되지 않았습니다.';

  @override
  String get release_core_chat_archive_history_unavailable =>
      '보관된 기록을 사용할 수 없습니다';

  @override
  String get release_core_quick_chat_history_unavailable =>
      '빠른 채팅 기록을 사용할 수 없습니다';

  @override
  String get release_core_chat_project_ownership_unavailable =>
      '프로젝트 소유 정보를 사용할 수 없습니다';

  @override
  String get release_core_chat_unknown_project => '알 수 없는 프로젝트';

  @override
  String get release_core_chat_local_search_fallback =>
      '메시지 검색을 사용할 수 없습니다. 로컬 일치 항목을 표시합니다.';

  @override
  String release_core_fleet_update_eligible(String version) {
    return '업데이트 가능 · $version';
  }

  @override
  String get release_core_fleet_update_state_1 => '건너뜀: 동일한 설치';

  @override
  String get release_core_fleet_update_state_2 => '확인하지 않음';

  @override
  String get release_core_fleet_update_state_3 => '건너뜀: 클라우드에서 관리됨';

  @override
  String get release_core_fleet_update_state_4 => '건너뜀: 직접 연결 게이트웨이로 등록되지 않음';

  @override
  String get release_core_fleet_update_state_5 => '건너뜀: 연결 끊김 또는 사용 중';

  @override
  String get release_core_fleet_update_state_6 => '적용 가능한 업데이트 없음';

  @override
  String get release_core_fleet_update_state_7 => '업데이트 가능 여부를 확인할 수 없음';

  @override
  String get release_core_fleet_update_state_8 => '건너뜀: 오래된 정보, 사용 중 또는 이미 요청됨';

  @override
  String get release_core_fleet_update_state_9 => '요청 중';

  @override
  String get release_core_fleet_update_state_10 => '수락됨. 처리 기록을 사용할 수 없음';

  @override
  String get release_core_fleet_update_state_11 => '수락됨. 처리 기록 대기 중';

  @override
  String get release_core_fleet_update_state_12 => '건너뜀: 이 설치에서 채팅 실행 중';

  @override
  String get release_core_fleet_update_state_13 => '확인되지 않음. 자동으로 다시 보내지 마세요';

  @override
  String get release_core_fleet_update_state_14 => '처리 기록을 확인하려면 다시 연결하세요';

  @override
  String get release_core_fleet_update_state_15 => '처리 기록을 사용할 수 없음';

  @override
  String get release_core_fleet_update_state_16 => '일치하는 처리 기록 대기 중';

  @override
  String get release_core_fleet_update_state_17 => '업데이트됨. 후속 조치 필요';

  @override
  String get release_core_fleet_update_state_19 => '일부 업데이트됨';

  @override
  String get release_core_fleet_update_state_20 => '업데이트 실패';

  @override
  String get release_core_fleet_update_state_21 => '확인되지 않음';

  @override
  String get release_core_cloud_status_ready => '준비됨';

  @override
  String get release_core_cloud_status_online => '온라인';

  @override
  String get release_core_cloud_status_stopped => '중지됨';

  @override
  String get release_core_cloud_status_error => '오류';

  @override
  String get ng_release_more_contributions_subtitle => '이 연결의 검토된 응답 카드';

  @override
  String get ng_release_more_gateway_fleet => '게이트웨이 플릿';

  @override
  String get ng_release_more_memory_graph => '메모리 그래프';

  @override
  String get ng_release_more_memory_graph_subtitle => '타임라인, 편집 및 메모리 제공업체';

  @override
  String get ng_release_more_capabilities_subtitle =>
      '스킬, 플러그인, 커넥터 및 도구 백엔드 설치와 관리';

  @override
  String get ng_release_more_browser_vault => '브라우저 보관함';

  @override
  String get ng_release_more_browser_vault_subtitle =>
      '사이트 로그인, 주소, 카드 및 자격 증명 소스';

  @override
  String get ng_release_more_agent_policy => '에이전트 정책';

  @override
  String get ng_release_more_agent_policy_subtitle =>
      '승인, 체크포인트, 브라우저 액세스 및 공유 지표';

  @override
  String get ng_release_more_schedules => '일정';

  @override
  String get ng_release_more_schedules_subtitle => '모든 프로필, 블루프린트, 누락 실행 및 중지';

  @override
  String get ng_release_more_host_subtitle => '원격 로그, 상태, 유지보수 및 업데이트';

  @override
  String get ng_release_more_providers_routes => '제공업체 및 경로';

  @override
  String get ng_release_more_providers_routes_subtitle =>
      '키, 엔드포인트, 위임 및 모델 조합';

  @override
  String get ng_release_more_credits_plans => '크레딧 및 요금제';

  @override
  String get ng_release_more_credits_plans_subtitle =>
      '계정이 허용하는 경우 동의에 따른 Nous 결제';

  @override
  String get ng_release_sign_in_or => '또는';

  @override
  String ng_release_deployment_sign_in_hint(String message) {
    return '$message 다음 단계에서 배포 세션 토큰으로 로그인할 수도 있습니다.';
  }

  @override
  String get ng_release_message_search_unavailable =>
      '메시지 검색을 사용할 수 없습니다. 로컬 일치 항목을 표시합니다.';

  @override
  String ng_release_insights_days(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days일',
      one: '$days일',
    );
    return '$_temp0';
  }

  @override
  String get ng_release_signed_in_you => '사용자';

  @override
  String get release_chat_unsent_prompt_gone => '해당 미전송 프롬프트는 더 이상 대기열에 없습니다.';

  @override
  String ng_release_attachment_not_attached(String name) {
    return '게이트웨이가 $name의 첨부를 확인하지 않았습니다.';
  }

  @override
  String get ng_release_gateway_not_connected => '아직 게이트웨이에 연결되지 않았습니다.';

  @override
  String get ng_release_gateway_unreachable => '게이트웨이에 연결할 수 없습니다.';

  @override
  String get ng_release_projects_scope_changed => '프로젝트 범위가 더 이상 선택되어 있지 않습니다';

  @override
  String get ng_release_missing_providers => '제공업체 누락';

  @override
  String get ng_release_missing_tasks => '작업 누락';

  @override
  String ng_release_age_minutes(int count) {
    return '$count분';
  }

  @override
  String ng_release_age_hours(int count) {
    return '$count시간';
  }

  @override
  String ng_release_age_days(int count) {
    return '$count일';
  }

  @override
  String ng_release_age_weeks(int count) {
    return '$count주';
  }

  @override
  String ng_release_age_years(int count) {
    return '$count년';
  }

  @override
  String ng_release_compact_billions(String count) {
    return '$count십억';
  }

  @override
  String ng_release_compact_millions(String count) {
    return '$count백만';
  }

  @override
  String ng_release_compact_thousands(String count) {
    return '$count천';
  }

  @override
  String ng_release_token_thousands(String count) {
    return '$count천';
  }

  @override
  String ng_release_elapsed_minutes_seconds(int minutes, int seconds) {
    return '$minutes분 $seconds초';
  }

  @override
  String ng_release_elapsed_seconds(int seconds) {
    return '$seconds초';
  }

  @override
  String get ng_release_notification_foreground => 'Ares가 화면에 표시되어 있었습니다';

  @override
  String get ng_release_notification_stopped => '턴이 중지되었습니다';

  @override
  String get ng_release_more_parallel_workspace => '병렬 워크스페이스';

  @override
  String get ng_release_more_parallel_workspace_subtitle =>
      '여러 채팅을 탭이나 나란히 배치하여 엽니다.';

  @override
  String get ng_release_more_cli => 'Hermes CLI';

  @override
  String get ng_release_more_cli_subtitle => '터미널을 열고 hermes를 실행합니다';

  @override
  String get ng_release_more_cli_insecure =>
      'HTTPS 또는 같은 기기의 게이트웨이 연결이 필요합니다. 일반 HTTP 네트워크 게이트웨이에서는 호스트 터미널을 열 수 없습니다.';

  @override
  String get release_chat_unknown_model => '알 수 없음';

  @override
  String release_chat_profile_default(String model) {
    return '프로필 기본값: $model';
  }

  @override
  String release_chat_profile_default_provider(String model, String provider) {
    return '프로필 기본값: $model • $provider';
  }

  @override
  String get release_chat_choose_provider =>
      '이 모델은 여러 제공업체에서 사용할 수 있습니다. 계속하려면 제공업체를 선택하세요.';

  @override
  String get release_chat_slash_needs_gateway =>
      '슬래시 명령에는 Desktop 게이트웨이가 필요합니다';

  @override
  String get release_chat_recovering_without_resending => '다시 보내지 않고 복구 중';

  @override
  String get release_chat_live_request_unreachable =>
      '죄송합니다. 해당 요청을 위해 Hermes에 연결할 수 없었습니다.';

  @override
  String release_chat_live_working(String tool) {
    return 'Hermes가 작업 중입니다: $tool. 아직 완료되지 않았습니다.';
  }

  @override
  String get release_chat_live_finished_without_spoken_result =>
      'Hermes가 음성 결과 없이 해당 요청을 완료했습니다.';

  @override
  String get release_chat_reply_language_unavailable => '선택한 응답 언어를 사용할 수 없습니다';

  @override
  String get release_chat_reply_voice_unavailable => '선택한 응답 음성을 사용할 수 없습니다';

  @override
  String get release_chat_reply_voice_configuration_unavailable =>
      '응답 음성 설정을 사용할 수 없습니다';

  @override
  String get release_chat_notification_review_action => '채팅을 열어 요청된 작업을 검토하세요.';

  @override
  String get release_chat_notification_respond => '채팅을 열어 응답하세요.';

  @override
  String get release_chat_start_new_main_window => '기본 창에서 새 채팅을 시작하세요.';

  @override
  String get release_chat_no_desktop_gateway => 'Desktop 게이트웨이 없음';

  @override
  String get release_chat_attachment_preparation_cancelled =>
      '첨부 파일 준비가 취소되었습니다.';

  @override
  String get release_chat_approval_authority_revoked => '승인 권한이 취소되었습니다.';

  @override
  String get release_chat_gateway_session_disconnected =>
      'Desktop 게이트웨이 세션의 연결이 끊어졌습니다';

  @override
  String get release_chat_stop_requested =>
      '중지를 요청했습니다. Hermes가 마칠 때까지 기다리고 있습니다.';

  @override
  String release_chat_stop_request_failed(String error) {
    return '중지를 요청할 수 없습니다: $error';
  }

  @override
  String get release_chat_queued_prompt_not_sent => '대기 중인 프롬프트가 전송되지 않았습니다.';

  @override
  String get release_chat_running_turn_unreachable =>
      '실행 중인 턴에 연결할 수 없습니다. 다시 보내지 않고 다시 연결하고 있습니다.';

  @override
  String get release_chat_wait_for_composer => '입력창을 사용할 수 있을 때까지 기다리세요.';

  @override
  String get release_chat_find_in_transcript => '대화 기록에서 찾기';

  @override
  String get release_chat_open_browser_preview => '브라우저 미리보기 열기';

  @override
  String get release_chat_more_tools => '채팅 도구 더 보기';

  @override
  String get release_chat_queue_until_finished => '이 턴이 끝날 때까지 대기열에 보관';

  @override
  String get release_chat_format_bold => '굵게';

  @override
  String get release_chat_format_italic => '기울임꼴';

  @override
  String get ng_release_chat_gateway_queue_requirements =>
      '게이트웨이 대기열에는 연결된 채팅과 텍스트 전용 프롬프트가 필요합니다.';

  @override
  String get ng_release_chat_start_new_main_screen => '기본 채팅 화면에서 새 채팅을 시작하세요.';

  @override
  String get ng_release_chat_image => '이미지';

  @override
  String ng_release_chat_tool_seconds(String seconds) {
    return '$seconds초';
  }

  @override
  String get release_preview_chat_changed =>
      '채팅이 변경되었습니다. 계속하려면 미리보기를 다시 연결하세요.';

  @override
  String get release_preview_authenticating_chat => '채팅 인증 중…';

  @override
  String release_preview_unavailable_reason(String reason) {
    return '미리보기를 사용할 수 없습니다: $reason';
  }

  @override
  String get release_preview_operation_failed => '미리보기 작업에 실패했습니다.';

  @override
  String get release_preview_added_to_draft => '초안에 추가했습니다. 아무것도 보내지 않았습니다.';

  @override
  String get release_preview_open_site_title => '이 사이트를 여시겠습니까?';

  @override
  String release_preview_open_site_body(String origin) {
    return '$origin\n\n읽기 모드는 이 문서만 불러옵니다. 쿠키, 로그인 정보 또는 페이지를 Hermes와 공유하지 않습니다.';
  }

  @override
  String get release_preview_open_site => '사이트 열기';

  @override
  String get release_preview_discard_pins_title => '초안에 추가하지 않은 핀을 버리시겠습니까?';

  @override
  String get release_preview_keep_pins => '핀 유지';

  @override
  String get release_preview_share_page_title => '이 페이지를 이 채팅과 공유하시겠습니까?';

  @override
  String release_preview_share_page_body(String origin) {
    return 'Hermes는 $origin에 표시된 텍스트와 요소 목록을 읽고 이 패널을 스크롤할 수 있습니다. 다른 페이지로 이동하면 공유가 종료됩니다. 양식과 자격 증명은 공유되지 않습니다.';
  }

  @override
  String get release_preview_share_page => '페이지 공유';

  @override
  String release_preview_comment_number(int number) {
    return '댓글 #$number';
  }

  @override
  String get release_preview_note => '메모';

  @override
  String get release_preview_keep_pin => '핀 유지';

  @override
  String get release_preview_title => '브라우저 미리보기';

  @override
  String get release_preview_hide => '미리보기 숨기기';

  @override
  String get release_preview_close_and_forget => '닫고 페이지 지우기';

  @override
  String get release_preview_site_address => '사이트 주소';

  @override
  String get release_preview_go_to_address => '주소로 이동';

  @override
  String get release_preview_forward => '앞으로';

  @override
  String get release_preview_reload => '다시 불러오기';

  @override
  String get release_preview_share_with_hermes => 'Hermes와 페이지 공유';

  @override
  String get release_preview_stop_sharing => '페이지 공유 중지';

  @override
  String get release_preview_annotate => '요소 또는 영역에 주석 추가';

  @override
  String get release_preview_reader_console => '읽기 모드 콘솔';

  @override
  String get release_preview_reconnect => '미리보기 다시 연결';

  @override
  String get release_preview_reader_mode_help =>
      '읽기 모드: HTML 및 텍스트만 지원합니다. 스크립트, 내장 리소스 또는 로그인된 브라우저 프로필은 사용하지 않습니다.';

  @override
  String release_preview_sharing_origin(String origin) {
    return '이 채팅과 읽기 모드 공유 중: $origin';
  }

  @override
  String get release_preview_annotation_help => '요소를 누르거나 영역을 드래그하여 댓글을 작성하세요.';

  @override
  String get release_preview_reader_requests => '읽기 모드 요청(JavaScript 꺼짐)';

  @override
  String release_preview_selected_requests(int count) {
    return '$count개 선택됨 · JavaScript 꺼짐';
  }

  @override
  String get release_preview_copy_all => '모두 복사';

  @override
  String get release_preview_copy_selected => '선택 항목 복사';

  @override
  String get release_preview_add_log_to_draft => '초안에 로그 추가';

  @override
  String release_preview_requests_draft(String log) {
    return '읽기 모드 요청:\n$log';
  }

  @override
  String release_preview_add_pins_to_draft(int count) {
    return '초안에 $count개 추가';
  }

  @override
  String release_preview_request_loaded(String origin, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '읽기 모드 요소 $count개',
      one: '읽기 모드 요소 $count개',
    );
    return 'HTTP 200 · $origin · $_temp0';
  }

  @override
  String release_preview_annotation_intro(String origin) {
    return '$origin 미리보기에 달린 이 댓글들을 검토하세요. 첨부된 잘라낸 이미지에는 같은 순서로 번호가 매겨져 있습니다.';
  }

  @override
  String get release_preview_reader_region => '읽기 모드 영역';

  @override
  String get release_preview_capture_failed => '이 영역의 이미지를 캡처할 수 없습니다.';

  @override
  String get release_preview_address_not_approved =>
      '이 주소는 승인된 미리보기 출처 밖에 있습니다.';

  @override
  String get release_preview_page_limit => '페이지가 읽기 모드 한도를 초과합니다.';

  @override
  String get release_preview_page_unreadable => '페이지를 읽을 수 없습니다.';

  @override
  String get release_preview_page_complex => '이 페이지는 읽기 모드로 처리하기에 너무 복잡합니다.';

  @override
  String release_preview_http_failed(int statusCode) {
    return 'HTTP $statusCode. 리디렉션을 따르거나 로그인을 진행하지 않았습니다.';
  }

  @override
  String get release_preview_unsupported_type =>
      '읽기 모드에서는 HTML과 일반 텍스트만 열 수 있습니다.';

  @override
  String get release_preview_load_insecure => '사이트를 안전하게 불러올 수 없습니다.';

  @override
  String get release_preview_crop_limit => '잘라낸 미리보기 이미지가 한도를 초과합니다.';

  @override
  String get release_preview_image_unreadable => '선택한 이미지가 비어 있거나 읽을 수 없습니다.';

  @override
  String get release_preview_image_budget =>
      '선택한 이미지가 초안 용량 한도인 64 MiB를 초과합니다.';

  @override
  String get release_preview_image_format =>
      '지원되지 않는 이미지 형식입니다. JPEG, PNG 또는 WebP 이미지를 선택하세요.';

  @override
  String get release_preview_image_decode =>
      '선택한 JPEG, PNG 또는 WebP 이미지를 안전하게 디코딩할 수 없습니다.';

  @override
  String get release_preview_image_sanitize =>
      '이 이미지를 안전하게 정리할 수 없습니다. 유효한 JPEG, PNG 또는 WebP 이미지를 선택하세요.';

  @override
  String get release_preview_draft_budget => '첨부 파일은 초안당 총 64 MiB로 제한됩니다.';

  @override
  String get release_preview_generic_file_limit => '일반 파일은 각각 16 MiB로 제한됩니다.';

  @override
  String get release_preview_image_not_sanitized =>
      '원격 이미지는 업로드 전에 안전하게 정리해야 합니다.';

  @override
  String get release_preview_stage_failed =>
      '미리보기 자료를 초안에 추가할 수 없습니다. 다시 시도하세요.';

  @override
  String get release_misc_find_hermes_on_lan => 'LAN에서 Hermes 찾기';

  @override
  String release_misc_discovery_failed(String error) {
    return '검색 실패: $error';
  }

  @override
  String get release_misc_no_lan_servers => '로컬 네트워크에서 Hermes 서버를 찾지 못했습니다.';

  @override
  String release_misc_api_key_rejected(String endpoint, int statusCode) {
    return '$endpoint에서 API 키를 거부했습니다(HTTP $statusCode).';
  }

  @override
  String get release_misc_api_key_required =>
      '서버에 API 키가 필요합니다. API_SERVER_KEY를 입력하세요.';

  @override
  String release_misc_gateway_not_found(String endpoint) {
    return '게이트웨이 엔드포인트 $endpoint에서 HTTP 404를 반환했습니다. 게이트웨이 경로 접두사와 리버스 프록시 경로를 확인하세요.';
  }

  @override
  String release_misc_gateway_http_error(String endpoint, int statusCode) {
    return '게이트웨이 엔드포인트 $endpoint에서 HTTP $statusCode를 반환했습니다.';
  }

  @override
  String release_misc_gateway_unreachable(String endpoint) {
    return '게이트웨이 엔드포인트 $endpoint에 연결할 수 없습니다.';
  }

  @override
  String get release_core_schedule_invalid_delivery_target =>
      '전송 대상이 올바르지 않습니다';

  @override
  String get release_core_file_save_direct_only =>
      '작업 디렉터리 바로 아래에 있는 파일만 저장할 수 있습니다.';

  @override
  String get release_core_file_save_hidden => '게이트웨이는 숨김 파일을 저장할 수 없습니다.';

  @override
  String get rel_admin_choose_provider => '공급자와 모델을 선택하세요.';

  @override
  String get rel_admin_known_effort => '알려진 추론 수준을 선택하세요.';

  @override
  String get rel_admin_endpoint_name_required => '이 엔드포인트의 이름을 입력하세요.';

  @override
  String get rel_admin_endpoint_model_required => '이 엔드포인트가 제공하는 모델을 입력하세요.';

  @override
  String get rel_admin_known_api_mode => '자동 또는 알려진 API 모드를 선택하세요.';

  @override
  String get rel_admin_endpoint_id_invalid => '이 엔드포인트 식별자는 사용할 수 없습니다.';

  @override
  String get rel_admin_endpoint_https =>
      '원격 엔드포인트에는 HTTPS를, localhost에는 HTTP를 사용하세요.';

  @override
  String get rel_admin_key_invalid => '해당 API 키를 저장할 수 없습니다.';

  @override
  String get rel_admin_response_shape => '게이트웨이 응답이 예상한 구조와 일치하지 않았습니다.';

  @override
  String get rel_admin_limits_required => '저장하기 전에 반복, 동시 실행 및 시간 제한을 입력하세요.';

  @override
  String get rel_admin_route_required => '각 경로를 저장하려면 이름과 모델이 필요합니다.';

  @override
  String get rel_admin_route_unique => '경로 이름은 고유해야 합니다.';

  @override
  String get rel_admin_route_default_invalid => '기본 경로는 저장된 경로 중 하나여야 합니다.';

  @override
  String get rel_admin_policy_required => '참조 모델 성능 저하 정책으로 알림 또는 무음을 선택하세요.';

  @override
  String get rel_admin_mixture_missing => '게이트웨이가 활성 혼합 구성을 반환하지 않았습니다.';

  @override
  String get rel_admin_mixture_slots_required =>
      '집계 모델과 모든 참조 모델의 공급자 및 모델을 지정하세요.';

  @override
  String get rel_admin_chat_id_required => '이 변경을 적용할 채팅 ID를 입력하세요.';

  @override
  String rel_admin_http_error(String status) {
    return '게이트웨이가 HTTP $status를 반환했습니다.';
  }

  @override
  String get rel_admin_response_unreadable => '게이트웨이 응답을 읽을 수 없습니다.';

  @override
  String get rel_admin_connect_before_change =>
      '결제 또는 채팅을 변경하기 전에 실시간 게이트웨이 세션에 연결하세요.';

  @override
  String get rel_admin_operation_unavailable => '이 게이트웨이는 해당 작업을 제공하지 않습니다.';

  @override
  String get rel_admin_key_required => '저장할 키를 입력하세요.';

  @override
  String get rel_admin_key_save_failed => '게이트웨이가 해당 키를 저장하지 않았습니다.';

  @override
  String get rel_admin_key_clear_required => '지울 공급자 키를 선택하세요.';

  @override
  String get rel_admin_key_clear_failed => '게이트웨이가 해당 키를 지우지 않았습니다.';

  @override
  String get rel_admin_endpoint_save_failed => '게이트웨이가 해당 엔드포인트를 저장하지 않았습니다.';

  @override
  String get rel_admin_endpoint_activate_failed =>
      '게이트웨이가 해당 엔드포인트를 활성화하지 않았습니다.';

  @override
  String get rel_admin_accounts_secure_required =>
      '공급자 계정에는 인증된 HTTPS 게이트웨이 또는 localhost가 필요합니다.';

  @override
  String get rel_admin_accounts_read_failed => '공급자 계정을 읽을 수 없습니다.';

  @override
  String get rel_admin_account_disconnect_failed =>
      '게이트웨이가 해당 계정을 연결 해제하지 않았습니다.';

  @override
  String get rel_admin_account_not_disconnectable =>
      '해당 공급자 계정은 연결 해제할 수 없습니다.';

  @override
  String get rel_admin_backend_required => '사용 가능한 위임 백엔드 중 하나를 선택하세요.';

  @override
  String get rel_admin_backend_save_failed => '게이트웨이가 해당 백엔드를 선택하지 않았습니다.';

  @override
  String get rel_admin_routes_save_failed => '게이트웨이가 해당 경로를 저장하지 않았습니다.';

  @override
  String get rel_admin_profile_route_required => '각 프로필 경로에는 프로필 이름이 필요합니다.';

  @override
  String get rel_admin_profile_route_unique => '프로필 경로는 고유해야 합니다.';

  @override
  String get rel_admin_profile_route_default_invalid =>
      '기본 프로필 경로는 허용된 프로필 중 하나여야 합니다.';

  @override
  String get rel_admin_profile_routes_save_failed =>
      '게이트웨이가 해당 프로필 경로를 저장하지 않았습니다.';

  @override
  String get rel_admin_limits_save_failed => '게이트웨이가 해당 제한을 저장하지 않았습니다.';

  @override
  String get rel_admin_mixture_save_failed => '게이트웨이가 해당 혼합 구성을 저장하지 않았습니다.';

  @override
  String get rel_admin_credit_amount_required => '제공된 크레딧 금액 중 하나를 선택하세요.';

  @override
  String get rel_admin_charge_check_failed => '해당 결제를 확인할 수 없습니다.';

  @override
  String get rel_admin_reload_amounts_missing =>
      '자동 충전 금액이 제공되지 않아 변경되지 않았습니다.';

  @override
  String get rel_admin_plan_required => '먼저 요금제를 선택하세요.';

  @override
  String get rel_admin_plan_scheduled_only => '여기서는 예약된 요금제 변경만 확정할 수 있습니다.';

  @override
  String get rel_admin_billing_refused => '게이트웨이가 이 결제 요청을 거부했습니다.';

  @override
  String get rel_admin_request_refused => '게이트웨이가 이 요청을 거부했습니다.';

  @override
  String get rel_admin_endpoint_answered => '엔드포인트가 응답했습니다.';

  @override
  String get rel_admin_endpoint_no_answer => '엔드포인트가 응답하지 않았습니다.';

  @override
  String get rel_admin_charge_unknown =>
      '결제 결과를 알 수 없습니다. 아직 정산될 수 있습니다. 재시도 전에 포털을 확인하세요.';

  @override
  String get rel_admin_connect_before_billing =>
      '결제 정보를 읽기 전에 실시간 게이트웨이 세션에 연결하세요. 이 페이지에서는 청구되지 않습니다.';

  @override
  String get rel_admin_preset_required => '프리셋을 적용하기 전에 저장하세요.';

  @override
  String get rel_admin_cancel => '취소';

  @override
  String get rel_admin_refresh => '새로고침';

  @override
  String get rel_admin_credits_and_plans => '크레딧 및 요금제';

  @override
  String get rel_admin_saved => '저장했어요';

  @override
  String get rel_admin_name => '이름';

  @override
  String get rel_admin_base_url => '기본 URL';

  @override
  String get rel_admin_model => '모델';

  @override
  String get rel_admin_signed_in => '로그인됨';

  @override
  String get rel_admin_not_signed_in => '로그인되지 않음';

  @override
  String get rel_admin_provider => '공급자';

  @override
  String get rel_admin_apply_to_this_chat => '이 채팅에 적용';

  @override
  String get rel_admin_auto => '자동';

  @override
  String get rel_admin_chat_completions => '채팅 완성';

  @override
  String get rel_admin_codex_responses => 'Codex 응답';

  @override
  String get rel_admin_anthropic_messages => 'Anthropic 메시지';

  @override
  String get rel_admin_could_not_complete_that_request => '해당 요청을 완료할 수 없습니다.';

  @override
  String get rel_admin_confirm => '확인';

  @override
  String get rel_admin_providers_and_billing => '공급자 및 결제';

  @override
  String get rel_admin_api_keys => 'API 키';

  @override
  String get rel_admin_custom_endpoints => '사용자 지정 엔드포인트';

  @override
  String get rel_admin_provider_accounts => '공급자 계정';

  @override
  String get rel_admin_effort_and_speed_presets => '추론 수준 및 속도 프리셋';

  @override
  String get rel_admin_delegation => '위임';

  @override
  String get rel_admin_mixture_of_agents => '에이전트 혼합';

  @override
  String get rel_admin_no_provider_keys_were_reported_for_this_profile =>
      '이 프로필에 보고된 공급자 키가 없습니다.';

  @override
  String get rel_admin_not_saved => '저장되지 않음';

  @override
  String get rel_admin_new_key_value => '새 키 값';

  @override
  String get rel_admin_provider_key_saved => '공급자 키를 저장했습니다.';

  @override
  String get rel_admin_save_key => '키 저장';

  @override
  String get rel_admin_clear_provider_key => '공급자 키 지우기';

  @override
  String get rel_admin_provider_key_cleared => '공급자 키를 지웠습니다.';

  @override
  String get rel_admin_clear_key => '키 지우기';

  @override
  String get rel_admin_new_endpoint => '새 엔드포인트';

  @override
  String get rel_admin_api_key => 'API 키';

  @override
  String get rel_admin_leave_blank_to_keep_a_key_this_endpoint_already_has =>
      '이 엔드포인트의 기존 키를 유지하려면 비워 두세요.';

  @override
  String get rel_admin_reachable => '연결 가능';

  @override
  String get rel_admin_unreachable => '연결 불가';

  @override
  String get rel_admin_test_endpoint => '엔드포인트 테스트';

  @override
  String get rel_admin_endpoint_saved => '엔드포인트를 저장했습니다.';

  @override
  String get rel_admin_save_endpoint => '엔드포인트 저장';

  @override
  String get rel_admin_use_this_endpoint => '이 엔드포인트 사용';

  @override
  String
  get rel_admin_make_this_named_endpoint_the_current_model_for_this_profile =>
      '이 명명된 엔드포인트를 이 프로필의 현재 모델로 설정할까요?';

  @override
  String get rel_admin_endpoint_is_now_current => '엔드포인트가 현재 설정으로 지정되었습니다.';

  @override
  String get rel_admin_use_endpoint => '엔드포인트 사용';

  @override
  String get rel_admin_delete_endpoint => '엔드포인트 삭제';

  @override
  String get rel_admin_delete_this_named_endpoint_from_the_profile =>
      '이 명명된 엔드포인트를 프로필에서 삭제할까요?';

  @override
  String get rel_admin_endpoint_deleted => '엔드포인트를 삭제했습니다.';

  @override
  String get rel_admin_signing_in_stays_on_the_provider_sign_in_screen =>
      '로그인은 공급자 로그인 화면에서 진행합니다. 이 게이트웨이가 계정을 제거할 수 있다고 알릴 때만 연결 해제가 실행됩니다.';

  @override
  String get rel_admin_disconnect_this_provider_account_on_the_gateway =>
      '게이트웨이에서 이 공급자 계정의 연결을 해제할까요?';

  @override
  String get rel_admin_provider_account_disconnected => '공급자 계정의 연결을 해제했습니다.';

  @override
  String get rel_admin_disconnect => '연결 해제';

  @override
  String get rel_admin_not_disconnectable => '연결 해제 불가';

  @override
  String get rel_admin_fast => '빠름';

  @override
  String get rel_admin_preset_saved_for_this_model => '이 모델의 프리셋을 저장했습니다.';

  @override
  String get rel_admin_save_preset => '프리셋 저장';

  @override
  String get rel_admin_chat_id => '채팅 ID';

  @override
  String get rel_admin_apply_preset => '프리셋 적용';

  @override
  String get rel_admin_set_this_chat_s_effort_and_speed_from_the_saved_preset =>
      '저장된 프리셋으로 이 채팅의 추론 수준과 속도를 설정할까요?';

  @override
  String get rel_admin_preset_applied_to_this_chat => '이 채팅에 프리셋을 적용했습니다.';

  @override
  String get rel_admin_this_route_sends_the_picked_effort_unchanged =>
      '이 경로는 선택한 추론 수준을 변경 없이 전송합니다.';

  @override
  String get rel_admin_show_route_clamp => '경로 제한 표시';

  @override
  String get rel_admin_delegation_backend => '위임 백엔드';

  @override
  String get rel_admin_delegation_backend_saved => '위임 백엔드를 저장했습니다.';

  @override
  String get rel_admin_save_backend => '백엔드 저장';

  @override
  String get rel_admin_max_iterations => '최대 반복 횟수';

  @override
  String get rel_admin_max_concurrent_children => '최대 동시 하위 에이전트 수';

  @override
  String get rel_admin_child_timeout_seconds => '하위 에이전트 시간 제한(초)';

  @override
  String get rel_admin_delegation_effort_leave_unchanged => '위임 추론 수준, 변경하지 않음';

  @override
  String get rel_admin_delegation_limits_saved => '위임 제한을 저장했습니다.';

  @override
  String get rel_admin_save_limits => '제한 저장';

  @override
  String get rel_admin_remove_route => '경로 제거';

  @override
  String get rel_admin_route_name => '경로 이름';

  @override
  String get rel_admin_route_provider => '경로 공급자';

  @override
  String get rel_admin_route_model => '경로 모델';

  @override
  String get rel_admin_route_effort_unchanged => '경로 추론 수준 변경 없음';

  @override
  String get rel_admin_add_route => '경로 추가';

  @override
  String get rel_admin_default_route => '기본 경로';

  @override
  String get rel_admin_delegation_routes_saved => '위임 경로를 저장했습니다.';

  @override
  String get rel_admin_save_routes => '경로 저장';

  @override
  String get rel_admin_profile_routes_saved => '프로필 경로를 저장했습니다.';

  @override
  String get rel_admin_save_profile_routes => '프로필 경로 저장';

  @override
  String get rel_admin_no_mixture_is_loaded => '로드된 혼합 구성이 없습니다.';

  @override
  String get rel_admin_mixture_enabled => '혼합 구성 활성화';

  @override
  String get rel_admin_loud_degraded_references => '참조 모델 성능 저하 알림';

  @override
  String get rel_admin_silent_degraded_references => '참조 모델 성능 저하 무음';

  @override
  String get rel_admin_aggregator => '집계 모델';

  @override
  String get rel_admin_aggregator_provider => '집계 모델 공급자';

  @override
  String get rel_admin_aggregator_model => '집계 모델';

  @override
  String get rel_admin_reference_provider => '참조 모델 공급자';

  @override
  String get rel_admin_reference_model => '참조 모델';

  @override
  String get rel_admin_add_reference_model => '참조 모델 추가';

  @override
  String get rel_admin_mixture_saved => '혼합 구성을 저장했습니다.';

  @override
  String get rel_admin_save_mixture => '혼합 구성 저장';

  @override
  String get rel_admin_credit_purchase_submitted => '크레딧 구매를 제출했습니다.';

  @override
  String get rel_admin_credit_purchase_settled => '크레딧 구매가 정산되었습니다.';

  @override
  String get rel_admin_credit_and_plan_changes_wait_for_confirmation_a_plan =>
      '크레딧 및 요금제 변경은 확인을 기다립니다. 즉시 청구되는 요금제는 표시되지만 여기서 확정되지 않습니다.';

  @override
  String get rel_admin_buy_credits => '크레딧 구매';

  @override
  String get rel_admin_retry_same_charge => '동일 결제 재시도';

  @override
  String get rel_admin_retry_the_same_credit_charge_this_does_not_start =>
      '동일한 크레딧 결제를 재시도합니다. 두 번째 구매를 시작하지 않습니다.';

  @override
  String get rel_admin_credit_purchases_are_not_available_for_this_account =>
      '이 계정에서는 크레딧을 구매할 수 없습니다.';

  @override
  String get rel_admin_auto_reload => '자동 충전';

  @override
  String get rel_admin_read_only_until_this_account_can_charge =>
      '이 계정에서 결제할 수 있을 때까지 읽기 전용입니다.';

  @override
  String get rel_admin_auto_reload_updated => '자동 충전을 업데이트했습니다.';

  @override
  String get rel_admin_keep_going_on_credits => '크레딧으로 계속';

  @override
  String get rel_admin_continue_on_credits_when_the_plan_window_is_used_up =>
      '요금제 기간의 할당량을 다 쓰면 크레딧으로 계속할까요?';

  @override
  String
  get rel_admin_stop_continuing_on_credits_when_the_plan_window_is_used_up =>
      '요금제 기간의 할당량을 다 쓰면 크레딧으로 계속하는 것을 중지할까요?';

  @override
  String get rel_admin_credit_continuation_updated => '크레딧 계속 사용 설정을 업데이트했습니다.';

  @override
  String get rel_admin_this_plan_change_is_not_confirmed_from_ares =>
      '이 요금제 변경은 Ares에서 확정되지 않습니다.';

  @override
  String get rel_admin_this_change_is_scheduled_confirm_to_apply_it =>
      '이 변경은 예약되어 있습니다. 적용하려면 확인하세요.';

  @override
  String get rel_admin_preview_plan => '요금제 미리 보기';

  @override
  String get rel_admin_schedule_plan_change => '요금제 변경 예약';

  @override
  String get rel_admin_plan_change_scheduled => '요금제 변경을 예약했습니다.';

  @override
  String get rel_admin_confirm_scheduled_plan_change => '예약된 요금제 변경 확정';

  @override
  String rel_admin_remove_key_confirm(String key) {
    return '이 프로필에서 저장된 $key 값을 제거할까요?';
  }

  @override
  String rel_admin_current_endpoint(String name) {
    return '$name · 현재';
  }

  @override
  String rel_admin_endpoint_result(
    String status,
    String transport,
    String count,
    String message,
  ) {
    return '$status · $transport · 모델 $count개. $message';
  }

  @override
  String rel_admin_disconnect_account(String name) {
    return '$name 연결 해제';
  }

  @override
  String rel_admin_delegation_blocked(String reason) {
    return '위임이 차단되었습니다: $reason';
  }

  @override
  String rel_admin_backend_unavailable(String name) {
    return '$name · 사용 불가';
  }

  @override
  String rel_admin_reference_number(String number) {
    return '참조 $number';
  }

  @override
  String rel_admin_reload_enable_confirm(String amount, String threshold) {
    return '자동 충전을 켜고 잔액이 $threshold 미만이 되면 $amount를 청구할까요?';
  }

  @override
  String rel_admin_reload_disable_confirm(String amount, String threshold) {
    return '자동 충전을 끌까요? 현재 잔액이 $threshold 미만이 되면 $amount가 청구됩니다.';
  }

  @override
  String get rel_admin_this_plan => '이 요금제';

  @override
  String rel_admin_plan_confirm(String name) {
    return '$name을(를) 예약합니다. 현재 기간이 끝날 때 적용됩니다. 지금은 청구되지 않습니다.';
  }

  @override
  String rel_admin_plan_confirm_price(String name, String price) {
    return '$name을(를) $price에 예약합니다. 현재 기간이 끝날 때 적용됩니다. 지금은 청구되지 않습니다.';
  }

  @override
  String rel_admin_plan_confirm_when(String name, String when) {
    return '$name을(를) 예약합니다. $when에 적용됩니다. 지금은 청구되지 않습니다.';
  }

  @override
  String rel_admin_plan_confirm_price_when(
    String name,
    String price,
    String when,
  ) {
    return '$name을(를) $price에 예약합니다. $when에 적용됩니다. 지금은 청구되지 않습니다.';
  }

  @override
  String rel_admin_balance(String amount) {
    return '잔액 $amount';
  }

  @override
  String rel_admin_buy_confirm(String amount) {
    return '이 Nous 계정의 결제 수단으로 \$$amount를 청구합니다. 실제 돈이 지출됩니다.';
  }

  @override
  String rel_admin_reload_portal(String url) {
    return '포털에서 자동 충전 변경: $url';
  }

  @override
  String rel_admin_team_portal(String url) {
    return '팀 구독은 포털에서 변경합니다: $url';
  }

  @override
  String get rel_admin_effort_none => '없음';

  @override
  String get rel_admin_effort_minimal => '최소';

  @override
  String get rel_admin_effort_low => '낮음';

  @override
  String get rel_admin_effort_medium => '중간';

  @override
  String get rel_admin_effort_high => '높음';

  @override
  String get rel_admin_effort_xhigh => '매우 높음';

  @override
  String get rel_admin_effort_max => '최대';

  @override
  String get rel_admin_effort_ultra => '초고';

  @override
  String get rel_admin_auto_lower => '자동';

  @override
  String get rel_admin_create => '만들기';

  @override
  String get rel_admin_prompt => '프롬프트';

  @override
  String get rel_admin_new_profile_id => '새 프로필 ID';

  @override
  String get rel_admin_this_operation_is_unavailable_on_this_gateway =>
      '이 게이트웨이에서는 이 작업을 사용할 수 없습니다.';

  @override
  String get rel_admin_access_denied_by_the_gateway => '게이트웨이가 접근을 거부했습니다.';

  @override
  String get rel_admin_connection_changed_reopen_profiles =>
      '연결이 변경되었습니다. 프로필을 다시 여세요.';

  @override
  String
  get rel_admin_invalid_input_or_gateway_response_check_the_target_before =>
      '입력 또는 게이트웨이 응답이 잘못되었습니다. 재시도 전에 대상을 확인하세요.';

  @override
  String get rel_admin_could_not_verify_the_result_refresh_the_target_before =>
      '결과를 확인할 수 없습니다. 다시 시도하기 전에 대상을 새로 고치세요.';

  @override
  String get rel_admin_edit_soul_md => 'SOUL.md 편집';

  @override
  String get rel_admin_persona => '페르소나';

  @override
  String get rel_admin_persona_saved => '페르소나를 저장했습니다.';

  @override
  String get rel_admin_not_set => '설정되지 않음';

  @override
  String get rel_admin_enabled => '활성화됨';

  @override
  String get rel_admin_keys_to_remove_comma_separated => '제거할 키(쉼표로 구분)';

  @override
  String get rel_admin_saved_and_applied_by_the_gateway =>
      '게이트웨이가 저장하고 적용했습니다.';

  @override
  String get rel_admin_saved_a_gateway_restart_may_be_required =>
      '저장했습니다. 게이트웨이를 다시 시작해야 할 수 있습니다.';

  @override
  String get rel_admin_create_signed_route => '서명된 경로 만들기';

  @override
  String get rel_admin_route_id => '경로 ID';

  @override
  String get rel_admin_signature => '서명';

  @override
  String get rel_admin_events_comma_separated => '이벤트(쉼표로 구분)';

  @override
  String get rel_admin_delivery_target => '전달 대상';

  @override
  String get rel_admin_skills_comma_separated => '스킬(쉼표로 구분)';

  @override
  String get rel_admin_delivery_mode => '전달 모드';

  @override
  String get rel_admin_delivery_chat_id_optional => '전달 채팅 ID(선택 사항)';

  @override
  String get rel_admin_hide_signing_secret => '서명 비밀키 숨기기';

  @override
  String get rel_admin_reveal_signing_secret => '서명 비밀키 표시';

  @override
  String get rel_admin_edit_persona => '페르소나 편집';

  @override
  String get rel_admin_portable_profile_bundle => '이동식 프로필 번들';

  @override
  String get rel_admin_clone_profile => '프로필 복제';

  @override
  String get rel_admin_rename_display_label => '표시 이름 바꾸기';

  @override
  String get rel_admin_rename_profile => '프로필 이름 바꾸기';

  @override
  String get rel_admin_new_name => '새 이름';

  @override
  String get rel_admin_rename_verified => '이름 변경을 확인했습니다.';

  @override
  String get rel_admin_delete_profile => '프로필 삭제';

  @override
  String get rel_admin_profile_id_to_delete => '삭제할 프로필 ID';

  @override
  String get rel_admin_profile_deleted => '프로필을 삭제했습니다.';

  @override
  String
  get rel_admin_profile_deleted_server_identity_cleanup_is_still_pending =>
      '프로필을 삭제했습니다. 서버 ID 정리는 아직 대기 중입니다.';

  @override
  String get rel_admin_export_profile_archive => '프로필 압축 파일 내보내기';

  @override
  String get rel_admin_import_profile_archive => '프로필 압축 파일 가져오기';

  @override
  String get rel_admin_import_a_trusted_profile => '신뢰할 수 있는 프로필 가져오기';

  @override
  String get rel_admin_absolute_archive_path_on_gateway => '게이트웨이의 압축 파일 절대 경로';

  @override
  String get rel_admin_messaging_channels => '메시징 채널';

  @override
  String get rel_admin_dm_pairing_requests => 'DM 페어링 요청';

  @override
  String get rel_admin_no_pending_or_approved_users => '대기 중이거나 승인된 사용자가 없습니다.';

  @override
  String get rel_admin_legacy_pairing_no_verifiable_request_id_ask_the_user =>
      '이전 페어링: 확인 가능한 요청 ID가 없습니다. 사용자에게 다시 페어링하도록 요청하세요.';

  @override
  String get rel_admin_pairing_change_verified => '페어링 변경을 확인했습니다.';

  @override
  String get rel_admin_create_telegram_bot_by_qr => 'QR로 Telegram 봇 만들기';

  @override
  String get rel_admin_create_telegram_bot => 'Telegram 봇 만들기';

  @override
  String get rel_admin_bot_name => '봇 이름';

  @override
  String get rel_admin_telegram_bot_creation_qr_code => 'Telegram 봇 생성 QR 코드';

  @override
  String get rel_admin_check_telegram_pairing => 'Telegram 페어링 확인';

  @override
  String get rel_admin_waiting_for_telegram => 'Telegram 대기 중.';

  @override
  String get rel_admin_apply_telegram_bot => 'Telegram 봇 적용';

  @override
  String get rel_admin_allowed_numeric_user_ids => '허용된 숫자 사용자 ID';

  @override
  String get rel_admin_saved_restart_still_required =>
      '저장했습니다. 여전히 다시 시작해야 합니다.';

  @override
  String get rel_admin_saved_gateway_restart_requested =>
      '저장했습니다. 게이트웨이 다시 시작을 요청했습니다.';

  @override
  String get rel_admin_cancel_telegram_setup => 'Telegram 설정 취소';

  @override
  String get rel_admin_inbound_webhooks => '수신 웹훅';

  @override
  String get rel_admin_enable_webhook_service => '웹훅 서비스 활성화';

  @override
  String get rel_admin_enable_webhooks => '웹훅 활성화';

  @override
  String get rel_admin_enabled_restart_still_required =>
      '활성화했습니다. 여전히 다시 시작해야 합니다.';

  @override
  String get rel_admin_enabled_restart_requested => '활성화했습니다. 다시 시작을 요청했습니다.';

  @override
  String get rel_admin_route_change_verified => '경로 변경을 확인했습니다.';

  @override
  String get rel_admin_delete_route => '경로 삭제';

  @override
  String get rel_admin_disable_route => '경로 비활성화';

  @override
  String get rel_admin_enable_route => '경로 활성화';

  @override
  String get rel_admin_back_up_entire_agent_home => '전체 에이전트 홈 백업';

  @override
  String get rel_admin_transfer_to_a_cloud_agent => 'Cloud 에이전트로 전송';

  @override
  String get rel_admin_check_backup_progress => '백업 진행 상황 확인';

  @override
  String get rel_admin_save_backup_to_this_device => '이 기기에 백업 저장';

  @override
  String get rel_admin_save_sensitive_full_home_archive => '민감한 전체 홈 압축 파일 저장';

  @override
  String get rel_admin_save_cancelled => '저장을 취소했습니다.';

  @override
  String get rel_admin_backup_saved => '백업을 저장했습니다.';

  @override
  String get rel_admin_up_to_32_mib_larger_archives_remain_on_the_gateway =>
      '최대 32 MiB. 더 큰 압축 파일은 게이트웨이에 남습니다.';

  @override
  String rel_admin_persona_scope(String scope) {
    return '$scope의 페르소나를 저장합니다.';
  }

  @override
  String rel_admin_configure_channel(String name) {
    return '$name 설정';
  }

  @override
  String rel_admin_channel_warning(String scope) {
    return '$scope에 적용됩니다. 비워 두면 기존 값이 유지됩니다. 값을 제거하려면 아래에 해당 키를 나열하세요.';
  }

  @override
  String rel_admin_hook_warning(String scope) {
    return '$scope에 적용됩니다. 고유한 이름을 사용하세요. 게이트웨이가 서명 비밀키를 만듭니다. 다른 운영자가 동시에 같은 이름을 만들면 호스트가 해당 경로를 대체할 수 있습니다.';
  }

  @override
  String rel_admin_hook_created(String url) {
    return '$url을(를) 만들었습니다. 떠나기 전에 서명 비밀키를 보관하세요.';
  }

  @override
  String rel_admin_clone_warning(String scope) {
    return '$scope에서 설정, 스킬, 페르소나 및 공급자 자격 증명을 복사할 수 있습니다. 메시징 토큰은 요청하지 않습니다.';
  }

  @override
  String rel_admin_cloned(String source, String destination) {
    return '$source을(를) $destination(으)로 복제했습니다.';
  }

  @override
  String rel_admin_rename_target(String name) {
    return '$name 이름 바꾸기';
  }

  @override
  String rel_admin_rename_label_warning(String scope) {
    return '$scope의 표시 이름을 변경합니다. ID는 default로 유지됩니다.';
  }

  @override
  String rel_admin_rename_warning(String scope) {
    return '서버에서 $scope의 이름을 변경합니다. 실행 중인 게이트웨이가 중지될 수 있습니다.';
  }

  @override
  String rel_admin_delete_target(String name) {
    return '$name 삭제';
  }

  @override
  String rel_admin_delete_profile_warning(String scope) {
    return '세션과 자격 증명을 포함한 $scope을(를) 영구 삭제합니다. 정확한 프로필 ID를 입력하세요.';
  }

  @override
  String rel_admin_export_target(String name) {
    return '$name 내보내기';
  }

  @override
  String rel_admin_export_warning(String scope) {
    return '$scope에 .tar.gz를 만듭니다. 알려진 자격 증명 저장소는 제외되지만 개인 데이터가 남을 수 있습니다. 공유하기 전에 검토하세요.';
  }

  @override
  String rel_admin_archive_on(String gateway, String path) {
    return '$gateway의 압축 파일: $path';
  }

  @override
  String rel_admin_import_warning(String gateway) {
    return '$gateway에 이미 있는 검토된 .tar.gz를 사용하세요. 플러그인, 스크립트 및 일정이 포함될 수 있습니다. 새 프로필 ID가 필요합니다.';
  }

  @override
  String rel_admin_imported(String name) {
    return '$name을(를) 가져왔습니다.';
  }

  @override
  String rel_admin_approve_user(String user) {
    return '$user 승인';
  }

  @override
  String rel_admin_revoke_user(String user) {
    return '$user 철회';
  }

  @override
  String rel_admin_allow_pair(String platform, String scope) {
    return '$scope의 $platform: 이 사용자의 메시징 접근을 허용합니다.';
  }

  @override
  String rel_admin_remove_pair(String platform, String scope) {
    return '$scope의 $platform: 이 사용자의 메시징 접근을 제거합니다.';
  }

  @override
  String rel_admin_telegram_start(String scope) {
    return '게이트웨이 설정 서비스를 사용하여 $scope에서 Telegram 페어링을 시작합니다.';
  }

  @override
  String rel_admin_expires(String time) {
    return '만료: $time';
  }

  @override
  String rel_admin_telegram_apply(String bot, String scope) {
    return '$scope에서 @$bot을(를) 활성화하고 게이트웨이 다시 시작을 시도합니다. 나열된 사용자만 메시지를 보낼 수 있습니다.';
  }

  @override
  String rel_admin_hooks_enable(String scope) {
    return '$scope에서 수신 웹훅을 활성화하고 게이트웨이 다시 시작을 시도합니다.';
  }

  @override
  String rel_admin_disable_target(String name) {
    return '$name 비활성화';
  }

  @override
  String rel_admin_enable_target(String name) {
    return '$name 활성화';
  }

  @override
  String rel_admin_hook_change(String name, String scope) {
    return '$scope의 $name만 변경합니다.';
  }

  @override
  String rel_admin_backup_warning(String gateway) {
    return 'Ares 설정 백업이 아닙니다. $gateway의 모든 프로필, 세션 및 자격 증명을 저장합니다. 압축 파일에는 민감한 정보가 있습니다.';
  }

  @override
  String rel_admin_backup_started(String gateway) {
    return '$gateway에서 백업을 시작했습니다.';
  }

  @override
  String rel_admin_backup_verified(String gateway, String path) {
    return '$gateway에서 백업을 확인했습니다: $path';
  }

  @override
  String rel_admin_backup_running(String gateway) {
    return '$gateway에서 백업이 아직 실행 중입니다.';
  }

  @override
  String get rel_admin_choice_yes => '예';

  @override
  String get rel_admin_choice_no => '아니요';

  @override
  String get rel_admin_choice_generic => '일반';

  @override
  String get rel_admin_choice_log => '로그';

  @override
  String get rel_admin_choice_email => '이메일';

  @override
  String get rel_admin_choice_github_comment => 'GitHub 댓글';

  @override
  String get rel_admin_choice_agent => '에이전트가 이벤트 처리';

  @override
  String get rel_admin_choice_direct => '직접 전달';

  @override
  String get rel_admin_configured => '구성됨';

  @override
  String get rel_admin_state_pending_restart => '다시 시작 대기 중';

  @override
  String get rel_admin_state_unknown => '알 수 없음';

  @override
  String get rel_admin_state_connected => '연결됨';

  @override
  String get rel_admin_state_disconnected => '연결 해제됨';

  @override
  String get rel_admin_state_disabled => '비활성화됨';

  @override
  String get rel_admin_state_enabled => '활성화됨';

  @override
  String get rel_admin_state_running => '실행 중';

  @override
  String get rel_admin_state_stopped => '중지됨';

  @override
  String get rel_admin_state_error => '오류';

  @override
  String get rel_admin_state_not_configured => '구성되지 않음';

  @override
  String get rel_admin_state_startup_failed => '시작 실패';

  @override
  String get rel_admin_state_gateway_stopped => '게이트웨이 중지됨';

  @override
  String get rel_admin_state_connecting => '연결 중';

  @override
  String get rel_admin_state_retrying => '재시도 중';

  @override
  String get rel_admin_state_fatal => '치명적 오류';

  @override
  String get rel_admin_unsupported_or_oversized_profile_archive =>
      '지원되지 않거나 너무 큰 프로필 압축 파일입니다.';

  @override
  String get rel_admin_current_layout => '현재 레이아웃';

  @override
  String get rel_admin_one_pane => '패널 하나';

  @override
  String get rel_admin_stacked => '위아래로';

  @override
  String get rel_admin_side_by_side => '나란히';

  @override
  String get rel_admin_no_supported_appearance_in_this_profile =>
      '이 프로필에 지원되는 모양이 없습니다.';

  @override
  String get rel_admin_review_appearance_saved_with_this_profile =>
      '이 프로필에 저장된 모양 검토';

  @override
  String get rel_admin_applies_only_to_this_named_profile_on_this_device =>
      '이 기기의 이 명명된 프로필에만 적용됩니다. 가져온 배치는 빈 패널로 시작하며 채팅은 직접 선택해야 합니다.';

  @override
  String get rel_admin_apply_to_this_profile_on_this_device =>
      '이 기기의 이 프로필에 적용';

  @override
  String get rel_admin_export_prepares_a_tar_gz_on_the_gateway_review =>
      '내보내기는 게이트웨이에 .tar.gz를 준비합니다. 여기에 사본을 저장하기 전에 이동 가능한 파일을 검토하세요. 가져오기는 검토를 위해 로컬 압축 파일을 열며, 열기만으로는 아무것도 업로드하지 않습니다.';

  @override
  String get rel_admin_prepare_profile_export => '프로필 내보내기 준비';

  @override
  String get rel_admin_open_tar_gz_from_this_device => '이 기기에서 .tar.gz 열기';

  @override
  String get rel_admin_only_selected_text_files_travel_review_for_secrets_and =>
      '선택한 텍스트 파일만 전송됩니다. 비밀 정보와 개인 정보가 있는지 검토하세요. 설정, 스킬 및 일정은 새 프로필의 동작을 바꿀 수 있습니다.';

  @override
  String get rel_admin_include_this_reviewed_file => '검토한 이 파일 포함';

  @override
  String get rel_admin_apply_appearance_to_the_new_profile_on_this_device =>
      '이 기기의 새 프로필에 모양 적용';

  @override
  String
  get rel_admin_imports_colours_and_pane_sizes_never_chats_tools_or_session_ids =>
      '색상과 패널 크기를 가져오며 채팅, 도구 또는 세션 ID는 가져오지 않습니다.';

  @override
  String
  get rel_admin_the_gateway_retains_a_private_staged_copy_import_creates =>
      '게이트웨이는 비공개 임시 사본을 보관합니다. 가져오기는 새 프로필을 만들며 기존 프로필을 대체하지 않습니다.';

  @override
  String get rel_admin_appearance_not_applied_the_gateway_did_not_confirm_the =>
      ' 모양을 적용하지 않았습니다. 게이트웨이가 검토한 오버레이를 확인하지 않았습니다.';

  @override
  String get rel_admin_appearance_applied_on_this_device =>
      ' 이 기기에 모양을 적용했습니다.';

  @override
  String get rel_admin_appearance_was_not_saved_on_this_device =>
      ' 이 기기에 모양을 저장하지 못했습니다.';

  @override
  String get rel_admin_save_reviewed_profile_bundle => '검토한 프로필 번들 저장';

  @override
  String get rel_admin_profile_bundle_saved => '프로필 번들을 저장했습니다.';

  @override
  String get rel_admin_import_selected_files => '선택한 파일 가져오기';

  @override
  String get rel_admin_save_selected_files_to_device => '선택한 파일을 기기에 저장';

  @override
  String rel_admin_layout_first_pane(String layout, String percent) {
    return '$layout · 첫 패널 $percent%';
  }

  @override
  String rel_admin_appearance_summary(String skin, String mode, String layout) {
    return '스킨: $skin · 모드: $mode · $layout';
  }

  @override
  String rel_admin_appearance_applied(String gateway, String profile) {
    return '$gateway / $profile에 모양을 적용했습니다.';
  }

  @override
  String rel_admin_bundle_summary(
    String profile,
    String count,
    String omitted,
  ) {
    return '번들: $profile · 검토 가능한 파일 $count개 · 제외 $omitted개';
  }

  @override
  String rel_admin_imported_on(String name, String gateway) {
    return '$gateway에서 $name을(를) 가져왔습니다.';
  }

  @override
  String get rel_admin_unchanged => '변경 없음';

  @override
  String get rel_admin_mode_system => '시스템';

  @override
  String get rel_admin_mode_light => '밝게';

  @override
  String get rel_admin_mode_dark => '어둡게';

  @override
  String get rel_admin_skin_classic => '클래식';

  @override
  String get rel_admin_skin_midnight => '한밤중';

  @override
  String get rel_admin_skin_ember => '불씨';

  @override
  String get rel_admin_skin_mono => '단색';

  @override
  String get rel_admin_skin_cyberpunk => '사이버펑크';

  @override
  String get rel_admin_skin_slate => '슬레이트';

  @override
  String get rel_admin_no_available_cloud_agents_in_this_account =>
      '이 계정에 사용 가능한 Cloud 에이전트가 없습니다.';

  @override
  String get rel_admin_the_previous_undo_receipt_could_not_be_verified_no =>
      '이전 실행 취소 확인서를 검증할 수 없습니다. 변경 사항이 없습니다.';

  @override
  String get rel_admin_transfer_to_cloud => 'Cloud로 전송';

  @override
  String
  get rel_admin_connection_changed_leave_this_page_a_restore_already_submitted =>
      '연결이 변경되었습니다. 이 페이지를 떠나세요. 이미 제출된 복원은 계속될 수 있습니다.';

  @override
  String get rel_admin_find_my_cloud_agents => '내 Cloud 에이전트 찾기';

  @override
  String
  get rel_admin_undo_replaces_the_destination_with_its_pre_transfer_backup =>
      '실행 취소는 대상을 전송 전 백업으로 대체합니다.';

  @override
  String get rel_admin_replace_this_cloud_agent_with_the_entire_source_home =>
      '이 Cloud 에이전트를 자격 증명, 대화 및 파일을 포함한 전체 원본 홈으로 대체합니다. 원본은 삭제되지 않습니다. 수신 메시징 봇은 꺼집니다.';

  @override
  String get rel_admin_type_destination_agent_id => '대상 에이전트 ID 입력';

  @override
  String
  get rel_admin_could_not_retain_the_local_undo_receipt_keep_this_page_open =>
      '로컬 실행 취소 확인서를 보관할 수 없습니다. 이 페이지를 열어 두세요.';

  @override
  String get rel_admin_undo_transfer => '전송 실행 취소';

  @override
  String get rel_admin_replace_cloud_agent => 'Cloud 에이전트 대체';

  @override
  String
  get rel_admin_local_undo_receipt_forgotten_no_remote_backup_was_removed =>
      '로컬 실행 취소 확인서를 삭제했습니다. 원격 백업은 제거되지 않았습니다.';

  @override
  String get rel_admin_forget_local_undo_receipt_only => '로컬 실행 취소 확인서만 삭제';

  @override
  String get rel_admin_stop_before_restore => '복원 전 중지';

  @override
  String get rel_admin_do_not_close_this_page_restore_runs_on_the =>
      '이 페이지를 닫지 마세요. 복원은 대상에서 실행되며 취소할 수 없습니다.';

  @override
  String get rel_admin_files_restored_destination_gateway_needs_attention =>
      '파일을 복원했습니다. 대상 게이트웨이를 확인해야 합니다.';

  @override
  String rel_admin_transfer_sign_in(String origin) {
    return '$origin에 대해 저장된 Ares 연결 중 정확히 하나에 로그인한 후 여기로 돌아오세요.';
  }

  @override
  String rel_admin_transfer_source(String gateway, String profile) {
    return '원본: $gateway / $profile';
  }

  @override
  String rel_admin_transfer_destination(String name, String origin) {
    return '대상: $name · $origin / default';
  }

  @override
  String rel_admin_agent_id(String id) {
    return '에이전트 ID: $id';
  }

  @override
  String rel_admin_transfer_status(String phase) {
    return '상태: $phase';
  }

  @override
  String rel_admin_copied_percent(String percent) {
    return '$percent% 복사됨';
  }

  @override
  String rel_admin_undo_point(String path) {
    return '대상의 실행 취소 지점: $path';
  }

  @override
  String rel_admin_messaging_disabled(String channels) {
    return '메시징 비활성화됨: $channels';
  }

  @override
  String get rel_admin_phase_prepared => '준비됨';

  @override
  String get rel_admin_phase_backup => '백업';

  @override
  String get rel_admin_phase_upload => '업로드';

  @override
  String get rel_admin_phase_restore => '복원';

  @override
  String get rel_admin_phase_finished => '완료됨';

  @override
  String get rel_admin_phase_failed => '실패';

  @override
  String get rel_admin_phase_undo => '실행 취소';

  @override
  String get rel_admin_phase_undone => '실행 취소됨';

  @override
  String rel_ops_cap_install_blocked(String verdict, String detail) {
    return '설치 차단됨($verdict): $detail';
  }

  @override
  String rel_ops_cap_scan_confirm(String verdict, String requested) {
    return '검사 결과: $verdict. 설치하기 전에 $requested을(를) 확인하세요.';
  }

  @override
  String rel_ops_cap_install_unconfirmed(String requested) {
    return '게이트웨이에서 $requested의 설치를 아직 확인하지 않았습니다.';
  }

  @override
  String rel_ops_cap_edit_skill(String name) {
    return '$name 편집';
  }

  @override
  String rel_ops_cap_archive_skill(String name) {
    return '$name을(를) 보관할까요?';
  }

  @override
  String rel_ops_cap_archive_explanation(String command) {
    return '스킬이 보관되며 $command 명령으로 복원할 수 있습니다.';
  }

  @override
  String rel_ops_cap_install_anyway(String name) {
    return '그래도 $name 설치';
  }

  @override
  String rel_ops_cap_install_despite_scan(String name) {
    return '검사 결과에도 불구하고 $name을(를) 설치할까요?';
  }

  @override
  String rel_ops_cap_scan_warning(String name) {
    return '보안 검사에서 $name을(를) 차단했습니다. 이 확인은 $name에만 적용됩니다.';
  }

  @override
  String rel_ops_cap_accept_scan_warning(String name) {
    return '기능 권한을 수락해도 $name의 검사 결과를 무시할 수 없습니다.';
  }

  @override
  String rel_ops_cap_review_scan(String name) {
    return '$name 검사 결과 검토';
  }

  @override
  String rel_ops_cap_desktop_grants(String description) {
    return '$description\n폴더 및 미리 보기 스크립트 권한은 해당 컴퓨터의 Desktop 앱에 유지됩니다. 여기서 플러그인을 제거해도 해당 로컬 권한은 취소되지 않습니다.';
  }

  @override
  String rel_ops_cap_remove_plugin(String name) {
    return '$name을(를) 제거할까요?';
  }

  @override
  String rel_ops_cap_probe_result(String name, String tools) {
    return '$name 연결 테스트: $tools';
  }

  @override
  String rel_ops_cap_save_tool_grants_for(String connector) {
    return '$connector의 도구 권한 저장';
  }

  @override
  String rel_ops_cap_backends_for(String name) {
    return '$name의 백엔드';
  }

  @override
  String rel_ops_cap_use_backend_confirmation(String name) {
    return '$name을(를) 사용할까요?';
  }

  @override
  String rel_ops_cap_unlock_source(String name) {
    return '$name 잠금 해제';
  }

  @override
  String get rel_ops_cap_capabilities => '기능';

  @override
  String get rel_ops_cap_plugins => '플러그인';

  @override
  String get rel_ops_cap_connectors => '커넥터';

  @override
  String get rel_ops_cap_backends => '백엔드';

  @override
  String get rel_ops_cap_save_skill => '스킬 저장';

  @override
  String get rel_ops_cap_archive => '보관';

  @override
  String get rel_ops_cap_hub_identifier => 'Hub 식별자';

  @override
  String get rel_ops_cap_install => '설치';

  @override
  String get rel_ops_cap_update_all => '모두 업데이트';

  @override
  String get rel_ops_cap_unlock => '잠금 해제';

  @override
  String get rel_ops_cap_lock => '잠금';

  @override
  String get rel_ops_cap_this_update_adds_capabilities_nothing_changed_yet =>
      '이 업데이트는 기능을 추가합니다. 아직 변경된 사항은 없습니다.';

  @override
  String get rel_ops_cap_the_scan_blocked_this_plugin => '검사에서 이 플러그인을 차단했습니다.';

  @override
  String get rel_ops_cap_the_plugin_was_not_changed => '플러그인이 변경되지 않았습니다.';

  @override
  String get rel_ops_cap_repository => '저장소';

  @override
  String get rel_ops_cap_install_plugin => '플러그인 설치';

  @override
  String get rel_ops_cap_update_plugins => '플러그인 업데이트';

  @override
  String get rel_ops_cap_accept_capabilities => '기능 권한 수락';

  @override
  String get rel_ops_cap_update => '업데이트';

  @override
  String get rel_ops_cap_remove_desktop_half => '데스크톱 구성 요소 제거';

  @override
  String get rel_ops_cap_server_name => '서버 이름';

  @override
  String get rel_ops_cap_command => '명령';

  @override
  String get rel_ops_cap_http_url => 'HTTP URL';

  @override
  String get rel_ops_cap_add_server => '서버 추가';

  @override
  String get rel_ops_cap_probe => '연결 테스트';

  @override
  String get rel_ops_cap_probe_failed => '연결 테스트에 실패했습니다.';

  @override
  String get rel_ops_cap_logs => '로그';

  @override
  String get rel_ops_cap_mcp_log => 'MCP 로그';

  @override
  String get rel_ops_cap_connector => '커넥터';

  @override
  String get rel_ops_cap_account_alias => '계정 별칭';

  @override
  String get rel_ops_cap_link_account => '계정 연결';

  @override
  String get rel_ops_cap_remove_account => '계정 제거';

  @override
  String get rel_ops_cap_tool_connector => '도구 커넥터';

  @override
  String get rel_ops_cap_load_tools => '도구 불러오기';

  @override
  String get rel_ops_cap_save_tool_grants => '도구 권한 저장';

  @override
  String
  get rel_ops_cap_this_policy_has_no_member_revision_so_tool_grants_stay_unchanged =>
      '이 정책에는 멤버 리비전이 없으므로 도구 권한이 변경되지 않습니다.';

  @override
  String get rel_ops_cap_active => '사용 중';

  @override
  String get rel_ops_cap_use => '사용';

  @override
  String get rel_ops_cap_run_setup => '설정 실행';

  @override
  String get rel_ops_cap_terminal_backends => '터미널 백엔드';

  @override
  String get rel_ops_cap_this_changes_the_terminal_backend_for_this_profile =>
      '이 프로필의 터미널 백엔드가 변경됩니다.';

  @override
  String get rel_ops_cap_use_backend => '백엔드 사용';

  @override
  String get rel_ops_cap_select => '선택';

  @override
  String get rel_ops_cap_browser_vault => '브라우저 보관함';

  @override
  String
  get rel_ops_cap_saved_site_logins_addresses_and_cards_passwords_stay_in_the_secure_fields_and_are_not_listed_here =>
      '저장된 사이트 로그인, 주소 및 카드입니다. 비밀번호는 보안 필드에 유지되며 여기에 표시되지 않습니다.';

  @override
  String get rel_ops_cap_remove_saved_item => '저장된 항목 제거';

  @override
  String get rel_ops_cap_delete_this_item => '이 항목을 삭제할까요?';

  @override
  String get rel_ops_cap_unlocked => '잠금 해제됨';

  @override
  String get rel_ops_cap_locked => '잠김';

  @override
  String get rel_ops_cap_not_detected => '감지되지 않음';

  @override
  String get rel_ops_cap_master_password => '마스터 비밀번호';

  @override
  String get rel_ops_cap_login => '로그인 정보';

  @override
  String get rel_ops_cap_address => '주소';

  @override
  String get rel_ops_cap_card => '카드';

  @override
  String get rel_ops_cap_label => '라벨';

  @override
  String get rel_ops_cap_site_origin => '사이트 출처';

  @override
  String get rel_ops_cap_identifier => '식별자';

  @override
  String get rel_ops_cap_password => '비밀번호';

  @override
  String get rel_ops_cap_authenticator_key => '인증 키';

  @override
  String get rel_ops_cap_street => '도로명 주소';

  @override
  String get rel_ops_cap_city => '도시';

  @override
  String get rel_ops_cap_postal_code => '우편번호';

  @override
  String get rel_ops_cap_country => '국가';

  @override
  String get rel_ops_cap_name_on_card => '카드 소유자 이름';

  @override
  String get rel_ops_cap_card_number => '카드 번호';

  @override
  String get rel_ops_cap_expiry_month => '만료 월';

  @override
  String get rel_ops_cap_expiry_year => '만료 연도';

  @override
  String get rel_ops_cap_security_code => '보안 코드';

  @override
  String get rel_ops_cap_this_gateway_has_no_shared_metrics_consent_method =>
      '이 게이트웨이에는 공유 지표 동의 메서드가 없습니다.';

  @override
  String get rel_ops_cap_agent_policy => '에이전트 정책';

  @override
  String get rel_ops_cap_loading_policy => '정책 불러오는 중';

  @override
  String get rel_ops_cap_approval_timeout => '승인 대기 시간 제한';

  @override
  String get rel_ops_cap_confirm_mcp_reloads => 'MCP 새로고침 확인';

  @override
  String get rel_ops_cap_command_allowlist => '명령 허용 목록';

  @override
  String get rel_ops_cap_file_checkpoints => '파일 체크포인트';

  @override
  String get rel_ops_cap_checkpoint_limit => '체크포인트 한도';

  @override
  String get rel_ops_cap_browser_private_urls => '브라우저 비공개 URL';

  @override
  String get rel_ops_cap_use_my_real_browser_profile => '내 실제 브라우저 프로필 사용';

  @override
  String get rel_ops_cap_save_policy => '정책 저장';

  @override
  String get rel_ops_cap_shared_metrics_for_this_profile => '이 프로필의 공유 지표';

  @override
  String get rel_ops_cap_send_shared_metrics => '공유 지표 전송';

  @override
  String get rel_ops_cap_error_enter_a_label => '라벨을 입력하세요.';

  @override
  String get rel_ops_cap_error_enter_a_valid_url_like_https_example_com =>
      'https://example.com과 같은 올바른 URL을 입력하세요.';

  @override
  String get rel_ops_cap_error_enter_the_identifier_and_password =>
      '식별자와 비밀번호를 입력하세요.';

  @override
  String
  get rel_ops_cap_error_enter_the_card_name_number_expiry_and_security_code =>
      '카드 소유자 이름, 번호, 만료일 및 보안 코드를 입력하세요.';

  @override
  String get rel_ops_cap_error_enter_the_street_city_postal_code_and_country =>
      '도로명 주소, 도시, 우편번호 및 국가를 입력하세요.';

  @override
  String
  get rel_ops_cap_error_the_gateway_returned_a_response_that_could_not_be_read =>
      '게이트웨이가 읽을 수 없는 응답을 반환했습니다.';

  @override
  String rel_ops_cap_error_the_gateway_refused_the_request_status(
    int statusCode,
  ) {
    return '게이트웨이가 요청을 거부했습니다($statusCode).';
  }

  @override
  String
  rel_ops_cap_error_this_connection_has_no_gateway_socket_so_method_is_unavailable(
    String method,
  ) {
    return '이 연결에는 게이트웨이 소켓이 없으므로 $method을(를) 사용할 수 없습니다.';
  }

  @override
  String get rel_ops_cap_error_choose_a_skill => '스킬을 선택하세요.';

  @override
  String get rel_ops_cap_error_the_skill_text_was_not_returned =>
      '스킬 텍스트가 반환되지 않았습니다.';

  @override
  String get rel_ops_cap_error_the_skill_was_not_saved => '스킬이 저장되지 않았습니다.';

  @override
  String get rel_ops_cap_error_the_skill_was_not_archived => '스킬이 보관되지 않았습니다.';

  @override
  String get rel_ops_cap_error_the_skill_was_not_installed => '스킬이 설치되지 않았습니다.';

  @override
  String get rel_ops_cap_error_skill_updates_did_not_start =>
      '스킬 업데이트가 시작되지 않았습니다.';

  @override
  String get rel_ops_cap_error_the_skill_was_not_removed => '스킬이 제거되지 않았습니다.';

  @override
  String get rel_ops_cap_error_enter_a_skill_or_plugin_identifier =>
      '스킬 또는 플러그인 식별자를 입력하세요.';

  @override
  String get rel_ops_cap_error_choose_a_plugin => '플러그인을 선택하세요.';

  @override
  String get rel_ops_cap_error_the_plugin_was_not_removed =>
      '플러그인이 제거되지 않았습니다.';

  @override
  String get rel_ops_cap_error_the_desktop_half_was_not_removed =>
      '데스크톱 구성 요소가 제거되지 않았습니다.';

  @override
  String
  get rel_ops_cap_error_this_gateway_did_not_give_the_plugin_a_stable_key =>
      '이 게이트웨이는 플러그인에 안정적인 키를 부여하지 않았습니다.';

  @override
  String get rel_ops_cap_error_the_plugin_was_not_changed =>
      '플러그인이 변경되지 않았습니다.';

  @override
  String get rel_ops_cap_error_choose_a_server => '서버를 선택하세요.';

  @override
  String get rel_ops_cap_error_name_the_server => '서버 이름을 지정하세요.';

  @override
  String get rel_ops_cap_error_give_the_server_a_command_or_an_http_s_url =>
      '서버에 명령 또는 http(s) URL을 지정하세요.';

  @override
  String get rel_ops_cap_error_choose_a_toolset => '도구 모음을 선택하세요.';

  @override
  String get rel_ops_cap_error_tool_backend_status_was_not_returned =>
      '도구 백엔드 상태가 반환되지 않았습니다.';

  @override
  String get rel_ops_cap_error_choose_a_provider => '제공업체를 선택하세요.';

  @override
  String get rel_ops_cap_error_this_provider_has_no_setup_action =>
      '이 제공업체에는 설정 작업이 없습니다.';

  @override
  String get rel_ops_cap_error_setup_did_not_start => '설정이 시작되지 않았습니다.';

  @override
  String get rel_ops_cap_error_choose_a_terminal_backend => '터미널 백엔드를 선택하세요.';

  @override
  String get rel_ops_cap_error_name_the_connector => '커넥터 이름을 지정하세요.';

  @override
  String get rel_ops_cap_error_choose_an_account => '계정을 선택하세요.';

  @override
  String
  get rel_ops_cap_error_reload_the_connector_policy_before_changing_tool_grants =>
      '도구 권한을 변경하기 전에 커넥터 정책을 새로고침하세요.';

  @override
  String get rel_ops_cap_error_choose_an_item => '항목을 선택하세요.';

  @override
  String get rel_ops_cap_error_choose_a_source => '소스를 선택하세요.';

  @override
  String get rel_ops_cap_error_enter_the_master_password => '마스터 비밀번호를 입력하세요.';

  @override
  String get rel_ops_cap_error_gateway_config_was_not_returned =>
      '게이트웨이 구성이 반환되지 않았습니다.';

  @override
  String get rel_ops_cap_error_choose_a_known_approval_mode =>
      '알려진 승인 모드를 선택하세요.';

  @override
  String get rel_ops_cap_error_use_a_positive_limit => '양수인 한도를 사용하세요.';

  @override
  String get rel_ops_cap_error_the_policy_was_not_saved => '정책이 저장되지 않았습니다.';

  @override
  String get rel_ops_cap_value_manual => '수동';

  @override
  String get rel_ops_cap_value_smart => '스마트';

  @override
  String get rel_ops_cap_value_off => '꺼짐';

  @override
  String get rel_ops_cap_value_safe => '안전';

  @override
  String get rel_ops_cap_value_caution => '주의';

  @override
  String get rel_ops_cap_value_dangerous => '위험';

  @override
  String get rel_ops_cap_value_blocked => '차단됨';

  @override
  String get rel_ops_cap_value_clean => '위협 없음';

  @override
  String get rel_ops_cap_value_ready => '준비됨';

  @override
  String get rel_ops_cap_value_available => '사용 가능';

  @override
  String get rel_ops_cap_value_unavailable => '사용 불가';

  @override
  String get rel_ops_cap_value_enabled => '활성화됨';

  @override
  String get rel_ops_cap_value_disabled => '비활성화됨';

  @override
  String get rel_ops_cap_value_active => '사용 중';

  @override
  String get rel_ops_cap_value_inactive => '사용하지 않음';

  @override
  String get rel_ops_cap_value_installed => '설치됨';

  @override
  String get rel_ops_cap_value_missing => '없음';

  @override
  String get rel_ops_cap_value_configured => '구성됨';

  @override
  String get rel_ops_cap_value_not_configured => '구성되지 않음';

  @override
  String get rel_ops_cap_value_error => '오류';

  @override
  String get rel_ops_cap_value_unknown => '알 수 없음';

  @override
  String get rel_ops_cap_value_login => '로그인 정보';

  @override
  String get rel_ops_cap_value_address => '주소';

  @override
  String get rel_ops_cap_value_payment => '결제';

  @override
  String get rel_ops_term_connecting => '연결 중…';

  @override
  String get rel_ops_term_unbound =>
      '일치하는 활성 세션이나 호스트 작업 디렉터리가 없습니다. 먼저 해당 채팅을 여세요.';

  @override
  String get rel_ops_term_unsupported =>
      '이 게이트웨이는 이 터미널 기능을 제공하지 않습니다. 로컬 셸은 시작되지 않았습니다.';

  @override
  String get rel_ops_term_local_pty_unavailable =>
      '포함된 로컬 PTY를 이 기기에서 사용할 수 없습니다.';

  @override
  String get rel_ops_term_operation_failed =>
      '터미널을 열거나 제어할 수 없습니다. 호스트, 인증 정보, 지문을 확인하세요. 대체 셸은 시작되지 않았습니다.';

  @override
  String get rel_ops_term_input_refused => '입력이 거부되었습니다. 원래 채팅을 다시 여세요.';

  @override
  String get rel_ops_term_cancel => '취소';

  @override
  String get rel_ops_term_confirm => '확인';

  @override
  String get rel_ops_term_open_device_title => '이 기기에서 셸을 열까요?';

  @override
  String get rel_ops_term_ssh_shell => 'SSH 셸';

  @override
  String get rel_ops_term_local_shell => '로컬 셸';

  @override
  String get rel_ops_term_connection_lost => '연결이 끊어졌습니다';

  @override
  String get rel_ops_term_shell_ended => '셸이 종료되었습니다';

  @override
  String get rel_ops_term_no_owner =>
      '이 채팅에는 인증된 게이트웨이 터미널 소유자가 없습니다. URL이나 클라우드 로그인만으로는 셸 액세스 권한이 부여되지 않습니다.';

  @override
  String get rel_ops_term_open_gateway_title => '게이트웨이 셸을 열까요?';

  @override
  String get rel_ops_term_shell_expired => '셸이 종료되었거나 만료되었습니다';

  @override
  String get rel_ops_term_disconnected => '연결 해제됨';

  @override
  String get rel_ops_term_gateway_shell => '게이트웨이 셸';

  @override
  String get rel_ops_term_close_body => '이 셸을 종료합니다. 계속 실행하려면 대신 창을 숨기세요.';

  @override
  String get rel_ops_term_closing => '닫는 중…';

  @override
  String get rel_ops_term_close_unconfirmed => '닫힘이 확인되지 않았습니다';

  @override
  String get rel_ops_term_processes_require_chat =>
      '에이전트 프로세스에는 인증된 해당 채팅이 필요합니다.';

  @override
  String get rel_ops_term_watching_processes =>
      '이 채팅의 에이전트 프로세스를 모니터링하고 있습니다. 미러 보기를 닫아도 해당 프로세스는 중지되지 않습니다.';

  @override
  String get rel_ops_term_paste_limit => '붙여넣기는 16 KiB로 제한됩니다.';

  @override
  String get rel_ops_term_paste => '붙여넣기';

  @override
  String get rel_ops_term_select_first => '먼저 터미널 출력을 선택하세요.';

  @override
  String get rel_ops_term_open_chat_to_insert => '출력을 삽입하기 전에 원래 채팅을 여세요.';

  @override
  String get rel_ops_term_added_to_draft => '원래 채팅의 초안에 추가했습니다. 전송된 내용은 없습니다.';

  @override
  String get rel_ops_term_close => '닫기';

  @override
  String get rel_ops_term_add_selection => '선택 항목을 채팅 초안에 추가';

  @override
  String get rel_ops_term_new_terminal => '새 터미널';

  @override
  String get rel_ops_term_gateway_terminal => '게이트웨이 호스트 터미널';

  @override
  String get rel_ops_term_verified_ssh_terminal => '검증된 SSH 터미널';

  @override
  String get rel_ops_term_device_local_shell => '이 기기 (로컬 셸)';

  @override
  String get rel_ops_term_local_unavailable_mobile => '모바일에서는 로컬 셸을 사용할 수 없습니다';

  @override
  String get rel_ops_term_watch_processes => '에이전트 프로세스 모니터링';

  @override
  String get rel_ops_term_select_output => '출력 선택 또는 복사';

  @override
  String get rel_ops_term_add_selected_output => '선택한 출력을 채팅 초안에 추가';

  @override
  String get rel_ops_term_review_paste => '클립보드 붙여넣기 검토';

  @override
  String get rel_ops_term_reconnect => '동일한 셸에 다시 연결';

  @override
  String get rel_ops_term_close_mirror => '미러 보기 닫기';

  @override
  String get rel_ops_term_close_shell => '셸 닫기';

  @override
  String get rel_ops_term_empty => '+를 선택하여 터미널을 여세요. 셸은 자동으로 시작되지 않습니다.';

  @override
  String rel_ops_term_open_cli_body(String host, String command) {
    return '$host에서 게이트웨이의 기본 폴더에 셸을 시작한 다음 $command을(를) 실행합니다. 기기 셸이 아닙니다.';
  }

  @override
  String get rel_ops_term_cli_empty =>
      'Hermes CLI가 시작되지 않았습니다. +를 선택하여 터미널을 여세요.';

  @override
  String get rel_ops_term_reason_stale => '오래된 상태';

  @override
  String get rel_ops_term_reason_mismatch => '불일치';

  @override
  String get rel_ops_term_reason_unbound => '연결 대상 없음';

  @override
  String get rel_ops_term_reason_unsupported => '지원되지 않음';

  @override
  String get rel_ops_term_reason_denied => '거부됨';

  @override
  String get rel_ops_term_reason_ineligible => '자격 없음';

  @override
  String get rel_ops_term_reason_unavailable => '사용할 수 없음';

  @override
  String get rel_ops_term_reason_invalid => '유효하지 않음';

  @override
  String get rel_ops_term_reason_insecure => '안전하지 않음';

  @override
  String rel_ops_term_refused(String reason) {
    return '게이트웨이가 이 터미널 작업을 거부했습니다 ($reason).';
  }

  @override
  String rel_ops_term_open_device_body(String connection) {
    return '이것은 $connection이(가) 아닌 Ares 기기입니다. 셸은 앱 권한을 사용하며 앱 저장소에서 시작됩니다.';
  }

  @override
  String rel_ops_term_open_gateway_body(String host) {
    return '$host에서 채팅의 검증된 작업 디렉터리에 셸을 시작합니다. 기기 셸이 아닙니다.';
  }

  @override
  String rel_ops_term_close_tab_title(String label) {
    return '$label을(를) 닫을까요?';
  }

  @override
  String rel_ops_term_read_only_status(String status) {
    return '읽기 전용 · $status';
  }

  @override
  String rel_ops_term_paste_title(String label) {
    return '$label에 붙여넣을까요?';
  }

  @override
  String rel_ops_term_output_title(String label) {
    return '출력 · $label';
  }

  @override
  String rel_ops_term_mirror_status(String label) {
    return '읽기 전용 프로세스 미러 · $label';
  }

  @override
  String rel_ops_term_status_label(String status, String label) {
    return '$status · $label';
  }

  @override
  String rel_ops_term_ssh_tab(String user, String host, int port, int number) {
    return 'SSH $user@$host:$port · $number';
  }

  @override
  String rel_ops_term_device_tab(int number) {
    return '이 기기 · $number';
  }

  @override
  String rel_ops_term_gateway_tab(String host, int number) {
    return '게이트웨이 $host · $number';
  }

  @override
  String get rel_ops_term_earlier_output_trimmed => '[이전 출력이 잘렸습니다]';

  @override
  String get rel_ops_term_ssh_dialog_title => '검증된 SSH 터미널 열기';

  @override
  String get rel_ops_term_ssh_dialog_body =>
      '호스트 관리자로부터 독립적인 경로로 얻은 지문을 사용하세요. 게이트웨이나 로컬 셸이 아닌 새 원격 로그인 세션을 엽니다.';

  @override
  String get rel_ops_term_ssh_host => 'SSH 호스트';

  @override
  String get rel_ops_term_ssh_port => '포트';

  @override
  String get rel_ops_term_ssh_user => '사용자';

  @override
  String get rel_ops_term_ssh_fingerprint => '호스트 키 지문 (SHA256:…)';

  @override
  String get rel_ops_term_ssh_fingerprint_optional => '호스트 키 지문(선택 사항)';

  @override
  String get rel_ops_term_ssh_fingerprint_auto_helper =>
      '비워 두세요. Ares가 게이트웨이로 서버를 확인하거나 한 번 물어봅니다.';

  @override
  String get rel_ops_term_ssh_password => 'SSH 비밀번호 (저장되지 않음)';

  @override
  String get rel_ops_term_connect => '연결';

  @override
  String get rel_ops_ssh_invalid_destination =>
      'SSH 호스트, 포트 또는 사용자가 올바르지 않습니다.';

  @override
  String get rel_ops_ssh_public_key_required =>
      'OpenSSH Ed25519 형식의 호스트 공개 키가 필요합니다.';

  @override
  String get rel_ops_ssh_invalid_public_key => 'Ed25519 호스트 키가 올바르지 않습니다.';

  @override
  String get rel_ops_ssh_invalid_saved_key => '저장된 호스트 키가 올바르지 않습니다.';

  @override
  String get rel_ops_ssh_enrollment_unverified => '호스트 키 등록을 검증할 수 없습니다.';

  @override
  String get rel_ops_ssh_different_key_pinned =>
      '다른 키가 이미 고정되어 있습니다. 변경 사항을 별도로 검증하세요.';

  @override
  String get rel_ops_ssh_open_ssh_unavailable => '시스템 OpenSSH를 사용할 수 없습니다.';

  @override
  String get rel_ops_ssh_confirm_host_key => '연결하기 전에 호스트 키를 확인하세요.';

  @override
  String get rel_ops_ssh_absolute_identity_required =>
      '절대 경로로 지정된 인증 키 파일을 선택하세요.';

  @override
  String get rel_ops_ssh_invalid_remote_port => '원격 포트가 올바르지 않습니다.';

  @override
  String get rel_ops_ssh_preview_too_large => '미리보기가 64 KiB 제한을 초과합니다.';

  @override
  String get rel_ops_ssh_connection_refused =>
      'SSH 연결이 거부되었습니다. 등록된 호스트 키, 인증 정보 및 서비스를 확인하세요.';

  @override
  String get rel_ops_ssh_http_not_ok => '원격 서비스가 HTTP 200을 반환하지 않았습니다.';

  @override
  String get rel_ops_ssh_encoded_response => '이 미리보기는 인코딩된 응답을 지원하지 않습니다.';

  @override
  String get rel_ops_ssh_preview_type_unsupported =>
      '텍스트와 HTML 소스만 미리 볼 수 있습니다.';

  @override
  String get rel_ops_ssh_health_unconfirmed =>
      '서비스가 게이트웨이의 정상 작동 상태를 확인해 주지 않았습니다.';

  @override
  String get rel_ops_ssh_enroll_host_key_first => '먼저 호스트의 공개 키를 등록하세요.';

  @override
  String get rel_ops_ssh_cancel => '취소';

  @override
  String get rel_ops_ssh_confirm => '확인';

  @override
  String get rel_ops_ssh_pin_title => '이 SSH 호스트 키를 고정하시겠습니까?';

  @override
  String rel_ops_ssh_pin_detail(String destination, String fingerprint) {
    return '$destination\n$fingerprint\n독립적인 채널을 통해 호스트 관리자와 이 지문을 대조하세요. 연결은 이루어지지 않습니다.';
  }

  @override
  String get rel_ops_ssh_host_key_pinned => '호스트 키가 고정되었습니다.';

  @override
  String get rel_ops_ssh_shell_detail => '대화형 로그인 셸을 엽니다.';

  @override
  String rel_ops_ssh_read_detail(String path, int port) {
    return 'SSH 채널을 통해 원격 127.0.0.1:$port의 $path를 읽습니다.';
  }

  @override
  String rel_ops_ssh_connect_title(String destination) {
    return '$destination에 연결하시겠습니까?';
  }

  @override
  String rel_ops_ssh_connect_detail(
    String detail,
    String fingerprint,
    String authentication,
  ) {
    return '$detail\n$fingerprint\n$authentication';
  }

  @override
  String get rel_ops_ssh_agent_auth => 'SSH 에이전트로 인증합니다.';

  @override
  String get rel_ops_ssh_identity_auth => '선택한 인증 키 파일을 사용합니다.';

  @override
  String rel_ops_ssh_gateway_responding(int port) {
    return '게이트웨이가 원격 루프백 포트 $port에서 응답하고 있습니다.';
  }

  @override
  String get rel_ops_ssh_session_closed => 'SSH 세션이 닫혔습니다.';

  @override
  String get rel_ops_ssh_session_unclean => 'SSH 세션이 정상적으로 종료되지 않았습니다.';

  @override
  String get rel_ops_ssh_operation_failed =>
      'SSH 작업에 실패했습니다. 대상과 인증 정보를 확인하세요.';

  @override
  String get rel_ops_ssh_title => '검증된 SSH';

  @override
  String get rel_ops_ssh_unsupported =>
      '이 기기에는 지원되는 시스템 OpenSSH 전송 수단이 없습니다. 고정된 게이트웨이 릴레이는 새 키를 자동으로 수락하므로 검증된 등록에 사용할 수 없습니다.';

  @override
  String get rel_ops_ssh_host => 'SSH 호스트';

  @override
  String get rel_ops_ssh_port => 'SSH 포트';

  @override
  String get rel_ops_ssh_user => 'SSH 사용자';

  @override
  String get rel_ops_ssh_identity => '인증 키 파일(선택 사항, 지정하지 않으면 SSH 에이전트 사용)';

  @override
  String get rel_ops_ssh_public_key => '관리자가 제공한 호스트 공개 키(ssh-ed25519)';

  @override
  String get rel_ops_ssh_review_key => '호스트 키 검토';

  @override
  String get rel_ops_ssh_remote_port => '원격 루프백 서비스 포트';

  @override
  String get rel_ops_ssh_check_gateway => 'SSH로 게이트웨이 확인';

  @override
  String get rel_ops_ssh_preview_source => 'SSH로 소스 미리보기';

  @override
  String get rel_ops_ssh_open_shell => 'SSH 셸 열기';

  @override
  String get rel_ops_ssh_shell_line => '원격 셸로 보낼 줄';

  @override
  String get rel_ops_ssh_disconnect => '셸 연결 해제';

  @override
  String get rel_ops_host_cancel => '취소';

  @override
  String get rel_ops_host_confirm => '확인';

  @override
  String get rel_ops_host_title => '호스트';

  @override
  String get rel_ops_host_refresh => '새로고침';

  @override
  String get rel_ops_host_update => '원격 Hermes 업데이트';

  @override
  String rel_ops_host_update_confirmation(String profile) {
    return '$profile의 게이트웨이 호스트에서 기존 설치를 업데이트합니다. 이 기기의 Ares는 업데이트되지 않습니다. 성공 여부는 일치하는 업데이트 처리 기록으로 확인하며, 호스트에 계속 연결할 수 있다는 것만으로는 성공을 의미하지 않습니다.';
  }

  @override
  String get rel_ops_host_update_awaiting =>
      '일치하는 처리 기록을 기다리는 중입니다. 업데이트가 아직 실행 중입니다.';

  @override
  String get rel_ops_host_receipt_success => '업데이트 처리 기록에 성공으로 표시되어 있습니다.';

  @override
  String get rel_ops_host_receipt_partial => '업데이트가 적용되었지만 후속 단계가 아직 남아 있습니다.';

  @override
  String get rel_ops_host_receipt_failed => '업데이트 처리 기록에 실패로 표시되어 있습니다.';

  @override
  String get rel_ops_host_receipt_refused => '업데이트 처리 기록에 거부로 표시되어 있습니다.';

  @override
  String get rel_ops_host_update_running => '업데이트가 아직 실행 중입니다.';

  @override
  String get rel_ops_host_update_unknown =>
      '업데이트 결과를 알 수 없습니다. 게이트웨이가 실행 중이라고 해서 업데이트가 성공한 것은 아닙니다.';

  @override
  String get rel_ops_host_default_profile => '게이트웨이 기본 프로필';

  @override
  String get rel_ops_host_restart => '원격 게이트웨이 다시 시작';

  @override
  String rel_ops_host_restart_shared_confirmation(String profiles) {
    return '$profiles에서 공유하는 게이트웨이를 다시 시작합니다. 이 게이트웨이에서 진행 중인 턴이 중단됩니다. 이후 다시 연결하세요. 연결할 수 있다는 것만으로 다시 시작이 완료되었다고 볼 수는 없습니다.';
  }

  @override
  String rel_ops_host_restart_confirmation(String profile) {
    return '$profile의 원격 게이트웨이를 다시 시작합니다. 이 게이트웨이에서 진행 중인 턴이 중단됩니다. 이후 다시 연결하세요.';
  }

  @override
  String get rel_ops_host_restart_running => '다시 시작 명령이 아직 실행 중입니다.';

  @override
  String get rel_ops_host_restart_finished =>
      '다시 시작 명령이 완료되었습니다. 호스트에 직접 다시 연결하세요.';

  @override
  String get rel_ops_host_restart_failed => '다시 시작 명령이 실패했습니다.';

  @override
  String rel_ops_host_maintenance_running(String name) {
    return '$name이(가) 아직 실행 중입니다';
  }

  @override
  String rel_ops_host_maintenance_finished(String name) {
    return '$name 완료';
  }

  @override
  String rel_ops_host_maintenance_failed(String name) {
    return '$name 실패';
  }

  @override
  String get rel_ops_host_curator_paused_result => '큐레이터가 일시 중지되었습니다.';

  @override
  String get rel_ops_host_curator_resumed_result => '큐레이터가 재개되었습니다.';

  @override
  String get rel_ops_host_reset => '원격 메모리 파일 초기화';

  @override
  String rel_ops_host_reset_confirmation(String targetName, String profile) {
    return '$profile의 $targetName 메모리 파일을 삭제할까요? Ares에서는 이 작업을 되돌릴 수 없습니다.';
  }

  @override
  String rel_ops_host_reset_result(String targetName, int count) {
    return '$targetName을(를) 초기화했습니다. 원격 파일 $count개를 삭제했습니다.';
  }

  @override
  String get rel_ops_host_share_not_redacted =>
      '호스트에서 진단 묶음의 민감 정보가 가려졌는지 확인하지 않았습니다. 링크가 표시되지 않습니다.';

  @override
  String rel_ops_host_scope(String connection, String profile) {
    return '이 컨트롤은 $profile의 원격 게이트웨이 $connection을(를) 조작합니다. 이 기기나 Ares 클라이언트 업데이트에는 적용되지 않습니다.';
  }

  @override
  String rel_ops_host_health_running(String version, int count) {
    return '게이트웨이 프로세스 실행 중 $version · 세션 $count개';
  }

  @override
  String rel_ops_host_health_stopped(String version, int count) {
    return '게이트웨이 프로세스 중지됨 $version · 세션 $count개';
  }

  @override
  String rel_ops_host_heartbeat_stale(num seconds) {
    return '호스트의 하트비트가 오래되었습니다($seconds초).';
  }

  @override
  String get rel_ops_host_doctor => 'Doctor 실행';

  @override
  String get rel_ops_host_security_audit => '보안 감사';

  @override
  String get rel_ops_host_check_receipt => '업데이트 처리 기록 확인';

  @override
  String get rel_ops_host_logs => '원격 호스트 로그';

  @override
  String get rel_ops_host_search_logs => '호스트 로그 검색';

  @override
  String get rel_ops_host_driver => '원격 호스트 드라이버';

  @override
  String get rel_ops_host_driver_scope =>
      '컴퓨터 제어 준비 상태는 이 기기가 아니라 게이트웨이 컴퓨터의 드라이버 및 운영 체제 권한에 관한 것입니다.';

  @override
  String rel_ops_host_computer_status(
    String platform,
    String installed,
    String ready,
  ) {
    return '$platform · 설치됨 $installed · 준비됨 $ready';
  }

  @override
  String get rel_ops_host_null => '확인 불가';

  @override
  String get rel_ops_host_true => '예';

  @override
  String get rel_ops_host_false => '아니요';

  @override
  String get rel_ops_host_curator => '큐레이터';

  @override
  String get rel_ops_host_curator_paused => '큐레이터 일시 중지됨';

  @override
  String get rel_ops_host_curator_running => '큐레이터 실행 중';

  @override
  String get rel_ops_host_no_run => '완료된 실행 없음';

  @override
  String get rel_ops_host_run_curator => '지금 큐레이터 실행';

  @override
  String get rel_ops_host_reset_memory => '메모리 파일 초기화';

  @override
  String get rel_ops_host_reset_user => '사용자 파일 초기화';

  @override
  String get rel_ops_host_reset_both => '두 파일 모두 초기화';

  @override
  String get rel_ops_host_share_consent =>
      '원격 호스트에서 민감 정보를 가린 진단 묶음을 업로드하는 데 동의합니다';

  @override
  String get rel_ops_host_share => '민감 정보를 가린 진단 정보 공유';

  @override
  String get rel_ops_host_update_unknown_installation =>
      '이 설치를 식별할 수 없어 업데이트를 보내지 않았습니다';

  @override
  String get rel_ops_host_update_busy_installation => '이 설치에서 채팅이 실행 중입니다';

  @override
  String get rel_ops_host_update_refused => '원격 업데이트 거부됨';

  @override
  String get rel_ops_host_error_stale => '원격 작업 공간: 오래된 상태';

  @override
  String get rel_ops_host_error_mismatch => '원격 작업 공간: 불일치';

  @override
  String get rel_ops_host_error_unbound => '원격 작업 공간: 연결 대상 미지정';

  @override
  String get rel_ops_host_error_unsupported => '원격 작업 공간: 지원되지 않음';

  @override
  String get rel_ops_host_error_denied => '원격 작업 공간: 접근 거부됨';

  @override
  String get rel_ops_host_error_ineligible => '원격 작업 공간: 작업 대상 부적격';

  @override
  String get rel_ops_host_error_unavailable => '원격 작업 공간: 사용 불가';

  @override
  String get rel_ops_host_error_invalid => '원격 작업 공간: 유효하지 않음';

  @override
  String get rel_ops_host_error_insecure => '원격 작업 공간: 안전하지 않음';

  @override
  String get rel_ops_host_error_request => '요청을 완료하지 못했습니다.';

  @override
  String get rel_svc_push_api_select_sessions =>
      '영구 세션 ID를 1~128개 선택하세요. 각 ID는 1~200자의 ASCII로, 문자, 숫자, _ . : @ 또는 -만 사용할 수 있습니다. 빈 ID와 공백을 제거하세요.';

  @override
  String get rel_svc_push_api_unavailable => '이 서버에서는 모바일 푸시를 사용할 수 없습니다.';

  @override
  String get rel_svc_push_api_invalid_vapid => '서버 VAPID 공개 키가 올바르지 않습니다.';

  @override
  String get rel_svc_push_api_update_plugin =>
      '자동 구독을 사용하려면 이 서버의 mobile-push 플러그인을 업데이트해야 합니다.';

  @override
  String get rel_svc_push_status_android_only => 'Android 전용';

  @override
  String get rel_svc_push_native_prefs_sync_failed =>
      '네이티브 알림 환경설정을 동기화할 수 없습니다.';

  @override
  String get rel_svc_push_choose_android_connection =>
      '먼저 Android에서 저장된 연결을 선택하세요.';

  @override
  String get rel_svc_push_status_checking_authorization => '서버 권한 확인 중';

  @override
  String get rel_svc_push_revoke_persist_failed =>
      '철회를 저장할 수 없습니다. 앱을 종료하기 전에 다시 비활성화하세요.';

  @override
  String get rel_svc_push_status_off_api_ready => '꺼짐, 서버 API 준비됨';

  @override
  String get rel_svc_push_status_off_revoke_pending => '꺼짐, 서버 철회 대기 중';

  @override
  String get rel_svc_push_status_off_connection_changed => '꺼짐, 저장된 연결 변경됨';

  @override
  String get rel_svc_push_status_pending_endpoint => '배포자 엔드포인트 대기 중';

  @override
  String get rel_svc_push_status_registering => '등록 중';

  @override
  String get rel_svc_push_status_pending_challenge =>
      '암호화된 챌린지 대기 중(자동 서버 확인 푸시 대기 중)';

  @override
  String get rel_svc_push_allow_android_notifications_retry =>
      '시스템 설정에서 Android 알림을 허용한 다음 다시 시도하세요.';

  @override
  String get rel_svc_push_plugin_invalid =>
      '서버 mobile-push 플러그인을 사용할 수 없거나 오래되었거나 잘못된 구독 응답을 반환했습니다. 운영자에게 업데이트를 요청한 다음 다시 시도하세요.';

  @override
  String get rel_svc_push_transport_unavailable =>
      '사용 가능한 푸시 전송 수단이 없습니다. 기본 제공 전송에는 정상 작동하는 Google Play 서비스가 필요합니다. 또는 UnifiedPush 배포자를 설치한 후 다시 시도하세요.';

  @override
  String get rel_svc_push_transport_choice =>
      '여러 UnifiedPush 배포자를 사용할 수 있습니다. 고급 전송에서 하나를 선택한 후 다시 시도하세요.';

  @override
  String get rel_svc_push_transport_missing =>
      '선택한 UnifiedPush 배포자를 사용할 수 없습니다. 복원하거나 고급 전송에서 다른 배포자를 선택하세요.';

  @override
  String get rel_svc_push_companion_unavailable =>
      '서버 mobile-push 컴패니언을 사용할 수 없습니다. 설치되지 않았거나 비활성화되었거나 이 연결이 잘못된 대시보드를 가리킬 수 있습니다. 서버에서 컴패니언을 설치 또는 활성화하고 대시보드 연결을 확인한 다음 새로 고치세요. 위의 서버 설정 가이드를 참조하세요.';

  @override
  String get rel_svc_push_server_denied =>
      '서버가 모바일 푸시를 거부했습니다. 운영자에게 이 주체와 세션을 승인해 달라고 요청하세요.';

  @override
  String get rel_svc_push_not_ready =>
      '모바일 푸시가 준비되지 않았습니다. 서버 플러그인 권한, 배포자, 네트워크를 확인한 후 다시 시도하세요.';

  @override
  String get rel_svc_push_availability_read_failed =>
      'Android 푸시 사용 가능 여부를 확인할 수 없습니다. 아래에서 다시 시도하세요.';

  @override
  String get rel_svc_push_setup_failed =>
      '푸시 설정에 실패했습니다. Android 권한, 서버 권한 및 전송 수단을 확인한 후 다시 시도하세요.';

  @override
  String rel_svc_push_status(String status) {
    return '상태: $status';
  }

  @override
  String rel_svc_push_status_bound(
    String bound,
    String connection,
    String status,
  ) {
    return '상태: $bound에 바인딩됨($connection에는 비활성, 핸드셰이크: $status)';
  }

  @override
  String get rel_svc_push_another_saved_connection => '다른 저장된 연결';

  @override
  String get rel_svc_push_background_notifications => '백그라운드 알림';

  @override
  String rel_svc_push_bound_subtitle(String bound, String connection) {
    return '$bound에 바인딩됨 — $connection에 사용 설정하기 전에 아래에서 이 바인딩을 철회하세요';
  }

  @override
  String rel_svc_push_private_activity(String connection) {
    return '$connection의 비공개 서버 활동';
  }

  @override
  String rel_svc_push_bound_warning_named(String bound) {
    return '다른 저장된 연결($bound)에 바인딩되어 있습니다. 이 연결에 사용 설정하기 전에 해당 바인딩을 비활성화하고 철회하세요.';
  }

  @override
  String get rel_svc_push_bound_warning =>
      '다른 저장된 연결에 바인딩되어 있습니다. 이 연결에 사용 설정하기 전에 해당 바인딩을 비활성화하고 철회하세요.';

  @override
  String get rel_svc_push_local_notifications_muted =>
      '위에서 로컬 알림이 꺼져 있습니다. 백그라운드 알림 동의는 유지되지만 \"알림 사용\"을 켤 때까지 일반 백그라운드 활동 알림은 음소거됩니다.';

  @override
  String rel_svc_push_legacy_subscription(int count) {
    return '레거시 구독: 선택된 세션 $count개만 포함됩니다. 자동으로 확장되지 않습니다. 서버 승인 세션에 동의하려면 껐다가 다시 켜세요.';
  }

  @override
  String get rel_svc_push_authorized_binding =>
      '이 저장된 연결과 프로필에만 바인딩됩니다. 세션 액세스는 현재 서버 권한을 따릅니다.';

  @override
  String get rel_svc_push_revocation_pending =>
      '서버 철회 대기 중입니다. 로컬 전송은 꺼져 있습니다. 원래 저장된 로그인을 사용할 수 있을 때 다시 시도하세요.';

  @override
  String get rel_svc_push_refresh_retry => '새로고침 / 다시 시도';

  @override
  String rel_svc_push_disable_named(String bound) {
    return '$bound 비활성화 및 철회';
  }

  @override
  String get rel_svc_push_other_connection => '다른 연결';

  @override
  String get rel_svc_push_disable => '비활성화 및 철회';

  @override
  String get rel_svc_push_refresh_explanation =>
      '새로고침 / 다시 시도는 서버 설정 후 사용 가능 여부를 다시 확인하지만 컴패니언을 설치할 수는 없습니다. 알림 활성화는 별도의 선택입니다.';

  @override
  String get rel_svc_push_companion_required =>
      '백그라운드 알림에는 서버 측 mobile-push 컴패니언을 별도로 설치하고 활성화해야 합니다. Android에서는 설치할 수 없습니다. APK 업데이트만으로는 서버가 설정되지 않습니다.';

  @override
  String get rel_svc_push_server_setup_guide => '서버 설정 가이드';

  @override
  String get rel_svc_push_enable_disclosure =>
      '사용 설정하면 Android 알림 권한을 요청하고 이 설치의 엔드포인트와 암호화 키를 이 서버와 공유합니다. 암호화된 활동 알림에는 채팅 내용이 포함되지 않습니다. 서버 로그인으로 승인된 세션만 포함됩니다.';

  @override
  String get rel_svc_push_transport_disclosure =>
      '기본 제공 전송은 Google 푸시 전송과 Google Play 서비스를 사용하지만 Firebase SDK는 포함하지 않습니다. 대신 선택적 UnifiedPush 배포자를 사용할 수 있습니다. 전송은 최선형이며 Hermes를 다시 열어 조정하세요.';

  @override
  String get rel_svc_push_advanced_transport => '고급 전송';

  @override
  String get rel_svc_push_automatic_explanation =>
      '자동은 기존 배포자 선택을 유지하고, 없으면 사용 가능한 기본 제공 Google 전송을 사용합니다. 전송을 변경하기 전에 비활성화하세요.';

  @override
  String get rel_svc_push_transport_label => '푸시 전송';

  @override
  String get rel_svc_push_automatic_recommended => '자동(권장)';

  @override
  String get rel_svc_push_selected_unavailable => '선택한 배포자(사용 불가)';

  @override
  String get rel_svc_push_no_transport_detected =>
      '사용 가능한 전송 수단이 감지되지 않았습니다. 기본 제공 전송에는 Google Play 서비스가 필요합니다. 없다면 UnifiedPush 배포자를 설치하고 구성한 후 새로 고치세요.';

  @override
  String get rel_svc_push_channel_turns_name => 'Ares 턴';

  @override
  String get rel_svc_push_channel_turns_description => '백그라운드에서 완료된 턴 알림';

  @override
  String get rel_svc_push_channel_attention_name => 'Ares 주의 필요';

  @override
  String get rel_svc_push_channel_attention_description =>
      '사용자가 필요한 승인 및 입력 요청';

  @override
  String get rel_svc_push_channel_background_name => 'Ares 백그라운드';

  @override
  String get rel_svc_push_channel_background_description => '백그라운드 작업 완료';

  @override
  String get rel_svc_push_channel_notices_name => 'Ares 알림';

  @override
  String get rel_svc_push_channel_notices_description => '크레딧 및 플러그인 알림';

  @override
  String get rel_svc_push_diag_not_initialised => '초기화되지 않음';

  @override
  String get rel_svc_push_diag_replies_off => '답변 알림이 꺼져 있음';

  @override
  String get rel_svc_push_diag_conversation => '대화';

  @override
  String get rel_svc_push_diag_conversation_permission_denied => '대화, 권한 거부됨';

  @override
  String rel_svc_push_diag_conversation_error(String error) {
    return '대화: $error';
  }

  @override
  String get rel_svc_push_diag_failures_off => '실패 알림이 꺼져 있음';

  @override
  String rel_svc_push_diag_kind_off(String kind) {
    return '$kind 꺼짐';
  }

  @override
  String get rel_svc_push_diag_windows_setting_unknown =>
      'Windows에서 알림 설정을 보고하지 않음';

  @override
  String get rel_svc_backup_not_hermes_configuration_backup =>
      '이 파일은 Hermes 구성 백업이 아닙니다.';

  @override
  String get rel_svc_backup_newer_version_cannot_import =>
      '이 백업은 더 최신 버전의 앱에서 만들어져 가져올 수 없습니다.';

  @override
  String get rel_svc_backup_missing_client_certificate =>
      '이 백업은 연결의 클라이언트 인증서를 지정하지만 포함하고 있지 않아 완전히 복원할 수 없습니다.';

  @override
  String get rel_svc_backup_damaged_unreadable => '이 백업 파일은 손상되어 읽을 수 없습니다.';

  @override
  String get rel_svc_backup_unsupported_preference_type =>
      '저장된 환경설정의 형식이 지원되지 않아 내보낼 수 없습니다.';

  @override
  String get rel_svc_backup_choose_passphrase_api_keys =>
      '암호를 선택하세요. 백업에 API 키가 포함되어 있습니다.';

  @override
  String get rel_svc_backup_could_not_protect_safely => '백업을 안전하게 보호할 수 없습니다.';

  @override
  String get rel_svc_backup_unsupported_encryption =>
      '이 백업은 지원되지 않는 암호화 방식을 사용합니다.';

  @override
  String get rel_svc_backup_wrong_passphrase_or_altered =>
      '암호가 잘못되었거나 이 백업 파일이 변경되었습니다.';

  @override
  String get rel_svc_backup_share_subject => 'Hermes 구성 백업';

  @override
  String get rel_svc_backup_selected_file_unreadable => '해당 파일을 읽을 수 없습니다.';

  @override
  String rel_svc_backup_connections_added(int count) {
    return '$count개 추가됨';
  }

  @override
  String rel_svc_backup_connections_updated(int count) {
    return '$count개 업데이트됨';
  }

  @override
  String rel_svc_backup_connections_removed(int count) {
    return '$count개 삭제됨';
  }

  @override
  String get rel_svc_backup_no_connection_changes => '연결 변경 없음';

  @override
  String rel_svc_backup_connections_summary(String changes) {
    return '연결: $changes';
  }

  @override
  String rel_svc_backup_restore_summary(String connections, int count) {
    return '$connections · 설정 $count개 복원됨';
  }

  @override
  String rel_svc_backup_certificate_not_included(String label, String error) {
    return '\"$label\"의 클라이언트 인증서를 이 백업에 포함할 수 없습니다: $error';
  }

  @override
  String get rel_svc_backup_certificate_password_needed =>
      '이 인증서에는 암호가 필요합니다. 아래에 입력하면 자동으로 열립니다.';

  @override
  String get rel_svc_backup_certificate_password_or_corrupt =>
      '인증서 암호가 잘못되었거나 파일이 손상되었습니다.';

  @override
  String get rel_svc_backup_certificate_password_incorrect =>
      '인증서 암호가 잘못되었습니다.';

  @override
  String get rel_svc_backup_certificate_unsupported_encryption =>
      '이 인증서는 앱에서 읽을 수 없는 암호화 방식을 사용합니다.';

  @override
  String get rel_svc_backup_certificate_unreadable_pkcs12 =>
      '선택한 파일은 읽을 수 있는 PKCS#12(.p12/.pfx) 인증서가 아닙니다.';

  @override
  String get rel_svc_backup_certificate_unreadable => '선택한 인증서를 읽을 수 없습니다.';

  @override
  String get rel_svc_backup_not_certificate_file =>
      '해당 파일은 인증서가 아닙니다. .p12/.pfx 컨테이너 또는 PEM 인증서와 키 파일을 선택하세요.';

  @override
  String get rel_svc_backup_not_pem_certificate => '선택한 인증서는 PEM 인증서가 아닙니다.';

  @override
  String get rel_svc_backup_not_pem_private_key => '선택한 개인 키는 PEM 개인 키가 아닙니다.';

  @override
  String get rel_svc_backup_certificate_pair_unloadable =>
      '선택한 인증서와 개인 키를 로드할 수 없습니다.';

  @override
  String get rel_svc_backup_saved_certificate_files_unreadable =>
      '저장된 클라이언트 인증서 파일을 읽을 수 없습니다.';

  @override
  String get rel_svc_backup_client_certificate_storage_failed =>
      '클라이언트 인증서를 이 기기에 안전하게 저장할 수 없습니다.';

  @override
  String get rel_svc_backup_certificate_storage_failed =>
      '인증서를 이 기기에 안전하게 저장할 수 없습니다.';

  @override
  String get rel_svc_backup_client_certificate_label => '클라이언트 인증서';

  @override
  String rel_svc_backup_search_dashboard_unreachable(String error) {
    return '대시보드에 연결할 수 없습니다: $error';
  }

  @override
  String get rel_svc_backup_search_credentials_rejected =>
      '대시보드가 저장된 자격 증명을 거부했습니다. 이 연결의 대시보드 사용자 이름과 암호를 확인하세요.';

  @override
  String get rel_svc_backup_search_not_supported =>
      '이 대시보드는 세션 검색을 제공하지 않습니다. 호스트의 Hermes를 업데이트하거나 기기 내 검색으로 전환하세요.';

  @override
  String rel_svc_backup_search_redirected(int statusCode) {
    return '대시보드가 세션 검색을 리디렉션했습니다(HTTP $statusCode). Ares는 저장된 자격 증명을 사용하는 리디렉션을 따르지 않습니다. 연결 주소를 확인하세요.';
  }

  @override
  String rel_svc_backup_search_http_failed(int statusCode) {
    return '세션 검색이 HTTP $statusCode(으)로 실패했습니다.';
  }

  @override
  String get rel_svc_backup_search_malformed_response =>
      '대시보드가 잘못된 형식의 검색 응답을 반환했습니다.';

  @override
  String get rel_svc_backup_search_unexpected_response =>
      '대시보드가 예상치 못한 검색 응답을 반환했습니다.';

  @override
  String get rel_svc_backup_search_too_many_results =>
      '대시보드가 요청한 것보다 많은 검색 결과를 반환했습니다.';

  @override
  String get rel_svc_backup_message_search_unexpected_response =>
      '예상치 못한 메시지 검색 응답입니다.';

  @override
  String get rel_svc_backup_message_search_unexpected_result =>
      '예상치 못한 메시지 검색 결과입니다.';

  @override
  String get rel_svc_backup_ai_search_api_key_rejected =>
      'Hermes API가 저장된 API 키를 거부했습니다.';

  @override
  String rel_svc_backup_ai_search_http_failed(int statusCode) {
    return 'AI 쿼리 재작성에 HTTP $statusCode 오류가 발생했습니다.';
  }

  @override
  String get rel_svc_backup_ai_search_no_usable_query =>
      '선택한 모델이 사용 가능한 검색 쿼리를 반환하지 않았습니다.';

  @override
  String get rel_svc_backup_ai_search_malformed_response =>
      'Hermes가 잘못된 형식의 AI 재작성 응답을 반환했습니다.';

  @override
  String get rel_svc_backup_space_name_already_exists => '이 이름의 스페이스가 이미 있습니다';

  @override
  String get rel_svc_backup_space_name_length_invalid => '스페이스 이름은 1~80자여야 합니다';

  @override
  String get ng_rel_svc_backup_gateway_address_required =>
      'Hermes 대시보드 주소를 입력하세요.';

  @override
  String ng_rel_svc_backup_gateway_address_scheme(String scheme) {
    return '주소는 http:// 또는 https://로 시작해야 합니다(입력: $scheme).';
  }

  @override
  String get ng_rel_svc_backup_gateway_address_invalid => '해당 주소가 올바르지 않습니다.';

  @override
  String get ng_rel_svc_backup_gateway_address_no_host => '주소에 호스트 이름이 없습니다.';

  @override
  String get ng_rel_svc_backup_sign_in_main_window => '기본 창에서 로그인하세요.';

  @override
  String get rel_svc_backup_sign_in_renewal_failed =>
      '게이트웨이가 지금 로그인을 갱신할 수 없습니다.';

  @override
  String get rel_svc_backup_sign_in_provider_unreachable =>
      '게이트웨이가 로그인을 갱신할 수 없습니다. 로그인 공급자에 연결할 수 없습니다.';

  @override
  String get rel_svc_backup_sign_in_renewal_timed_out => '로그인 갱신 시간이 초과되었습니다.';

  @override
  String get rel_svc_backup_sign_in_no_tokens => '게이트웨이가 로그인 토큰을 반환하지 않았습니다.';

  @override
  String get ng_rel_svc_backup_probe_timed_out =>
      '시간이 초과되었습니다. 주소, VPN 또는 Tailscale 연결을 확인하세요.';

  @override
  String ng_rel_svc_backup_probe_tls_failed(String error) {
    return 'TLS 핸드셰이크 실패: $error';
  }

  @override
  String ng_rel_svc_backup_gateway_answered_http(int statusCode) {
    return '게이트웨이가 HTTP $statusCode(으)로 응답했습니다.';
  }

  @override
  String get ng_rel_svc_backup_gateway_answer_timed_out =>
      '게이트웨이 응답이 너무 오래 걸렸습니다.';

  @override
  String ng_rel_svc_backup_browser_callback_not_ready(String error) {
    return '브라우저가 돌아올 준비를 할 수 없습니다: $error';
  }

  @override
  String get ng_rel_svc_backup_browser_signed_in_body => '이제 Hermes로 돌아가도 됩니다.';

  @override
  String get ng_rel_svc_backup_browser_waiting_title => '로그인 대기 중';

  @override
  String get ng_rel_svc_backup_browser_not_current =>
      '이 페이지는 현재 로그인에 속하지 않습니다.';

  @override
  String get ng_rel_svc_backup_browser_open_failed => '로그인할 브라우저를 열 수 없습니다.';

  @override
  String get ng_rel_svc_backup_browser_sign_in_timed_out =>
      '로그인 시간이 너무 오래 걸렸습니다. 다시 시도하세요.';

  @override
  String ng_rel_svc_backup_gateway_refused_sign_in(int statusCode) {
    return '게이트웨이가 로그인을 거부했습니다(HTTP $statusCode).';
  }

  @override
  String get rel_svc_misc_alert_caution => '주의';

  @override
  String get rel_svc_misc_alert_important => '중요';

  @override
  String get rel_svc_misc_alert_tip => '팁';

  @override
  String get rel_svc_misc_alert_warning => '경고';

  @override
  String get rel_svc_misc_allow_folder_session => '세션이 끝날 때까지 이 폴더를 허용합니다.';

  @override
  String get rel_svc_misc_allow_website_session => '세션이 끝날 때까지 이 웹사이트를 허용합니다.';

  @override
  String rel_svc_misc_approval_needed_title(String title) {
    return '승인 필요 — $title';
  }

  @override
  String get rel_svc_misc_attach_file_reference => '파일 참조 첨부';

  @override
  String get rel_svc_misc_attach_folder_reference => '폴더 참조 첨부';

  @override
  String get rel_svc_misc_attach_git_context => 'git 컨텍스트 첨부';

  @override
  String get rel_svc_misc_attach_image_reference => '이미지 참조 첨부';

  @override
  String get rel_svc_misc_attach_staged_diff => '스테이징된 diff 첨부';

  @override
  String get rel_svc_misc_attach_tool_reference => '도구 참조 첨부';

  @override
  String get rel_svc_misc_attach_unstaged_diff => '스테이징되지 않은 diff 첨부';

  @override
  String get rel_svc_misc_attach_url_reference => 'URL 참조 첨부';

  @override
  String get rel_svc_misc_background_task_completed => '백그라운드 작업 완료';

  @override
  String rel_svc_misc_background_task_named_completed(String taskId) {
    return '백그라운드 작업 $taskId 완료';
  }

  @override
  String get rel_svc_misc_chat => '채팅';

  @override
  String get rel_svc_misc_compacting_context => '대화 컨텍스트 압축 중…';

  @override
  String rel_svc_misc_completed_in(String duration) {
    return '$duration 만에 완료';
  }

  @override
  String get rel_svc_misc_context_compacted => '대화 컨텍스트 압축 완료';

  @override
  String get rel_svc_misc_cron_readback_mismatch => 'Cron 모델 다시 읽기가 일치하지 않았습니다';

  @override
  String get rel_svc_misc_cron_update_rejected => 'Cron 업데이트가 거부되었습니다';

  @override
  String get rel_svc_misc_deny_folder_grant => '이 폴더에 권한을 부여하지 않습니다.';

  @override
  String get rel_svc_misc_deny_website_grant => '이 웹사이트에 권한을 부여하지 않습니다.';

  @override
  String rel_svc_misc_failed_after(String duration) {
    return '$duration 후 실패';
  }

  @override
  String get rel_svc_misc_gateway_folder_unnamed => '게이트웨이가 폴더를 지정하지 않았습니다.';

  @override
  String get rel_svc_misc_gateway_idle_unconfirmed =>
      '게이트웨이가 유휴 상태입니다. 이전 턴의 결과를 확인할 수 없습니다.';

  @override
  String get rel_svc_misc_gateway_turn_failed => '게이트웨이 턴 실패';

  @override
  String rel_svc_misc_gateway_turn_status(String status) {
    return '게이트웨이 턴: $status';
  }

  @override
  String get rel_svc_misc_gateway_website_unnamed => '게이트웨이가 웹사이트를 지정하지 않았습니다.';

  @override
  String get rel_svc_misc_hermes_review => 'Hermes 검토';

  @override
  String get rel_svc_misc_hermes_turn_failed => 'Hermes 턴 실패';

  @override
  String get rel_svc_misc_image_recovery_companion_gap =>
      '컴패니언 복구에서는 이미지 및 텍스트 복구를 사용할 수 없습니다. 이 연결에서는 확인되지 않은 이미지 전송을 복원할 수 없으며 자동으로 다시 전송되지 않습니다.';

  @override
  String get rel_svc_misc_image_recovery_rest_gap =>
      'Classic REST/SSE에서는 이미지 및 텍스트 복구를 사용할 수 없습니다. 이 연결에서는 확인되지 않은 이미지 전송을 복원할 수 없으며 자동으로 다시 전송되지 않습니다.';

  @override
  String rel_svc_misc_input_needed_title(String title) {
    return '입력 필요 — $title';
  }

  @override
  String get rel_svc_misc_parallel_workspace_connection_changed =>
      '연결이 변경되었습니다. 작업 공간을 사용하려면 다시 여세요.';

  @override
  String get rel_svc_misc_preparing => '준비 중';

  @override
  String get rel_svc_misc_save_folder_grant =>
      '이 폴더 권한을 이후 요청에 사용할 수 있도록 저장합니다.';

  @override
  String get rel_svc_misc_save_website_grant =>
      '이 웹사이트 권한을 이후 요청에 사용할 수 있도록 저장합니다.';

  @override
  String get rel_svc_misc_stored_identity_turn_conflict =>
      '다른 턴이 허용된 동안 이 채팅이 저장된 ID를 통해 열렸습니다. 전송되지 않은 프롬프트는 보내지지 않았습니다. 해당 턴이 끝난 후 명시적으로 다시 시도하세요.';

  @override
  String get rel_svc_misc_untitled => '제목 없음';

  @override
  String get rel_svc_misc_wake_capture_silent =>
      '클라이언트 깨우기 캡처에서 무음만 감지됩니다. OS 마이크 접근 권한을 확인하고 깨우기 단어를 껐다가 다시 켜세요.';

  @override
  String get rel_svc_misc_wake_capture_stalled =>
      '클라이언트 깨우기 캡처가 멈췄습니다. 마이크 오디오 콜백이 도착하지 않았습니다.';

  @override
  String rel_svc_misc_wake_feed_refused(int count, String detail) {
    return '깨우기 단어 피드가 연속된 프레임 $count개를 거부했습니다$detail. 깨우기 단어를 껐다가 다시 켜세요.';
  }

  @override
  String rel_svc_misc_wake_microphone_failed(String error) {
    return '클라이언트 깨우기 마이크 스트림 실패: $error';
  }

  @override
  String get rel_svc_misc_wake_track_ended =>
      '깨우기 단어 캡처 중 마이크 트랙이 종료되었습니다. 깨우기 단어를 껐다가 다시 켜세요.';

  @override
  String get rel_svc_misc_website => '웹사이트';

  @override
  String get rel_svc_lan_timeout => 'LAN 검색 시간이 초과되었습니다';

  @override
  String get rel_svc_notification_permission_denied => '권한이 거부됨';

  @override
  String get rel_svc_notifications_off => '알림이 꺼져 있음';

  @override
  String rel_chat_preview_pin_label(int number, String note) {
    return '#$number $note';
  }

  @override
  String rel_chat_preview_pin_number(int number) {
    return '#$number';
  }

  @override
  String ng_rel_chat_wake_status_notice(String status, String notice) {
    return '$status — $notice';
  }

  @override
  String ng_rel_chat_cost_amount(String amount) {
    return '\$$amount';
  }

  @override
  String ng_rel_chat_context_ratio(String used, String maximum) {
    return '$used / $maximum';
  }

  @override
  String ng_rel_chat_connection_reason(String status, String reason) {
    return '$status $reason';
  }

  @override
  String ng_rel_chat_notice_time(String message, String time) {
    return '$message · $time';
  }

  @override
  String ng_rel_chat_attachment_progress(String name, String progress) {
    return '$name · $progress';
  }

  @override
  String ng_rel_chat_tool_detail(String name, String detail) {
    return '$name · $detail';
  }

  @override
  String get fleet_managed_ssh_title => '게이트웨이 관리 SSH';

  @override
  String get fleet_managed_ssh_intro =>
      '이 게이트웨이에 이미 저장된 SSH 호스트를 모든 기기에서 관리하세요. 원격 호스트에 Hermes가 이미 설치되어 있어야 합니다. 이 작업은 게이트웨이가 소유한 원격 서비스를 시작하거나 해당 서비스에 연결하며, Ares 채팅 연결이 아닙니다. 관리형 업데이트 및 복구는 네이티브 데스크톱 앱에서만 사용할 수 있습니다.';

  @override
  String get fleet_managed_ssh_read => '저장된 SSH 호스트 읽기';

  @override
  String get fleet_managed_ssh_trust =>
      '이 첫 연결에서 게이트웨이는 이 호스트의 SSH 키를 신뢰하고 기억합니다. 이후 키가 변경되면 이를 감지하고 연결을 차단합니다. 게이트웨이는 키 지문을 제공하지 않으므로 Ares는 이를 표시하거나 저장할 수 없습니다. 이 첫 연결을 신뢰하는 경우에만 계속하세요.';

  @override
  String get fleet_managed_ssh_changed =>
      '이 호스트의 SSH 키가 변경되었습니다. 연결이 차단되었습니다. 게이트웨이 호스트에 접근할 수 있는 사람이 새 키의 지문을 독립적으로 확인하고 해당 호스트에서 기존의 신뢰된 키를 제거해야 합니다. 확인 및 복구가 완료된 후에만 다시 시도하세요. Ares는 신뢰된 키를 교체하지 않습니다.';

  @override
  String get fleet_managed_ssh_disconnect_warning =>
      'SSH 터널 연결을 끊고 이 게이트웨이가 소유한 원격 서비스를 중지할까요? 해당 서비스를 사용하는 다른 클라이언트의 작동이 중단될 수 있습니다.';

  @override
  String get fleet_managed_ssh_verify => '대신 직접 키 확인';

  @override
  String fleet_managed_ssh_pending(int seconds) {
    return '게이트웨이 대기 중: $seconds초. 이 페이지를 떠나도 초기 설정은 취소되지 않습니다. 요청이 실패하면 다시 시도하기 전에 상태를 확인하세요.';
  }

  @override
  String fleet_managed_ssh_status(
    String host,
    int localPort,
    int remotePort,
    String version,
    String reused,
  ) {
    return '호스트: $host\n게이트웨이 루프백 포트: $localPort\n원격 루프백 포트: $remotePort\nHermes: $version\n재사용: $reused';
  }

  @override
  String get fleet_managed_ssh_disconnect => '연결 끊기';

  @override
  String get ng_slash_suggestions_loading => '명령을 불러오는 중…';

  @override
  String get ng_slash_suggestions_empty => '일치하는 명령이 없습니다';

  @override
  String get ng_slash_suggestions_label => '명령 제안';

  @override
  String get ng_slash_suggestions_skill => '스킬';

  @override
  String get settings_classic_title => 'Classic 설정';

  @override
  String get settings_nextgen_title => 'NextGen 설정';

  @override
  String get settings_category_general => '일반 및 언어';

  @override
  String get settings_category_chat => '채팅 및 세션';

  @override
  String get settings_category_device => '기기 및 단축키';

  @override
  String get settings_category_connections => '연결 및 모델';

  @override
  String get settings_category_security => '개인정보 및 백업';

  @override
  String get settings_category_about => '정보 및 도움말';

  @override
  String get settings_reopen_chat => '게이트웨이로 돌아갈 때 마지막 채팅 복원';

  @override
  String get settings_reopen_chat_hint =>
      '앱을 새로 시작하면 환영 화면이 열립니다. 링크와 알림은 요청된 채팅을 엽니다.';

  @override
  String get settings_danger => '위험 구역';

  @override
  String browser_vault_lock_source(String name) {
    return '$name을(를) 잠글까요?';
  }

  @override
  String get release_core_fleet_update_state_refused => '업데이트가 거부됨';

  @override
  String get git_review_discard_listed_title => '목록의 변경 사항을 삭제할까요?';

  @override
  String get git_review_discard_listed_body =>
      '여기에 나열된 파일만 삭제됩니다. 추적 중인 파일은 HEAD로 되돌아가고 목록의 추적되지 않은 파일은 제거됩니다. 이 목록을 불러온 뒤 생긴 파일은 유지됩니다.';

  @override
  String get git_review_scope_changed =>
      '변경된 파일이 검토한 목록과 더 이상 일치하지 않습니다. 목록을 새로 고쳤습니다. 검토한 뒤 다시 시도하세요.';

  @override
  String get git_review_scope_folder =>
      '이 목록에는 파일이 하나씩 나열되지 않는 추적되지 않은 폴더 전체가 포함되어 있습니다. 먼저 해당 폴더만 따로 스테이징하거나 삭제하세요.';

  @override
  String get git_review_scope_incomplete =>
      '일부 변경된 파일을 표시할 수 없어 전체 목록에 대한 작업을 사용할 수 없습니다. 파일을 하나씩 처리하세요.';

  @override
  String get release_chat_queued_prompt_delivery_uncertain =>
      '대기 중인 프롬프트를 보내는 동안 연결이 끊어졌습니다. Ares가 Hermes의 수신 여부를 확인하고 있으며, 확인될 때까지 다시 보내지 않습니다.';

  @override
  String get release_core_client_held_queue_bar_delivery_uncertain =>
      '이 프롬프트가 수신되었는지 확인하는 중';

  @override
  String get release_chat_queued_prompt_resend_uncertain =>
      '이 프롬프트는 이미 Hermes에 도달했을 수 있습니다. 다시 보내면 두 번 실행될 수 있습니다.';

  @override
  String get release_chat_queued_prompt_send_again => '다시 보내기';

  @override
  String get model_picker_settings_title => '모델 선택기';

  @override
  String get model_picker_settings_subtitle => '모델 선택기에 표시할 공급자와 모델을 선택합니다';

  @override
  String get model_picker_automatic => '자동';

  @override
  String get model_picker_show => '표시';

  @override
  String get model_picker_hide => '숨기기';

  @override
  String get model_picker_explain_confirmed =>
      '자동은 이 게이트웨이가 이 프로필에 구성되었다고 보고한 공급자를 표시합니다.';

  @override
  String get model_picker_explain_unconfirmed =>
      '이 서버는 어떤 공급자를 구성했는지 확인해 주지 않으므로 자동은 사용자 지정, 로컬 및 현재 공급자만 표시합니다. 사용하는 다른 공급자는 표시를 선택하세요.';

  @override
  String get model_picker_pinned_note => '채팅에서 사용 중인 모델은 항상 선택기에 남아 있습니다.';

  @override
  String get model_picker_hint_configured => '구성됨';

  @override
  String get model_picker_hint_custom => '사용자 지정 엔드포인트';

  @override
  String get model_picker_hint_current => '현재 공급자';

  @override
  String get model_picker_hint_local => '로컬 모델';

  @override
  String get model_picker_hint_routing => '라우팅 모드';

  @override
  String get model_picker_hint_unconfirmed => '자격 증명 발견, 구성 여부 확인 안 됨';

  @override
  String get model_picker_hint_not_signed_in => '로그인 안 됨';

  @override
  String model_picker_model_count(int count) {
    return '모델: $count';
  }

  @override
  String get model_picker_auto_shown => '자동: 표시됨';

  @override
  String get model_picker_auto_hidden => '자동: 숨김';

  @override
  String get model_picker_choose_models => '모델 선택';

  @override
  String model_picker_hidden_count(int count) {
    return '숨김: $count';
  }

  @override
  String get model_picker_provider_hidden_note =>
      '이 공급자는 숨겨져 있어 모델이 선택기에 나타나지 않습니다.';

  @override
  String get model_picker_missing_title => '이 게이트웨이에서 더 이상 보고되지 않음';

  @override
  String get model_picker_forget => '삭제';

  @override
  String get model_picker_reset => '모두 자동으로 재설정';

  @override
  String model_picker_load_failed(Object error) {
    return '공급자를 불러올 수 없습니다: $error';
  }

  @override
  String get model_picker_save_failed => '모델 선택기 설정을 저장할 수 없습니다.';

  @override
  String get model_picker_no_providers => '이 게이트웨이가 보고한 공급자가 없습니다.';

  @override
  String get model_picker_all_hidden => '모델 선택기 설정으로 모든 모델이 숨겨져 있습니다.';

  @override
  String get notification_connection_missing =>
      '이 알림은 이 기기에 더 이상 저장되어 있지 않은 연결에 속해 있습니다.';

  @override
  String get whats_new_title => 'Ares의 새로운 기능';

  @override
  String get whats_new_dismiss => '확인';

  @override
  String get whats_new_501_sidebar =>
      '왼쪽 가장자리에서 뒤로 스와이프하면 이제 사이드바가 열리고 열린 상태로 유지됩니다.';

  @override
  String get whats_new_501_popup => '이제 업데이트할 때마다 변경된 내용을 보여 줍니다.';

  @override
  String get whats_new_520_picker =>
      '모델 선택 휠이 새로워졌습니다. 화면 안으로 미끄러져 들어가는 입체 키, 한 번에 다섯 개의 모델, 그리고 모델 검색을 지원합니다.';

  @override
  String get whats_new_520_widgets =>
      '답변 속 위젯이 이제 텍스트로 표시되지 않고 채팅 안에서 바로 실행됩니다.';

  @override
  String get whats_new_520_widgets_browser =>
      '답변 속 위젯을 이제 브라우저에서 실행되는 상태로 열 수 있습니다.';

  @override
  String get whats_new_520_context =>
      '컨텍스트 미터가 움직이는 별빛이 있는 더 두꺼운 막대로 바뀌었고, ‘컨텍스트’ 글자와 백분율이 막대 안에 표시됩니다.';

  @override
  String get whats_new_520_local_hermes =>
      '이제 Ares가 이 컴퓨터에 Hermes를 설치하고 실행할 수 있으며 로컬 모델도 사용할 수 있습니다. 연결을 추가할 때 ‘이 컴퓨터에서 Hermes 실행’ 또는 설정에서 찾을 수 있습니다.';

  @override
  String get whats_new_520_install_game =>
      '설치와 모델 다운로드에 진행률이 표시되고, 기다리는 동안 즐길 수 있는 작은 스케이트보드 게임이 생겼습니다.';

  @override
  String get whats_new_520_agents =>
      '에이전트가 사이드바에 새로 자리 잡았습니다. 각 에이전트는 그리스 신의 메달을 달고 있으며, 만들 때나 아바타 변경에서 고를 수 있습니다. 탭하면 채팅이 열립니다.';

  @override
  String get whats_new_520_skate => '버튼 하나로 즐기는 스케이트보드 게임 \'스케이트\'가 더보기에 있습니다.';

  @override
  String get whats_new_521_agents_status =>
      '에이전트 아바타가 이제 각 에이전트의 상태를 보여 줍니다. 작업 중이면 초록색, 사용자를 기다리면 노란색, 마지막 턴이 실패하면 빨간색으로 빛납니다. 에이전트 채팅 상단에는 아바타, 이름, 상태가 표시됩니다.';

  @override
  String get whats_new_521_agents_setup =>
      '에이전트의 모델은 모델 휠에서 고르고, 만들거나 편집할 때 신 아바타를 고를 수 있습니다.';

  @override
  String get whats_new_521_bubbles =>
      '에이전트 버블: 설정에서 켜면 Ares를 최소화한 동안에도 고정한 에이전트가 채팅 버블로 화면에 남습니다. 탭하면 지금 하던 작업 위에서 간단히 채팅할 수 있습니다.';

  @override
  String get whats_new_521_local_models =>
      '로컬 모델: 다운로드를 취소할 수 있고, 한 번 더 탭하면 이미 다운로드 중이라고 알려 줍니다. Gemma 4 E2B가 이제 도구를 사용하고, 속도 카운터가 작동하며, Hermes는 몇 초의 재시작만으로 제자리에서 업데이트됩니다.';

  @override
  String get whats_new_521_genui =>
      'Hermes GenUI 보드의 카드가 채팅에 표시되고, 답장에 접을 수 있는 섹션을 넣을 수 있습니다.';

  @override
  String get whats_new_521_highlights =>
      '새 채팅 설정으로 읽지 않은 답장이 있는 채팅의 강조 표시를 끌 수 있습니다. 사용자 입력 요청과 실행 중인 채팅은 계속 표시됩니다.';

  @override
  String get whats_new_521_return_key =>
      '휴대전화에서 Return 키가 다시 줄을 바꿉니다. 보내기 버튼으로 보내세요.';

  @override
  String get whats_new_521_skate =>
      'Skate는 진행할수록 빨라지고 간격도 다양해지지만, 모든 점프는 여전히 넘을 수 있습니다.';

  @override
  String get whats_new_522_fallbacks =>
      '새 에이전트와 프로필 편집에서 에이전트마다 대체 모델을 지정할 수 있습니다. 에이전트의 모델을 사용할 수 없을 때 순서대로 시도합니다.';

  @override
  String get whats_new_522_fixes =>
      '방 탭이 다시 방을 불러오고, 새 에이전트의 \'프로필에서 복제\' 레이블이 더 이상 가려지지 않습니다.';

  @override
  String get whats_new_523_mentions =>
      '아무 채팅에서나 @를 입력해 에이전트를 태그하세요. 이제 에이전트가 아바타와 실시간 상태와 함께 맨 위에 표시되고, 키보드가 열려 있어도 목록에 더 많은 행이 보입니다.';

  @override
  String get whats_new_524_questions =>
      'Ares로 돌아와도 에이전트의 질문이 더 이상 사라지지 않으며, 긴 답변 선택지는 줄바꿈되어 모든 단어를 읽을 수 있습니다.';

  @override
  String get whats_new_512_slider =>
      '사고 수준 슬라이더를 끝까지 드래그해도 모델 선택기가 회색 상자로 바뀌지 않습니다.';

  @override
  String get whats_new_511_links =>
      '답변의 파일 링크가 이제 다른 앱을 요구하지 않고 Ares 안에서 열립니다. 이메일 및 전화 링크도 열립니다.';

  @override
  String get whats_new_510_nextgen =>
      '이제 Ares는 모든 곳에서 NextGen 인터페이스를 사용합니다. 클래식 모드는 제거되었습니다.';

  @override
  String get whats_new_510_picker =>
      '새 모델 선택 휠: 제공자까지 돌려 탭한 다음 모델을 고르세요. 뒤로를 누르면 제공자 목록으로 돌아갑니다.';

  @override
  String get whats_new_510_slider =>
      '사고 수준 슬라이더가 더 높아졌고, 수준이 올라갈수록 빨라지는 애니메이션 별빛이 추가되었습니다.';

  @override
  String get whats_new_510_notifications =>
      '알림 설정이 한 페이지로 정리되었으며, Android에서는 Hermes Mobile 커넥터를 통해 서버 푸시를 받을 수 있습니다.';

  @override
  String get whats_new_510_phone_use =>
      '휴대폰 사용: 사용자의 허용을 받아 Hermes가 화면을 읽고, 탭하고 입력하며, 캘린더와 연락처를 확인하고 메시지 초안을 작성할 수 있습니다. 민감한 작업마다 승인을 요청합니다.';

  @override
  String get whats_new_510_phone_use_ios =>
      '휴대폰 사용: 사용자의 허용을 받아 Hermes가 캘린더와 연락처를 확인하고, 위치를 사용하며, 링크와 앱을 열고 메시지 및 통화 초안을 작성할 수 있습니다. 민감한 작업마다 승인을 요청합니다.';

  @override
  String get whats_new_506_play_packaging =>
      'Play 휴대전화 버전에서 Android Auto 지원을 제거했습니다.';

  @override
  String get whats_new_505_context_meter =>
      'Classic과 NextGen 입력창 근처에 항상 표시되는 실시간 컨텍스트 미터를 추가했습니다. 실시간 컨텍스트 창 사용률을 백분율로 표시하며(사용량에 따라 초록·주황·빨강, 추정치는 ~, 미제공 시 —), 탭하여 항목별 세부 내역을 열 수 있습니다.';

  @override
  String get whats_new_504_profiles =>
      '프로필 목록을 제공하는 Dashboard 기반 호스트에서는 하나의 로그인으로 Classic과 NextGen에서 서버 프로필을 바로 전환할 수 있습니다. 초안, 고정, 프로젝트, 읽지 않음 상태, 턴 복구는 프로필별로 분리되며 실행 중인 턴과 알림 출처도 유지됩니다.';

  @override
  String get whats_new_503_dictation =>
      '음성 입력이 끝나도 텍스트는 초안에 남습니다. 계속을 선택해 더 입력한 뒤 준비되면 보내세요. 음성 인식 서비스는 잠깐 말을 멈춰도 종료될 수 있습니다.';

  @override
  String get whats_new_502_drafts =>
      '보내지 않은 텍스트는 초안으로 보관됩니다. 다른 채팅으로 갔다가 돌아오거나 새 채팅을 벗어나도 입력한 내용이 그대로 남아 있습니다.';

  @override
  String get whats_new_500_workspace => '탭과 나란히 보는 채팅을 지원하는 병렬 작업 공간.';

  @override
  String get whats_new_500_terminals => '터미널과 Hermes CLI.';

  @override
  String get whats_new_500_fleet => '게이트웨이 플릿, 원격 프로필, 봇, 칸반.';

  @override
  String get whats_new_500_voice => 'GPT-Live 음성.';

  @override
  String get whats_new_500_history => '세션 기록, 되감기, 내보내기, 메시지 검색.';

  @override
  String get whats_new_500_models => '제공자와 모델을 표시하거나 숨기는 모델 선택기 설정.';

  @override
  String get whats_new_500_fixes =>
      '알림을 탭하면 올바른 채팅이 열리고, 대기 중인 프롬프트가 더 이상 두 번 실행되지 않습니다.';

  @override
  String get whats_new_500_languages => '아랍어와 중국어 번체.';

  @override
  String get dictation_paused_tap_to_continue => '받아쓰기 일시 중지됨 — 탭하여 계속하기';

  @override
  String get server_profile_label => '서버 프로필';

  @override
  String get server_profile_switch => '서버 프로필 전환';

  @override
  String get server_profile_sheet_title => '서버 프로필';

  @override
  String server_profile_server_default_subtitle(String profile) {
    return '서버 기본 프로필 사용 ($profile)';
  }

  @override
  String get server_profile_server_default_hint => '서버 기본 프로필 사용';

  @override
  String get server_profile_unavailable_current =>
      '선택한 프로필이 이 서버 목록에 더 이상 없습니다';

  @override
  String get server_profile_load_failed => '서버 프로필을 불러오지 못했습니다';

  @override
  String get server_profile_unsupported =>
      '이 서버는 프로필 전환을 지원하지 않습니다. 현재 연결은 그대로 유지됩니다.';

  @override
  String get server_profile_auth_failed =>
      '서버 프로필을 불러오는 중 인증이 거부되었습니다. 현재 연결은 그대로 유지됩니다.';

  @override
  String get server_profile_malformed =>
      '서버가 예기치 않은 프로필 목록을 반환했습니다. 현재 연결은 그대로 유지됩니다.';

  @override
  String get server_profile_network_failed =>
      '프로필을 불러오기 위해 서버에 연결할 수 없습니다. 현재 연결은 그대로 유지됩니다.';

  @override
  String get server_profile_save_failed => '선택한 서버 프로필을 저장하지 못했습니다.';

  @override
  String get server_profile_switch_connection => '연결 전환';

  @override
  String get server_profile_saved_connections => '저장된 연결';

  @override
  String get ng_local_title => '로컬 Hermes';

  @override
  String get ng_local_run_on_device => '이 기기에서 Hermes 실행';

  @override
  String get ng_local_run_on_device_subtitle =>
      '온디바이스 모델을 사용하는 실험적 오프라인 기본 채팅. 클라우드 폴백 없음.';

  @override
  String get ng_local_experimental_badge => '실험적 · 기본 채팅';

  @override
  String get ng_local_experimental_notice =>
      '에이전트 도구나 사고 모드 없는 실험적 로컬 텍스트 채팅입니다. 포그라운드에서만 실행되며 클라우드 모델로 폴백하지 않습니다.';

  @override
  String get ng_local_single_model_notice =>
      '이 실험 빌드는 고정된 단일 모델만 지원합니다(카탈로그/검색 없음). Hugging Face 로그인이 필요하지 않습니다.';

  @override
  String get ng_local_runtime_section => '런타임 및 출처';

  @override
  String get ng_local_fork_commit => 'Hermes 포크';

  @override
  String get ng_local_upstream_base => '업스트림 기준';

  @override
  String get ng_local_context_window => '컨텍스트 창';

  @override
  String get ng_local_model_section => '고정 모델';

  @override
  String get ng_local_model_size_ram_note =>
      '다운로드 크기는 약 639 MB이지만 추론 실행에는 훨씬 더 많은 RAM(보통 약 1.5~1.8 GiB)이 필요합니다.';

  @override
  String get ng_local_device_preflight => '기기 확인';

  @override
  String ng_local_ram_summary(String available, String total) {
    return 'RAM $total 중 $available 사용 가능';
  }

  @override
  String ng_local_storage_summary(String free) {
    return '여유 저장 공간 $free';
  }

  @override
  String get ng_local_storage_insufficient => '모델을 다운로드하고 검증할 여유 저장 공간이 부족합니다.';

  @override
  String get ng_local_memory_low =>
      '기기 메모리가 부족합니다. 추론이 느리거나 Android가 언로드할 수 있습니다.';

  @override
  String get ng_local_download_model => '모델 다운로드 (~639 MB)';

  @override
  String get ng_local_start_without_model => 'Start without a local model';

  @override
  String get ng_connector_pair => 'Pair this phone';

  @override
  String get ng_connector_unpair => 'Unpair';

  @override
  String get ng_connector_pairing => 'Pairing…';

  @override
  String get ng_connector_relay_missing => 'Relay offline';

  @override
  String ng_connector_relay_missing_hint(String command) {
    return 'The Ares push relay is not running on the server. Install it with $command';
  }

  @override
  String ng_connector_this_phone(int received, int shown) {
    return 'This phone receives server push. $received received, $shown shown.';
  }

  @override
  String get ng_notify_section_device => 'On this device';

  @override
  String get ng_notify_section_server => 'Server push';

  @override
  String get ng_connector_title => 'Hermes Mobile connector';

  @override
  String get ng_connector_hint =>
      'Nous’s official plugin: push alerts when Hermes replies, needs an approval, asks a question or a cron job delivers.';

  @override
  String get ng_connector_checking => 'Checking';

  @override
  String get ng_connector_paired => 'Paired';

  @override
  String get ng_connector_not_paired => 'Not paired';

  @override
  String get ng_connector_not_paired_hint =>
      'Pair this phone to get notifications from the server, even when Ares is closed.';

  @override
  String get ng_connector_missing => 'Not installed';

  @override
  String get ng_connector_unavailable => 'Unavailable';

  @override
  String get ng_connector_plugin_page => 'Plugin page';

  @override
  String get ng_connector_announcement => 'Announcement';

  @override
  String get ng_connector_refresh => 'Refresh';

  @override
  String get ng_push_previews_title => '알림에 메시지 미리보기 표시';

  @override
  String get ng_push_previews_off_hint =>
      '알림에는 새 활동이 있다는 사실만 표시되며 메시지 내용은 포함되지 않습니다.';

  @override
  String get ng_push_previews_on_hint =>
      '알림에 완료된 각 응답의 최대 240자가 표시됩니다. 텍스트는 Hermes 서버와 이 휴대전화만 읽을 수 있습니다.';

  @override
  String get ng_push_previews_lock_title => '잠금 화면에 미리보기 표시';

  @override
  String get ng_push_previews_lock_off_hint => '잠금 화면에는 새 활동이 있다는 사실만 표시됩니다.';

  @override
  String get ng_push_previews_lock_on_hint =>
      '잠금 화면을 볼 수 있는 사람은 누구나 미리보기를 읽을 수 있습니다.';

  @override
  String get ng_push_previews_unavailable =>
      '메시지 미리보기를 사용하려면 이 연결과 페어링된 서버 푸시가 필요하며, 서버가 미리보기를 지원해야 합니다. 위에서 페어링하거나 서버 푸시 플러그인을 업데이트하세요.';

  @override
  String ng_connector_relay(String relay, String source) {
    return 'Relay $relay ($source)';
  }

  @override
  String ng_connector_missing_hint(String command) {
    return 'Install it on the server: $command';
  }

  @override
  String ng_local_download_offline(String size) {
    return 'Download for offline use ~$size';
  }

  @override
  String get ng_local_no_model_installed => 'No on-device model installed';

  @override
  String get ng_local_import_model => 'Import GGUF';

  @override
  String get ng_local_load_model => 'Load on-device model';

  @override
  String get ng_local_resume_download => '다운로드 재개';

  @override
  String get ng_local_pause_download => '일시 중지';

  @override
  String get ng_local_cancel_download => '취소';

  @override
  String get ng_local_already_downloading => '이 모델은 이미 다운로드 중입니다';

  @override
  String get ng_agent_status_working => '작업 중';

  @override
  String get ng_agent_status_waiting => '응답을 기다리는 중';

  @override
  String get ng_agent_status_error => '마지막 턴이 실패했습니다';

  @override
  String get ng_local_retry_download => '다시 시도';

  @override
  String get ng_local_delete_model => '모델 삭제';

  @override
  String get ng_local_verifying_model => 'SHA-256 체크섬 검증 중…';

  @override
  String get ng_local_downloading => '다운로드 중';

  @override
  String get ng_skate_start => '기다리는 동안 탭해서 스케이트 타기';

  @override
  String get ng_skate_again => '넘어졌어요. 탭해서 다시 하기';

  @override
  String get ng_skate_start_desktop => '기다리는 동안 클릭하거나 스페이스바를 눌러 스케이트 타기';

  @override
  String get ng_skate_again_desktop => '넘어졌어요. 클릭하거나 스페이스바를 눌러 다시 하기';

  @override
  String get ng_skate_play => '탭해서 플레이';

  @override
  String get ng_skate_play_desktop => '클릭하거나 스페이스바를 눌러 플레이';

  @override
  String get ng_skate => '스케이트';

  @override
  String get ng_skate_subtitle => '버튼 하나로 즐기는 스케이트보드 게임';

  @override
  String get ng_skate_semantics => '스케이트보드 게임. 탭해서 장애물을 뛰어넘으세요.';

  @override
  String get ng_local_model_ready => '기기에서 모델 검증됨';

  @override
  String get ng_local_model_not_downloaded => '다운로드되지 않음';

  @override
  String get ng_local_start => '로컬 Hermes 시작';

  @override
  String get ng_local_stop => '로컬 Hermes 중지';

  @override
  String get ng_local_use_this_device => '이 기기 사용';

  @override
  String get ng_local_starting => '로컬 Hermes 시작 중…';

  @override
  String get ng_local_stopping => '중지 중…';

  @override
  String get ng_local_running_status => '기기에서 실행 중 (비공개 루프백)';

  @override
  String get ng_local_stopped_status => '중지됨';

  @override
  String get ng_local_device_account_label => '이 기기 (로컬 Hermes)';

  @override
  String get ng_local_on_device_loopback => '온디바이스 (비공개 루프백)';

  @override
  String get ng_local_resuming_title => '이 기기에서 로컬 Hermes 시작 중';

  @override
  String get ng_local_resuming_body =>
      '비공개 온디바이스 런타임과 검증된 모델 준비를 기다리는 중입니다. 클라우드 폴백은 사용되지 않습니다.';

  @override
  String get ng_local_open_setup => '로컬 Hermes 설정 열기';

  @override
  String get ng_local_switch_gateway => '게이트웨이 전환';

  @override
  String get ng_local_unsupported_message =>
      '이 빌드 또는 기기에서는 로컬 Hermes를 사용할 수 없습니다.';

  @override
  String get ng_local_badge_on_device => '기기 내';

  @override
  String get ng_local_full_subtitle =>
      '이 휴대폰에서 Hermes를 실행합니다. 기기 내 모델로 오프라인 채팅하거나 도구를 쓰려면 클라우드 제공자를 연결하세요.';

  @override
  String get ng_local_full_notice =>
      'Hermes가 도구와 함께 이 기기에서 실행됩니다. 기기 내 모델은 텍스트 전용이며 Ares가 열려 있을 때만 작동합니다. 클라우드 모델은 도구를 사용하고 백그라운드에서도 계속 작업할 수 있습니다.';

  @override
  String get ng_local_greeting_checking => 'Hermes가 이 기기에서 실행 중입니다.';

  @override
  String get ng_local_greeting_provider_required =>
      'No model is configured. Connect a cloud provider before starting a chat, or download the on-device model from Local Hermes settings.';

  @override
  String get ng_local_greeting_on_device =>
      '이 채팅은 기기 내 모델을 사용합니다: 텍스트 전용, 도구 없음, Ares가 열려 있을 때만 작동합니다. 도구를 쓰려면 클라우드 모델을 선택하세요.';

  @override
  String ng_local_greeting_tools(String model, String toolsets) {
    return '$model은(는) 여기서 도구를 사용할 수 있습니다: $toolsets.';
  }

  @override
  String ng_local_greeting_no_tools(String model) {
    return '$model은(는) 여기서 켜진 도구가 없어 텍스트로만 답합니다.';
  }

  @override
  String ng_local_context_tokens(String tokens) {
    return '$tokens개 토큰';
  }

  @override
  String get ng_model_badge_on_device => '기기 내 · 텍스트 전용 · 포그라운드 전용';

  @override
  String ng_model_badge_tools(String toolsets) {
    return '도구: $toolsets';
  }

  @override
  String get ng_model_badge_no_tools => '도구 없음';

  @override
  String get ng_cloud_providers => '클라우드 제공자';

  @override
  String get ng_cloud_providers_subtitle => '이 기기의 Hermes용 API 키와 제공자 로그인';

  @override
  String get ng_cloud_providers_intro =>
      '키를 추가하거나 로그인하면 이 기기의 Hermes가 클라우드 모델을 사용할 수 있습니다. 입력한 내용은 이 기기의 Hermes로 바로 전송되며 Ares는 사본을 보관하지 않습니다.';

  @override
  String get ng_cloud_api_keys => 'API 키';

  @override
  String get ng_cloud_key_saved => '저장됨';

  @override
  String get ng_cloud_key_not_set => '설정 안 됨';

  @override
  String ng_cloud_key_title(String provider) {
    return '$provider API 키';
  }

  @override
  String get ng_cloud_key_field => 'API 키';

  @override
  String get ng_cloud_key_save => '확인 후 저장';

  @override
  String get ng_cloud_key_remove => '키 삭제';

  @override
  String ng_cloud_key_saved_toast(String provider) {
    return '$provider 키를 저장했습니다';
  }

  @override
  String ng_cloud_key_removed_toast(String provider) {
    return '$provider 키를 삭제했습니다';
  }

  @override
  String get ng_cloud_key_rejected => '키가 거부되었습니다. 확인 후 다시 시도하세요.';

  @override
  String get ng_cloud_key_save_failed => '키를 저장하지 못했습니다. 변경된 내용은 없습니다.';

  @override
  String get ng_cloud_keys_unavailable => '이 기기의 Hermes에서 제공자 키를 불러오지 못했습니다.';

  @override
  String get ng_cloud_no_keys => '이 Hermes에는 제공자 키 목록이 없습니다.';

  @override
  String get ng_cloud_more => '더보기';

  @override
  String get ng_cloud_default_model => '기본 모델';

  @override
  String get ng_cloud_default_model_subtitle => '새 채팅에 사용할 모델 선택(로컬 또는 클라우드)';

  @override
  String get ng_onboarding_cloud_title => '클라우드 제공자 연결(선택)';

  @override
  String get ng_onboarding_cloud_body =>
      '기기 내 모델은 오프라인 텍스트 채팅만 합니다. 클라우드 제공자를 연결하면 Hermes가 도구를 사용하고 백그라운드에서 계속 작업할 수 있습니다. 나중에 설정 → 로컬 Hermes에서 할 수도 있습니다.';

  @override
  String get ng_onboarding_cloud_connect => '클라우드 제공자 연결';

  @override
  String get ng_onboarding_cloud_skip => '지금은 건너뛰기';

  @override
  String get ng_local_background_title => '클라우드 모델은 백그라운드에서 계속 작업';

  @override
  String get ng_local_background_subtitle =>
      'Ares를 나간 뒤에도 클라우드 모델 채팅은 알림과 함께 계속 실행됩니다. 기기 내 모델은 Ares가 열려 있을 때만 실행됩니다.';

  @override
  String get ng_local_background_permission_denied =>
      '백그라운드에서 계속 작업하려면 Ares 알림을 허용하세요.';

  @override
  String get ng_local_background_unavailable =>
      '이 빌드는 아직 Hermes를 백그라운드에서 실행할 수 없습니다.';

  @override
  String get ng_local_background_failed => '백그라운드 작동을 변경하지 못했습니다. 다시 시도하세요.';

  @override
  String get ng_phone_use_title => '휴대폰 사용';

  @override
  String get ng_phone_use_settings_subtitle =>
      'Hermes(이 휴대폰 또는 원격 서버)가 이 휴대폰을 사용하도록 허용';

  @override
  String get ng_phone_use_search_terms => '휴대폰 사용 접근성 화면 탭 입력 캘린더 연락처 원격 서버';

  @override
  String get ng_phone_use_unavailable =>
      '이 기기 또는 이 Ares 빌드에서는 휴대폰 사용 기능을 이용할 수 없습니다.';

  @override
  String get ng_phone_use_save_failed => '휴대폰 사용 설정을 저장하지 못했습니다.';

  @override
  String get ng_phone_use_intro_heading => 'Hermes가 이 휴대폰을 사용하도록 허용';

  @override
  String get ng_phone_use_intro_body =>
      'Hermes는 화면 읽기, 탭 및 입력과 함께 캘린더, 연락처, SMS/통화 초안, 알람, 위치, 알림, 클립보드를 사용할 수 있습니다. 이 기능이 켜져 있고 사용자가 허용한 범주에서만 동작하며, 변경 전에는 항상 확인합니다. 비밀번호를 읽거나 입력하지 않으며 Ares 내부에서는 동작하지 않습니다.';

  @override
  String get ng_phone_use_intro_body_ios =>
      'Hermes는 캘린더와 연락처 확인, 위치 사용, 링크 및 앱 열기, 메시지·통화 초안 작성, 클립보드 사용을 할 수 있습니다. 이 기능이 켜져 있고 사용자가 허용한 범주에서만 동작하며, 변경 전에는 항상 확인합니다.';

  @override
  String get ng_phone_use_play_note =>
      'Google Play 버전의 Ares에는 화면 읽기와 화면 제어가 포함되어 있지 않습니다.';

  @override
  String get ng_phone_use_intro_servers =>
      '기기 내 Hermes: 별도 설치 없이 바로 작동합니다. client-toolsets 패치와 ares_phone 플러그인이 이미 포함되어 있습니다.\n원격 Hermes 서버: 서버에 client-toolsets 패치와 ares_phone 플러그인이 필요합니다.';

  @override
  String get ng_phone_use_intro_servers_ios =>
      '원격 Hermes 서버: 서버에 client-toolsets 패치와 ares_phone 플러그인이 필요합니다.';

  @override
  String get ng_phone_use_remote_guide_link => '원격 Hermes 서버에서 휴대폰 사용 설정하기';

  @override
  String get ng_phone_use_master_on => '켜짐. 새 채팅에서 아래 범주를 사용할 수 있습니다.';

  @override
  String get ng_phone_use_master_off => '꺼짐. Hermes가 이 휴대폰을 사용할 수 없습니다.';

  @override
  String get ng_phone_use_section_android_access => 'Android 접근 권한';

  @override
  String get ng_phone_use_section_permissions => '권한';

  @override
  String get ng_phone_use_reset_disclosures => '동의 초기화';

  @override
  String get ng_phone_use_section_categories => 'Hermes에 허용할 항목';

  @override
  String get ng_phone_use_section_activity => '활동';

  @override
  String get ng_phone_use_clear_activity => '지우기';

  @override
  String get ng_phone_use_no_activity => '아직 휴대폰 작업 기록이 없습니다.';

  @override
  String get ng_phone_use_allow_without_asking => '묻지 않고 허용';

  @override
  String get ng_phone_use_access_open => '열기';

  @override
  String get ng_phone_use_status_on => '켜짐';

  @override
  String get ng_phone_use_status_granted => '허용됨';

  @override
  String get ng_phone_use_access_a11y_title => '접근성 서비스';

  @override
  String get ng_phone_use_access_a11y_fix =>
      '화면을 읽고 제어하는 데 필요합니다. \"Ares phone use\"를 켜세요.';

  @override
  String get ng_phone_use_access_notifications_title => '알림 접근 권한';

  @override
  String get ng_phone_use_access_notifications_fix => '선택 사항: 알림을 읽을 때만 필요합니다.';

  @override
  String get ng_phone_use_access_calendar_title => '캘린더 권한';

  @override
  String get ng_phone_use_access_calendar_fix => '선택 사항: 일정을 읽을 때 필요합니다.';

  @override
  String get ng_phone_use_access_contacts_title => '연락처 권한';

  @override
  String get ng_phone_use_access_contacts_fix => '선택 사항: 연락처를 검색할 때 필요합니다.';

  @override
  String get ng_phone_use_access_location_title => '위치 권한';

  @override
  String get ng_phone_use_access_location_fix => '선택 사항: 위치 확인에 필요합니다.';

  @override
  String get ng_phone_use_location_precise => '정확한 위치';

  @override
  String get ng_phone_use_location_approximate => '대략적인 위치';

  @override
  String get ng_phone_use_cat_screen_read_title => '화면 읽기';

  @override
  String get ng_phone_use_cat_screen_read_desc => '화면 내용 및 스크린샷(접근성 서비스 필요)';

  @override
  String get ng_phone_use_cat_screen_control_title => '화면 제어';

  @override
  String get ng_phone_use_cat_screen_control_desc => '탭, 입력, 스와이프, 스크롤, 뒤로/홈';

  @override
  String get ng_phone_use_cat_apps_title => '앱 및 링크 열기';

  @override
  String get ng_phone_use_cat_apps_desc => '이름으로 앱 실행, 웹 링크 열기';

  @override
  String get ng_phone_use_cat_apps_desc_ios => 'URL 스킴으로 앱 열기, 웹 링크 열기';

  @override
  String get ng_phone_use_cat_calendar_title => '캘린더';

  @override
  String get ng_phone_use_cat_calendar_desc => '일정 읽기, 새 일정은 캘린더에서 열어 저장';

  @override
  String get ng_phone_use_cat_contacts_title => '연락처';

  @override
  String get ng_phone_use_cat_contacts_desc => '이름, 전화번호, 이메일 검색';

  @override
  String get ng_phone_use_cat_messaging_title => 'SMS 및 통화 초안';

  @override
  String get ng_phone_use_cat_messaging_desc =>
      '초안 또는 다이얼러를 엽니다(전송/통화는 사용자가 누름)';

  @override
  String get ng_phone_use_cat_alarms_title => '알람 및 타이머';

  @override
  String get ng_phone_use_cat_alarms_desc => '알람 또는 타이머로 시계 앱 열기';

  @override
  String get ng_phone_use_cat_location_title => '위치';

  @override
  String get ng_phone_use_cat_location_desc => '마지막으로 알려진 위치(GPS를 켜지 않음)';

  @override
  String get ng_phone_use_cat_location_desc_ios =>
      '앱 사용 중 1회 위치 조회(백그라운드 추적 없음)';

  @override
  String get ng_phone_use_cat_notifications_title => '알림';

  @override
  String get ng_phone_use_cat_notifications_desc => '현재 알림 읽기(알림 접근 권한 필요)';

  @override
  String get ng_phone_use_cat_clipboard_title => '클립보드';

  @override
  String get ng_phone_use_cat_clipboard_desc => '텍스트 읽기 및 복사';

  @override
  String get ng_phone_use_disclosure_accessibility_title => '접근성 권한 안내';

  @override
  String get ng_phone_use_disclosure_accessibility_body =>
      'Hermes에 화면 읽기 또는 제어를 요청하면 Ares는 Android 접근성 서비스를 사용하여 화면의 텍스트, 상호작용 요소, 실행 중인 앱 이름 및(요청 시) 스크린샷을 읽고, 사용자를 대신해 탭·입력·스와이프·스크롤·탐색을 수행합니다. 비밀번호 입력란과 Ares 자체 화면은 항상 차단됩니다.';

  @override
  String get ng_phone_use_disclosure_notifications_title => '알림 접근 권한 안내';

  @override
  String get ng_phone_use_disclosure_notifications_body =>
      'Hermes에 알림 확인을 요청하면 Ares가 현재 활성화된 알림을 읽습니다. 알림은 백그라운드에서 저장되거나 수집되지 않습니다.';

  @override
  String get ng_phone_use_disclosure_calendar_title => '캘린더 접근 권한 안내';

  @override
  String get ng_phone_use_disclosure_calendar_body =>
      'Hermes에 일정 확인을 요청하면 Ares가 기기 캘린더에서 일정을 읽습니다(읽기 전용이며, 일정 생성 시 사용자가 저장할 수 있도록 캘린더 앱을 엽니다).';

  @override
  String get ng_phone_use_disclosure_contacts_title => '연락처 접근 권한 안내';

  @override
  String get ng_phone_use_disclosure_contacts_body =>
      'Hermes에 연락처 검색을 요청하면 Ares가 기기의 연락처 이름, 전화번호, 이메일 주소를 검색합니다.';

  @override
  String get ng_phone_use_disclosure_location_title => '위치 접근 권한 안내';

  @override
  String get ng_phone_use_disclosure_location_body =>
      'Hermes에 위치를 물어보면 Ares가 기기의 마지막으로 알려진 위치를 읽습니다(연속 GPS 추적은 켜지 않음).';

  @override
  String get ng_phone_use_disclosure_location_body_ios =>
      'Hermes에 위치를 물어보면 Ares가 앱 사용 중 1회 위치 조회를 요청합니다(연속 또는 백그라운드 추적 없음).';

  @override
  String get ng_phone_use_disclosure_usage_note =>
      '데이터 사용 방식: 휴대폰 사용과 해당 범주가 켜져 있고 요청을 처리하는 데 필요할 때만 접근합니다. 데이터는 연결한 Hermes 서버로만 전송되거나(또는 기기 내 로컬 Hermes에서 처리됨) Ares가 제3자와 공유하지 않습니다.';

  @override
  String get ng_phone_use_disclosure_not_now => '나중에';

  @override
  String get ng_phone_use_disclosure_agree => '동의 및 계속';

  @override
  String get ng_phone_use_remote_guide_title => '원격 서버 설정';

  @override
  String get ng_phone_use_remote_guide_open_github => 'GitHub에서 열기';

  @override
  String get ng_phone_use_remote_guide_browser_error => '브라우저를 열지 못했습니다.';

  @override
  String get ng_phone_use_remote_guide_load_error => '설정 가이드를 불러오지 못했습니다.';

  @override
  String get ng_phone_use_approval_title => '이 휴대폰 작업을 허용할까요?';

  @override
  String ng_phone_use_desc_tap_element(String elementId) {
    return '요소 $elementId 탭';
  }

  @override
  String ng_phone_use_desc_long_press_element(String elementId) {
    return '요소 $elementId 길게 누르기';
  }

  @override
  String ng_phone_use_desc_tap_at(String x, String y) {
    return '($x, $y) 탭';
  }

  @override
  String ng_phone_use_desc_long_press_at(String x, String y) {
    return '($x, $y) 길게 누르기';
  }

  @override
  String ng_phone_use_desc_type(int count, String text) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count자 입력: “$text”',
    );
    return '$_temp0';
  }

  @override
  String ng_phone_use_desc_swipe(String x1, String y1, String x2, String y2) {
    return '($x1, $y1)에서 ($x2, $y2)로 스와이프';
  }

  @override
  String ng_phone_use_desc_scroll(String direction) {
    return '$direction 방향으로 스크롤';
  }

  @override
  String ng_phone_use_desc_navigate(String action) {
    return '$action 누르기';
  }

  @override
  String ng_phone_use_desc_open_app(String app) {
    return '앱 “$app” 열기';
  }

  @override
  String ng_phone_use_desc_open_url(String url) {
    return '$url 열기';
  }

  @override
  String ng_phone_use_desc_calendar_create(String title) {
    return '“$title” 일정으로 캘린더 열기(저장은 직접 탭)';
  }

  @override
  String ng_phone_use_desc_sms_draft(String recipient) {
    return '$recipient에게 보낼 SMS 초안 열기(전송은 직접 누름)';
  }

  @override
  String ng_phone_use_desc_call_draft(String number) {
    return '$number 번호로 다이얼러 열기(통화는 직접 누름)';
  }

  @override
  String ng_phone_use_desc_timer(String seconds) {
    return '$seconds초 타이머 시작';
  }

  @override
  String get ng_phone_use_desc_show_alarms => '알람 보기';

  @override
  String ng_phone_use_desc_set_alarm(String time) {
    return '$time 알람 설정';
  }

  @override
  String ng_phone_use_desc_clipboard_write(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count자를 클립보드에 복사',
    );
    return '$_temp0';
  }

  @override
  String ng_phone_use_desc_generic(String tool) {
    return '$tool 실행';
  }

  @override
  String get ng_desktop_local_error_not_installed =>
      '이 컴퓨터에 아직 Hermes가 설치되지 않았습니다.';

  @override
  String ng_desktop_local_error_exited(String code) {
    return '시작 중 Hermes가 종료되었습니다 (종료 코드 $code).';
  }

  @override
  String ng_desktop_local_error_crashed(String code) {
    return 'Hermes가 예기치 않게 중지되었습니다 (종료 코드 $code).';
  }

  @override
  String get ng_desktop_local_error_health_timeout =>
      'Hermes가 준비되는 데 시간이 너무 오래 걸렸습니다.';

  @override
  String get ng_desktop_local_error_spawn_failed =>
      '이 컴퓨터에서 Hermes를 시작할 수 없습니다.';

  @override
  String get ng_desktop_local_account_label => '이 컴퓨터 (로컬 Hermes)';

  @override
  String get ng_desktop_local_run_on_computer => '이 컴퓨터에서 Hermes 실행';

  @override
  String get ng_desktop_local_run_subtitle =>
      '로컬 모델 또는 클라우드 공급자와 함께 Hermes를 로컬에 설치하고 실행합니다.';

  @override
  String get ng_desktop_local_badge_computer => '이 컴퓨터';

  @override
  String get ng_desktop_local_use_this_computer => '이 컴퓨터 사용';

  @override
  String ng_desktop_local_running_on_port(String port) {
    return '이 컴퓨터에서 실행 중 (포트 $port)';
  }

  @override
  String get ng_desktop_local_resuming_title => '이 컴퓨터에서 로컬 Hermes 시작 중';

  @override
  String get ng_desktop_local_resuming_body =>
      '이 컴퓨터의 로컬 Hermes가 준비될 때까지 기다리는 중입니다.';

  @override
  String get ng_desktop_local_connect_this_mac => '이 Mac의 Hermes에 연결';

  @override
  String get ng_desktop_local_connect_this_mac_subtitle =>
      '이 컴퓨터에서 이미 실행 중인 Hermes 대시보드(포트 9119)를 찾습니다.';

  @override
  String get ng_desktop_local_connect_this_mac_not_found =>
      'localhost 포트 9119에서 Hermes 대시보드를 찾을 수 없습니다. 먼저 이 컴퓨터에서 Hermes를 시작한 뒤 다시 시도하세요.';

  @override
  String get ng_desktop_local_connect_this_mac_found =>
      'localhost 포트 9119에서 Hermes를 찾았습니다.';

  @override
  String get ng_desktop_local_hermes_section => '이 컴퓨터의 Hermes';

  @override
  String get ng_desktop_local_notice =>
      'Ares는 이 컴퓨터의 기존 Hermes 설치와 분리된 전용 폴더에서 프라이빗 Hermes 설치를 관리합니다.';

  @override
  String get ng_desktop_local_checking => '로컬 Hermes 설치 확인 중…';

  @override
  String get ng_desktop_local_not_installed => '설치되지 않음';

  @override
  String get ng_desktop_local_not_installed_body =>
      '최신 공식 Hermes 릴리스를 Ares 전용 폴더에 다운로드하여 설치합니다.';

  @override
  String get ng_desktop_local_install => 'Hermes 설치';

  @override
  String get ng_desktop_local_installing => 'Hermes 설치 중…';

  @override
  String get ng_desktop_local_updating => 'Hermes 업데이트 중…';

  @override
  String get ng_desktop_local_cancel_install => '취소';

  @override
  String ng_desktop_local_installed_version(String version) {
    return '설치됨 (v$version)';
  }

  @override
  String get ng_desktop_local_installed_unknown => '설치됨';

  @override
  String ng_desktop_local_update_available(String version) {
    return '업데이트 가능 (v$version)';
  }

  @override
  String get ng_desktop_local_update => '업데이트';

  @override
  String ng_desktop_local_restart_pending(String version) {
    return 'Hermes $version 준비가 끝났습니다. 다시 시작하면 업데이트가 완료됩니다. 몇 초면 됩니다.';
  }

  @override
  String get ng_desktop_local_restart_update => '다시 시작하여 업데이트';

  @override
  String get ng_desktop_local_install_failed => '설치 실패';

  @override
  String ng_desktop_local_install_failed_code(String code) {
    return '설치 실패 (종료 코드 $code)';
  }

  @override
  String get ng_desktop_local_retry_install => '다시 시도';

  @override
  String get ng_desktop_local_view_log => '로그 보기';

  @override
  String get ng_desktop_local_log_title => '로컬 Hermes 로그';

  @override
  String get ng_desktop_local_log_install_tab => '설치 프로그램';

  @override
  String get ng_desktop_local_log_server_tab => '서버';

  @override
  String get ng_desktop_local_log_empty => '아직 로그 출력이 없습니다.';

  @override
  String get ng_desktop_local_log_copied => '로그 복사됨';

  @override
  String get ng_desktop_local_models_section => '로컬 모델';

  @override
  String get ng_desktop_local_models_start_hint =>
      '하드웨어 호환성을 확인하고 모델을 다운로드하며 로컬 모델 서버를 관리하려면 위에서 로컬 Hermes를 시작하세요.';

  @override
  String get ng_desktop_local_models_unavailable =>
      '이 Hermes 버전은 로컬 모델 API를 지원하지 않습니다. 로컬 모델을 관리하려면 Hermes를 업데이트하세요.';

  @override
  String get ng_desktop_local_hardware_title => '하드웨어 및 엔진';

  @override
  String ng_desktop_local_hardware_unified(String vram) {
    return '통합 메모리: $vram';
  }

  @override
  String ng_desktop_local_hardware_vram(String vram) {
    return 'GPU 메모리: $vram';
  }

  @override
  String ng_desktop_local_hardware_ram(String available, String total) {
    return '시스템 RAM: $total 중 $available 사용 가능';
  }

  @override
  String ng_desktop_local_engine_installed(String backend) {
    return '로컬 모델 엔진 준비됨 ($backend)';
  }

  @override
  String get ng_desktop_local_engine_not_installed => '로컬 모델 엔진이 아직 설치되지 않음';

  @override
  String get ng_desktop_local_engine_install => '엔진 설치';

  @override
  String get ng_desktop_local_server_running => '모델 서버 실행 중';

  @override
  String get ng_desktop_local_server_stopped => '모델 서버 중지됨';

  @override
  String get ng_desktop_local_server_start => '서버 시작';

  @override
  String get ng_desktop_local_server_stop => '서버 중지';

  @override
  String get ng_desktop_local_catalog_section => '모델 카탈로그';

  @override
  String get ng_desktop_local_catalog_empty => '사용 가능한 카탈로그 모델이 없습니다.';

  @override
  String get ng_desktop_local_custom_models_section => '다운로드 및 가져온 모델';

  @override
  String get ng_desktop_local_phone_section => '소형 모델';

  @override
  String ng_desktop_local_phone_ram(String ram) {
    return 'RAM $ram';
  }

  @override
  String get ng_desktop_local_phone_tools => '도구 지원';

  @override
  String get ng_desktop_local_phone_chat => '기본 채팅만';

  @override
  String get ng_desktop_local_pill_recommended => '추천';

  @override
  String get ng_desktop_local_pill_active => '활성';

  @override
  String get ng_desktop_local_pill_loaded => '로드됨';

  @override
  String get ng_desktop_local_pill_downloaded => '다운로드됨';

  @override
  String get ng_desktop_local_pill_too_big => '너무 큼';

  @override
  String get ng_desktop_local_pill_needs_ram => 'RAM 사용';

  @override
  String get ng_desktop_local_pill_fits_gpu => 'GPU 적합';

  @override
  String get ng_desktop_local_pill_vision => '비전';

  @override
  String get ng_desktop_local_pill_needs_engine => '엔진 업데이트 필요';

  @override
  String get ng_desktop_local_action_download => '다운로드';

  @override
  String get ng_desktop_local_action_activate => '활성화';

  @override
  String get ng_desktop_local_action_eject => '언로드';

  @override
  String get ng_desktop_local_action_delete => '삭제';

  @override
  String ng_desktop_local_delete_confirm(String model) {
    return '이 컴퓨터에서 $model 모델을 삭제할까요?';
  }

  @override
  String get ng_desktop_local_job_paused => '일시정지됨';

  @override
  String get ng_desktop_local_hf_section => 'Hugging Face GGUF 검색';

  @override
  String get ng_desktop_local_hf_hint => 'GGUF 모델 검색 (예: Qwen3, Llama, Gemma)…';

  @override
  String get ng_desktop_local_hf_search => '검색';

  @override
  String get ng_desktop_local_hf_no_results => '일치하는 GGUF 저장소를 찾을 수 없습니다.';

  @override
  String ng_desktop_local_hf_files_title(String repo) {
    return '$repo의 GGUF 파일';
  }

  @override
  String get ng_desktop_local_hf_no_files =>
      '이 저장소에서 사용할 수 있는 GGUF 파일을 찾을 수 없습니다.';

  @override
  String get ng_desktop_local_sideload_title => '로컬 GGUF 파일 가져오기';

  @override
  String get ng_desktop_local_sideload_subtitle =>
      '이 컴퓨터에 이미 있는 .gguf 파일을 가능하면 복사하지 않고 등록합니다.';

  @override
  String get ng_desktop_local_sideload_button => 'GGUF 가져오기';

  @override
  String ng_desktop_local_sideload_success(String model) {
    return '$model 가져옴';
  }

  @override
  String ng_desktop_local_catalog_engine_hint(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '최신 Hermes와 모델 엔진을 설치하면 모델 $count개가 더 표시됩니다.',
    );
    return '$_temp0';
  }

  @override
  String get ng_room_send_unsupported =>
      '이 게이트웨이는 방 메시지를 지원하지 않습니다. 게이트웨이를 업데이트한 뒤 다시 확인하세요.';

  @override
  String get ng_room_send_denied =>
      '게이트웨이가 이 방 메시지를 거부했습니다. 연결 권한을 확인한 뒤 다시 확인하세요.';

  @override
  String get ng_room_send_owner_unreachable =>
      '이 방을 소유한 게이트웨이가 응답하지 않았습니다. 사용 가능한 상태인지 확인한 뒤 다시 확인하세요.';

  @override
  String get ng_room_send_worker_unavailable =>
      '방 실행 작업자를 사용할 수 없습니다. 게이트웨이 운영자에게 작업자 점검을 요청한 뒤 다시 확인하세요. 방의 제어 상태가 작업자의 준비 상태를 의미하지는 않습니다.';

  @override
  String get ng_room_send_runtime_required =>
      '방 실행 작업자를 사용할 수 없습니다. 게이트웨이 운영자에게 작업자 점검을 요청한 뒤 다시 확인하세요.';

  @override
  String get ng_room_send_account_denied =>
      '게이트웨이가 이 방 메시지를 거부했습니다. 연결 권한과 선택한 계정을 확인한 뒤 다시 확인하세요.';

  @override
  String get ng_room_send_approval_pending =>
      '방이 승인을 기다리고 있습니다. 대기 중인 작업을 검토한 뒤 다시 확인하세요.';

  @override
  String get ng_room_send_room_missing =>
      '이 방은 더 이상 사용할 수 없습니다. 보내기 전에 방을 다시 확인하세요.';

  @override
  String get ng_room_send_unconfirmed =>
      '게이트웨이가 이 방 메시지를 확인하지 못했습니다. 재시도하기 전에 방을 다시 확인하세요.';

  @override
  String get ng_room_send_not_admitted =>
      '이 시도는 처리 대상으로 접수되지 않았습니다. 초안과 파일이 보관됩니다.';

  @override
  String get ng_room_send_unknown_kept =>
      '전달 여부가 확인되지 않았습니다. 초안과 파일이 보관됩니다. 재시도는 새 메시지를 만들지 않고 같은 메시지 ID를 사용합니다.';

  @override
  String ng_room_send_rpc_code(String explanation, int code) {
    return '$explanation (RPC $code)';
  }

  @override
  String get ng_room_execution_problem => '방 실행 중 문제가 보고되었습니다. 방 상태를 다시 확인하세요.';

  @override
  String get ng_host_browser_zoom_in => '확대';

  @override
  String get ng_host_browser_zoom_out => '축소';

  @override
  String get ng_host_browser_zoom_reset => '화면에 맞게 초기화';

  @override
  String get ng_host_browser_title => '호스트 브라우저';

  @override
  String get ng_host_browser_more_subtitle => 'Hermes가 자기 컴퓨터에서 쓰는 브라우저 보기';

  @override
  String get ng_host_browser_not_installed_title => '이 Hermes에는 설정되어 있지 않습니다';

  @override
  String get ng_host_browser_not_installed_body =>
      '이 Hermes 서버에는 ares_browser_view 플러그인이 필요합니다. 서버의 플러그인 폴더에 복사하고 활성화한 뒤 대시보드를 다시 시작하세요.';

  @override
  String get ng_host_browser_open_guide => '설정 안내 열기';

  @override
  String get ng_host_browser_not_configured_title => '이 Hermes에는 브라우저가 없습니다';

  @override
  String get ng_host_browser_not_configured_body =>
      '이 Hermes 프로필에는 Camofox 브라우저가 설정되어 있지 않습니다(CAMOFOX_URL).';

  @override
  String get ng_host_browser_unreachable_title => '브라우저가 응답하지 않습니다';

  @override
  String get ng_host_browser_unreachable_body =>
      'Hermes가 Camofox 브라우저에 연결할 수 없습니다. Hermes 컴퓨터에서 실행 중인지 확인하세요.';

  @override
  String get ng_host_browser_no_tabs_title => '열린 페이지 없음';

  @override
  String get ng_host_browser_no_tabs_body =>
      'Hermes가 브라우저 도구로 페이지를 열면 여기에 표시됩니다.';

  @override
  String get ng_host_browser_error_title => '호스트 브라우저를 불러오지 못했습니다';

  @override
  String get ng_host_browser_untitled => '제목 없는 페이지';

  @override
  String get ng_host_browser_pages => '열린 페이지';

  @override
  String get ng_host_browser_control => '제어';

  @override
  String get ng_host_browser_control_off =>
      '보기 전용입니다. 켜면 페이지를 탭하고 스크롤하고 입력할 수 있습니다.';

  @override
  String get ng_host_browser_control_on =>
      '탭과 입력은 Hermes 컴퓨터의 브라우저로 전송됩니다. Hermes가 동시에 사용 중일 수 있습니다.';

  @override
  String ng_host_browser_picture_of(String title) {
    return '$title의 실시간 화면';
  }

  @override
  String get ng_host_browser_address_hint => '웹 주소';

  @override
  String get ng_host_browser_go => '이동';

  @override
  String get ng_host_browser_type_hint => '페이지에 입력';

  @override
  String get ng_host_browser_send_text => '텍스트 보내기';

  @override
  String get ng_host_browser_back => '뒤로';

  @override
  String get ng_host_browser_forward => '앞으로';

  @override
  String get ng_host_browser_reload => '새로 고침';

  @override
  String ng_host_browser_press_key(String key) {
    return '$key 누르기';
  }

  @override
  String get ng_host_browser_tab_closed => '해당 페이지가 닫혔습니다.';

  @override
  String get ng_host_browser_address_refused =>
      '웹 주소(http 또는 https)만 열 수 있습니다.';

  @override
  String get ng_host_browser_input_refused => '브라우저가 해당 동작을 받아들이지 않았습니다.';

  @override
  String get ng_sidebar_agents_setting_title => '사이드바에 에이전트 표시';

  @override
  String get ng_sidebar_agents_setting_subtitle =>
      '최근 채팅 위에 에이전트, 그룹 채팅 및 에이전트 세션을 표시합니다';

  @override
  String get ng_sidebar_agents_expand => '에이전트 섹션 펼치기';

  @override
  String get ng_sidebar_agents_collapse => '에이전트 섹션 접기';

  @override
  String get ng_sidebar_agents_open_menu => '에이전트 열기';

  @override
  String get ng_sidebar_order => '사이드바 순서';

  @override
  String get ng_sidebar_groups_first => '그룹 먼저';

  @override
  String get ng_sidebar_agents_first => '에이전트 먼저';

  @override
  String get ng_sidebar_agents_group_chats => '그룹 채팅';

  @override
  String get ng_sidebar_agents_sessions => '에이전트 세션';

  @override
  String ng_sidebar_agents_show_all(int count) {
    return '모두 표시 ($count)';
  }

  @override
  String get ng_sidebar_agents_show_less => '간략히 표시';

  @override
  String get ng_sidebar_agents_loading => '에이전트 불러오는 중…';

  @override
  String get ng_sidebar_agents_empty => '아직 에이전트가 없습니다';

  @override
  String get ng_sidebar_agents_load_failed => '에이전트를 불러오지 못했습니다';

  @override
  String get ng_agent_browser_title => '에이전트 브라우저';

  @override
  String get ng_agent_browser_settings_subtitle =>
      '지켜보는 가운데 Hermes가 Ares 안에서 웹 페이지를 열고 조작하도록 허용';

  @override
  String get ng_agent_browser_search_terms =>
      '에이전트 브라우저 webview 미리보기 클릭 입력 자동화';

  @override
  String get ng_auto_notifications_title => 'Android Auto 메시지 알림';

  @override
  String get ng_auto_notifications_hint =>
      'Android Auto가 연결되어 있으면 이 휴대전화에서 Ares가 열려 있어도 답변이 차량으로 전송되어 읽어 주며, 음성으로 답장할 수 있습니다.';

  @override
  String get ng_auto_notifications_search_terms =>
      'android auto 자동차 운전 메시지 읽어주기 음성 답장 알림';

  @override
  String get ng_agent_browser_settings_desc =>
      'Hermes가 지켜보는 가운데 Ares 안에서 웹 페이지를 열고 읽으며 클릭하거나 입력할 수 있습니다. 페이지는 이 기기의 Ares 전용 브라우저 저장소에서 실행됩니다. 비밀번호와 카드 필드는 Hermes에게 절대 노출되지 않으며 언제든 제어권을 가져올 수 있습니다.';

  @override
  String get ng_agent_browser_not_available_linux => 'Linux에서는 사용할 수 없음';

  @override
  String get ng_agent_browser_clear_data => '브라우징 데이터 지우기';

  @override
  String get ng_agent_browser_clear_data_subtitle =>
      '이 기기의 에이전트 브라우저에 저장된 쿠키 및 사이트 저장소 삭제';

  @override
  String get ng_agent_browser_clear_data_confirm_title =>
      '에이전트 브라우저 데이터를 지울까요?';

  @override
  String get ng_agent_browser_clear_data_confirm_body =>
      '에이전트 브라우저에서 로그인한 웹사이트에서 로그아웃되며 이 기기의 쿠키와 로컬 저장소가 삭제됩니다.';

  @override
  String get ng_agent_browser_clear_data_done => '에이전트 브라우저 데이터를 지웠습니다';

  @override
  String get ng_agent_browser_hermes_driving => 'Hermes가 조작 중';

  @override
  String get ng_agent_browser_user_control => '직접 제어 중';

  @override
  String get ng_agent_browser_take_over => '제어 가져오기';

  @override
  String get ng_agent_browser_hand_back => '제어 넘기기';

  @override
  String get ng_agent_browser_take_over_hint => '상호작용하려면 제어를 가져오세요';

  @override
  String get ng_agent_browser_back => '뒤로';

  @override
  String get ng_agent_browser_forward => '앞으로';

  @override
  String get ng_agent_browser_reload => '새로고침';

  @override
  String get ng_agent_browser_stop => '불러오기 중지';

  @override
  String get ng_agent_browser_open_external => '시스템 브라우저에서 열기';

  @override
  String get ng_agent_browser_close => '에이전트 브라우저 닫기';

  @override
  String get ng_agent_browser_collapse => '에이전트 브라우저 접기';

  @override
  String get ng_agent_browser_expand => '에이전트 브라우저 열기';

  @override
  String get ng_agent_browser_url_hint => '웹 주소 입력';

  @override
  String get ng_agent_browser_edit_url => '주소 편집';

  @override
  String get ng_agent_browser_activity_title => '에이전트 활동';

  @override
  String get ng_agent_browser_activity_empty => '이 페이지에서 아직 에이전트 작업이 없습니다.';

  @override
  String get ng_agent_browser_consent_title => 'Hermes가 Ares에서 페이지를 열려고 합니다';

  @override
  String get ng_agent_browser_consent_body =>
      '에이전트 브라우저를 켜면 Hermes가 채팅 옆에서 웹 페이지를 열고 조작할 수 있습니다. 비밀번호와 카드 필드는 숨겨지며 언제든 제어권을 가져올 수 있습니다.';

  @override
  String get ng_agent_browser_consent_turn_on => '에이전트 브라우저 켜기';

  @override
  String get ng_agent_browser_consent_not_now => '나중에';

  @override
  String get ng_agent_browser_linux_notice => '에이전트 브라우저는 Linux에서 사용할 수 없습니다.';

  @override
  String get ng_agent_browser_empty_hint =>
      '위에 웹 주소를 입력해 로그인하거나 탐색한 뒤 준비되면 Hermes에게 제어를 넘기세요.';

  @override
  String get ng_agent_browser_open_menu => '에이전트 브라우저 열기';

  @override
  String get ng_agent_browser_enable_prompt_title => '에이전트 브라우저를 켤까요?';

  @override
  String get ng_agent_browser_enable_and_open => '켜고 열기';

  @override
  String get ng_agent_browser_dismiss => '닫기';

  @override
  String ng_agent_browser_act_clicked(String target) {
    return '‘$target’ 클릭';
  }

  @override
  String ng_agent_browser_act_typed(String target) {
    return '‘$target’에 입력';
  }

  @override
  String ng_agent_browser_act_hovered(String target) {
    return '‘$target’ 위에 올림';
  }

  @override
  String ng_agent_browser_act_pressed(String target) {
    return '‘$target’ 누름';
  }

  @override
  String get ng_agent_browser_act_scrolled => '페이지 스크롤';

  @override
  String get ng_agent_browser_act_read => '페이지 읽기';

  @override
  String get ng_host_browser_chat_setting_title => '채팅에 호스트 브라우저 표시';

  @override
  String get ng_host_browser_chat_setting_subtitle =>
      'Hermes가 자기 컴퓨터의 브라우저를 쓰는 동안 메시지 입력란 위에 막대를 표시합니다. 누르면 지켜볼 수 있습니다.';

  @override
  String get ng_host_browser_dock_open => '호스트 브라우저 보기';

  @override
  String get ng_host_browser_dock_using => 'Hermes가 브라우저를 사용 중';

  @override
  String get ng_host_browser_install => '이 서버에 설치';

  @override
  String get ng_host_browser_install_confirm_title => '호스트 브라우저 플러그인을 설치할까요?';

  @override
  String get ng_host_browser_install_confirm_body =>
      'Ares가 이 Hermes 서버에 github.com/rusty4444/ares에서 ares_browser_view 플러그인을 내려받아 켜 달라고 요청합니다. 이 플러그인은 Ares가 브라우저 화면을 읽는 페이지를 대시보드 자체 로그인 뒤에 추가합니다. 도구를 추가하지 않으며 모델에는 아무것도 바뀌지 않습니다.';

  @override
  String get ng_host_browser_installing => '설치 중…';

  @override
  String get ng_host_browser_install_failed => '플러그인이 설치되지 않았습니다.';

  @override
  String get ng_host_browser_restart_title => '설치됨. 다시 시작하면 완료됩니다';

  @override
  String get ng_host_browser_restart_body =>
      '플러그인이 서버에 있지만 이 Hermes는 시작할 때만 불러옵니다. 호스트에서 게이트웨이를 다시 시작한 뒤 여기로 돌아오세요. 다시 시작하면 실행 중인 채팅이 중단됩니다.';

  @override
  String get ng_host_browser_open_host => '호스트 열기';

  @override
  String get ng_host_browser_setup_link => '서버에서 설정';

  @override
  String get ng_core_handoff_title => '그룹 작업 완료';

  @override
  String get ng_core_handoff_supported => '연결된 서버는 그룹 작업 완료 인계를 지원합니다.';

  @override
  String get ng_core_handoff_update =>
      'Core 지원이 없습니다. 아래 SSH 유지보수에서 이 서버를 안전하게 업데이트할 수 있는지 확인하세요. 플러그인은 이 Core 기능을 추가할 수 없습니다.';

  @override
  String get ng_core_handoff_unknown =>
      '이 서버의 Core 기능을 확인할 수 없습니다. 업데이트는 시도되지 않았습니다.';

  @override
  String get ng_server_plugins_title => '서버 플러그인';

  @override
  String get ng_server_plugins_more_subtitle => 'Ares 기능에 필요한 것을 Hermes에 설치';

  @override
  String get ng_server_plugins_intro =>
      '이 플러그인들은 Hermes 서버에서 실행됩니다. Ares가 Hermes에 내려받아 켜 달라고 요청하며, 확인하기 전에는 아무것도 설치되지 않습니다.';

  @override
  String get ng_server_plugins_restart_note =>
      '설치 후 플러그인이 동작하지 않으면 호스트에서 게이트웨이를 다시 시작하세요. 다시 시작하면 실행 중인 채팅이 중단됩니다.';

  @override
  String get ng_server_plugins_state_on => '설치됨';

  @override
  String get ng_server_plugins_state_off => '설치됨, 꺼짐';

  @override
  String get ng_server_plugins_state_missing => '설치되지 않음';

  @override
  String get ng_server_plugins_enable => '켜기';

  @override
  String ng_server_plugins_confirm_title(String name) {
    return '$name을(를) 설치할까요?';
  }

  @override
  String ng_server_plugins_confirm_body(String name, String source) {
    return 'Ares가 이 Hermes 서버에 $source에서 $name을(를) 내려받아 켜 달라고 요청합니다.';
  }

  @override
  String ng_server_plugins_installed(String name) {
    return '$name 설치 완료.';
  }

  @override
  String get ng_server_plugins_unavailable =>
      '이 Hermes에서는 Ares로 플러그인을 나열하거나 설치할 수 없습니다.';

  @override
  String get ng_server_plugins_also_needed => '추가로 필요';

  @override
  String get ng_server_plugins_host_browser_for =>
      '호스트 브라우저: Hermes가 자기 컴퓨터에서 쓰는 브라우저를 보여 줍니다.';

  @override
  String get ng_server_plugins_camofox_for =>
      'Hermes가 조작하는 브라우저이며, 호스트 브라우저에 표시됩니다.';

  @override
  String get ng_server_plugins_camofox_note =>
      'Camofox 브라우저 서버와 Hermes 서버의 CAMOFOX_URL 설정.';

  @override
  String get ng_server_plugins_mobile_push_for => 'UnifiedPush를 통한 백그라운드 알림.';

  @override
  String get ng_server_plugins_mobile_push_note =>
      '서버의 서명 키와 설정. 푸시 설정 안내를 참고하세요.';

  @override
  String get ng_server_plugins_connector_for => '푸시 알림을 위해 이 기기를 페어링합니다.';

  @override
  String get ng_server_plugins_connector_note =>
      '커넥터가 접근할 수 있는 푸시 릴레이(예: Ares 푸시 릴레이).';

  @override
  String get ng_server_plugins_relay_for => '커넥터의 알림을 Ares로 전달합니다.';

  @override
  String get ng_server_plugins_relay_note =>
      '릴레이 서비스 자체. 서버에서 Ares 저장소의 install.sh로 시작합니다.';

  @override
  String get ng_server_plugins_phone_for =>
      '채팅이 휴대전화가 아니라 이 서버에서 실행될 때의 휴대전화 사용.';

  @override
  String get ng_server_plugins_phone_note =>
      '클라이언트 도구를 지원하는 Hermes. 오래된 서버에는 휴대전화 사용 안내의 패치가 필요합니다.';

  @override
  String ng_sidebar_agent_sessions_show(String name) {
    return '$name의 세션 보기';
  }

  @override
  String ng_sidebar_agent_sessions_hide(String name) {
    return '$name의 세션 숨기기';
  }

  @override
  String get ng_room_settings => '룸 설정';

  @override
  String get ng_room_image_section => '룸 이미지';

  @override
  String get ng_room_image_choose => '이미지 선택';

  @override
  String get ng_room_image_use_faces => '멤버 얼굴 사용';

  @override
  String get ng_room_image_device_only => '이 이미지는 이 기기에만 저장됩니다.';

  @override
  String get ng_room_image_too_large => '이미지가 너무 큽니다. 15 MB 이하의 이미지를 선택하세요.';

  @override
  String get ng_room_image_unreadable =>
      '이미지를 읽을 수 없습니다. PNG, JPEG, WebP 또는 GIF를 선택하세요.';

  @override
  String get ng_room_image_save_failed => '룸 이미지를 저장하지 못했습니다.';

  @override
  String get ng_room_name_section => '룸 이름';

  @override
  String get ng_room_name_save => '이름 저장';

  @override
  String get ng_room_name_saved => '룸 이름이 변경되었습니다.';

  @override
  String get ng_room_context_section => '룸 컨텍스트';

  @override
  String get ng_room_context_optional => '선택 사항';

  @override
  String get ng_room_purpose_label => '목적';

  @override
  String get ng_room_purpose_hint => '이 룸의 용도';

  @override
  String get ng_room_notes_label => '공유 메모';

  @override
  String get ng_room_notes_hint => '모든 멤버가 참고해야 할 배경 정보';

  @override
  String get ng_room_who_replies => '응답 주체';

  @override
  String get ng_room_routing_everyone => '모두';

  @override
  String get ng_room_routing_lead => '리드';

  @override
  String get ng_room_routing_auto => '자동';

  @override
  String get ng_room_lead_label => '리드 멤버';

  @override
  String get ng_room_lead_required => '리드 멤버를 선택하세요.';

  @override
  String get ng_room_context_next_message => '멤버들은 다음 메시지부터 이 변경 사항을 보게 됩니다.';

  @override
  String get ng_room_context_save => '컨텍스트 저장';

  @override
  String get ng_room_context_saved => '룸 컨텍스트가 저장되었습니다.';

  @override
  String ng_room_context_create_failed(String error) {
    return '룸은 만들어졌지만 컨텍스트를 저장하지 못했습니다: $error';
  }

  @override
  String get ng_room_members_section => '멤버';

  @override
  String get ng_room_members_idle_note => '룸이 유휴 상태일 때만 멤버를 변경할 수 있습니다.';

  @override
  String get ng_room_members_peer_locked => '다른 게이트웨이의 에이전트는 이 룸에 유지됩니다.';

  @override
  String get ng_room_members_save => '멤버 저장';

  @override
  String get ng_room_members_saved => '룸 멤버가 업데이트되었습니다.';

  @override
  String get ng_room_changed_reloaded => '이 룸이 변경되었습니다. 최신 설정을 다시 불러왔습니다.';

  @override
  String get ng_room_disband_section => '위험 구역';

  @override
  String get ng_room_disband => '룸 해산';

  @override
  String get ng_room_disband_hint => '해산하면 이 룸이 영구적으로 닫히고 진행 중인 작업이 중지됩니다.';

  @override
  String ng_room_disband_confirm_title(String name) {
    return '$name을(를) 해산할까요?';
  }

  @override
  String get ng_room_disband_confirm_body =>
      '이 작업은 영구적이며 되돌릴 수 없습니다. 이 룸에서 실행 중인 작업은 모두 중지됩니다.';

  @override
  String get ng_room_disbanded => '룸이 해산되었습니다.';

  @override
  String ng_room_options(String name) {
    return '$name 옵션';
  }

  @override
  String get ng_room_no_server_settings =>
      '이 Hermes 서버는 Ares에서 룸 설정 변경을 지원하지 않습니다.';

  @override
  String get ng_h1se_inbox_title => '받은편지함';

  @override
  String get ng_h1se_inbox_running => '실행 중';

  @override
  String get ng_h1se_inbox_unread => '읽지 않음';

  @override
  String ng_h1se_inbox_unread_count(int count) {
    return '읽지 않음 $count개';
  }

  @override
  String get ng_h1se_inbox_no_preview => '미리 보기가 없습니다';

  @override
  String get ng_h1se_inbox_empty_title => '받은편지함이 비어 있습니다';

  @override
  String get ng_h1se_inbox_empty_body => '받은편지함으로 전달되도록 설정된 예약 작업이 여기에 표시됩니다.';

  @override
  String get ng_h1se_inbox_load_failed => '받은편지함을 불러오지 못했습니다';

  @override
  String get ng_h1se_inbox_mark_read => '읽음으로 표시';

  @override
  String get ng_h1se_inbox_mark_unread => '읽지 않음으로 표시';

  @override
  String get ng_h1se_inbox_mark_read_failed => '읽음 상태를 업데이트하지 못했습니다';

  @override
  String get ng_h1se_inbox_search_hint => '받은편지함 필터링';

  @override
  String get ng_h1se_inbox_refresh => '받은편지함 새로고침';

  @override
  String get ng_h1se_hk_title => '세션 정리';

  @override
  String get ng_h1se_hk_subtitle => '통계, 일괄 삭제, 오래된 채팅 정리, 내보내기 및 가져오기';

  @override
  String get ng_h1se_hk_stats_section => '저장소 통계';

  @override
  String get ng_h1se_hk_stat_total => '전체';

  @override
  String get ng_h1se_hk_stat_active => '활성';

  @override
  String get ng_h1se_hk_stat_archived => '보관됨';

  @override
  String get ng_h1se_hk_stat_messages => '메시지';

  @override
  String get ng_h1se_hk_actions_section => '유지 관리';

  @override
  String ng_h1se_hk_delete_empty(int count) {
    return '빈 채팅 삭제 ($count)';
  }

  @override
  String get ng_h1se_hk_delete_empty_none => '삭제할 빈 채팅이 없습니다';

  @override
  String ng_h1se_hk_delete_empty_confirm_title(int count) {
    return '빈 채팅 $count개를 삭제할까요?';
  }

  @override
  String ng_h1se_hk_delete_empty_confirm_body(int count) {
    return '종료된 빈 채팅 $count개를 영구 삭제합니다. 활성 및 보관된 채팅은 유지됩니다.';
  }

  @override
  String ng_h1se_hk_deleted_empty_result(int count) {
    return '빈 채팅 $count개를 삭제했습니다.';
  }

  @override
  String get ng_h1se_hk_prune => '오래된 채팅 정리';

  @override
  String get ng_h1se_hk_prune_subtitle => '지정한 일수보다 오래된 종료 채팅 제거';

  @override
  String get ng_h1se_hk_prune_days_label => '기준 일수(일 이상)';

  @override
  String get ng_h1se_hk_prune_include_archived => '보관된 채팅 포함';

  @override
  String get ng_h1se_hk_prune_preview => '대상 개수 확인';

  @override
  String get ng_h1se_hk_prune_invalid_days => '1일 이상을 입력하세요.';

  @override
  String get ng_h1se_hk_prune_none_matched => '조건에 맞는 종료된 채팅이 없습니다.';

  @override
  String ng_h1se_hk_prune_confirm_title(int count) {
    return '채팅 $count개를 정리할까요?';
  }

  @override
  String ng_h1se_hk_prune_confirm_body(int count, int days) {
    return '$days일보다 오래된 종료 채팅 $count개가 영구 삭제됩니다.';
  }

  @override
  String ng_h1se_hk_prune_confirm_skipped(int skipped) {
    return '활성 채팅 $skipped개는 건너뜁니다.';
  }

  @override
  String ng_h1se_hk_prune_done(int count) {
    return '채팅 $count개를 정리했습니다.';
  }

  @override
  String get ng_h1se_hk_import => '채팅 가져오기 (JSON)';

  @override
  String get ng_h1se_hk_import_subtitle => '내보낸 세션 JSON 파일을 이 프로필로 복원';

  @override
  String ng_h1se_hk_import_done(int imported, int skipped) {
    return '$imported개 가져옴($skipped개 건너뜀).';
  }

  @override
  String get ng_h1se_hk_import_invalid => '올바른 세션 JSON 내보내기 파일이 아닙니다.';

  @override
  String get ng_h1se_hk_export_chat => '채팅을 JSON으로 내보내기';

  @override
  String get ng_h1se_hk_export_saved => '채팅을 JSON으로 내보냈습니다.';

  @override
  String get ng_h1se_hk_chats_section => '채팅';

  @override
  String get ng_h1se_hk_select_all => '모두 선택';

  @override
  String get ng_h1se_hk_clear_selection => '지우기';

  @override
  String ng_h1se_hk_delete_selected(int count) {
    return '선택 삭제 ($count)';
  }

  @override
  String ng_h1se_hk_bulk_confirm_title(int count) {
    return '채팅 $count개를 삭제할까요?';
  }

  @override
  String ng_h1se_hk_bulk_confirm_body(int count) {
    return '선택한 채팅 $count개가 영구 삭제됩니다.';
  }

  @override
  String ng_h1se_hk_bulk_deleted(int count) {
    return '채팅 $count개를 삭제했습니다.';
  }

  @override
  String ng_h1se_hk_bulk_deleted_with_skipped(int deleted, int skipped) {
    return '$deleted개 삭제됨(활성 $skipped개 건너뜀).';
  }

  @override
  String get ng_h1se_hk_unavailable => '세션 정리를 사용할 수 없음';

  @override
  String get ng_h1se_hk_unavailable_body =>
      '이 Hermes 서버는 세션 정리 엔드포인트를 지원하지 않습니다.';

  @override
  String get ng_h1se_hk_load_failed => '세션 정리 데이터를 불러오지 못했습니다';

  @override
  String get ng_h1se_undo_last_turn => '마지막 턴 실행 취소';

  @override
  String ng_h1se_undo_done(int count) {
    return '마지막 턴을 취소했습니다(메시지 $count개 제거).';
  }

  @override
  String get ng_h1se_undo_nothing => '실행 취소할 내용이 없습니다.';

  @override
  String get ng_h1se_undo_usage => '사용법: /undo [N] (양의 정수 턴 수).';

  @override
  String get ng_h1se_undo_busy_running => '먼저 현재 응답을 중지한 다음 실행 취소하세요.';

  @override
  String get ng_h1se_undo_busy_compressing =>
      '/compress 실행 중입니다. 완료된 후 다시 시도하세요.';

  @override
  String get ng_h1se_queue_held_banner => '중지 후 대기열이 보류됨';

  @override
  String ng_h1se_queue_held_count(int count) {
    return '중지 후 대기열이 보류됨 ($count개 대기)';
  }

  @override
  String get ng_h1se_queue_resume => '대기열 재개';

  @override
  String get ng_h1se_queue_resumed => '대기열을 재개했습니다.';

  @override
  String get ng_h1se_queue_held_subtitle =>
      '재개하거나 새 메시지를 보낼 때까지 대기 중인 메시지가 일시 중지됩니다.';

  @override
  String get ng_h1tt_show_all => '모두 보기';

  @override
  String ng_h1tt_show_all_with_size(String size) {
    return '모두 보기 ($size)';
  }

  @override
  String get ng_h1tt_loading_full_message => '전체 메시지를 불러오는 중…';

  @override
  String get ng_h1tt_full_message_failed => '전체 메시지를 불러올 수 없습니다';

  @override
  String get ng_h1tt_retry => '다시 시도';

  @override
  String get ng_h1tt_load_more_prompts => '프롬프트 더 불러오기';

  @override
  String get ng_h1tt_viewing_earlier_history => '이전 기록 보는 중';

  @override
  String get ng_h1tt_jump_to_latest => '최신으로 이동';

  @override
  String get ng_h1tt_jump_to_bottom => '맨 아래로 이동';

  @override
  String ng_h1tt_timeline_count(int loaded, int total) {
    return '프롬프트 $loaded/$total개';
  }

  @override
  String get ng_h1tt_timeline_loading_page => '프롬프트로 이동하는 중…';

  @override
  String get ng_h1tt_timeline_jump_failed => '대화 기록의 해당 부분을 불러올 수 없습니다';

  @override
  String ng_h1tt_sticky_prompt_label(String preview) {
    return '프롬프트로 이동: $preview';
  }

  @override
  String get ng_h1tt_timeline_rail_label => '대화 타임라인';

  @override
  String ng_h1tt_timeline_marker_label(int index, int total, String preview) {
    return '프롬프트 $index/$total: $preview';
  }

  @override
  String ng_h1tt_timeline_position(int index, int total) {
    return '$index / $total';
  }

  @override
  String get ng_h1pa_search_hint => '명령을 검색하거나 세션 ID를 붙여넣으세요';

  @override
  String ng_h1pa_cache_warm(String time) {
    return '프롬프트 캐시 유효: $time 남음';
  }

  @override
  String get ng_h1pa_cache_cold => '프롬프트 캐시 만료';

  @override
  String ng_h1pa_turn_time(String time) {
    return '턴 경과 시간: $time';
  }

  @override
  String ng_h1ad_mcp_remove_server_title(String name) {
    return '$name을(를) 제거할까요?';
  }

  @override
  String ng_h1ad_mcp_remove_server_body(String name) {
    return '이 프로필의 MCP 서버 목록에서 $name을(를) 제거합니다.';
  }

  @override
  String get ng_h1ad_mcp_sign_in => '로그인';

  @override
  String ng_h1ad_mcp_oauth_title(String name) {
    return '$name에 로그인';
  }

  @override
  String get ng_h1ad_mcp_oauth_starting => 'OAuth 로그인을 시작하는 중...';

  @override
  String get ng_h1ad_mcp_oauth_waiting => '브라우저에서 로그인을 완료한 뒤 여기로 돌아오세요.';

  @override
  String get ng_h1ad_mcp_oauth_open_browser => '브라우저에서 열기';

  @override
  String get ng_h1ad_mcp_oauth_browser_failed =>
      '브라우저를 자동으로 열 수 없습니다. 아래 링크를 직접 여세요:';

  @override
  String ng_h1ad_mcp_oauth_approved(String name) {
    return '$name에 로그인되었습니다.';
  }

  @override
  String ng_h1ad_mcp_oauth_approved_tools(String name, int count) {
    return '$name에 로그인되었습니다(도구 $count개 사용 가능).';
  }

  @override
  String ng_h1ad_mcp_oauth_failed(String error) {
    return '로그인 실패: $error';
  }

  @override
  String get ng_h1ad_mcp_oauth_timeout => '브라우저 인증 대기 시간이 초과되었습니다.';

  @override
  String get ng_h1ad_mcp_oauth_cancelled => '로그인이 취소되었습니다.';

  @override
  String get ng_h1ad_mcp_tool_filter => '도구 필터';

  @override
  String ng_h1ad_mcp_tool_filter_title(String name) {
    return '$name의 도구 필터';
  }

  @override
  String get ng_h1ad_mcp_filter_mode => '필터 모드';

  @override
  String get ng_h1ad_mcp_filter_all => '모든 도구';

  @override
  String get ng_h1ad_mcp_filter_include => '지정한 도구만 포함';

  @override
  String get ng_h1ad_mcp_filter_exclude => '지정한 도구 제외';

  @override
  String get ng_h1ad_mcp_filter_names_label => '도구 이름(줄당 하나 또는 쉼표로 구분)';

  @override
  String get ng_h1ad_mcp_filter_load_tools => '서버 도구 불러오기';

  @override
  String ng_h1ad_mcp_filter_summary_include(int count) {
    return '포함: $count';
  }

  @override
  String ng_h1ad_mcp_filter_summary_exclude(int count) {
    return '제외: $count';
  }

  @override
  String ng_h1ad_mcp_plugin_badge(String plugin) {
    return '플러그인: $plugin';
  }

  @override
  String get ng_h1ad_mcp_oauth_badge => 'OAuth';

  @override
  String get ng_h1ad_mcp_error_not_removed => '서버가 제거되지 않았습니다.';

  @override
  String get ng_h1ad_mcp_error_oauth_missing => '게이트웨이에서 OAuth 흐름을 반환하지 않았습니다.';

  @override
  String get ng_h1ad_mcp_error_invalid_auth_url => '게이트웨이가 잘못된 인증 URL을 반환했습니다.';

  @override
  String get ng_h1ad_mcp_error_filter_not_saved => '도구 필터가 저장되지 않았습니다.';

  @override
  String get ng_h1ad_ts_api_keys => 'API 키';

  @override
  String get ng_h1ad_ts_api_keys_note => '키는 쓰기 전용이며 앱으로 다시 읽혀 오지 않습니다.';

  @override
  String get ng_h1ad_ts_key_set => '설정됨';

  @override
  String get ng_h1ad_ts_key_not_set => '설정되지 않음';

  @override
  String get ng_h1ad_ts_key_hint_replace => '교체할 새 값 입력';

  @override
  String get ng_h1ad_ts_key_hint_enter => 'API 키 입력';

  @override
  String get ng_h1ad_ts_save_keys => 'API 키 저장';

  @override
  String get ng_h1ad_ts_keys_saved => 'API 키가 저장되었습니다.';

  @override
  String get ng_h1ad_ts_model_section => '모델';

  @override
  String get ng_h1ad_ts_model_label => '생성 모델';

  @override
  String get ng_h1ad_ts_model_saved => '모델이 업데이트되었습니다.';

  @override
  String get ng_h1ad_ts_error_enter_key => 'API 키를 하나 이상 입력하세요.';

  @override
  String get ng_h1ad_ts_error_toggle_failed => '도구 세트를 업데이트할 수 없습니다.';

  @override
  String get ng_h1ad_ts_error_keys_not_saved => 'API 키가 저장되지 않았습니다.';

  @override
  String get ng_h1ad_ts_error_choose_model => '모델을 선택하세요.';

  @override
  String get ng_h1ad_ts_error_model_not_saved => '모델이 저장되지 않았습니다.';

  @override
  String get ng_h1ad_hub_check_updates => '업데이트 확인';

  @override
  String get ng_h1ad_hub_checking_updates => '업데이트를 확인하는 중...';

  @override
  String ng_h1ad_hub_updates_available(int count) {
    return '스킬 업데이트 $count개 사용 가능';
  }

  @override
  String get ng_h1ad_hub_no_updates => '모든 허브 스킬이 최신 상태입니다.';

  @override
  String get ng_h1ad_hub_update_badge => '업데이트 가능';

  @override
  String get ng_h1ad_hub_section_title => 'Skills Hub';

  @override
  String get ng_h1ad_hub_tab_official => '공식 카탈로그';

  @override
  String get ng_h1ad_hub_tab_search => '허브 검색';

  @override
  String get ng_h1ad_hub_source_label => '소스';

  @override
  String get ng_h1ad_hub_source_all => '모든 소스';

  @override
  String ng_h1ad_hub_source_rate_limited(String label) {
    return '$label (요청 한도 초과)';
  }

  @override
  String get ng_h1ad_hub_search_label => '스킬 검색';

  @override
  String get ng_h1ad_hub_search_button => '검색';

  @override
  String get ng_h1ad_hub_featured => '추천';

  @override
  String get ng_h1ad_hub_no_results => '일치하는 스킬을 찾을 수 없습니다.';

  @override
  String get ng_h1ad_hub_empty_official => '공식 선택 스킬을 찾을 수 없습니다.';

  @override
  String ng_h1ad_hub_timed_out(String sources) {
    return '일부 소스에서 시간이 초과되었습니다: $sources';
  }

  @override
  String get ng_h1ad_hub_preview => '미리보기';

  @override
  String get ng_h1ad_hub_preview_loading => '스킬 미리보기를 불러오는 중...';

  @override
  String ng_h1ad_hub_preview_files(int count) {
    return '파일 ($count)';
  }

  @override
  String get ng_h1ad_hub_preview_empty_md => '이 스킬에는 SKILL.md 내용이 없습니다.';

  @override
  String get ng_h1ad_hub_installed => '설치됨';

  @override
  String ng_h1ad_hub_uninstall_title(String name) {
    return '$name을(를) 제거할까요?';
  }

  @override
  String ng_h1ad_hub_uninstall_body(String name) {
    return '이 프로필에서 허브 스킬 $name을(를) 제거합니다.';
  }

  @override
  String get ng_h1ad_hub_uninstall => '제거';

  @override
  String get ng_h1ad_hub_error_preview_missing => '스킬 미리보기가 반환되지 않았습니다.';

  @override
  String get ng_h1ad_mcp_edit_config => '설정 편집';

  @override
  String get ng_h1ad_mcp_config_title => 'MCP 설정';

  @override
  String get ng_h1ad_mcp_config_hint =>
      'config.yaml의 mcp_servers 섹션을 편집합니다. 플러그인에서 제공하는 서버는 별도로 관리됩니다.';

  @override
  String get ng_h1ad_mcp_config_loading => '설정을 불러오는 중...';

  @override
  String get ng_h1ad_mcp_config_save => '저장';

  @override
  String get ng_h1ad_mcp_config_saving => '저장 중...';

  @override
  String get ng_h1ad_mcp_config_discard_title => '저장하지 않은 변경 사항을 버릴까요?';

  @override
  String get ng_h1ad_mcp_config_discard_body => 'MCP 설정에 대한 변경 사항이 저장되지 않았습니다.';

  @override
  String get ng_h1ad_mcp_config_keep_editing => '계속 편집';

  @override
  String get ng_h1ad_mcp_config_discard => '버리기';

  @override
  String ng_h1ad_mcp_config_parse_error(int line, int column, String error) {
    return '$line행 $column열의 JSON이 올바르지 않습니다: $error';
  }

  @override
  String get ng_h1ad_mcp_config_root_object => '설정은 JSON 객체여야 합니다.';

  @override
  String get ng_h1ad_mcp_config_wrap_server =>
      '서버 항목을 서버 이름과 함께 mcpServers 아래에 넣어 주세요.';

  @override
  String get ng_h1ad_mcp_config_wrapper_object =>
      'mcpServers는 서버 이름과 설정을 매핑하는 JSON 객체여야 합니다.';

  @override
  String get ng_h1ad_mcp_config_entry_name_empty =>
      '각 MCP 서버에는 비어 있지 않은 이름이 필요합니다.';

  @override
  String ng_h1ad_mcp_config_entry_object(String name) {
    return '서버 \'$name\'은(는) JSON 객체여야 합니다.';
  }

  @override
  String ng_h1ad_mcp_config_redacted_notice(String fields) {
    return '불러오는 중 일부 자격 증명 값이 가려졌습니다($fields). 저장하기 전에 실제 시크릿이나 환경 변수 참조로 교체하세요.';
  }

  @override
  String ng_h1ad_mcp_config_redacted_refuse(String fields) {
    return '가려진 자격 증명 값은 저장할 수 없습니다($fields). 실제 시크릿이나 환경 변수 참조로 교체하세요.';
  }

  @override
  String get ng_h1ad_mcp_error_config_not_saved => 'MCP 설정을 저장하지 못했습니다.';

  @override
  String get ng_h1ad_mcp_error_redacted_credentials =>
      '가려진 자격 증명 값은 저장할 수 없습니다. 실제 시크릿이나 환경 변수 참조로 교체하세요.';

  @override
  String get ng_h1ad_skill_new => '새 스킬';

  @override
  String get ng_h1ad_skill_create_title => '새 스킬';

  @override
  String get ng_h1ad_skill_create_hint => '이 프로필에 로컬 SKILL.md를 생성합니다.';

  @override
  String get ng_h1ad_skill_name_label => '이름';

  @override
  String get ng_h1ad_skill_name_hint => 'my-skill';

  @override
  String get ng_h1ad_skill_category_label => '카테고리(선택 사항)';

  @override
  String get ng_h1ad_skill_category_hint => 'devops';

  @override
  String get ng_h1ad_skill_description_label => '설명';

  @override
  String get ng_h1ad_skill_description_helper =>
      '짧은 트리거 문장(기본 인덱스 한도 60자, 최대 1024자).';

  @override
  String get ng_h1ad_skill_body_label => '지침(SKILL.md 본문)';

  @override
  String get ng_h1ad_skill_create_button => '스킬 생성';

  @override
  String get ng_h1ad_skill_creating => '생성 중...';

  @override
  String get ng_h1ad_skill_discard_title => '새 스킬을 버릴까요?';

  @override
  String get ng_h1ad_skill_discard_body => '작성 중인 스킬이 아직 생성되지 않았습니다.';

  @override
  String get ng_h1ad_skill_err_name_required => '스킬 이름은 필수입니다.';

  @override
  String ng_h1ad_skill_err_name_too_long(int max) {
    return '스킬 이름은 최대 $max자까지 입력할 수 있습니다.';
  }

  @override
  String get ng_h1ad_skill_err_name_invalid =>
      '소문자, 숫자, 하이픈, 마침표, 밑줄만 사용하고 문자나 숫자로 시작하세요.';

  @override
  String ng_h1ad_skill_err_category_too_long(int max) {
    return '카테고리는 최대 $max자까지 입력할 수 있습니다.';
  }

  @override
  String get ng_h1ad_skill_err_category_invalid =>
      '카테고리는 소문자, 숫자, 하이픈, 마침표, 밑줄로 이루어진 단일 이름이어야 합니다.';

  @override
  String get ng_h1ad_skill_err_description_required => '설명은 필수입니다.';

  @override
  String ng_h1ad_skill_err_description_too_long(int max) {
    return '설명은 최대 $max자까지 입력할 수 있습니다.';
  }

  @override
  String get ng_h1ad_skill_err_body_required => '스킬 지침은 필수입니다.';

  @override
  String ng_h1ad_skill_err_content_too_long(int max) {
    return 'SKILL.md 내용이 $max자를 초과했습니다.';
  }

  @override
  String get ng_h1ad_skill_error_not_created => '스킬을 생성하지 못했습니다.';

  @override
  String ng_h1cr_remove_reference(String label) {
    return '$label 제거';
  }

  @override
  String get ng_h1cr_mention_session_meta => '이전 채팅 연결';

  @override
  String get ng_h1cr_no_matching_sessions => '일치하는 채팅이 없습니다';

  @override
  String get ng_h1cr_untitled_chat => '제목 없는 채팅';

  @override
  String get ng_h1cr_add_to_chat => '채팅에 추가';

  @override
  String get ng_h1ev_restoring_history => '채팅 기록을 복원하는 중…';

  @override
  String get ng_h1ev_restore_history_failed => '채팅 기록을 복원하지 못했습니다.';

  @override
  String get ng_h1vs_streaming_dictation_live => '실시간 받아쓰기';

  @override
  String get ng_h1vs_streaming_tts_speaking => '실시간 읽기 중';

  @override
  String get ng_h1vs_stop_speaking => '읽기 중지';

  @override
  String get ng_h1ba_annotate_button => '주석';

  @override
  String get ng_h1ba_annotate_stop => '주석 중지';

  @override
  String get ng_h1ba_annotate_banner_hint => '요소를 탭하거나 영역을 드래그해 핀을 추가하세요';

  @override
  String ng_h1ba_annotate_add_to_chat(int count) {
    return '채팅에 추가 ($count)';
  }

  @override
  String ng_h1ba_annotate_pin_area(int width, int height) {
    return '영역 ($width×$height)';
  }

  @override
  String ng_h1ba_annotate_remove_pin(int number) {
    return '핀 $number 제거';
  }

  @override
  String ng_h1ba_annotate_pin_dialog_title(int number) {
    return '핀 $number';
  }

  @override
  String get ng_h1ba_annotate_note_hint => 'Hermes에게 남길 메모를 입력하세요…';

  @override
  String get ng_h1ba_annotate_save_note => '저장';

  @override
  String ng_h1ba_annotate_cap_reached(int max) {
    return '핀 한도에 도달했습니다 ($max)';
  }

  @override
  String get ng_h1ba_annotate_no_screenshot_platform =>
      '이 플랫폼에서는 스크린샷을 지원하지 않습니다';

  @override
  String get ng_h1ba_annotate_no_screenshot_secret => '민감한 필드로 인해 스크린샷 생략됨';

  @override
  String get ng_h1ba_annotate_no_screenshot_failed => '스크린샷을 사용할 수 없음';

  @override
  String get ng_h1ba_annotate_added_to_chat => '채팅 초안에 추가됨';

  @override
  String get ng_h1ba_annotate_failed => '주석 모드를 시작할 수 없습니다';

  @override
  String get ng_h1ba_annotate_done => '완료';

  @override
  String get ng_h1ba_annotate_no_screenshot_zoom =>
      '페이지 확대/축소 또는 뷰포트 불일치로 스크린샷 생략됨';

  @override
  String get ng_h1mg_wa_setup_title => 'QR 코드로 WhatsApp 연결';

  @override
  String get ng_h1mg_wa_setup_subtitle => '이 프로필에서 QR 코드로 WhatsApp을 페어링합니다';

  @override
  String get ng_h1mg_wa_mode_label => 'WhatsApp 모드';

  @override
  String get ng_h1mg_wa_mode_bot => '전용 봇';

  @override
  String get ng_h1mg_wa_mode_self_chat => '셀프 채팅';

  @override
  String get ng_h1mg_wa_allowed_users_label => '허용된 전화번호(선택 사항, 쉼표로 구분)';

  @override
  String get ng_h1mg_wa_reset_session => '기존 WhatsApp 세션 교체';

  @override
  String get ng_h1mg_wa_start => 'QR 페어링 시작';

  @override
  String get ng_h1mg_wa_cancel => '페어링 취소';

  @override
  String get ng_h1mg_wa_starting => 'WhatsApp 페어링을 시작하는 중…';

  @override
  String get ng_h1mg_wa_installing => 'WhatsApp 브리지를 설치하는 중…';

  @override
  String get ng_h1mg_wa_scan_hint =>
      '휴대전화에서 WhatsApp을 열고 연결된 기기를 탭한 뒤 이 코드를 스캔하세요.';

  @override
  String get ng_h1mg_wa_qr_semantics => 'WhatsApp 페어링 QR 코드';

  @override
  String get ng_h1mg_wa_connected => 'WhatsApp 연결됨';

  @override
  String ng_h1mg_wa_linked_account(String account) {
    return '연결된 계정: $account';
  }

  @override
  String get ng_h1mg_wa_apply => 'WhatsApp 저장 및 활성화';

  @override
  String get ng_h1mg_wa_expired =>
      '이 WhatsApp QR 코드가 만료되었습니다. 새 페어링을 시작해 다시 시도하세요.';

  @override
  String get ng_h1mg_wa_start_again => '다시 시작';

  @override
  String get ng_h1mg_wa_busy => '다른 WhatsApp 설정이 진행 중이거나 WhatsApp이 현재 사용 중입니다.';

  @override
  String get ng_h1mg_wa_not_ready =>
      'WhatsApp이 페어링을 마무리하는 중입니다. 잠시 후 다시 저장해 보세요.';

  @override
  String get ng_h1mg_wa_failed => 'WhatsApp 페어링에 실패했습니다. 새 페어링을 시작해 다시 시도하세요.';

  @override
  String get ng_h1mg_wa_saved_restarting =>
      'WhatsApp이 저장되고 활성화되었습니다. 게이트웨이 재시작을 요청했습니다.';

  @override
  String get ng_h1mg_wa_saved_restart_required =>
      'WhatsApp이 저장되고 활성화되었습니다. 게이트웨이 재시작이 여전히 필요합니다.';

  @override
  String get ng_h1mg_wa_cancelled => 'WhatsApp 페어링이 취소되었습니다.';

  @override
  String get ng_h1mg_wa_poll_retrying => 'WhatsApp을 계속 기다리는 중입니다. 다시 시도 중…';

  @override
  String get ng_h1mg_wa_close => '닫기';

  @override
  String get ng_h1mg_room_members_range_note => '대화방에는 2~6명의 멤버를 둘 수 있습니다.';

  @override
  String get ng_h1mg_room_members_max_reached => '최대 6명의 멤버가 선택되었습니다.';

  @override
  String get ng_h1mg_room_pending_actions_title => '대기 중인 대화방 작업';

  @override
  String ng_h1mg_room_approval_prompt(String name) {
    return '$name의 승인이 필요합니다';
  }

  @override
  String get ng_h1mg_room_approval_action_label => '작업';

  @override
  String get ng_h1mg_room_approval_command_label => '명령어';

  @override
  String get ng_h1mg_room_approval_details_missing =>
      '승인 세부 정보가 불완전합니다. 허용하기 전에 새로고침하세요.';

  @override
  String get ng_h1mg_room_approval_allow_once => '한 번 허용';

  @override
  String get ng_h1mg_room_approval_deny => '거부';

  @override
  String get ng_h1mg_room_approval_blocks_send =>
      '새 메시지를 보내기 전에 대기 중인 승인을 처리하세요.';

  @override
  String ng_h1mg_room_retry_prompt(String name) {
    return '$name의 재시도 확인이 필요합니다';
  }

  @override
  String get ng_h1mg_room_retry_action => '다시 시도';

  @override
  String ng_h1mg_room_discard_prompt(String name) {
    return '$name에 상태가 불확실한 턴이 있습니다';
  }

  @override
  String get ng_h1mg_room_discard_action => '버리기';

  @override
  String get ng_h1mg_room_discard_confirm_title => '불확실한 턴을 버릴까요?';

  @override
  String ng_h1mg_room_discard_confirm_body(String name) {
    return '$name의 턴이 이미 시작되었을 수 있습니다. 버리면 이 대화방에서 제거됩니다.';
  }

  @override
  String ng_h1mg_room_continue_paused(int count) {
    return '메시지 $count개 후 일시 중지됨';
  }

  @override
  String get ng_h1mg_room_continue_action => '계속';

  @override
  String get ng_h1mg_room_continued_notice => '토론을 계속합니다';

  @override
  String get ng_h1mg_room_attach_file => '파일 첨부';

  @override
  String get ng_h1mg_room_uploading_attachment => '첨부 파일 업로드 중…';

  @override
  String get ng_h1mg_room_attachment_too_large => '첨부 파일이 15MB 제한을 초과합니다.';

  @override
  String get ng_h1mg_room_attachment_limit_reached =>
      '메시지당 최대 8개의 첨부 파일까지 가능합니다.';

  @override
  String get ng_h1mg_room_attachment_upload_failed => '첨부 파일을 업로드할 수 없습니다.';

  @override
  String ng_h1mg_room_attachment_download(String name) {
    return '$name 다운로드';
  }

  @override
  String ng_h1mg_room_attachment_saved(String name) {
    return '$name을(를) 저장했습니다.';
  }

  @override
  String get ng_h1mg_room_attachment_download_failed => '첨부 파일을 다운로드할 수 없습니다.';

  @override
  String ng_h1mg_room_remove_attachment(String name) {
    return '$name 제거';
  }

  @override
  String ng_h1mg_room_action_failed(String detail) {
    return '대화방 작업 실패: $detail';
  }

  @override
  String get ng_h1mg_room_disbanded_notice => '이 대화방은 해산되어 읽기 전용입니다.';

  @override
  String get ng_h1mg_channel_test_action => '연결 테스트';

  @override
  String get ng_h1mg_channel_testing => '테스트 중…';

  @override
  String get ng_h1mg_channel_test_unsupported =>
      '이 게이트웨이에서는 연결 테스트를 지원하지 않습니다.';

  @override
  String get ng_h1mg_channel_test_failed => '연결을 테스트할 수 없습니다.';

  @override
  String get ng_h1mg_channel_relay_managed_badge => '공유 봇 릴레이';

  @override
  String get ng_h1mg_catalog_section_title => '사용 가능한 메시징 플랫폼';

  @override
  String get ng_h1mg_catalog_badge_official => '공식';

  @override
  String get ng_h1mg_catalog_badge_verified => '검증됨';

  @override
  String get ng_h1mg_catalog_disclosure_label => '참고';

  @override
  String get ng_h1mg_catalog_install_action => '설치';

  @override
  String get ng_h1mg_catalog_installing => '설치 중…';

  @override
  String ng_h1mg_catalog_install_confirm_title(String title) {
    return '$title을(를) 설치할까요?';
  }

  @override
  String ng_h1mg_catalog_install_confirm_body(String title, String scope) {
    return '$scope에 $title 메시징 플러그인을 설치하고 활성화할까요?';
  }

  @override
  String ng_h1mg_catalog_blocked_command(String command) {
    return '터미널에서 설치: $command';
  }

  @override
  String ng_h1mg_catalog_installed_success(String title) {
    return '$title을(를) 설치하고 활성화했습니다.';
  }

  @override
  String ng_h1mg_catalog_install_failed(String title) {
    return '$title을(를) 설치할 수 없습니다.';
  }

  @override
  String get ng_h1mg_relay_section_title => 'Messaging Relay';

  @override
  String get ng_h1mg_relay_section_subtitle => '이 게이트웨이의 공유 봇에 채팅 계정을 연결합니다.';

  @override
  String get ng_h1mg_relay_not_ready =>
      'Messaging Relay가 아직 준비되지 않았습니다. 게이트웨이가 실행 중인지 확인한 뒤 다시 시도하세요.';

  @override
  String get ng_h1mg_relay_not_configured => '이 인스턴스에 활성화된 공유 봇 릴레이 플랫폼이 없습니다.';

  @override
  String get ng_h1mg_relay_portal_managed => '이 에이전트의 계정은 Nous Portal에서 연결됩니다.';

  @override
  String get ng_h1mg_relay_open_portal => 'Portal 열기';

  @override
  String get ng_h1mg_relay_linked_accounts => '연결된 계정';

  @override
  String get ng_h1mg_relay_no_linked_accounts => '아직 연결된 계정이 없습니다.';

  @override
  String ng_h1mg_relay_link_action(String platform) {
    return '$platform 연결';
  }

  @override
  String ng_h1mg_relay_link_another(String platform) {
    return '다른 $platform 계정 연결';
  }

  @override
  String get ng_h1mg_relay_send_command_hint => '이 일회용 명령어를 공유 봇에 보내세요:';

  @override
  String get ng_h1mg_relay_copy_command => '명령어 복사';

  @override
  String get ng_h1mg_relay_copied => '명령어가 복사되었습니다.';

  @override
  String get ng_h1mg_relay_open_bot => '공유 봇 열기';

  @override
  String ng_h1mg_relay_qr_semantics(String platform) {
    return '$platform 공유 봇을 여는 QR 코드';
  }

  @override
  String get ng_h1mg_relay_waiting => '연결 확인 대기 중…';

  @override
  String ng_h1mg_relay_linked_success(String platform) {
    return '$platform 계정이 연결되었습니다.';
  }

  @override
  String get ng_h1mg_relay_link_expired =>
      '연결 코드가 만료되었습니다. 새 코드를 받으려면 다시 시작하세요.';

  @override
  String get ng_h1mg_relay_link_refused => '연결 요청이 거부되었습니다.';

  @override
  String ng_h1mg_relay_link_no_new_account(String platform) {
    return '새 $platform 계정이 연결되지 않았습니다.';
  }

  @override
  String get ng_h1mg_relay_cancel_link => '연결 취소';

  @override
  String get ng_h1mg_relay_unlink_action => '연결 해제';

  @override
  String get ng_h1mg_relay_unlink_confirm_title => '계정 연결을 해제할까요?';

  @override
  String ng_h1mg_relay_unlink_confirm_body(String account, String platform) {
    return '$platform에서 $account을(를) 제거할까요? 다시 연결하기 전까지 이 에이전트에 도달하지 않습니다.';
  }

  @override
  String get ng_h1mg_relay_unlinked_success => '계정 연결이 해제되었습니다.';

  @override
  String get ng_h1mg_relay_open_url_failed => '브라우저에서 링크를 열 수 없습니다.';

  @override
  String get ng_h1mg_relay_request_failed => '릴레이 작업을 완료할 수 없습니다.';

  @override
  String get ng_h1cp_cloud_machines_title => '클라우드 머신';

  @override
  String get ng_h1cp_cloud_refresh => '새로고침';

  @override
  String get ng_h1cp_cloud_no_accounts =>
      '여기에 클라우드 머신을 표시하려면 Hermes에서 Nous Portal에 로그인하세요.';

  @override
  String get ng_h1cp_cloud_no_machines => '이 팀에는 아직 클라우드 머신이 없습니다.';

  @override
  String get ng_h1cp_cloud_scope_required =>
      '이 로그인은 Hermes Cloud 권한 이전의 세션입니다. 클라우드 머신을 관리하려면 Nous에 다시 로그인하세요.';

  @override
  String get ng_h1cp_cloud_list_stale =>
      '머신 목록을 새로고침하지 못했습니다. 마지막 캐시 목록을 표시합니다.';

  @override
  String get ng_h1cp_cloud_load_failed => 'Hermes Cloud 머신을 불러오지 못했습니다.';

  @override
  String get ng_h1cp_cloud_status_running => '실행 중';

  @override
  String get ng_h1cp_cloud_status_sleeping => '절전 중';

  @override
  String get ng_h1cp_cloud_status_starting => '시작 중';

  @override
  String get ng_h1cp_cloud_status_stopped => '중지됨';

  @override
  String get ng_h1cp_cloud_status_error => '오류';

  @override
  String get ng_h1cp_cloud_health_degraded => '성능 저하';

  @override
  String get ng_h1cp_cloud_health_unhealthy => '비정상';

  @override
  String get ng_h1cp_cloud_this_device => '이 기기';

  @override
  String get ng_h1cp_cloud_this_device_desc => '현재 연결된 게이트웨이입니다.';

  @override
  String get ng_h1cp_cloud_missing => '더 이상 이 팀에 없음';

  @override
  String get ng_h1cp_cloud_disconnected => '연결 해제됨';

  @override
  String get ng_h1cp_cloud_connect => '연결';

  @override
  String get ng_h1cp_cloud_start => '시작';

  @override
  String get ng_h1cp_cloud_reconnect => '다시 연결';

  @override
  String get ng_h1cp_cloud_start_confirm_title => '클라우드 머신을 시작할까요?';

  @override
  String ng_h1cp_cloud_start_confirm_body(String name) {
    return '$name을(를) 시작하면 Hermes Cloud에서 깨어나며 실행되는 동안 Nous Cloud 잔액을 사용합니다.';
  }

  @override
  String ng_h1cp_cloud_start_min_balance(String amount) {
    return '서버가 알린 최소 필요 잔액: $amount.';
  }

  @override
  String ng_h1cp_cloud_started(String name) {
    return '$name이(가) 실행 중입니다.';
  }

  @override
  String ng_h1cp_cloud_starting_notice(String name) {
    return '$name을(를) 시작하는 중입니다. 준비되면 잠시 후 새로고침하여 연결하세요.';
  }

  @override
  String ng_h1cp_cloud_connected(String name) {
    return '$name을(를) 저장하고 인증했습니다.';
  }

  @override
  String ng_h1cp_cloud_reconnected(String name) {
    return '$name을(를) 다시 연결했습니다.';
  }

  @override
  String get ng_h1cp_cloud_err_insufficient_balance =>
      '잔액이 부족해 이 머신을 시작할 수 없습니다. Nous Portal에서 크레딧을 충전한 뒤 다시 시도하세요.';

  @override
  String ng_h1cp_cloud_err_insufficient_balance_min(String amount) {
    return '이 머신을 시작하려면 최소 $amount 이상의 잔액이 필요합니다. Nous Portal에서 크레딧을 충전한 뒤 다시 시도하세요.';
  }

  @override
  String get ng_h1cp_cloud_err_rate_limited =>
      'Hermes Cloud 요청이 너무 많습니다. 잠시 후 다시 시도하세요.';

  @override
  String ng_h1cp_cloud_err_rate_limited_wait(int seconds) {
    return 'Hermes Cloud 요청이 제한되었습니다. $seconds초 후에 다시 시도하세요.';
  }

  @override
  String get ng_h1cp_cloud_err_signin_required =>
      'Nous Portal 로그인이 만료되었습니다. 게이트웨이에서 다시 로그인하세요.';

  @override
  String get ng_h1cp_cloud_err_forbidden =>
      '이 계정에는 이 머신에서 해당 작업을 수행할 권한이 없습니다.';

  @override
  String get ng_h1cp_cloud_err_not_ready =>
      '이 머신이 아직 준비되지 않았습니다. 목록을 새로고침하고 다시 시도하세요.';

  @override
  String get ng_h1cp_cloud_err_not_found =>
      '이 머신은 더 이상 이 팀에 없습니다. 목록을 새로고침하세요.';

  @override
  String get ng_h1cp_cloud_err_busy =>
      '이 머신은 다른 변경 작업을 처리 중입니다. 잠시 후 다시 시도하세요.';

  @override
  String get ng_h1cp_cloud_err_unreachable =>
      'Nous Portal에 연결할 수 없습니다. 게이트웨이 연결을 확인하고 다시 시도하세요.';

  @override
  String get ng_h1cp_billing_usage_title => '사용량';

  @override
  String get ng_h1cp_billing_usage_plan => '요금제';

  @override
  String get ng_h1cp_billing_usage_topup => '충전 크레딧';

  @override
  String ng_h1cp_billing_usage_bar_summary(
    String remaining,
    String total,
    String spent,
  ) {
    return '총 $total 중 $remaining 남음 ($spent 사용)';
  }

  @override
  String ng_h1cp_billing_usage_pct_used(int pct) {
    return '$pct% 사용됨';
  }

  @override
  String ng_h1cp_billing_usage_total_spendable(String amount) {
    return '총 사용 가능액: $amount';
  }

  @override
  String ng_h1cp_billing_usage_renews(String when) {
    return '$when 갱신';
  }

  @override
  String get ng_h1cp_billing_usage_load => '사용량 확인';

  @override
  String get ng_h1cp_billing_usage_refresh => '사용량 새로고침';

  @override
  String get ng_h1cp_billing_step_up_title => '원격 결제 승인';

  @override
  String get ng_h1cp_billing_step_up_needed =>
      '이 작업을 실행하려면 먼저 Nous Portal에서 결제 승인이 필요합니다.';

  @override
  String get ng_h1cp_billing_step_up_start => '브라우저에서 승인';

  @override
  String get ng_h1cp_billing_step_up_waiting => '게이트웨이의 인증 코드를 기다리는 중…';

  @override
  String ng_h1cp_billing_step_up_enter_code(String code) {
    return 'Nous Portal을 열고 코드 $code을(를) 입력해 결제 권한을 승인하세요.';
  }

  @override
  String get ng_h1cp_billing_step_up_open => '승인 페이지 열기';

  @override
  String get ng_h1cp_billing_step_up_copy_code => '코드 복사';

  @override
  String get ng_h1cp_billing_step_up_code_copied => '인증 코드를 복사했습니다.';

  @override
  String get ng_h1cp_billing_step_up_cancel => '승인 취소';

  @override
  String get ng_h1cp_billing_step_up_granted =>
      '원격 결제가 승인되었습니다. 이제 변경을 다시 시도할 수 있습니다.';

  @override
  String get ng_h1cp_billing_step_up_denied =>
      '원격 결제 승인이 부여되지 않았습니다. 관리자 권한이 있는지 확인하고 Nous Portal에서 원격 결제를 허용하세요.';

  @override
  String get ng_h1cp_billing_step_up_expired =>
      '확인 전에 승인 코드가 만료되었습니다. 승인을 다시 시작하세요.';

  @override
  String get ng_h1cp_billing_step_up_cancelled => '원격 결제 승인이 취소되었습니다.';

  @override
  String get ng_h1cp_billing_step_up_unsupported =>
      '이 게이트웨이는 앱 내 결제 승인을 지원하지 않습니다. Nous Portal에서 결제를 관리하세요.';

  @override
  String get ng_h1cp_billing_upgrade_ready =>
      '이 업그레이드는 등록된 카드에 즉시 청구됩니다. 확인 전에 금액을 검토하세요.';

  @override
  String get ng_h1cp_billing_upgrade_action => '지금 요금제 업그레이드';

  @override
  String get ng_h1cp_billing_upgrade_confirm_title => '요금제 업그레이드 확인';

  @override
  String ng_h1cp_billing_upgrade_confirm_amount(
    String plan,
    String price,
    String amount,
  ) {
    return '$plan($price/월)(으)로 업그레이드하고 등록된 카드에서 지금 $amount을(를) 결제할까요?';
  }

  @override
  String ng_h1cp_billing_upgrade_confirm_prorated(String plan, String price) {
    return '$plan($price/월)(으)로 업그레이드하고 등록된 카드에서 지금 일할 계산 금액을 결제할까요?';
  }

  @override
  String ng_h1cp_billing_upgrade_confirm_amount_no_price(
    String plan,
    String amount,
  ) {
    return '$plan(으)로 업그레이드하고 등록된 카드에서 지금 $amount을(를) 결제할까요?';
  }

  @override
  String ng_h1cp_billing_upgrade_confirm_prorated_no_price(String plan) {
    return '$plan(으)로 업그레이드하고 등록된 카드에서 지금 일할 계산 금액을 결제할까요?';
  }

  @override
  String ng_h1cp_billing_upgrade_credits_delta(String delta) {
    return '월간 크레딧 변경: $delta';
  }

  @override
  String ng_h1cp_billing_upgrade_done(String plan) {
    return '$plan(으)로 업그레이드되었습니다.';
  }

  @override
  String ng_h1cp_billing_upgrade_already(String plan) {
    return '이미 $plan 요금제를 사용 중입니다.';
  }

  @override
  String get ng_h1cp_billing_upgrade_requires_action =>
      '업그레이드를 완료하려면 브라우저에서 추가 결제 확인이 필요합니다.';

  @override
  String get ng_h1cp_billing_upgrade_open_recovery => '브라우저에서 확인 완료';

  @override
  String get ng_h1cp_billing_upgrade_payment_failed =>
      '업그레이드 결제에 실패했습니다. Nous Portal에서 결제 수단을 업데이트하고 다시 시도하세요.';

  @override
  String get ng_h1cp_billing_upgrade_unknown =>
      '업그레이드 상태를 확인할 수 없습니다. 중복 결제를 방지하려면 다시 시도하기 전에 상태를 새로고침하세요.';

  @override
  String get ng_h1cp_billing_upgrade_retry => '동일 업그레이드 다시 시도';

  @override
  String get ng_h1cp_billing_upgrade_retry_body =>
      '동일한 멱등성 키로 같은 업그레이드 요청을 다시 시도할까요? 두 번째 업그레이드가 시작되지 않습니다.';

  @override
  String get ng_h1cp_billing_upgrade_unsupported =>
      '이 게이트웨이는 앱 내 요금제 업그레이드를 지원하지 않습니다. Nous Portal에서 업그레이드하세요.';

  @override
  String ng_h1cp_billing_pending_cancel(String plan, String when) {
    return '$plan 요금제가 $when에 해지될 예정입니다.';
  }

  @override
  String ng_h1cp_billing_pending_downgrade(String plan, String when) {
    return '요금제가 $when에 $plan(으)로 변경될 예정입니다.';
  }

  @override
  String get ng_h1cp_billing_resume_action => '구독 재개';

  @override
  String get ng_h1cp_billing_keep_plan_action => '현재 요금제 유지';

  @override
  String get ng_h1cp_billing_resume_confirm_title => '구독을 재개할까요?';

  @override
  String ng_h1cp_billing_resume_confirm_price(String plan, String price) {
    return '예정된 변경을 취소하고 $plan($price/월)의 자동 갱신을 유지할까요?';
  }

  @override
  String ng_h1cp_billing_resume_confirm(String plan) {
    return '예정된 변경을 취소하고 $plan의 자동 갱신을 유지할까요?';
  }

  @override
  String get ng_h1cp_billing_resume_done => '구독이 재개되었습니다. 현재 요금제가 계속 유지됩니다.';

  @override
  String get ng_h1cp_billing_auth_expired =>
      'Nous Portal 결제 세션이 만료되었거나 철회되었습니다. Nous Portal에서 다시 연결한 뒤 새로고침하세요.';

  @override
  String get ng_h1cp_billing_open_portal => 'Nous Portal 열기';

  @override
  String get ng_h1cp_billing_recheck_status => '상태 새로고침';

  @override
  String get ng_h1xm_peer_bots_section => '다른 게이트웨이의 봇';

  @override
  String get ng_h1xm_peer_bots_hint =>
      '저장된 게이트웨이를 선택해 이 방에 참여할 피어 봇을 검색하세요. 활성 채팅 연결은 유지됩니다.';

  @override
  String get ng_h1xm_peer_gateway_label => '피어 게이트웨이';

  @override
  String get ng_h1xm_peer_discover_action => '피어 봇 검색';

  @override
  String get ng_h1xm_peer_discovering => '피어 게이트웨이 기능 확인 중…';

  @override
  String ng_h1xm_peer_discover_failed(String gateway, String reason) {
    return '$gateway 확인 실패: $reason';
  }

  @override
  String ng_h1xm_peer_no_bots(String gateway) {
    return '$gateway에서 봇을 찾지 못했습니다.';
  }

  @override
  String get ng_h1xm_peer_ready_badge => '준비됨';

  @override
  String ng_h1xm_peer_setup_needed(String gateway, String reason) {
    return '$gateway에서 아직 이 봇을 제공할 수 없습니다: $reason';
  }

  @override
  String get ng_h1xm_peer_setup_api_server =>
      'API 서버(gateway.platforms.api_server)를 켜고 해당 기기의 Hermes를 재시작하세요.';

  @override
  String get ng_h1xm_peer_setup_run_storage =>
      '해당 기기에서 실행 기록을 영구 저장할 수 있는지 확인하고 재시작하세요.';

  @override
  String get ng_h1xm_peer_setup_room_key =>
      '해당 기기에서 RoomLink 권한 키를 생성할 수 있는지 확인하세요.';

  @override
  String get ng_h1xm_peer_setup_approvals =>
      '해당 기기에서 수동 또는 스마트 승인(approvals.mode)을 활성화하세요.';

  @override
  String get ng_h1xm_peer_setup_address =>
      '해당 기기에서 도달 가능한 HTTPS 또는 루프백 gateway.room_link_url을 설정하세요.';

  @override
  String get ng_h1xm_peer_setup_background =>
      '해당 기기에서 상주 게이트웨이(hermes gateway run 또는 서비스)를 실행하세요.';

  @override
  String get ng_h1xm_peer_setup_update => '해당 기기의 Hermes를 업데이트하고 다시 확인하세요.';

  @override
  String get ng_h1xm_peer_setup_generic =>
      '해당 기기의 Hermes를 업데이트하고 gateway.room_link_url과 API 서버 및 승인을 활성화하세요.';

  @override
  String get ng_h1xm_peer_grant_confirm_title => '기기 간 방 권한을 승인할까요?';

  @override
  String ng_h1xm_peer_grant_confirm_body(String home, String targets) {
    return '선택한 피어 게이트웨이에서 방 범위 RoomLink 권한을 발급하고 $home에 등록합니다: $targets';
  }

  @override
  String get ng_h1xm_peer_grant_confirm_action => '승인 및 참여';

  @override
  String ng_h1xm_peer_created_unjoined(String names) {
    return '방이 생성되었지만 $names이(가) 아직 참여하지 못했습니다. 방에서 다시 참여를 사용하세요.';
  }

  @override
  String ng_h1xm_room_authority_line(String gateway, String epoch) {
    return '권한 호스트: $gateway · 에포크 $epoch';
  }

  @override
  String get ng_h1xm_peer_badge_ready => '연결됨';

  @override
  String get ng_h1xm_peer_badge_missing => '미참여';

  @override
  String get ng_h1xm_peer_badge_reauth => '권한 만료';

  @override
  String get ng_h1xm_peer_badge_offline => '오프라인';

  @override
  String get ng_h1xm_peer_join_section => '원격 기기 멤버';

  @override
  String ng_h1xm_peer_status_missing(String name) {
    return '$name이(가) 아직 이 방에 참여하지 않았습니다.';
  }

  @override
  String ng_h1xm_peer_status_reauth(String name) {
    return '$name의 접근 권한이 만료되었습니다. 게이트웨이를 선택하고 확인해 새 권한을 발급하세요.';
  }

  @override
  String ng_h1xm_peer_status_offline(String name) {
    return '$name의 게이트웨이에 연결할 수 없습니다. 다음 메시지에서 다시 시도하거나 재연결할 수 있습니다.';
  }

  @override
  String get ng_h1xm_peer_rejoin_action => '피어 다시 참여';

  @override
  String ng_h1xm_peer_rejoin_select_gateway(String name) {
    return '$name의 저장된 게이트웨이 선택';
  }

  @override
  String get ng_h1xm_peer_rejoin_no_saved =>
      '먼저 이 멤버의 게이트웨이를 추가하고 로그인한 뒤 다시 시도하세요.';

  @override
  String ng_h1xm_peer_rejoin_failed(String name, String reason) {
    return '$name 참여 실패: $reason';
  }

  @override
  String ng_h1xm_peer_rejoin_success(String name) {
    return '$name이(가) 방에 참여했습니다.';
  }

  @override
  String ng_h1xm_peer_start_without_action(String name) {
    return '$name 없이 새 방 시작';
  }

  @override
  String ng_h1xm_peer_start_without_confirm_title(String name) {
    return '$name 없이 새 방을 시작할까요?';
  }

  @override
  String get ng_h1xm_peer_start_without_confirm_body =>
      '남은 멤버로 새 방을 만듭니다. 기존 방은 남은 피어가 모두 참여하고 중지 및 권한 철회를 확인한 뒤에만 해산됩니다. 이전 메시지는 복사되지 않습니다.';

  @override
  String get ng_h1xm_peer_start_without_confirm_button => '새 방 시작';

  @override
  String get ng_h1xm_peer_start_without_kept =>
      '새 방을 만들었지만 일부 멤버 이전을 완료하지 못해 기존 방을 유지했습니다.';

  @override
  String get ng_h1xm_room_authority_lost => '방 소유권이 변경되었습니다';

  @override
  String get ng_h1xm_room_authority_claimed => '방 소유권을 인수했습니다';

  @override
  String get ng_h1xm_bots_relay_action => '게이트웨이 릴레이 및 전달';

  @override
  String get ng_h1xm_relay_sheet_title => '게이트웨이 릴레이 및 전달';

  @override
  String get ng_h1xm_waits_title => '팀원 응답 대기 중';

  @override
  String get ng_h1xm_waits_empty => '미완료 팀원 전달 항목이 없습니다.';

  @override
  String get ng_h1xm_waits_queued => '대기열';

  @override
  String get ng_h1xm_waits_claimed => '접수됨';

  @override
  String get ng_h1xm_waits_working => '처리 중';

  @override
  String get ng_h1xm_waits_approval => '승인 대기 중 — 허용 또는 거부';

  @override
  String get ng_h1xm_waits_clarify => '답변 대기 중 — 질문에 답하세요';

  @override
  String ng_h1xm_waits_failed(String reason) {
    return '실패: $reason';
  }

  @override
  String get ng_h1xm_waits_unknown_outcome => '결과 알 수 없음';

  @override
  String get ng_h1xm_waits_never_resent =>
      '여기 항목은 자동으로 재전송되지 않습니다. 결과가 불명확하면 상대가 이미 실행했을 수 있으니 다시 요청하기 전에 채팅을 확인하세요.';

  @override
  String get ng_h1xm_waits_stale => '새로고침하지 못했습니다 — 마지막 확인 상태를 표시합니다.';

  @override
  String get ng_h1xm_waits_open => '열기';

  @override
  String get ng_h1xm_waits_dismiss => '닫기';

  @override
  String get ng_h1xm_waits_unsupported => '이 게이트웨이는 팀원 전달 상태를 지원하지 않습니다.';

  @override
  String get ng_h1xm_dm_section => '게이트웨이 간 봇 DM';

  @override
  String get ng_h1xm_dm_target_bot => '대상 봇';

  @override
  String get ng_h1xm_dm_message_label => '메시지';

  @override
  String ng_h1xm_dm_message_hint(String sender) {
    return '@$sender에서 선택한 피어 게이트웨이의 봇으로 직접 메시지 보내기';
  }

  @override
  String get ng_h1xm_dm_send_action => '피어 DM 보내기';

  @override
  String get ng_h1xm_dm_confirm_title => '게이트웨이 간 봇 DM을 보낼까요?';

  @override
  String ng_h1xm_dm_confirm_body(
    String sender,
    String home,
    String target,
    String peer,
  ) {
    return '@$sender($home)에서 $peer의 @$target에게 이 메시지를 전달할까요?';
  }

  @override
  String ng_h1xm_dm_settled(String target, String reply) {
    return '@$target에게 전달됨: $reply';
  }

  @override
  String ng_h1xm_dm_in_progress(String target, String status) {
    return '@$target에 접수됨($status). 응답은 해당 채팅에서 확인하세요.';
  }

  @override
  String ng_h1xm_dm_failed(String target, String reason) {
    return '@$target 전달 실패: $reason';
  }

  @override
  String ng_h1xm_dm_unknown(String target) {
    return '@$target 전달 결과를 알 수 없습니다. 자동으로 재전송하지 말고 대상 봇 채팅을 먼저 확인하세요.';
  }

  @override
  String get ng_h1xm_relay_ops_section => '피어 명단 동기화 및 발신함 릴레이';

  @override
  String get ng_h1xm_relay_sync_action => '피어 명단 동기화';

  @override
  String get ng_h1xm_relay_sync_confirm_title => '게이트웨이 간 에이전트 명단을 동기화할까요?';

  @override
  String ng_h1xm_relay_sync_confirm_body(String home, String peer) {
    return '$home과(와) $peer 사이에 에이전트 핸들과 이름을 공유해 봇들이 게이트웨이 간에 대화할 수 있게 할까요?';
  }

  @override
  String ng_h1xm_relay_sync_done(String homeCount, String peerCount) {
    return '로컬 $homeCount개, 피어 $peerCount개 에이전트를 동기화했습니다.';
  }

  @override
  String get ng_h1xm_relay_drain_action => '대기 발신함 릴레이';

  @override
  String get ng_h1xm_relay_outbox_pending_badge => '발신 대기 있음';

  @override
  String get ng_h1xm_relay_drain_empty => '발신함에 대기 중인 게이트웨이 간 메시지가 없습니다.';

  @override
  String ng_h1xm_relay_drain_summary(String count) {
    return '발신함 메시지 $count건을 처리했습니다.';
  }

  @override
  String get ng_h1xm_relay_no_peers =>
      '게이트웨이 간 방과 봇 릴레이를 사용하려면 로그인된 다른 게이트웨이 연결을 추가하세요.';

  @override
  String get ng_h1xm_peer_changed_refresh =>
      '저장된 피어 연결이 변경되었습니다. 새로 고침된 피어를 다시 선택하고 확인하세요.';

  @override
  String get ng_h1xm_relay_sync_unavailable =>
      '게이트웨이가 동기화 시 전체 원격 명단을 교체하여 다른 피어가 사라질 수 있으므로 1:1 명단 동기화가 비활성화되었습니다.';

  @override
  String get ng_h1mg_room_migration_title_pending => '마이그레이션 진행 중';

  @override
  String get ng_h1mg_room_migration_title_ready => '마이그레이션 완료 준비됨';

  @override
  String get ng_h1mg_room_migration_title_uncertain => '마이그레이션 완료 확인 중';

  @override
  String get ng_h1mg_room_migration_title_blocked => '마이그레이션 확인 필요';

  @override
  String ng_h1mg_room_migration_original_line(String room, String status) {
    return '원본 방: $room ($status)';
  }

  @override
  String ng_h1mg_room_migration_status_active(String revision) {
    return '활성 · rev $revision';
  }

  @override
  String get ng_h1mg_room_migration_status_disbanded => '해산됨';

  @override
  String get ng_h1mg_room_migration_status_drifted => '서버에서 변경됨';

  @override
  String get ng_h1mg_room_migration_status_unknown => '상태 미확인';

  @override
  String ng_h1mg_room_migration_waiting_peers(String peers) {
    return '마이그레이션을 마치기 전에 유지된 피어 봇($peers)을 모두 다시 참여시키세요. 재참여만으로는 원본 방이 종료되지 않습니다.';
  }

  @override
  String ng_h1mg_room_migration_missing_members(String peers) {
    return '이 대체 방에 유지된 피어 봇($peers)이 모두 포함되어 있지 않습니다. 원본 방이 유지되었습니다.';
  }

  @override
  String get ng_h1mg_room_migration_ready_hint =>
      '유지된 피어 봇이 모두 연결되었습니다. 원본 방을 종료할 준비가 되면 마이그레이션을 완료하세요.';

  @override
  String get ng_h1mg_room_migration_finish_action => '마이그레이션 완료';

  @override
  String get ng_h1mg_room_migration_retry_finish_action => '마이그레이션 완료 재시도';

  @override
  String get ng_h1mg_room_migration_recheck_action => '원본 방 확인';

  @override
  String get ng_h1mg_room_migration_open_original_action => '원본 방 열기';

  @override
  String get ng_h1mg_room_migration_abandon_action => '마이그레이션 닫기';

  @override
  String get ng_h1mg_room_migration_finish_confirm_title =>
      '마이그레이션을 완료하고 원본 방을 종료할까요?';

  @override
  String ng_h1mg_room_migration_finish_confirm_body(
    String replacement,
    String original,
  ) {
    return '대체 방 $replacement에 유지된 모든 피어가 연결되었습니다. 원본 방 $original을(를) 종료하면 작업이 중지되고 피어 접근 권한이 철회되며 영구적으로 해산됩니다.';
  }

  @override
  String get ng_h1mg_room_migration_finish_confirm_button => '원본 방 종료';

  @override
  String get ng_h1mg_room_migration_abandon_confirm_title =>
      '마이그레이션 추적을 해제할까요?';

  @override
  String ng_h1mg_room_migration_abandon_confirm_body(String original) {
    return '원본 방 $original은(는) 종료되지 않고 서버에 그대로 남습니다. 이 기기에서 마이그레이션 안내를 지울까요?';
  }

  @override
  String get ng_h1mg_room_migration_abandon_confirm_button => '해제';

  @override
  String ng_h1mg_room_migration_completed_banner(String original) {
    return '마이그레이션 완료 — 원본 방 $original이(가) 종료되었습니다.';
  }

  @override
  String ng_h1mg_room_migration_source_drifted(String original, String detail) {
    return '마이그레이션 시작 후 원본 방 $original이(가) 변경되었습니다($detail). 변경된 방을 실수로 종료하지 않도록 안전하게 중단했습니다. 원본 방을 열어 확인하거나 이 안내를 닫으세요.';
  }

  @override
  String ng_h1mg_room_migration_source_already_disbanded(String original) {
    return '원본 방 $original은(는) 이미 해산되었습니다. 추가 조치가 필요하지 않습니다.';
  }

  @override
  String ng_h1mg_room_migration_uncertain_disband(String original) {
    return '$original의 종료 완료 여부를 확인하지 못했습니다. 다시 시도하기 전에 원본 방 상태를 안전하게 확인하세요.';
  }

  @override
  String get ng_h1mg_room_migration_drift_authority => '권한 게이트웨이 변경됨';

  @override
  String get ng_h1mg_room_migration_drift_epoch => '권한 에포크 변경됨';

  @override
  String get ng_h1mg_room_migration_drift_revision => '리비전 변경됨';

  @override
  String get ng_h1mg_room_migration_drift_members => '멤버십 변경됨';

  @override
  String ng_h1mg_room_migration_disband_refused(
    String original,
    String reason,
  ) {
    return '원본 방 $original을(를) 종료할 수 없습니다: $reason. 원본 방은 유지됩니다. 준비되면 다시 시도하세요.';
  }

  @override
  String get ng_h1mg_room_migration_owner_switched =>
      '연결 또는 계정이 변경되었습니다. 마이그레이션을 관리하려면 소유 계정으로 방을 다시 여세요.';

  @override
  String get ng_h1mg_room_migration_replacement_disbanded =>
      '이 대체 방이 해산되어 여기에서 마이그레이션을 완료할 수 없습니다.';

  @override
  String ng_h1mg_room_migration_original_probe_failed(
    String original,
    String reason,
  ) {
    return '원본 방 $original을(를) 확인하지 못했습니다: $reason. 상태를 다시 확인하세요.';
  }

  @override
  String ng_h1mg_room_migration_outgoing_banner(
    String replacement,
    String removed,
  ) {
    return '이 방의 대체 방($replacement)이 시작되었습니다($removed 제외).';
  }

  @override
  String get ng_h1mg_room_migration_open_replacement_action => '대체 방 열기';

  @override
  String get ng_h1mg_room_migration_storage_failed =>
      '이 기기에 룸 마이그레이션 상태를 저장하지 못했습니다. 기기 저장소를 사용할 수 있을 때 다시 시도하세요.';

  @override
  String get ng_h1mg_room_migration_identity_unavailable =>
      '룸 마이그레이션을 위해 이 연결의 클라이언트 인증서 또는 자격 증명 ID를 확인할 수 없습니다.';

  @override
  String ng_cacheui_warm(String time) {
    return '캐시 활성 · $time';
  }

  @override
  String get ng_cacheui_cold => '캐시 만료';

  @override
  String ng_cacheui_warm_semantics(String time) {
    return '프롬프트 캐시 활성, $time 남음';
  }

  @override
  String get ng_cacheui_cold_semantics => '프롬프트 캐시 만료';

  @override
  String get ng_cacheui_setting_status_title => '프롬프트 캐시 상태';

  @override
  String get ng_cacheui_setting_status_subtitle =>
      '컨텍스트 미터 위에 프롬프트 캐시 활성 또는 만료 상태를 표시합니다';

  @override
  String get ng_cacheui_setting_animate_title => '캐시 아이콘 애니메이션';

  @override
  String get ng_cacheui_setting_animate_subtitle =>
      '캐시 아이콘에 은은한 불꽃과 눈꽃 움직임을 표시합니다';

  @override
  String get ng_cacheui_setting_animate_disabled_hint =>
      '아이콘을 애니메이션하려면 프롬프트 캐시 상태를 켜세요';

  @override
  String get ng_discover_title => '탐색';

  @override
  String get ng_discover_more_subtitle => '플러그인, 도구 및 스킬 찾아보기 및 설치';

  @override
  String get ng_discover_skills_tab => '스킬';

  @override
  String get ng_discover_plugins_tab => '플러그인';

  @override
  String get ng_discover_filter_all => '전체';

  @override
  String get ng_discover_filter_available => '설치 가능';

  @override
  String get ng_discover_filter_installed => '설치됨';

  @override
  String get ng_discover_search_skills_hint => '스킬 검색';

  @override
  String get ng_discover_search_plugins_hint => '플러그인 검색';

  @override
  String get ng_discover_source_filter_label => '소스';

  @override
  String get ng_discover_source_all => '모든 소스';

  @override
  String get ng_discover_tier_filter_label => '등급';

  @override
  String get ng_discover_tier_all => '모든 등급';

  @override
  String get ng_discover_category_filter_label => '카테고리';

  @override
  String get ng_discover_category_all => '모든 카테고리';

  @override
  String get ng_discover_status_installed => '설치됨';

  @override
  String get ng_discover_status_enabled => '활성화됨';

  @override
  String get ng_discover_status_disabled => '비활성화됨';

  @override
  String get ng_discover_status_needs_setup => '설정 필요';

  @override
  String get ng_discover_status_restart_required => '재시작 필요';

  @override
  String get ng_discover_status_update_available => '업데이트 가능';

  @override
  String get ng_discover_badge_featured => '추천';

  @override
  String get ng_discover_source_gateway => '게이트웨이 카탈로그';

  @override
  String get ng_discover_source_public_feed => '공식 Hermes 카탈로그';

  @override
  String get ng_discover_check_updates => '업데이트 확인';

  @override
  String get ng_discover_checking_updates => '업데이트 확인 중…';

  @override
  String get ng_discover_no_updates => '모두 최신 상태입니다.';

  @override
  String ng_discover_updates_found(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '업데이트 $count개 가능',
    );
    return '$_temp0';
  }

  @override
  String ng_discover_update_check_failed(String error) {
    return '업데이트 확인 실패: $error';
  }

  @override
  String get ng_discover_update_check_unavailable =>
      '확인을 완료하지 못했습니다. 연결을 확인하고 다시 시도하세요.';

  @override
  String get ng_discover_update_check_partial =>
      '설치된 일부 플러그인을 확인하지 못했습니다. 나중에 다시 시도하세요.';

  @override
  String get ng_discover_empty_title => '아직 항목이 없습니다';

  @override
  String get ng_discover_empty_filtered => '현재 검색 또는 필터와 일치하는 항목이 없습니다.';

  @override
  String get ng_discover_clear_filters => '필터 초기화';

  @override
  String get ng_discover_error_title => '카탈로그를 불러올 수 없습니다';

  @override
  String get ng_discover_permission_denied_title => '권한이 거부되었습니다';

  @override
  String get ng_discover_permission_denied_body =>
      '이 게이트웨이가 카탈로그 접근을 거부했습니다. 계정 권한을 확인한 후 다시 시도하세요.';

  @override
  String get ng_discover_unsupported_skills =>
      '이 게이트웨이는 스킬 탐색 허브를 지원하지 않습니다. 설치된 스킬은 계속 사용할 수 있습니다.';

  @override
  String ng_discover_unsupported_plugins(String detail) {
    return '이 게이트웨이와 공식 플러그인 피드를 모두 불러올 수 없습니다 ($detail). 아래에서 검증된 Git 저장소로 설치하거나 설치된 플러그인을 관리할 수 있습니다.';
  }

  @override
  String get ng_discover_retry => '다시 시도';

  @override
  String get ng_discover_refresh => '새로고침';

  @override
  String get ng_discover_details => '세부 정보';

  @override
  String get ng_discover_install => '설치';

  @override
  String get ng_discover_installing => '설치 중…';

  @override
  String get ng_discover_enable => '활성화';

  @override
  String get ng_discover_disable => '비활성화';

  @override
  String get ng_discover_update => '업데이트';

  @override
  String get ng_discover_remove => '제거';

  @override
  String get ng_discover_install_from_git => 'Git에서 설치';

  @override
  String get ng_discover_git_source_label => '저장소 또는 owner/repo';

  @override
  String get ng_discover_git_source_hint =>
      'https://github.com/owner/repo 또는 owner/repo#subdir';

  @override
  String get ng_discover_git_ref_label => '고정 커밋 SHA(선택 사항, 40자 16진수)';

  @override
  String get ng_discover_git_ref_hint =>
      '비워 두면 먼저 정확한 커밋을 확인합니다. 브랜치 이름은 허용되지 않습니다.';

  @override
  String get ng_discover_git_ref_invalid =>
      '커밋 참조는 40자 16진수 SHA여야 합니다. 브랜치 이름은 허용되지 않습니다.';

  @override
  String get ng_discover_inspect_action => '소스 검사';

  @override
  String get ng_discover_inspecting => '소스 검사 중…';

  @override
  String get ng_discover_insecure_scheme_warning =>
      '이 URL은 암호화되지 않았거나 로컬 스킴을 사용합니다. https:// 또는 git@를 권장합니다.';

  @override
  String get ng_discover_detail_origin => '소스 출처';

  @override
  String get ng_discover_detail_version => '버전';

  @override
  String get ng_discover_detail_commit_ref => '고정 커밋';

  @override
  String get ng_discover_detail_installed_ref => '설치된 커밋';

  @override
  String get ng_discover_detail_platforms => '플랫폼';

  @override
  String get ng_discover_detail_requires_hermes => '필요한 Hermes';

  @override
  String get ng_discover_detail_permissions => '기능 및 권한';

  @override
  String get ng_discover_detail_setup_env => '설정 필요(환경 변수)';

  @override
  String get ng_discover_detail_known_issues => '설정 및 알려진 주의사항';

  @override
  String get ng_discover_detail_instructions => '스킬 지침(읽기 전용 미리보기)';

  @override
  String ng_discover_detail_files(int count) {
    return '파일 ($count)';
  }

  @override
  String get ng_discover_detail_docs => '문서 열기';

  @override
  String get ng_discover_detail_components => '감지된 구성 요소';

  @override
  String get ng_discover_detail_component_agent => '에이전트 플러그인';

  @override
  String get ng_discover_detail_component_desktop =>
      '데스크톱 UI 구성(모바일에서는 실행되지 않음)';

  @override
  String get ng_discover_plugin_code_warning =>
      '플러그인은 게이트웨이 호스트에서 코드를 실행하며 활성화하려면 수동 게이트웨이 재시작이 필요할 수 있습니다.';

  @override
  String get ng_discover_not_running_note =>
      '설치됨 상태는 활성화 및 필요한 게이트웨이 재시작이 완료되기 전까지 실행 중임을 의미하지 않습니다.';

  @override
  String ng_discover_confirm_install_title(String name) {
    return '$name을(를) 설치할까요?';
  }

  @override
  String ng_discover_confirm_install_body(String target, String source) {
    return '대상 게이트웨이: $target\n소스: $source';
  }

  @override
  String ng_discover_confirm_install_commit(String sha) {
    return '고정 커밋: $sha';
  }

  @override
  String ng_discover_confirm_remove_title(String name) {
    return '$name을(를) 제거할까요?';
  }

  @override
  String ng_discover_confirm_remove_body(String name, String target) {
    return '$target에서 $name을(를) 제거합니다. 게이트웨이의 설치 파일과 설정이 삭제되거나 비활성화될 수 있습니다.';
  }

  @override
  String get ng_discover_install_outcome_unknown =>
      '설치 결과를 알 수 없습니다(연결 끊김 또는 시간 초과). 다시 시도하기 전에 목록을 새로고침하세요.';

  @override
  String ng_discover_install_spawned(String target) {
    return '$target에서 설치가 시작되었습니다. 새로고침하여 완료를 확인하세요.';
  }

  @override
  String ng_discover_install_success(String name, String target) {
    return '$name이(가) $target에 설치되었습니다.';
  }

  @override
  String get ng_discover_restart_banner =>
      '변경 사항을 활성화하려면 게이트웨이 재시작이 필요합니다. 준비되면 호스트 작업에서 수동으로 재시작하세요.';

  @override
  String ng_discover_setup_banner(String name, String items) {
    return '$name 설정 필요: $items을(를) 구성하세요.';
  }

  @override
  String ng_discover_removed_blocked(String reason) {
    return '카탈로그에서 차단됨: $reason';
  }

  @override
  String get ng_discover_owner_changed =>
      '선택한 게이트웨이 또는 계정이 변경되어 대기 중인 세부 정보를 닫았습니다.';

  @override
  String ng_discover_skill_scan_caution_title(String name) {
    return '$name 보안 주의';
  }

  @override
  String ng_discover_skill_scan_caution_body(String target, String findings) {
    return '대상 게이트웨이: $target\n탐지 내용: $findings\n\n그래도 설치할까요?';
  }

  @override
  String get ng_discover_pending_install => '대기 중…';

  @override
  String get ng_discover_outcome_unknown_button => '결과 알 수 없음';

  @override
  String ng_discover_install_spawned_pending(String target) {
    return '$target에서 설치가 실행 중입니다. 새로고침하여 완료를 확인하세요.';
  }

  @override
  String ng_discover_install_failed(String detail) {
    return '설치 실패: $detail';
  }

  @override
  String ng_discover_skill_caution_unavailable(String command) {
    return '이 게이트웨이에서는 주의 강제 설치를 지원하지 않습니다(--yes는 --force를 전달하지 않음).\n\n호스트에서 결과를 검토한 후 신뢰할 수 있는 경우 직접 실행하세요:\n$command';
  }

  @override
  String ng_discover_disable_still_running(String name) {
    return '설정에서 $name을(를) 비활성화했지만 게이트웨이를 수동으로 재시작할 때까지 활성 핸들러가 계속 실행됩니다.';
  }

  @override
  String get ng_discover_disabled_still_running_note =>
      '설정에서 비활성화됨; 수동 게이트웨이 재시작 전까지 활성 핸들러가 계속 실행됩니다.';

  @override
  String ng_discover_missing_deps_banner(String name, String deps) {
    return '$name이(가) 디스크에 있지만 누락된 종속성 때문에 수동 게이트웨이 재시작이 필요합니다: $deps';
  }

  @override
  String ng_discover_update_restart_banner(String name) {
    return '$name이(가) 디스크에 업데이트되었습니다. 활성화하려면 게이트웨이를 수동으로 재시작하세요.';
  }

  @override
  String ng_discover_source_drifted(String name) {
    return '전송 전 $name의 카탈로그 소스가 변경되었습니다. 새로고침 후 다시 확인하세요.';
  }

  @override
  String get ng_discover_notice_title => '공개 디렉터리를 탐색할까요?';

  @override
  String get ng_discover_notice_body =>
      '둘러보기에서는 이미지 및 데모 동영상을 위해 hermes-agent.nousresearch.com, nousresearch.github.io, clawhub.ai, browse.sh 및 GitHub와 미디어 호스트에 연결합니다. 검색어만 전송되며 자격 증명, 쿠키, 대화 내용 또는 기기 ID는 전송되지 않습니다.';

  @override
  String get ng_discover_notice_continue => '계속';

  @override
  String get ng_discover_notice_not_now => '나중에';

  @override
  String ng_discover_installs_go_to(String target) {
    return '설치 대상: $target';
  }

  @override
  String get ng_discover_switch_target => '전환';

  @override
  String get ng_discover_disconnected_banner =>
      'Hermes에 연결되어 있지 않습니다. 둘러보기는 가능하지만 설치는 사용할 수 없습니다.';

  @override
  String get ng_discover_disconnected_reason => '설치하려면 Hermes에 연결하세요';

  @override
  String get ng_discover_search_hint => '플러그인, 도구 및 스킬 검색';

  @override
  String get ng_discover_kind_all => '전체';

  @override
  String get ng_discover_kind_plugins => '플러그인';

  @override
  String get ng_discover_kind_tools => '도구';

  @override
  String get ng_discover_kind_skills => '스킬';

  @override
  String get ng_discover_kind_plugin_singular => '플러그인';

  @override
  String get ng_discover_kind_tool_singular => '도구';

  @override
  String get ng_discover_kind_skill_singular => '스킬';

  @override
  String get ng_discover_cat_browser => '브라우저';

  @override
  String get ng_discover_cat_writing => '글쓰기';

  @override
  String get ng_discover_cat_design => '디자인';

  @override
  String get ng_discover_cat_coding => '코딩';

  @override
  String get ng_discover_cat_research => '리서치';

  @override
  String get ng_discover_cat_data => '데이터';

  @override
  String get ng_discover_cat_productivity => '생산성';

  @override
  String get ng_discover_cat_media => '미디어';

  @override
  String get ng_discover_cat_voice => '음성';

  @override
  String get ng_discover_cat_memory => '메모리';

  @override
  String get ng_discover_cat_automation => '자동화';

  @override
  String get ng_discover_cat_models => '모델';

  @override
  String get ng_discover_cat_messaging => '메시징';

  @override
  String get ng_discover_cat_desktop => '데스크톱';

  @override
  String get ng_discover_section_for_you => '추천';

  @override
  String get ng_discover_section_popular => '인기';

  @override
  String get ng_discover_section_official_verified => '공식 및 검증됨';

  @override
  String get ng_discover_section_new => '신규';

  @override
  String get ng_discover_section_new_catalogue => '마지막 방문 이후 신규';

  @override
  String get ng_discover_section_browse_sh => '사이트 스킬 (browse.sh)';

  @override
  String get ng_discover_section_hub => 'Hermes 스킬 허브';

  @override
  String get ng_discover_section_search_results => '검색 결과';

  @override
  String get ng_discover_tier_official => '공식';

  @override
  String get ng_discover_tier_verified => '검증됨';

  @override
  String get ng_discover_tier_community => '커뮤니티';

  @override
  String get ng_discover_tier_unknown => '미검증';

  @override
  String get ng_discover_tier_official_desc =>
      'Nous Research가 관리하며 검토된 커밋에 고정되어 있습니다.';

  @override
  String get ng_discover_tier_verified_desc =>
      'Nous Research가 검토했거나 디렉터리에서 검증했습니다.';

  @override
  String get ng_discover_tier_community_desc =>
      '커뮤니티에서 게시했습니다. Hermes가 설치 전에 검사합니다.';

  @override
  String get ng_discover_tier_unknown_desc =>
      '디렉터리에서 신뢰 수준을 제공하지 않았습니다. Hermes가 설치 전에 검사합니다.';

  @override
  String get ng_discover_dir_hermes_catalogue => 'Hermes 카탈로그';

  @override
  String get ng_discover_dir_clawhub => 'ClawHub';

  @override
  String get ng_discover_dir_browse_sh => 'browse.sh';

  @override
  String get ng_discover_dir_hermes_hub => 'Hermes 허브';

  @override
  String ng_discover_stat_downloads(String count) {
    return '다운로드 $count회';
  }

  @override
  String ng_discover_stat_installs(String count) {
    return '설치 $count회';
  }

  @override
  String ng_discover_stat_stars(String count) {
    return '스타 $count개';
  }

  @override
  String get ng_discover_stale_cache => '오프라인 사본';

  @override
  String get ng_discover_section_error => '이 디렉터리를 불러올 수 없습니다.';

  @override
  String get ng_discover_no_results => '일치하는 플러그인, 도구 또는 스킬이 없습니다.';

  @override
  String ng_discover_by_maintainer(String maintainer) {
    return '제작: $maintainer';
  }

  @override
  String ng_discover_version(String version) {
    return '버전 $version';
  }

  @override
  String get ng_discover_what_it_adds => '추가되는 항목';

  @override
  String get ng_discover_adds_tools => '도구';

  @override
  String get ng_discover_adds_hooks => '훅';

  @override
  String get ng_discover_adds_middleware => '미들웨어';

  @override
  String get ng_discover_requires_env => '필수 환경 변수';

  @override
  String get ng_discover_known_issues => '알려진 문제';

  @override
  String get ng_discover_screenshots => '스크린샷';

  @override
  String get ng_discover_demo => '데모';

  @override
  String get ng_discover_play_demo => '데모 재생';

  @override
  String get ng_discover_open_external_video => '외부에서 동영상 열기';

  @override
  String get ng_discover_open_docs => '문서 열기';

  @override
  String get ng_discover_skill_preview => 'SKILL.md 미리 보기';

  @override
  String get ng_discover_installed => '설치됨';

  @override
  String ng_discover_confirm_title(String name) {
    return '$name을(를) 설치할까요?';
  }

  @override
  String ng_discover_confirm_body(
    String name,
    String directory,
    String tier,
    String target,
  ) {
    return '$directory($tier)에서 $name을(를) $target에 설치합니다.';
  }

  @override
  String get ng_discover_community_warning =>
      'Nous가 검토하지 않았습니다. Hermes가 설치 전에 검사합니다.';

  @override
  String get ng_discover_install_refused => '설치가 거부됨';

  @override
  String get ng_discover_scan_blocked => '보안 검사에 의해 차단됨';

  @override
  String get ng_discover_consent_title => '추가 기능 권한 필요';

  @override
  String get ng_discover_consent_accept => '수락 및 설치';

  @override
  String get ng_discover_close => '닫기';

  @override
  String get ng_discover_setting_title => '둘러보기 공개 디렉터리';

  @override
  String get ng_discover_setting_subtitle =>
      '둘러보기가 hermes-agent.nousresearch.com, nousresearch.github.io, clawhub.ai, browse.sh 및 GitHub/미디어 호스트에 연결하도록 허용합니다. 끄면 외부 디렉터리 요청이 즉시 중단됩니다.';

  @override
  String ng_gap_verbose_in_tokens(String count) {
    return '입력 $count';
  }

  @override
  String ng_gap_verbose_out_tokens(String count) {
    return '출력 $count';
  }

  @override
  String ng_gap_verbose_tools_count(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '도구 $count개',
    );
    return '$_temp0';
  }

  @override
  String get ng_gap_clarify_images_unsupported =>
      '이미지 첨부에는 활성 게이트웨이 세션이 필요합니다.';

  @override
  String get ng_gap_clarify_image_upload_failed =>
      '이미지를 업로드하지 못했습니다. 제거하거나 다시 시도하세요.';

  @override
  String get ng_gap_clarify_request_expired => '이 질문은 더 이상 활성 상태가 아닙니다.';

  @override
  String get ng_gap_clarify_picker_busy => '다른 이미지 선택을 열기 전에 현재 선택을 완료하세요.';

  @override
  String get ng_free_models_title => '무료 모델';

  @override
  String get ng_free_models_subtitle => '설정된 공급자의 무료 모델과 할당 상태를 모니터링합니다';

  @override
  String get ng_free_models_notify_new_title => '새 무료 모델';

  @override
  String get ng_free_models_notify_new_hint => '설정된 공급자에 새 무료 모델이 등록되면 알림';

  @override
  String get ng_free_models_notify_unavailable_title => '할당된 무료 모델 사용 불가';

  @override
  String get ng_free_models_notify_unavailable_hint =>
      '할당된 무료 모델이 제거되거나 유료로 전환되면 알림';

  @override
  String get ng_free_models_consent_title => '공급자 카탈로그 직접 확인';

  @override
  String get ng_free_models_consent_body =>
      'Ares는 공개 공급자 모델 카탈로그에만 비인증 GET 요청을 보냅니다. 채팅 내용, 쿼리, API 키, 게이트웨이 토큰, 쿠키는 전송되지 않습니다.';

  @override
  String get ng_free_models_consent_accept => '계속하고 카탈로그 불러오기';

  @override
  String get ng_free_models_consent_enable => '허용 및 활성화';

  @override
  String get ng_free_models_automotive_blocked =>
      '주차된 차량용 모드에서는 무료 모델 카탈로그 탐색과 백그라운드 확인을 사용할 수 없습니다.';

  @override
  String get ng_free_models_refresh => '카탈로그 새로고침';

  @override
  String ng_free_models_last_checked(String time) {
    return '마지막 확인: $time';
  }

  @override
  String get ng_free_models_never_checked => '아직 확인 안 됨';

  @override
  String get ng_free_models_checking => '카탈로그 확인 중…';

  @override
  String get ng_free_models_stale => '오래됨';

  @override
  String get ng_free_models_search_hint => '모델, ID 또는 공급자 검색';

  @override
  String get ng_free_models_filter_all_providers => '모든 공급자';

  @override
  String get ng_free_models_filter_all => '사용 가능 전체';

  @override
  String get ng_free_models_filter_new => '신규';

  @override
  String get ng_free_models_filter_assigned => '할당됨';

  @override
  String get ng_free_models_filter_removed => '제거됨';

  @override
  String get ng_free_models_filter_paid => '유료 전환';

  @override
  String get ng_free_models_providers_heading => '설정된 공급자';

  @override
  String get ng_free_models_no_providers => '이 게이트웨이 프로필에 설정된 공급자가 없습니다.';

  @override
  String get ng_free_models_unsupported_pricing => '가격 카탈로그 미지원';

  @override
  String get ng_free_models_provider_error => '확인 실패 — 마지막 유효 스냅샷 표시 중';

  @override
  String get ng_free_models_assigned_heading => '할당된 무료 모델';

  @override
  String get ng_free_models_available_heading => '사용 가능한 무료 모델';

  @override
  String get ng_free_models_empty_models => '일치하는 무료 모델이 없습니다.';

  @override
  String get ng_free_models_status_free => '무료';

  @override
  String get ng_free_models_status_new => '신규 무료';

  @override
  String get ng_free_models_status_removed => '제거됨';

  @override
  String get ng_free_models_status_paid => '유료 전환';

  @override
  String get ng_free_models_status_rate_limited => '속도 제한';

  @override
  String get ng_free_models_status_unknown => '가격 알 수 없음';

  @override
  String ng_free_models_context_tokens(String count) {
    return '컨텍스트 $count';
  }

  @override
  String get ng_free_models_tools => '도구';

  @override
  String get ng_free_models_reasoning => '추론';

  @override
  String get ng_free_models_allocations_heading => 'Ares 할당';

  @override
  String ng_free_models_coverage_partial(String reasons) {
    return '부분 목록: $reasons';
  }

  @override
  String get ng_free_models_open_pricing => '공급자 가격 페이지 열기';

  @override
  String get ng_free_models_open_models => '모델 관리 열기';

  @override
  String get ng_free_models_open_agents => '에이전트 열기';

  @override
  String get ng_free_models_open_providers => '공급자 열기';

  @override
  String get ng_free_models_master_off_hint => '기기 알림이 설정 → 알림에서 꺼져 있습니다.';

  @override
  String get ng_free_models_open_settings => '알림 설정';

  @override
  String get ng_free_models_permission_denied_hint => 'OS에서 알림 권한이 거부되었습니다.';

  @override
  String get ng_free_models_grant_permission => '알림 허용';

  @override
  String get ng_free_models_schedule_note =>
      '약 60분마다(OS 최선 노력; 강제 종료 또는 배터리 제한 시 일시 중지) 및 오래된 경우 앱 재개 시 확인합니다. 공개 제한은 계정 할당량을 보장하지 않습니다.';

  @override
  String ng_free_models_batch_new_title(String count, String provider) {
    return '$provider의 새 무료 모델 $count개';
  }

  @override
  String ng_free_models_single_new_title(String provider) {
    return '$provider의 새 무료 모델';
  }

  @override
  String get ng_free_models_removed_alert_title => '할당된 무료 모델이 제거됨';

  @override
  String get ng_free_models_paid_alert_title => '할당된 무료 모델이 유료로 전환됨';

  @override
  String ng_free_models_alert_affected(
    String model,
    String provider,
    String targets,
  ) {
    return '$model ($provider) — 사용 중: $targets';
  }

  @override
  String get ng_free_models_tap_wrong_account =>
      '이 알림을 보려면 해당 게이트웨이와 프로필로 다시 전환하세요.';

  @override
  String ng_free_models_alias_mapping(String alias, String canonical) {
    return '별칭 $alias → $canonical';
  }

  @override
  String get ng_free_models_open_monitor => '무료 모델 보기';

  @override
  String get ng_group_workspace_no_rooms => '일치하는 그룹 채팅이 없습니다. +로 만들거나 참여하세요.';

  @override
  String get ng_group_workspace_rooms_unsupported =>
      '이 게이트웨이는 그룹 채팅을 지원하지 않습니다.';

  @override
  String get ng_group_workspace_expand => '작업 중인 에이전트 표시';

  @override
  String get ng_group_workspace_collapse => '작업 중인 에이전트 숨기기';

  @override
  String get ng_group_workspace_no_active => '작업 중인 에이전트 없음';

  @override
  String get ng_group_workspace_chat_unavailable => '현재 채팅을 사용할 수 없음';

  @override
  String get ng_group_workspace_kanban_unavailable =>
      '이 게이트웨이에서는 방 작업 링크를 사용할 수 없습니다.';

  @override
  String ng_group_workspace_active(int count) {
    return '활성 에이전트 $count명';
  }

  @override
  String get ng_group_workspace_expand_groups => '그룹 채팅 펼치기';

  @override
  String get ng_group_workspace_collapse_groups => '그룹 채팅 접기';

  @override
  String get ng_group_feedback_checking => '실행 상태 확인 중';

  @override
  String get ng_group_feedback_unavailable => '업데이트 불가 · 재시도 중';

  @override
  String get ng_group_feedback_stopping => '중지 중';

  @override
  String get ng_group_feedback_attention => '주의 필요';

  @override
  String get ng_group_feedback_round_limit => '일시 중지 · 라운드 제한';

  @override
  String get ng_group_feedback_message_limit => '일시 중지 · 메시지 제한';

  @override
  String get ng_group_feedback_time_limit => '일시 중지 · 시간 제한';

  @override
  String get ng_group_feedback_provider_limit => '일시 중지 · 제공업체 제한';

  @override
  String get ng_group_feedback_quiescent => '실행 가능한 차례 없음 · 완료 미확인';

  @override
  String ng_group_feedback_checked(String time) {
    return '확인 시각 $time';
  }

  @override
  String ng_group_feedback_last_activity(String activity) {
    return '최근 활동: $activity';
  }

  @override
  String get ng_group_feedback_quiet_short => '실행 가능한 차례 없음';

  @override
  String get ng_room_tasks_empty => '확인된 방 작업 없음';

  @override
  String get ng_room_tasks_failed => '방 작업 링크 또는 세부 정보를 읽을 수 없습니다';

  @override
  String ng_room_tasks_blocked(int count) {
    return '$count개 차단됨';
  }

  @override
  String get managed_server_title => '별도의 Ares 관리 서버';

  @override
  String get managed_server_existing_core =>
      '기존 호스트 업데이트는 설치된 원본을 따르므로 Ares 공유 컨텍스트 코어를 설치할 수 없습니다. 별도의 관리 서버를 선택적으로 설치할 수 있으며 원래 연결은 유지됩니다.';

  @override
  String get managed_server_body =>
      '호스트 키를 검증한 SSH를 통한 선택적 설치입니다. Python 3.11+, Git, Bash, Curl을 갖춘 Linux/macOS의 비루트 계정이 필요합니다. 독립된 실행 환경과 데이터 디렉터리를 만들며 기존 Hermes, 공급자 자격 증명, 기록, 프로필, 서비스는 복사하거나 변경하지 않습니다. 공급자는 별도로 설정하세요. 내장 Android, Docker/시스템 설치, 공개 수신은 지원하지 않습니다. 버전 1은 루프백에서만 시작하며 원격 접근에는 별도의 보안 터널이 필요합니다. 연결은 자동으로 추가되지 않습니다. 기존 관리 버전과 사용 중이거나 상태를 알 수 없는 작업은 덮어쓰지 않고 거부합니다.';

  @override
  String get managed_server_install => '별도 서버 설치';

  @override
  String get managed_server_start => '루프백에서 시작 (별도 동의)';

  @override
  String get managed_server_receipt => '기존 작업 영수증 확인';

  @override
  String managed_server_consent(
    String identity,
    String fingerprint,
    String release,
  ) {
    return 'SSH 계정 $identity 및 별도 경로로 검증한 호스트 키를 확인하세요:\n$fingerprint\n\n$release를 ~/.local/share/ares-server 안에만 설치합니다. 다운로드와 종속성도 전용 경로를 사용합니다. root/sudo 설치나 자동 이전은 없습니다. 화면을 닫아도 이미 허용된 원격 단계는 완료될 수 있습니다. 재시도 대신 영수증을 확인하세요. 설치만으로 서버가 시작되지는 않습니다.';
  }

  @override
  String get managed_server_start_consent =>
      '준비 및 검증된 Ares 관리 서버만 인증된 루프백에서 시작합니다. 원래 서버 재시작, 공개/LAN 수신, 공급자 설정, 공유 활성화, 연결 추가는 하지 않습니다. 새 세션은 원래 채팅과 별개입니다. 응답을 잃으면 영수증을 확인하고 다른 인스턴스를 시작하지 마세요.';

  @override
  String get managed_server_progress => '작업이 허용되었습니다. 영구 영수증과 네이티브 확인을 기다리는 중…';

  @override
  String get managed_server_progress_short => '진행 중…';

  @override
  String get managed_server_staged =>
      '별도 서버를 준비했습니다. 임시 데이터 디렉터리에서 인증된 runtime.describe 및 chat.bridge.describe 확인을 통과했습니다. 관리 인스턴스는 아직 시작되지 않았습니다. 시작에는 별도 동의가 필요합니다.';

  @override
  String get managed_server_ready =>
      '관리 인스턴스를 루프백에서 시작했습니다. 인증된 네이티브 확인에 성공했으며 공유는 꺼져 있습니다. 공급자와 보안 터널은 별도로 설정하세요. 원래 연결은 변경되지 않았습니다.';

  @override
  String get managed_server_unknown =>
      '검증된 결과가 없습니다. 호스트, 키, 다운로드 또는 영수증을 사용할 수 없거나 계정이 변경되었습니다. 재설치하거나 다른 인스턴스를 시작하지 마세요. 동일한 검증된 SSH 계정에서 기존 영수증을 확인하세요.';

  @override
  String managed_server_refused(String reason) {
    return '관리 작업 거부: $reason. 호환성이나 연결을 확인할 수 없습니다.';
  }

  @override
  String get whats_new_531_managed_server =>
      '검증된 SSH를 통해 별도의 Ares 공유 컨텍스트 서버를 선택적으로 설치할 수 있습니다. 기존 서버, 공급자, 기록은 변경하지 않습니다. 설치와 루프백 시작에는 각각 동의가 필요하며 자동 이전이나 공개 수신은 없습니다.';

  @override
  String get ng_host_browser_trackpad => '트랙패드';

  @override
  String get ng_host_browser_trackpad_hint => '드래그하여 커서를 이동하고 탭하여 클릭하세요.';

  @override
  String get ng_host_browser_click => '클릭';

  @override
  String get whats_new_531_html_files =>
      'HTML 파일을 렌더링된 미리보기로 열고 소스 보기로 전환할 수 있습니다.';

  @override
  String get whats_new_531_group_completion =>
      '리더가 있는 그룹에서는 완료된 작업이 방의 제한 내에서 자동으로 리더에게 돌아갑니다. 업데이트된 서버가 필요합니다.';

  @override
  String get whats_new_531_browser_precision =>
      '원격 브라우저 제어에 트랙패드가 추가되었습니다. 업데이트된 브라우저 플러그인은 탭한 위치를 정확하게 유지합니다.';

  @override
  String get group_hide_idle => '대기/패스 항목 숨기기';

  @override
  String get group_push_messages => '백그라운드 그룹 메시지';

  @override
  String get group_push_idle => '패스 알림 (구독한 모든 그룹)';

  @override
  String get group_push_disclosure =>
      '먼저 설정에서 백그라운드 알림을 켜세요. 업데이트된 서버와 이 방에 대한 운영자의 명시적 허가가 필요합니다. 선택을 변경하면 암호화된 동의가 갱신되고 이전 알림은 삭제됩니다.';

  @override
  String get group_task_actions => '작업';

  @override
  String get group_task_create => '작업 만들기';

  @override
  String get group_task_assign => '작업 할당 / 재할당';

  @override
  String get group_task_board => '보드';

  @override
  String get group_task_card => '작업';

  @override
  String get group_task_title => '제목';

  @override
  String get group_task_description => '설명';

  @override
  String get group_task_agent => '에이전트';

  @override
  String get group_task_close => '닫기';

  @override
  String get group_task_scheduling =>
      '할당된 작업은 서버가 예약합니다. 재할당하면 현재 작업자가 중지될 수 있습니다. 저장은 에이전트 시작을 확인하는 것이 아닙니다.';

  @override
  String get group_task_board_only =>
      '보드 작업만 생성: 이 서버는 수동으로 만든 작업을 이 그룹에 연결할 수 없습니다. 보드와 작업 ID는 대화 상자를 닫을 때까지 표시됩니다.';

  @override
  String get group_task_peer => '이 서버의 로컬 Kanban API로는 피어 에이전트를 할당할 수 없습니다.';

  @override
  String get group_task_saved => '저장 및 확인 완료';

  @override
  String get group_task_failed =>
      '사용할 수 없거나 변경되었습니다. 닫고 다시 열어 권한과 대상을 새로 고치세요.';

  @override
  String get group_task_unverified =>
      '쓰기 결과를 확인할 수 없습니다. 다른 작업을 만들기 전에 보드를 확인하세요.';

  @override
  String get group_task_open_board => '보드 작업 열기';

  @override
  String get ng_wheel_list_view => '목록 보기';

  @override
  String get ng_wheel_picker_view => '휠 보기';

  @override
  String get ng_wheel_previous => '이전';

  @override
  String get ng_wheel_next => '다음';

  @override
  String get maintenance_title => 'SSH 서버 유지보수';

  @override
  String get maintenance_body =>
      '두 번째 서버가 아닌 기존 서버를 업데이트합니다. 검토한 델타는 관련 없는 공급자 변경과 설정을 보존합니다. 소유한 macOS launchd gateway 및 dashboard, 일반 Linux 사용자 systemd 서비스와 검증된 수동 네이티브 gateway를 검색합니다. Windows 서버와 알 수 없거나 사용 중인 프로세스는 거부합니다. ~/.hermes/hermes-agent의 750c82d8 기준만 허용합니다. 이 연결의 호스트 이름을 사용하세요. 준비는 Core를 변경하지 않습니다. 중지/적용과 재시작은 각각 승인이 필요합니다.';

  @override
  String get maintenance_stage => '검증된 델타 준비';

  @override
  String get maintenance_stop_apply => '서버 중지 후 적용';

  @override
  String get maintenance_activate => '재시작 승인';

  @override
  String get maintenance_rollback => '검증된 파일 복원; 서버 중지 유지';

  @override
  String get maintenance_staged => '준비됨. Core는 변경되지 않았고 서버도 중지되지 않았습니다.';

  @override
  String get maintenance_applied => '적용됨. 서버가 오프라인입니다. 재시작에는 별도 승인이 필요합니다.';

  @override
  String get maintenance_activated =>
      '시작되었지만 인증된 실행 기능이 아직 검증되지 않았습니다. 기록을 읽고 다시 재시작하지 마세요.';

  @override
  String get maintenance_unknown =>
      '결과가 불확실합니다. 저장된 기록을 읽으세요. 변경 작업을 반복하지 마세요. 부분 변경은 중지 상태를 유지하며 소유자 검토가 필요합니다.';

  @override
  String get maintenance_apply_consent =>
      'gateway, 소유한 dashboard 및 모든 프로필이 오프라인이 됩니다. 중단 승인 없이 네이티브 중지를 사용하고 감독 서비스의 종료 정책은 변경하지 않습니다. 모든 알려진 프로세스의 중지가 확인된 후 델타를 적용합니다. 사용 중, 알 수 없음 또는 충돌 상태는 거부합니다. 자동 재시작은 없습니다. 중지 및 적용을 승인할까요?';

  @override
  String get maintenance_activate_consent =>
      '검증된 파일로 동일한 소유 서비스들을 재시작할까요? Ares가 실제 실행 프로세스와 인증된 Core 기능을 확인합니다. 모델, 공급자, 설정 및 방은 변경하지 않습니다.';

  @override
  String get maintenance_restart_old => '복원된 Core 재시작 승인';

  @override
  String get maintenance_restart_old_consent =>
      '정확히 복원된 이전 파일로 동일한 서비스들을 재시작할까요? Ares가 이전 해시와 실행 프로세스를 검증합니다. 이는 롤백이며 새 Core 기능이 준비되었다는 확인이 아닙니다.';

  @override
  String get maintenance_rolled_back_running =>
      '복원된 Core가 실행 중이며 검증되었습니다. 새 기능은 준비 완료로 표시하지 않습니다.';

  @override
  String get maintenance_rolled_back_stopped =>
      '이전 파일을 복원하고 검증했습니다. 서버는 오프라인 상태로 유지됩니다. 이전 Core 재시작은 별도 승인이 필요합니다.';

  @override
  String get maintenance_new_action => '완료된 작업 검증 후 새 요청 허용';

  @override
  String get maintenance_new_action_consent =>
      '완료된 작업을 종료하기 전에 최종 기록, 현재 파일 해시 및 실행 중인 서버를 다시 확인합니다. 중지, 적용 또는 재시작하지 않습니다. 알 수 없거나 미완료된 변경은 계속 차단됩니다. 새 요청에는 별도 승인이 필요합니다.';

  @override
  String get whats_new_532_kanban_bar =>
      '그룹 채팅에 진행 중(노란색) 또는 차단됨(빨간색) 상태의 상시 칸반 바를 추가했습니다. 펼치면 작업과 에이전트를 확인할 수 있으며, 호환 게이트웨이가 지원하면 검증된 워커 채팅을 열 수 있습니다.';

  @override
  String get whats_new_532_group_activity =>
      '그룹 활동 펼침 목록에 작업 중인 모든 에이전트가 표시되며, 키보드 레이아웃과 탐색 보호가 개선되었습니다.';

  @override
  String get maintenance_inspect => '준비 상태 확인';

  @override
  String get maintenance_inspect_consent =>
      'SSH를 통해 읽기 전용 준비 상태 확인을 실행할까요? 서비스는 중지되지 않으며 파일도 변경되지 않습니다.';

  @override
  String get maintenance_voice_not_needed =>
      '준비 확인을 통과했습니다. 독립 실행 중인 Voice 서비스가 없으므로 표준 업데이트 절차를 사용하세요.';

  @override
  String get maintenance_voice_available =>
      '준비 확인을 통과했습니다. 알려진 유휴 Voice 서비스를 일시 중지했다가 검증된 활성화 또는 롤백 후 복원할 수 있습니다.';

  @override
  String get maintenance_voice_busy =>
      '서버 또는 Voice 서비스에서 활성 작업이 감지되었습니다. 유휴 상태가 될 때까지 기다리세요. 어떤 서비스도 중지되지 않았습니다.';

  @override
  String get maintenance_voice_unsupported =>
      '준비 확인이 차단되었습니다. 알 수 없거나 외부이거나 검증되지 않은 서비스나 파일에서는 Voice 협업을 사용할 수 없습니다.';

  @override
  String get maintenance_voice_consent_checkbox =>
      '스테이징 전에 검증된 Voice 서비스를 일시 중지하고 검증된 완료 또는 취소 후 복원';

  @override
  String get maintenance_stage_voice => 'Voice 일시 중지 및 검증된 델타 스테이징';

  @override
  String get maintenance_stage_voice_consent =>
      '모든 기준 파일, 소유자 바인딩 및 유휴 상태를 다시 확인한 뒤 백업 스테이징 전에 공개 CLI로 검증된 독립 Voice 서비스만 중지합니다. 이 단계에서는 Core 파일이 변경되지 않습니다. 승인할까요?';

  @override
  String get maintenance_voice_paused =>
      '이 유지보수 작업을 위해 검증된 Voice 서비스가 일시 중지되었습니다. 검증된 Core 활성화, 롤백 또는 취소 후 복원하세요.';

  @override
  String get maintenance_voice_restored =>
      '검증된 Voice 서비스가 복원되어 실행 중임이 확인되었습니다.';

  @override
  String get maintenance_voice_stopped_staging =>
      'Voice는 중지되었지만 Core 파일이 변경되기 전에 스테이징이 거부되었습니다. Core는 변경되지 않았습니다. Voice 복원으로 회복하세요.';

  @override
  String get maintenance_restore_voice => 'Voice 서비스 복원';

  @override
  String get maintenance_restore_voice_consent =>
      'Core 파일과 실행 중인 서버를 확인한 후 검증된 독립 Voice 서비스만 시작할까요? Ares는 새 Voice 프로세스와 최신 상태를 검증하며 자동 재시도를 하지 않습니다.';

  @override
  String get maintenance_cancel_restore_voice => '업데이트 취소 및 Voice 복원';

  @override
  String get maintenance_cancel_restore_voice_consent =>
      'Core를 변경하지 않고 취소하며 검증된 독립 Voice 서비스만 복원할까요? 저장된 유지보수 영수증은 검토를 위해 원장에 유지됩니다.';

  @override
  String get maintenance_cancelled_voice_restored =>
      'Core 적용 전에 업데이트가 취소되었습니다. 기존 Core와 검증된 Voice 서비스가 실행 중입니다.';

  @override
  String get maintenance_ux_title => '서버 업데이트';

  @override
  String get maintenance_ux_benefit =>
      '서버의 Hermes 소프트웨어를 업데이트하여 그룹 채팅이 에이전트에게 작업을 맡기고 각 작업이 끝나면 보고를 받을 수 있게 하고, 최대 256 MiB 파일을 업로드할 수 있게 합니다(25 MiB를 넘는 파일은 이 업데이트가 필요합니다).';

  @override
  String get maintenance_ux_target_label => '대상 서버';

  @override
  String get maintenance_ux_not_checked => '아직 확인하지 않음';

  @override
  String get maintenance_ux_not_checked_hint =>
      '시작하려면 서버를 확인하세요. 확인은 읽기 전용이며 서비스를 중지하거나 파일을 변경하지 않습니다.';

  @override
  String maintenance_ux_last_checked(String time) {
    return '마지막 확인: $time';
  }

  @override
  String get maintenance_ux_saved_record_banner =>
      '이전 세션에서 저장된 기록입니다 — 현재 서버 상태를 다시 확인하세요.';

  @override
  String get maintenance_ux_badge_not_checked => '아직 확인하지 않음';

  @override
  String get maintenance_ux_badge_checking => '진행 중';

  @override
  String get maintenance_ux_badge_ready_to_prepare => '준비 가능';

  @override
  String get maintenance_ux_badge_busy => '서버 사용 중';

  @override
  String get maintenance_ux_badge_blocked => '준비되지 않음';

  @override
  String get maintenance_ux_badge_prepared => '파일 준비됨';

  @override
  String get maintenance_ux_badge_restart_required => '재시작 필요';

  @override
  String get maintenance_ux_badge_awaiting_verify => '검증 대기 중';

  @override
  String get maintenance_ux_badge_voice_paused => 'Voice 일시 중지됨';

  @override
  String get maintenance_ux_badge_updated => '업데이트 완료';

  @override
  String get maintenance_ux_badge_rolled_back => '이전 버전 복원됨';

  @override
  String get maintenance_ux_badge_cancelled => '업데이트 취소됨';

  @override
  String get maintenance_ux_badge_uncertain => '상태 확인 필요';

  @override
  String get maintenance_ux_steps_heading => '업데이트 단계';

  @override
  String get maintenance_ux_step_check => '확인';

  @override
  String get maintenance_ux_step_prepare => '준비';

  @override
  String get maintenance_ux_step_install => '설치';

  @override
  String get maintenance_ux_step_restart => '재시작 및 검증';

  @override
  String get maintenance_ux_step_restore_voice => 'Voice 복원';

  @override
  String get maintenance_ux_how_it_works =>
      '작동 방식: Ares는 SSH로 서버에 로그인하고, 각 단계를 승인한 후에만 실행합니다. 확인 단계는 아무것도 바꾸지 않습니다. 설정, 모델, 채팅, 방은 유지되며 문제가 생기면 이전 버전으로 되돌릴 수 있습니다.';

  @override
  String get maintenance_ux_step_check_desc =>
      '아무것도 바꾸지 않고 서버를 살펴보며, 실행 중인 채팅이나 작업이 없는지 확인합니다.';

  @override
  String get maintenance_ux_step_prepare_desc =>
      '업데이트를 내려받고 현재 파일을 백업합니다. 서버는 계속 실행됩니다.';

  @override
  String get maintenance_ux_step_install_desc => '서버를 잠시 멈추고 새 파일을 설치합니다.';

  @override
  String get maintenance_ux_step_restart_desc =>
      '서버를 다시 시작하고 업데이트가 작동하는지 확인합니다.';

  @override
  String maintenance_ux_progress_step(int step, int total) {
    return '$total단계 중 $step단계';
  }

  @override
  String get maintenance_ux_trust_title => '이 서버를 신뢰할까요?';

  @override
  String maintenance_ux_trust_body(String host) {
    return 'Ares가 SSH로 $host에 처음 연결하며, 게이트웨이가 어떤 컴퓨터인지 확인하지 못했습니다. 서버의 SSH 키 지문은 다음과 같습니다:';
  }

  @override
  String get maintenance_ux_trust_note =>
      '확인하려면 서버에서 ssh-keygen -lf /etc/ssh/ssh_host_ed25519_key.pub 를 실행하세요. Ares는 응답을 기억하고, 이 서버의 키가 바뀌면 중단합니다.';

  @override
  String get maintenance_ux_trust_accept => '신뢰하고 계속';

  @override
  String get maintenance_ux_err_host_key_gateway_body =>
      '이 주소의 서버는 게이트웨이가 실행되는 컴퓨터가 아닙니다. SSH 키가 게이트웨이가 알려 준 키와 일치하지 않습니다. Ares는 로그인 전에 중단했습니다. 다른 주소나 컨테이너를 통해 서버에 접속한다면 SSH 대화 상자에 지문을 입력하세요.';

  @override
  String get maintenance_ux_err_host_key_changed_body =>
      '이 서버의 SSH 키가 이전에 승인한 키와 다릅니다. 서버를 다시 설치한 경우일 수 있지만, 누군가 연결을 가로채고 있다는 뜻일 수도 있습니다. Ares는 로그인 전에 중단했습니다. 예상한 변경이라면 SSH 대화 상자에 새 지문을 입력하세요.';

  @override
  String get maintenance_ux_phase_preparing => '검증된 업데이트 확인 준비 중...';

  @override
  String get maintenance_ux_phase_connecting => 'SSH 연결 중...';

  @override
  String get maintenance_ux_phase_sending => '서버에 요청 전송 중...';

  @override
  String get maintenance_ux_phase_waiting => '서버 결과 대기 중...';

  @override
  String get maintenance_ux_phase_verifying => '인증된 서버 런타임 검증 중...';

  @override
  String maintenance_ux_elapsed_seconds(int seconds) {
    return '경과: $seconds초';
  }

  @override
  String get maintenance_ux_cta_check => '서버 확인';

  @override
  String get maintenance_ux_cta_check_again => '서버 다시 확인';

  @override
  String get maintenance_ux_cta_prepare => '업데이트 준비';

  @override
  String get maintenance_ux_cta_prepare_voice => 'Voice 일시 중지 및 준비';

  @override
  String get maintenance_ux_cta_install => '서버 중지 및 설치';

  @override
  String get maintenance_ux_cta_restart => '재시작 및 검증';

  @override
  String get maintenance_ux_cta_restore_voice => 'Voice 서비스 복원';

  @override
  String get maintenance_ux_cta_cancel_voice => '업데이트 취소 및 Voice 복원';

  @override
  String get maintenance_ux_cta_check_status => '업데이트 상태 확인';

  @override
  String get maintenance_ux_cta_reconcile_voice => '보류 중인 Voice 상태 확인';

  @override
  String get maintenance_ux_cta_rollback => '이전 파일로 되돌리기';

  @override
  String get maintenance_ux_cta_restart_old => '이전 서버 재시작';

  @override
  String get maintenance_ux_cta_finish => '검증 및 다음 업데이트 허용';

  @override
  String get maintenance_ux_cta_recheck => '다시 확인';

  @override
  String get maintenance_ux_state_ready_prepare_body =>
      '서버 확인을 통과했습니다. 서버를 중지하거나 Core 파일을 변경하지 않고 업데이트 파일을 준비할 수 있습니다.';

  @override
  String get maintenance_ux_state_ready_prepare_voice_body =>
      '서버 확인을 통과했습니다. Voice 서비스가 유휴 상태이므로 업데이트 중 안전하게 일시 중지할 수 있습니다.';

  @override
  String get maintenance_ux_state_busy_body =>
      'Hermes가 사용 중입니다. 이 앱에서 열려 있는 채팅을 포함해 서버에서 채팅이나 작업이 실행 중입니다. 끝날 때까지 기다린 뒤 다시 확인하세요. 아무것도 중지되거나 변경되지 않았습니다.';

  @override
  String get maintenance_ux_state_unsupported_body =>
      '현재 서버 구성은 자동 업데이트를 지원하지 않습니다. 아무것도 중지되거나 변경되지 않았습니다.';

  @override
  String get maintenance_ux_state_staged_body =>
      '업데이트 파일이 준비되었습니다. 서버는 이전 버전으로 계속 실행 중입니다. 설치 시 잠시 중지되며 재시작은 별도 승인이 필요합니다.';

  @override
  String get maintenance_ux_state_staged_voice_note =>
      '이 업데이트를 위해 Voice가 일시 중지되었습니다. 지금 설치하거나 Core를 변경하지 않고 취소하여 복원할 수 있습니다.';

  @override
  String get maintenance_ux_state_voice_stopped_body =>
      'Voice가 일시 중지되었지만 Core 파일 변경 전에 준비가 거부되었습니다. 지금 Voice를 복원하세요.';

  @override
  String get maintenance_ux_state_applied_body =>
      '업데이트 파일이 설치되었으며 서버가 현재 오프라인입니다. 재시작을 승인하여 온라인으로 복구하고 검증하세요.';

  @override
  String get maintenance_ux_state_activated_body =>
      '서버가 재시작되었지만 새 기능이 아직 확인되지 않았습니다. 다시 재시작하지 말고 상태를 확인하세요.';

  @override
  String get maintenance_ux_state_core_verified_voice_body =>
      '서버 업데이트가 검증되었지만 Voice가 아직 일시 중지되어 있습니다. Voice를 복원하여 완료하세요.';

  @override
  String get maintenance_ux_state_ready_body =>
      '서버가 업데이트되고 검증되었습니다. 그룹 작업 링크 및 완료 기능을 사용할 수 있습니다.';

  @override
  String get maintenance_ux_state_ready_voice_note =>
      'Voice 서비스도 복원되어 정상 실행이 확인되었습니다.';

  @override
  String get maintenance_ux_state_rolled_back_stopped_body =>
      '이전 서버 파일이 복원되었습니다. 서버는 오프라인이며 업데이트되지 않았습니다. 준비되면 이전 서버를 재시작하세요.';

  @override
  String get maintenance_ux_state_rolled_back_running_body =>
      '서버가 복원된 이전 버전으로 실행 중입니다. 새 업데이트는 설치되지 않았습니다.';

  @override
  String get maintenance_ux_state_cancelled_body =>
      'Core 파일 변경 전에 업데이트가 취소되었습니다. 이전 서버와 Voice 서비스가 실행 중입니다.';

  @override
  String get maintenance_ux_state_pending_local_body =>
      '이 기기에서 이전 업데이트 기록이 발견되었습니다. 실시간 상태가 아니므로 다음 단계 전에 상태를 확인하세요.';

  @override
  String get maintenance_ux_state_unknown_body =>
      '마지막 단계를 확인할 수 없습니다. 반복하지 말고 서버에 저장된 영수증을 확인하세요.';

  @override
  String get maintenance_ux_state_refused_body =>
      '설치 보호를 위해 서버가 이 단계를 거부했습니다. 아래 이유를 확인하세요.';

  @override
  String maintenance_ux_ssh_body(String host) {
    return '해당 컴퓨터의 SSH에 쓰는 사용자 이름과 비밀번호로 $host에 로그인하세요. Ares는 비밀번호를 한 번만 사용하고 저장하지 않습니다.';
  }

  @override
  String maintenance_ux_ssh_host_helper(String host) {
    return '정확히 이 서버 호스트와 일치해야 합니다: $host';
  }

  @override
  String maintenance_ux_confirm_target(String target) {
    return '대상: $target';
  }

  @override
  String get maintenance_ux_confirm_inspect =>
      '이 서버에서 읽기 전용 확인을 실행할까요? 아무것도 중지되거나 변경되지 않습니다.';

  @override
  String get maintenance_ux_confirm_stage =>
      '검증된 업데이트 백업을 준비할까요? 서버는 계속 온라인이며 Core 파일은 변경되지 않습니다.';

  @override
  String get maintenance_ux_confirm_stage_voice =>
      '유휴 Voice 서비스를 일시 중지하고 백업을 준비할까요? 이 단계에서는 Core 파일이 변경되지 않습니다.';

  @override
  String get maintenance_ux_confirm_apply =>
      '업데이트 파일을 설치하기 위해 서버와 대시보드를 잠시 중지할까요? 설정, 모델, 방은 유지됩니다. 재시작은 별도 확인이 필요합니다.';

  @override
  String get maintenance_ux_confirm_activate =>
      '업데이트된 파일로 서버를 재시작하고 그룹 작업 완료 기능을 검증할까요? 설정, 모델, 방은 변경되지 않습니다.';

  @override
  String get maintenance_ux_confirm_restore_voice =>
      '독립 Voice 서비스를 다시 시작하고 실행 여부를 검증할까요?';

  @override
  String get maintenance_ux_confirm_cancel_voice =>
      'Core 파일을 변경하지 않고 업데이트를 취소한 뒤 Voice를 다시 시작할까요?';

  @override
  String get maintenance_ux_confirm_receipt =>
      '서버에 저장된 업데이트 영수증을 읽을까요? 읽기 전용이며 아무것도 변경하지 않습니다.';

  @override
  String get maintenance_ux_confirm_reconcile_voice =>
      '보류 중인 Voice 단계를 반복하지 않고 확인할까요? 아무것도 중지하거나 시작하지 않습니다.';

  @override
  String get maintenance_ux_confirm_rollback =>
      '이전 검증된 Core 파일을 복원하고 서버를 오프라인 상태로 둘까요? 재시작은 별도 확인이 필요합니다.';

  @override
  String get maintenance_ux_confirm_restart_old =>
      '복원된 이전 버전으로 서버를 재시작할까요? 새 업데이트는 활성화되지 않습니다.';

  @override
  String get maintenance_ux_confirm_renew =>
      '완료된 업데이트를 검증하고 이 기록을 정리할까요? 아무것도 중지하거나 재시작하지 않습니다.';

  @override
  String get maintenance_ux_err_wrong_host_title => '잘못된 서버 호스트 입력';

  @override
  String maintenance_ux_err_wrong_host_body(String host) {
    return '이 연결에는 정확한 호스트 $host가 필요합니다. SSH 창에 $host를 입력하세요. 서버는 변경되지 않았습니다.';
  }

  @override
  String get maintenance_ux_err_invalid_ssh_title => '잘못된 SSH 정보';

  @override
  String get maintenance_ux_err_invalid_ssh_body =>
      '호스트, 포트, 사용자 이름을 확인하세요. 지문은 선택 사항이며, 입력할 경우 SHA256: 뒤에 43자가 와야 합니다. 서버에는 아무것도 변경되지 않았습니다.';

  @override
  String get maintenance_ux_err_missing_password_title => 'SSH 비밀번호 필요';

  @override
  String get maintenance_ux_err_missing_password_body =>
      '연결하려면 SSH 비밀번호를 입력하세요. 비밀번호는 저장되지 않습니다. 변경 사항이 없습니다.';

  @override
  String get maintenance_ux_err_host_key_title => 'SSH 호스트 키 지문 불일치';

  @override
  String get maintenance_ux_err_host_key_body =>
      '서버의 SSH 키가 입력한 지문과 일치하지 않습니다. 확인 후 다시 시도하세요. 변경 사항이 없습니다.';

  @override
  String get maintenance_ux_err_auth_title => 'SSH 로그인 실패';

  @override
  String get maintenance_ux_err_auth_body =>
      'SSH 사용자 이름과 비밀번호를 확인하고 다시 시도하세요. 변경 사항이 없습니다.';

  @override
  String get maintenance_ux_err_connection_title => '서버에 연결할 수 없음';

  @override
  String get maintenance_ux_err_connection_body_readonly =>
      '서버가 온라인 상태이고 네트워크에서 접근 가능한지 확인한 후 다시 시도하세요. 변경 사항이 없습니다.';

  @override
  String get maintenance_ux_err_connection_body_uncertain =>
      '업데이트 단계 전송 후 연결이 끊겼습니다. 서버가 변경되지 않았다고 가정하지 말고 먼저 상태를 확인하세요.';

  @override
  String get maintenance_ux_err_timeout_title => '서버 응답 시간 초과';

  @override
  String get maintenance_ux_err_timeout_body_readonly =>
      '확인이 시간 내에 완료되지 않았습니다. 네트워크를 확인하고 다시 시도하세요. 변경 사항이 없습니다.';

  @override
  String get maintenance_ux_err_timeout_body_uncertain =>
      '전송 후 요청 시간이 초과되었습니다. 다음 작업 전에 업데이트 상태를 확인하세요.';

  @override
  String get maintenance_ux_err_target_changed_title => 'SSH 대상 또는 저장 기록이 변경됨';

  @override
  String get maintenance_ux_err_target_changed_body =>
      '시작할 때 사용한 것과 동일한 SSH 호스트, 포트, 사용자, 지문을 사용하거나 다시 확인하세요.';

  @override
  String get maintenance_ux_err_diff_release_title => '다른 버전의 보류 중인 업데이트가 있음';

  @override
  String get maintenance_ux_err_diff_release_body =>
      '새 업데이트를 시작하기 전에 먼저 상태를 확인해 이전 기록을 마무리하세요.';

  @override
  String get maintenance_ux_err_blocked_title => '서버 보호를 위해 작업이 차단됨';

  @override
  String get maintenance_ux_err_blocked_body =>
      '완료되지 않은 업데이트가 이미 기록되어 있습니다. 단계를 반복하지 말고 상태를 확인하세요.';

  @override
  String get maintenance_ux_err_voice_not_restored_title =>
      '먼저 Voice 서비스를 복원해야 함';

  @override
  String get maintenance_ux_err_voice_not_restored_body =>
      '이 업데이트 기록을 마치기 전에 일시 중지된 Voice 서비스를 복원하세요.';

  @override
  String get maintenance_ux_err_unverified_title => '실행 중인 서버를 검증할 수 없음';

  @override
  String get maintenance_ux_err_unverified_body =>
      '인증된 연결로 서버 프로세스를 확인할 수 없습니다. 서버 시작이 끝난 뒤 상태를 확인하세요.';

  @override
  String get maintenance_ux_err_malformed_title => '서버 응답을 검증할 수 없음';

  @override
  String get maintenance_ux_err_malformed_body_readonly =>
      '서버가 읽을 수 없거나 일치하지 않는 영수증을 반환했습니다. 변경 사항이 없습니다.';

  @override
  String get maintenance_ux_err_malformed_body_uncertain =>
      '전송 후 읽을 수 없는 영수증이 반환되었습니다. 계속하기 전에 상태를 확인하세요.';

  @override
  String get maintenance_ux_err_stale_title => '활성 서버 연결이 변경됨';

  @override
  String get maintenance_ux_err_stale_body =>
      '서버 플러그인으로 돌아가 현재 서버에 대해 이 화면을 다시 여세요.';

  @override
  String get maintenance_ux_err_unknown_title => '문제가 발생했습니다';

  @override
  String get maintenance_ux_err_unknown_body_readonly =>
      '확인을 완료할 수 없습니다. 서버는 변경되지 않았습니다. 아래에서 안전한 진단 보고서를 복사할 수 있습니다.';

  @override
  String get maintenance_ux_err_unknown_body_uncertain =>
      '확인을 받기 전에 단계가 종료되었습니다. 계속하기 전에 상태를 확인하세요.';

  @override
  String get maintenance_ux_reason_busy =>
      '서버 또는 Voice 서비스에서 채팅이나 작업이 아직 실행 중입니다.';

  @override
  String get maintenance_ux_reason_restarting =>
      '서버에서 Hermes가 다시 시작되는 중입니다. 다시 실행되고 진행 중인 작업이 없을 때까지 업데이트가 기다립니다.';

  @override
  String get maintenance_ux_reason_other_gateway =>
      '이 서버에서 다른 게이트웨이 프로세스가 실행 중입니다.';

  @override
  String get maintenance_ux_reason_unsupported_env =>
      '이 서버 설치 또는 서비스 관리자는 자동 업데이트를 지원하지 않습니다.';

  @override
  String get maintenance_ux_reason_baseline => '현재 서버 파일이 예상 기준 버전과 일치하지 않습니다.';

  @override
  String get maintenance_ux_reason_lifecycle =>
      '서버의 중지 또는 시작이 정상적으로 확인되지 않았습니다.';

  @override
  String get maintenance_ux_reason_voice_unavail =>
      '독립 Voice 서비스를 자동으로 제어할 수 없습니다.';

  @override
  String get maintenance_ux_reason_generic =>
      '설정을 안전하게 유지하기 위해 서버가 이 단계를 거부했습니다.';

  @override
  String get maintenance_ux_details_title => '기술 세부정보 및 복구';

  @override
  String get maintenance_ux_copy_diagnostic => '진단 보고서 복사';

  @override
  String get maintenance_ux_diagnostic_copied => '진단 보고서가 복사되었습니다(비밀번호 제외).';

  @override
  String get maintenance_ux_details_version => '업데이트 버전';

  @override
  String get maintenance_ux_details_action_id => '작업 ID';

  @override
  String get maintenance_ux_details_raw_state => '원시 상태';

  @override
  String get maintenance_ux_details_raw_code => '진단 코드';

  @override
  String get maintenance_ux_details_recovery => '복구 작업';

  @override
  String get whats_new_533_guided_maintenance =>
      '검증된 SSH 기반 안내형 서버 유지 관리에서 실제 단계별 진행 상황, 명확한 오류 설명, 안전한 다음 작업을 표시하며, 각 단계의 명시적 승인은 그대로 유지됩니다.';

  @override
  String get whats_new_533_group_labels_files =>
      '그룹 채팅에서 서버가 제공한 작성자 레이블을 정확히 표시하고, 그룹 파일을 저장 및 공유 작업이 포함된 카드로 표시합니다.';

  @override
  String get ng_room_sender_automated => '자동 업데이트';

  @override
  String get ng_room_sender_unknown => '알 수 없는 발신자';

  @override
  String get ng_room_media_unavailable => '파일을 사용할 수 없음';

  @override
  String get ng_room_media_unavailable_origin =>
      '이 게이트웨이에서는 이 발신자의 파일을 사용할 수 없습니다.';

  @override
  String get attachment_unauthorized => '이 파일을 다운로드할 권한이 없습니다.';

  @override
  String get attachment_not_found => '게이트웨이에서 파일을 찾을 수 없습니다.';

  @override
  String get attachment_download_cancelled => '다운로드가 취소되었습니다.';

  @override
  String get attachment_cancel_download => '다운로드 취소';

  @override
  String get attachment_save_file => '파일 저장';

  @override
  String attachment_kanban_label(String id) {
    return '칸반 첨부 파일 #$id';
  }

  @override
  String ng_board_upload_too_large(int limitMb) {
    return '파일이 업로드 제한($limitMb MB)을 초과합니다.';
  }

  @override
  String ng_board_upload_memory_limit(int limitMb) {
    return '이 브라우저에서는 메모리에서 최대 $limitMb MB 파일만 업로드할 수 있습니다.';
  }

  @override
  String get whats_new_534_free_models_deadline =>
      '무료 모델 백그라운드 확인이 제한 시간에 도달하면 추가 봇 요청을 보내지 않고 깔끔하게 중단됩니다.';

  @override
  String get whats_new_534_video_cleanup => '동영상 미리보기가 임시 파일을 안전하게 정리합니다.';

  @override
  String get whats_new_535_gateway_html_preview =>
      '에이전트가 Hermes 서버에 만든 HTML 파일이 이제 오류 대신 Ares의 샌드박스 미리보기에서 열립니다.';

  @override
  String get whats_new_535_status_bar_collapse =>
      '상태 표시줄 설정에서 컨텍스트 사용량을 끄면 이제 측정기와 세부 내역이 숨겨집니다. 모든 상태 항목을 끄면 상태 표시줄이 공간을 차지하지 않습니다.';

  @override
  String get whats_new_535_custom_headers_auth =>
      '게이트웨이에 추가한 사용자 지정 요청 헤더가 이제 로그인 토큰 갱신, 대체 상태 확인 및 비밀번호 로그인 시에도 전송됩니다.';

  @override
  String get whats_new_536_context_meter_default =>
      '컨텍스트 미터가 다시 기본으로 표시됩니다. + 메뉴의 상태에서 숨길 수 있으며 Ares가 선택을 기억합니다.';

  @override
  String get whats_new_536_status_chips_keyboard =>
      '키보드가 열려 있을 때 메시지 입력란 위의 상태 칩이 더 이상 잘리지 않습니다. 공간이 부족하면 키보드를 닫을 때까지 해당 줄이 숨겨집니다.';

  @override
  String get whats_new_536_server_update_ssh =>
      '이제 서버 업데이트에 SSH 지문이 필요 없습니다. Ares가 게이트웨이로 서버를 확인하거나 한 번 물어봅니다. 각 단계가 하는 일을 알려 주며, 진행률은 컨텍스트 미터와 같은 막대로 표시됩니다.';

  @override
  String get whats_new_537_enter_sends =>
      '이제 Enter를 누르면 그룹 채팅을 포함해 항상 메시지가 전송되고, Shift+Enter는 줄을 바꿉니다. Enter로 줄을 바꾸려면 설정의 키보드 단축키에서 켜세요.';

  @override
  String get whats_new_537_send_button_spacing =>
      '보내기 버튼이 더 이상 메시지 입력란 가장자리에 닿지 않습니다.';

  @override
  String get ng_booster_title => '할당량 부스터';

  @override
  String ng_booster_intro(int hours) {
    return '구독 사용량이 $hours시간 이내에 초기화되고 남은 할당량이 있으면, 게이트웨이가 해당 모델을 높은 추론 수준의 기본 모델로 지정하고 할당량을 다 쓰거나 초기화되면 원래대로 되돌립니다.';
  }

  @override
  String get ng_booster_state_boosting => '부스트 중';

  @override
  String get ng_booster_state_watching => '감시 중';

  @override
  String get ng_booster_state_observe => '관찰만';

  @override
  String get ng_booster_state_paused => '일시 중지됨';

  @override
  String get ng_booster_pause => '일시 중지';

  @override
  String get ng_booster_resume => '재개';

  @override
  String get ng_booster_paused_toast => '부스터를 일시 중지했습니다.';

  @override
  String get ng_booster_resumed_toast => '부스터를 재개했습니다.';

  @override
  String get ng_booster_action_failed => '부스터를 변경하지 못했습니다. 다시 시도하세요.';

  @override
  String get ng_booster_unavailable => '할당량 부스터를 불러오지 못했습니다.';

  @override
  String ng_booster_active(String model, String effort) {
    return '$model 사용 중 (추론 수준: $effort)';
  }

  @override
  String ng_booster_active_reason(String window, String percent, String time) {
    return '$window: $percent% 남음, $time 초기화';
  }

  @override
  String ng_booster_returns_to(String model) {
    return '이후 $model(으)로 돌아갑니다';
  }

  @override
  String get ng_booster_not_run => '이 게이트웨이에서 부스터가 아직 실행되지 않았습니다.';

  @override
  String get ng_booster_observe_note => '관찰만: 할 작업을 기록만 하고 기본 모델은 바꾸지 않습니다.';

  @override
  String get ng_booster_usage_stale => '사용량 데이터가 없거나 오래되어 새 부스트를 시작하지 않습니다.';

  @override
  String ng_booster_error(String message) {
    return '마지막 실행에서 문제가 보고되었습니다: $message';
  }

  @override
  String get ng_booster_watched => '감시 중인 할당량';

  @override
  String get ng_booster_eligible => '준비됨';

  @override
  String ng_booster_left(String percent) {
    return '$percent% 남음';
  }

  @override
  String ng_booster_resets(String time) {
    return '$time 초기화';
  }

  @override
  String get ng_booster_unknown => '알 수 없음';

  @override
  String get ng_booster_recent => '최근 변경';

  @override
  String get ng_booster_event_start => '부스트함';

  @override
  String get ng_booster_event_switch => '전환함';

  @override
  String get ng_booster_event_revert => '복원함';

  @override
  String get ng_booster_event_abandon => '사용자 변경 유지';

  @override
  String get ng_booster_event_heal => '추론 수준 재적용';

  @override
  String get ng_booster_event_would => '부스트 예정';

  @override
  String get ng_booster_event_error => '문제';

  @override
  String get ng_boosterhost_title => '할당량 부스터';

  @override
  String get ng_boosterhost_intro =>
      '서버 유지 관리가 그룹 채팅 Core를 업데이트하는 것과 같은 방식으로 이 게이트웨이의 서버에 SSH로 할당량 부스터를 설치합니다. 5분마다 실행되고 관찰 모드로 시작하며, 켜기 전까지는 기본 모델을 바꾸지 않습니다. 감시할 할당량은 서버의 설정 파일에서 정합니다.';

  @override
  String get ng_boosterhost_card_body =>
      '곧 초기화되는 구독 할당량을 먼저 사용합니다. SSH로 설치, 업데이트하거나 켤 수 있습니다.';

  @override
  String get ng_boosterhost_open => '설정';

  @override
  String get ng_boosterhost_not_checked =>
      '아직 확인하지 않았습니다. \'서버 확인\'은 SSH로 연결만 하고 아무것도 바꾸지 않습니다.';

  @override
  String get ng_boosterhost_check => '서버 확인';

  @override
  String get ng_boosterhost_install => '설치';

  @override
  String get ng_boosterhost_update => '업데이트';

  @override
  String get ng_boosterhost_activate => '켜기';

  @override
  String get ng_boosterhost_activate_title => '부스터를 켤까요?';

  @override
  String get ng_boosterhost_activate_body =>
      '이제부터 할당량 초기화가 다가오면 서버가 스스로 기본 모델을 바꾸고, 이후 다시 되돌립니다. 모델 페이지에서 일시 중지할 수 있습니다.';

  @override
  String get ng_boosterhost_remove => '제거';

  @override
  String get ng_boosterhost_remove_title => '할당량 부스터를 제거할까요?';

  @override
  String get ng_boosterhost_remove_body =>
      '진행 중인 부스트를 먼저 되돌리므로 기본 모델은 이전 모델로 돌아갑니다. 설정과 변경 기록은 서버에 남습니다.';

  @override
  String ng_boosterhost_installed(String version) {
    return '설치됨: $version';
  }

  @override
  String get ng_boosterhost_not_installed => '설치되지 않음';

  @override
  String ng_boosterhost_update_available(String version) {
    return '업데이트가 있습니다($version).';
  }

  @override
  String get ng_boosterhost_unmanaged =>
      'Ares가 설치하지 않은 사본이 있습니다. 설치하면 교체되며 이전 사본은 서버에 보관됩니다.';

  @override
  String ng_boosterhost_schedule(String state) {
    return '일정: $state';
  }

  @override
  String get ng_boosterhost_sched_loaded => '5분마다 실행';

  @override
  String get ng_boosterhost_sched_stopped => '설치됐지만 실행 중이 아님';

  @override
  String get ng_boosterhost_sched_missing => '설정되지 않음';

  @override
  String get ng_boosterhost_sched_unsupported =>
      '이 서버에는 launchd도 systemd도 없습니다';

  @override
  String ng_boosterhost_mode(String mode) {
    return '모드: $mode';
  }

  @override
  String get ng_boosterhost_mode_active => '활성';

  @override
  String ng_boosterhost_rules(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '할당량 $count개 감시 중',
      zero: '감시 중인 할당량 없음',
    );
    return '$_temp0';
  }

  @override
  String get ng_boosterhost_no_rules =>
      '감시할 할당량을 정하려면 서버의 ~/.hermes/plugin-data/model-booster/settings.json에 규칙을 추가하세요.';

  @override
  String ng_boosterhost_main_model(String model) {
    return '기본 모델: $model';
  }

  @override
  String get ng_boosterhost_working => '서버에서 작업 중…';

  @override
  String get ng_boosterhost_done => '완료했습니다.';

  @override
  String get ng_boosterhost_err_connect =>
      'SSH로 연결하지 못했습니다. 호스트, 포트, 사용자 이름, 비밀번호, 지문을 확인하세요.';

  @override
  String get ng_boosterhost_err_details =>
      'SSH 정보가 올바르지 않습니다. 호스트, 사용자 이름, 지문(SHA256:…)을 확인하세요.';

  @override
  String get ng_boosterhost_err_unreachable => '해당 주소와 포트에서 서버가 응답하지 않았습니다.';

  @override
  String get ng_boosterhost_err_host_key =>
      '서버의 호스트 키가 일치하지 않습니다. 아무것도 보내지 않았습니다.';

  @override
  String get ng_boosterhost_err_receipt =>
      '서버 응답이 이 요청과 맞지 않아 아무것도 가정하지 않습니다. 서버를 다시 확인하세요.';

  @override
  String get ng_boosterhost_err_hermes => '서버에서 이 계정의 홈 폴더에 Hermes가 없습니다.';

  @override
  String get ng_boosterhost_err_busy =>
      '서버에서 다른 부스터 변경이 진행 중입니다. 잠시 후 다시 시도하세요.';

  @override
  String get ng_boosterhost_err_enable => '플러그인은 복사했지만 Hermes가 활성화하지 못했습니다.';

  @override
  String get ng_boosterhost_err_import =>
      '이 서버의 Hermes Python으로 플러그인을 시작하지 못했습니다. 아무것도 바꾸지 않았습니다.';

  @override
  String get ng_boosterhost_err_not_installed => '이 서버에는 부스터가 설치되어 있지 않습니다.';

  @override
  String get ng_boosterhost_err_settings => '서버의 부스터 설정이 올바르지 않습니다.';

  @override
  String ng_boosterhost_err_other(String code) {
    return '서버에서 이 작업을 끝내지 못했습니다($code).';
  }

  @override
  String get whats_new_538_quota_booster =>
      '할당량 부스터: 서버가 곧 초기화될 구독 모델로 전환해 할당량을 다 쓰거나 초기화될 때까지 높은 추론 수준으로 사용한 뒤 원래대로 돌아갈 수 있습니다. 더보기 › 서버 플러그인에서 설정하고, 모델 페이지에서 상태를 보거나 일시 중지하세요.';

  @override
  String get maint_queue_cta_run_when_idle => '유휴 상태일 때 실행';

  @override
  String get maint_queue_cta_cancel => '예약된 업데이트 취소';

  @override
  String get maint_queue_confirm_title => '유휴 상태일 때 업데이트를 실행할까요?';

  @override
  String get maint_queue_confirm_body =>
      'Ares가 5분마다 확인하여 실행 중인 작업이 없을 때 업데이트를 설치합니다(게이트웨이가 잠시 재시작됩니다). 업데이트 확인에 실패하면 자동으로 롤백됩니다. 대기열은 7일 후 만료되며 완료 후 자동으로 제거됩니다.';

  @override
  String get maint_queue_confirm_cancel_title => '예약된 업데이트를 취소할까요?';

  @override
  String get maint_queue_confirm_cancel_body =>
      '서버에서 예약된 업데이트 작업을 제거할까요? 아직 중지되거나 변경된 내용은 없습니다.';

  @override
  String get maint_queue_voice_checkbox =>
      '업데이트 중 유휴 상태의 Voice 서비스도 잠시 중지한 뒤 다시 시작';

  @override
  String get maint_queue_badge_waiting => '유휴 대기 중';

  @override
  String get maint_queue_badge_running => '업데이트 중';

  @override
  String get maint_queue_badge_failed => '예약 업데이트 실패';

  @override
  String get maint_queue_badge_expired => '대기열 만료됨';

  @override
  String get maint_queue_badge_cancelled => '대기열 취소됨';

  @override
  String get maint_queue_waiting_title => '서버가 유휴 상태가 되기를 기다리는 중';

  @override
  String get maint_queue_waiting_body =>
      '서버가 5분마다 확인하며 실행 중인 작업이 없으면 자동으로 업데이트를 설치한 뒤 이 작업을 제거합니다.';

  @override
  String get maint_queue_running_body =>
      '서버가 유휴 상태가 되어 지금 업데이트를 설치하고 있습니다. 잠시 후 상태를 다시 확인하세요.';

  @override
  String maint_queue_last_checked(String time) {
    return '마지막 확인: $time';
  }

  @override
  String maint_queue_waiting_reason(String reason) {
    return '대기 이유: $reason';
  }

  @override
  String maint_queue_expires(String time) {
    return '만료: $time';
  }

  @override
  String get maint_queue_outcome_done => '예약된 업데이트가 자동으로 완료되었고 예약 작업이 제거되었습니다.';

  @override
  String maint_queue_outcome_failed(String reason) {
    return '예약된 업데이트가 중단되었고 예약 작업이 제거되었습니다. $reason';
  }

  @override
  String get maint_queue_outcome_expired =>
      '예약된 업데이트가 7일 동안 유휴 시간을 찾지 못해 만료되었고 예약 작업이 제거되었습니다. 변경된 내용은 없습니다.';

  @override
  String get maint_queue_outcome_cancelled =>
      '예약된 업데이트가 취소되었고 예약 작업이 제거되었습니다. 변경된 내용은 없습니다.';

  @override
  String get maint_queue_details_state => '대기열 상태';

  @override
  String get whats_new_539_run_when_idle =>
      '이제 서버 유지 관리에서 서버에 실행 중인 작업이 없을 때까지 기다렸다가 그룹 채팅 업데이트를 자동으로 설치할 수 있습니다.';

  @override
  String get ng_sidebar_shortcuts_title => '사이드바 바로 가기';

  @override
  String get ng_sidebar_shortcuts_subtitle =>
      '더 보기와 설정 위에 있는 바로 가기 4개를 선택하세요. 사이드바에서 바로 가기를 길게 눌러도 됩니다.';

  @override
  String get ng_sidebar_shortcuts_change => '바로 가기 변경';

  @override
  String get ng_sidebar_shortcuts_fixed => '더 보기와 설정은 항상 사이드바에 표시됩니다.';

  @override
  String get ng_sidebar_shortcuts_reset => '기본값으로 재설정';

  @override
  String ng_sidebar_shortcuts_slot(int number) {
    return '바로 가기 $number';
  }

  @override
  String get ng_bubbles_setting_title => '메시지마다 별도 말풍선';

  @override
  String get ng_bubbles_setting_subtitle =>
      '도구 호출 사이에 어시스턴트가 보내는 각 메시지를 자체 복사 버튼이 있는 별도 말풍선으로 표시합니다. 모두 복사는 답장의 ⋯ 메뉴에 있습니다.';

  @override
  String get ng_bubbles_copy_all => '모두 복사';

  @override
  String get ng_bubbles_more_actions => '추가 작업';

  @override
  String get ng_bubbles_react => '반응하기';

  @override
  String get ng_bubbles_reaction_thumbs_up => '좋아요';

  @override
  String get ng_bubbles_reaction_thumbs_down => '싫어요';

  @override
  String get ng_bubbles_reaction_done => '해결됨';

  @override
  String get ng_bubbles_reaction_looking => '확인 중';

  @override
  String get ng_bubbles_reaction_question => '질문';

  @override
  String get whats_new_5310_sidebar_shortcuts =>
      '칸반이나 에이전트처럼 사이드바 바로 가기가 열 화면을 선택하세요. 바로 가기를 길게 누르거나 설정 › 채팅 및 세션으로 이동하세요.';

  @override
  String get whats_new_5310_run_when_idle_sign_in =>
      '대시보드 로그인이 필요한 서버에서도 이제 \'유휴 상태일 때 실행\'이 표시됩니다.';

  @override
  String get whats_new_540_toolbar =>
      '채팅 도구 모음: 설정 › 채팅에서 아이콘으로 표시할 작업을 선택하세요. 선택하기 전에는 모두 메뉴에 있으며, 이전 레이아웃도 그곳에서 다시 켤 수 있습니다.';

  @override
  String get whats_new_540_push_previews =>
      '서버 푸시 알림에 답변의 첫 부분을 표시할 수 있습니다. 설정 › 알림에서 메시지 미리 보기를 끄거나 잠금 화면에 표시하도록 허용할 수 있습니다.';

  @override
  String get whats_new_540_scroll =>
      '스트리밍 중인 답변이 더 이상 깜박이지 않으며, 새 답변은 첫 줄에서 멈추고 최신으로 이동 버튼이 표시됩니다(설정 › 채팅).';

  @override
  String get whats_new_540_bubbles =>
      '답변의 각 메시지를 별도 말풍선으로 표시하는 옵션이 생겼고(설정 › 모양), 이모지 반응은 이제 반응하기 버튼 하나에 모였습니다.';

  @override
  String get whats_new_540_read_aloud =>
      '소리 내어 읽기가 긴 답변에서 더 빨리 시작되고, 일시 중지와 재개가 가능하며, 읽고 있는 문장을 강조하고 실패한 이유를 알려 줍니다.';

  @override
  String get whats_new_540_questions =>
      'Hermes의 질문은 답할 때까지 화면에 남아 있고, 하위 에이전트 카드와 실행 중인 하위 에이전트가 더 이상 멈추지 않습니다.';

  @override
  String get whats_new_540_render =>
      '[SILENT]만 있는 답변은 숨겨집니다. 수식 조판과 채팅 속 세션 링크를 위한 새 스위치가 추가되었습니다(설정 › 채팅).';

  @override
  String get whats_new_540_look =>
      '새로운 시스템과 일치 강조 색상, 더 큰 터치 영역, 텍스트 크기에 맞춰 아이콘 크기를 조절하는 옵션이 추가되었고, 저장된 게이트웨이 이름을 바꿀 수 있습니다.';

  @override
  String get whats_new_540_tailnet =>
      '내장 Tailscale을 사용하는 연결이 이제 채팅과 음성에 연결되며, Kanban 사용 불가 알림은 닫거나 끌 수 있습니다.';

  @override
  String get whats_new_540_car =>
      '차량이 연결되어 있는 동안에는 휴대전화에서 Ares가 열려 있어도 답변이 차량으로 전달되어 소리 내어 읽힙니다(설정 › 알림).';

  @override
  String get whats_new_541_server_update_retry =>
      '서버 업데이트: 업데이트를 설치하려는 순간 서버가 바빠지면, Ares가 오류로 멈추지 않고 기다렸다가 다시 시도합니다.';

  @override
  String get room_tasks_open => '그룹 작업';

  @override
  String get room_tasks_title => '이 그룹의 작업';

  @override
  String get room_tasks_section_open => '진행 중';

  @override
  String get room_tasks_assign => '배정 대상';

  @override
  String get room_tasks_reassign => '재배정 대상';

  @override
  String get room_tasks_reassign_running =>
      '이 작업은 실행 중입니다. 재배정하면 현재 에이전트의 작업이 중단되고 작업이 새 에이전트에게 넘어갑니다.';

  @override
  String get room_tasks_delete_running =>
      '이 작업은 실행 중입니다. 삭제하면 현재 에이전트의 작업이 중지되고 작업이 영구적으로 삭제됩니다.';

  @override
  String room_tasks_assigned_to(String name) {
    return '담당: $name';
  }

  @override
  String room_tasks_assigned_ok(String name) {
    return '이제 $name에게 배정되었습니다.';
  }

  @override
  String get room_tasks_no_agents => '이 그룹에는 이 작업을 맡을 수 있는 다른 에이전트가 없습니다';

  @override
  String get room_tasks_block_reason => '차단된 이유';

  @override
  String get room_tasks_no_reason => '이유가 제공되지 않았습니다.';

  @override
  String get room_tasks_note_hint => '해결 방법 또는 결정 입력';

  @override
  String room_tasks_note_hint_for(String name) {
    return '$name에게 보낼 해결 방법 또는 결정 입력';
  }

  @override
  String get room_tasks_note_explain =>
      '답변이 작업에 추가됩니다. 담당 에이전트는 작업이 재개될 때 이를 읽습니다.';

  @override
  String get room_tasks_blocked_unassigned =>
      '담당자가 없습니다. 답변이 전달되도록 에이전트를 배정하세요.';

  @override
  String get room_tasks_send_only => '보내고 차단 유지';

  @override
  String get room_tasks_send_unblock => '보내고 차단 해제';

  @override
  String get room_tasks_unblock => '차단 해제';

  @override
  String get room_tasks_unblocked => '차단이 해제되었습니다.';

  @override
  String room_tasks_sent_only(String name) {
    return '$name에게 보냈습니다. 작업은 아직 차단되어 있습니다.';
  }

  @override
  String get room_tasks_sent_only_unassigned => '작업에 추가했습니다. 아직 차단되어 있습니다.';

  @override
  String room_tasks_sent_unblocked(String name) {
    return '$name에게 보내고 차단을 해제했습니다.';
  }

  @override
  String get room_tasks_sent_unblocked_unassigned => '작업에 추가하고 차단을 해제했습니다.';

  @override
  String get room_tasks_sent_not_unblocked =>
      '답변은 저장되었지만 작업 차단을 해제하지 못했습니다. 다시 탭하여 재시도하세요. 답변이 두 번 전송되지는 않습니다.';

  @override
  String get room_tasks_no_longer_blocked =>
      '이 작업은 더 이상 차단되어 있지 않습니다. 아무것도 전송되지 않았습니다.';

  @override
  String get room_tasks_action_failed => '작업에 실패했습니다. 변경된 내용이 없습니다.';

  @override
  String get whats_new_550_group_tasks =>
      '그룹 작업: 그룹 채팅 상단의 작업 버튼을 탭하면 모든 작업과 담당자를 볼 수 있습니다. 차단된 작업은 빨간색으로 표시되며, 그 자리에서 답변하고 차단을 해제할 수 있습니다. 에이전트를 배정하거나 재배정할 수도 있습니다.';

  @override
  String get whats_new_551_tailscale =>
      '내장 Tailscale: 서버의 첫 확인이 실패해도 Ares가 tailnet에서 이 기기의 자리를 유지하므로 다시 시도할 때 새 인증 키가 필요하지 않습니다. Ares가 백그라운드에 있을 때도 연결이 유지되며, 인증 키가 거부되면 그렇게 알려 줍니다.';

  @override
  String get whats_new_556_groups_models =>
      '그룹 채팅은 선택적 세부 정보를 기다리지 않고 열리며, 수락된 메시지는 바로 표시됩니다. 두 선택 방식 모두 사용자 지정 모델 ID를 입력할 수 있습니다. 프로젝트별 채팅, 대기열 첨부 파일 및 설정 백업도 포함됩니다.';

  @override
  String get whats_new_555_reliability =>
      '메시지를 보낸 뒤 바로 다음 초안을 준비하고, 거절 시 더 안전하게 복원할 수 있습니다. 프로세스 보고를 간결하게 표시하고 채팅을 점진적으로 렌더링하며 중복 알림을 줄였습니다. 기존 기능은 모두 유지됩니다.';

  @override
  String get whats_new_554_commands =>
      '슬래시 명령: /discard는 Hermes 재시작 중 손실된 턴을 다시 보내지 않고 해결하고, /queue는 공유 서버 큐를 사용하며, 추가 편집기 바로 가기로 Clear, Retry, Compress, History, Export, Branch, Rewind, Checkpoints를 열 수 있습니다.';

  @override
  String get whats_new_552_first_run =>
      '안내식 첫 실행: Hermes를 실행할 곳을 선택하고 SSH, 명령 또는 QR 코드로 컴퓨터에 설치한 다음 Nous Portal을 연결해 첫 에이전트를 설정하세요.';

  @override
  String get whats_new_552_existing =>
      '안전한 설정: Hermes가 이미 설치되어 있으면 Ares는 재설치, 비밀번호 변경 또는 재시작을 하지 않고 그대로 둡니다. 에이전트의 기존 SOUL도 보존합니다.';

  @override
  String get whats_new_552_nous =>
      '브라우저에서 돌아오면 Ares를 재시작하지 않아도 Nous 로그인 상태가 새로고침됩니다. 데스크톱 설정은 공유 시트 대신 시스템 브라우저와 복사를 사용합니다.';

  @override
  String get whats_new_552_delete_tasks =>
      '그룹 작업: 메뉴에서 작업을 삭제할 수 있으며, 확인 절차와 실행 중인 작업에 대한 경고가 표시됩니다.';

  @override
  String get whats_new_550_asks_you =>
      '멘션: 채팅에서 에이전트의 @이름이 강조 표시되고, 나에게 질문하거나 내 결정을 기다리는 답변에는 \"나에게 질문\" 표시가 붙습니다. 이 표시는 설정에서 끌 수 있습니다.';

  @override
  String get whats_new_550_groups_profiles =>
      '그룹: 서버의 다른 프로필에 속한 그룹(예: Hermes 데스크톱 앱에서 만든 그룹)이 이제 그룹 목록에 표시됩니다.';

  @override
  String get whats_new_550_local_hermes =>
      'Local Hermes(실험적): 이제 서버를 설정하지 않고도 이 기기에서 Hermes를 실행할 수 있습니다. 설정에서 Local Hermes를 열어 시작하세요.';

  @override
  String get ng_message_asks_you => '질문함';

  @override
  String get ng_asks_you_highlight => '묻는 메시지 강조';

  @override
  String get ng_asks_you_highlight_summary => '결정이 필요하거나 당신을 기다리는 답변을 표시합니다.';

  @override
  String get ng_fr_tagline => '내 Hermes 에이전트, 이 기기에서도 일하는 어디서나.';

  @override
  String get ng_fr_get_started => '시작하기';

  @override
  String get ng_fr_existing => '이미 Hermes를 실행 중이에요';

  @override
  String get ng_fr_welcome_footnote =>
      'Ares는 Nous Research의 Hermes Agent를 위한 독립 앱입니다.';

  @override
  String get ng_fr_where_title => 'Hermes를 어디에서 실행할까요?';

  @override
  String get ng_fr_where_body =>
      'Hermes는 에이전트이고, Ares는 에이전트와 대화하는 공간입니다. 나중에 다른 위치도 추가할 수 있어요.';

  @override
  String get ng_fr_where_phone => '이 휴대폰에서';

  @override
  String get ng_fr_where_phone_body =>
      '개인적으로 오프라인에서도 작동합니다. 도구와 더 큰 모델을 쓰려면 Nous Portal을 추가하세요.';

  @override
  String get ng_fr_where_computer => '내 컴퓨터에서';

  @override
  String get ng_fr_where_computer_body =>
      'Mac, Linux 또는 Windows 컴퓨터에 Hermes를 설치합니다. Ares가 SSH로 대신 설치해 드릴 수 있어요.';

  @override
  String get ng_fr_where_server => '이미 실행 중';

  @override
  String get ng_fr_where_server_body =>
      '서버, Tailscale 또는 HTTPS 주소에서 실행 중인 Hermes에 연결합니다.';

  @override
  String get ng_fr_install_title => '컴퓨터에 Hermes 설치';

  @override
  String get ng_fr_tab_ssh => '자동 설치';

  @override
  String get ng_fr_tab_command => '명령어';

  @override
  String get ng_fr_tab_qr => 'QR 코드';

  @override
  String get ng_fr_ssh_body =>
      'Ares가 SSH로 Mac 또는 Linux 컴퓨터에 로그인해 공식 Hermes 설치 프로그램을 실행하고 이 휴대폰의 로그인을 설정합니다. 약 5분 걸립니다.';

  @override
  String get ng_fr_ssh_mac => 'Mac: 시스템 설정 > 일반 > 공유에서 \'원격 로그인\'을 켜세요.';

  @override
  String get ng_fr_ssh_linux =>
      'Linux: SSH 서버가 실행 중이어야 합니다. Windows: 대신 명령어를 사용하세요.';

  @override
  String get ng_fr_ssh_button => 'SSH로 설치';

  @override
  String get ng_fr_ssh_dialog_body =>
      '해당 컴퓨터에서 사용하는 사용자 이름과 비밀번호로 로그인하세요. Ares는 비밀번호를 한 번만 사용하며 절대 저장하지 않습니다.';

  @override
  String get ng_fr_ssh_host_helper =>
      '컴퓨터 이름 또는 로컬 주소(예: 192.168.1.20 또는 my-mac.local).';

  @override
  String get ng_fr_step_connecting => 'SSH로 연결 중';

  @override
  String get ng_fr_step_checking => 'Hermes 확인 중';

  @override
  String get ng_fr_step_installing => 'Hermes 설치 중(몇 분 소요)';

  @override
  String get ng_fr_step_sign_in => '이 휴대폰 로그인 설정 중';

  @override
  String get ng_fr_step_opening => '네트워크용 Hermes 시작 중';

  @override
  String ng_fr_ssh_done(String host) {
    return 'Hermes가 $host에 설치되어 실행 중입니다.';
  }

  @override
  String get ng_fr_ssh_connect => '연결하기';

  @override
  String get ng_fr_ssh_log =>
      '자세한 내용은 해당 컴퓨터의 ~/.hermes/logs/ares-install.log에서 확인하세요.';

  @override
  String get ng_fr_err_unsupported_os =>
      'Ares는 Mac 또는 Linux에서만 SSH 설치를 지원합니다. Windows에서는 명령어를 사용하세요.';

  @override
  String get ng_fr_err_no_git =>
      '해당 컴퓨터에 먼저 Git이 필요합니다. Mac에서는 xcode-select --install을 실행하고, Linux에서는 git 패키지를 설치하세요.';

  @override
  String get ng_fr_err_no_curl => '해당 컴퓨터에 먼저 curl이 필요합니다.';

  @override
  String get ng_fr_err_download =>
      'Hermes 설치 프로그램을 다운로드하지 못했습니다. 해당 컴퓨터의 인터넷 연결을 확인하세요.';

  @override
  String get ng_fr_err_install => '오류로 인해 Hermes 설치 프로그램이 중단되었습니다.';

  @override
  String get ng_fr_err_listen =>
      'Hermes가 설치되었지만 아직 응답하지 않습니다. 잠시 후 네트워크를 다시 검색해 보세요.';

  @override
  String get ng_fr_err_generic => '해당 컴퓨터에서 문제가 발생했습니다. 추가 변경 사항은 없습니다.';

  @override
  String get ng_fr_cmd_posix => 'Mac 또는 Linux';

  @override
  String get ng_fr_cmd_windows => 'Windows';

  @override
  String get ng_fr_cmd_step1_terminal => '1. 터미널을 열고 실행하세요:';

  @override
  String get ng_fr_cmd_step1_powershell => '1. PowerShell을 열고 실행하세요:';

  @override
  String get ng_fr_cmd_step2 => '2. 이 휴대폰에서 접근할 수 있게 하세요:';

  @override
  String get ng_fr_cmd_step3 => '3. 이 화면을 열어 두세요. Ares가 Wi-Fi에서 Hermes를 찾습니다.';

  @override
  String get ng_fr_cmd_share => '내 컴퓨터로 보내기';

  @override
  String ng_fr_share_text(String command, String expose, String url) {
    return 'Hermes Agent 설치:\n$command\n\n휴대폰에서 접근할 수 있게 하기:\n$expose\n\n가이드: $url';
  }

  @override
  String get ng_fr_qr_body => '설정할 컴퓨터나 태블릿으로 스캔하세요. Hermes 설치 가이드가 열립니다.';

  @override
  String get ng_fr_searching => '네트워크에서 Hermes 찾는 중…';

  @override
  String get ng_fr_found => 'Hermes를 찾았습니다';

  @override
  String get ng_fr_search_again => '다시 검색';

  @override
  String get ng_fr_not_found_hint =>
      '아직 찾지 못했나요? 휴대폰과 컴퓨터가 같은 Wi-Fi에 연결되어 있는지 확인하세요.';

  @override
  String get ng_fr_nous_title => 'Nous Portal 로그인';

  @override
  String get ng_fr_nous_body =>
      '한 번만 로그인하면 이 Hermes에서 Nous Portal의 모델과 도구를 사용할 수 있습니다. Nous가 처음이라면 계정을 만든 뒤 포털에서 요금제를 선택하거나 크레딧을 충전하세요.';

  @override
  String get ng_fr_nous_sign_in => 'Nous로 로그인';

  @override
  String get ng_fr_nous_plans => '요금제 및 크레딧';

  @override
  String get ng_fr_nous_other => '다른 제공업체 사용';

  @override
  String get ng_fr_nous_done => 'Nous Portal에 로그인됨';

  @override
  String get ng_fr_nous_checking => 'Nous 로그인 확인 중…';

  @override
  String get ng_fr_agent_title => '첫 번째 에이전트 설정';

  @override
  String get ng_fr_agent_name => '이름';

  @override
  String get ng_fr_agent_purpose => '에이전트가 어떤 일을 도와주면 좋을까요?';

  @override
  String get ng_fr_agent_hint => '예: 리서치, 코딩 또는 주간 계획 세우기.';

  @override
  String get ng_fr_agent_chip_research => '리서치';

  @override
  String get ng_fr_agent_chip_coding => '코딩';

  @override
  String get ng_fr_agent_chip_planning => '주간 계획';

  @override
  String get ng_fr_agent_chip_writing => '글쓰기';

  @override
  String get ng_fr_agent_chip_home => '가정 및 가족';

  @override
  String get ng_fr_agent_save => '저장하고 계속';

  @override
  String get ng_fr_agent_failed => 'Hermes가 저장하지 못했습니다. 나중에 에이전트에서 변경할 수 있어요.';

  @override
  String get ng_fr_done_title => '모두 준비되었어요';

  @override
  String ng_fr_done_body(String name) {
    return '$name에게 인사해 보세요. 더보기에서 언제든 컴퓨터, 제공업체, 에이전트를 추가할 수 있습니다.';
  }

  @override
  String get ng_fr_done_notifications => '알림 허용';

  @override
  String get ng_fr_done_notifications_body =>
      '작업이 끝나거나 에이전트가 답변을 필요로 할 때 알림을 받으세요.';

  @override
  String get ng_fr_done_notifications_on => '알림이 켜져 있어요';

  @override
  String get ng_fr_done_start => '대화 시작하기';

  @override
  String get ng_fr_err_library =>
      '그 컴퓨터에 Hermes에 필요한 시스템 라이브러리가 없습니다. 설치할 패키지는 그 컴퓨터의 로그에 나와 있습니다. 설치한 뒤 다시 시도하세요.';

  @override
  String get ng_fr_nous_on_computer =>
      '이 컴퓨터는 HTTPS 없이 네트워크로 연결되어 있어 Ares에서 Nous 로그인을 실행할 수 없습니다. 그 컴퓨터에서 다음을 실행한 뒤 다시 확인하세요:';

  @override
  String get ng_fr_nous_check_again => '다시 확인';

  @override
  String get ng_fr_highlight_chat => '이 기기에서 채팅하고 대화하고 루틴을 설정하세요';

  @override
  String get ng_fr_highlight_places => '이 기기, 컴퓨터 또는 서버에서 실행되는 Hermes';

  @override
  String get ng_fr_highlight_models => 'Nous Portal 모델 또는 원하는 제공업체';

  @override
  String ng_fr_ssh_existing(String host) {
    return '$host에 이미 Hermes가 있습니다. Ares는 아무것도 바꾸지 않았습니다. 그 컴퓨터에서 이미 쓰는 로그인 정보로 로그인하세요.';
  }

  @override
  String get ng_fr_err_existing_unreachable =>
      '그 컴퓨터에 이미 Hermes가 있지만 이 휴대폰에서 연결할 수 없습니다. Ares는 기존 Hermes를 변경하지 않습니다. 그 컴퓨터에서 직접 hermes webapp --host 0.0.0.0을 실행하거나 명령어 탭을 사용하세요.';

  @override
  String get ng_no_project => '프로젝트 없음';

  @override
  String get ng_custom_model => '사용자 지정 모델';

  @override
  String get ng_custom_model_hint => '목록에 없는 모델 ID를 사용합니다.';

  @override
  String get ng_custom_model_provider => '제공자';

  @override
  String get ng_custom_model_id => '모델 ID';

  @override
  String get ng_custom_model_use => '모델 사용';
}
