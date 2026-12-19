// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Polish (`pl`).
class AppLocalizationsPl extends AppLocalizations {
  AppLocalizationsPl([String locale = 'pl']) : super(locale);

  @override
  String get ng_discover_operation_preparing => 'Przygotowywanie działania…';

  @override
  String get ng_discover_operation_confirm => 'Sprawdź i potwierdź';

  @override
  String get ng_discover_operation_updating => 'Aktualizowanie na bramie…';

  @override
  String get ng_discover_operation_verifying => 'Sprawdzanie stanu bramy…';

  @override
  String get ng_discover_operation_ready => 'Gotowe na bramie';

  @override
  String get ng_discover_operation_unknown =>
      'Wynik jest nieznany. Sprawdź bramę przed ponowną próbą.';

  @override
  String get ng_discover_operation_failed => 'Działanie nie powiodło się';

  @override
  String get ng_discover_operation_check => 'Sprawdź stan bramy';

  @override
  String get ng_discover_operation_setup_help =>
      'Skonfiguruj wymienione klucze lub usługi na bramie. W razie potrzeby włącz element lub uruchom ponownie ręcznie.';

  @override
  String get ng_discover_operation_no_percentage =>
      'Brama nie podaje postępu w procentach.';

  @override
  String get ng_discover_operation_not_started =>
      'Działanie nie zostało rozpoczęte. Odśwież i sprawdź uprawnienia.';

  @override
  String ng_discover_operation_confirm_update(String name) {
    return 'Zaktualizować $name?';
  }

  @override
  String get ng_discover_operation_update_ref_notice =>
      'Brama wybiera wersję aktualizacji. Wyświetlony commit to bieżący punkt odniesienia katalogu; po aktualizacji sprawdź zainstalowaną wersję.';

  @override
  String get ng_shared_title => 'Kontekst i synchronizacja botów';

  @override
  String get ng_shared_legacy => 'Tylko lokalnie · tekst, to urządzenie';

  @override
  String get ng_shared_sync =>
      'Wspólna historia i załączniki · synchronizowane powiązania';

  @override
  String get ng_shared_scope =>
      'Wspólne tury otrzymują publiczną historię użytkownika i asystenta do oznaczonej wiadomości włącznie, obrazy oraz tekst UTF-8, Markdown, CSV lub JSON. Każdy bot używa własnego modelu, narzędzi i zwykłego limitu użycia. Dane uwierzytelniające źródła, zasady systemowe i narzędzia nie są importowane. Odpowiedzi nie trafiają do głównego czatu. Włącz tę funkcję przed przesłaniem plików; starsze niezweryfikowane pliki trzeba załączyć ponownie. Pliki PDF i biurowe oraz dźwięk i wideo nie są obsługiwane.';

  @override
  String get ng_shared_consent =>
      'Wyrażam zgodę na udostępnianie historii i dozwolonych załączników wybranym profilom lokalnym, dodatkowe zwykłe zużycie modelu oraz zmianę listy dozwolonych odbiorców na tym serwerze.';

  @override
  String get ng_shared_prerequisite =>
      'Wymagana jest zgodna, opublikowana wersja Hermes. Aktualizacje hosta korzystają z kanału wydań serwera; nie mogą zainstalować tego nieopublikowanego commitu funkcji. Użyj dostępnych kontroli konserwacji, sprawdź i zatwierdź aktualizację, osobno potwierdź ponowne uruchomienie, jeśli zostanie zaproponowane, a następnie połącz się ponownie i sprawdź tutaj.';

  @override
  String get ng_shared_maintenance => 'Aktualizacja i konserwacja serwera';

  @override
  String get ng_shared_enable => 'Włącz i używaj wspólnych tur botów';

  @override
  String get ng_shared_disable => 'Wyłącz udostępnianie na serwerze';

  @override
  String get ng_shared_recheck =>
      'Sprawdź ponownie serwer i zsynchronizowane tury';

  @override
  String get ng_shared_targets => 'Dozwolone lokalne profile docelowe (do 8)';

  @override
  String get ng_shared_enabled => 'Udostępnianie na serwerze włączone';

  @override
  String get ng_shared_disabled => 'Udostępnianie na serwerze wyłączone';

  @override
  String get ng_shared_unavailable =>
      'Wspólne tury wymagają zgodnej aktualizacji serwera. Nie uruchomiono lokalnego trybu zastępczego.';

  @override
  String get ng_shared_protocol_error =>
      'Serwer zwrócił niezgodną odpowiedź udostępniania. Nie uruchomiono lokalnego trybu zastępczego.';

  @override
  String get ng_shared_unknown =>
      'Potwierdzenie udostępniania jest niedostępne. Sprawdź serwer ponownie; to urządzenie nie ponowi automatycznie zgłoszenia do bota.';

  @override
  String ng_shared_refused(String reason) {
    return 'Serwer odmówił udostępniania ($reason). Nie uruchomiono lokalnego trybu zastępczego.';
  }

  @override
  String get ng_shared_pending =>
      'Oczekiwanie na potwierdzenie źródła lub serwera. Żadne zgłoszenie do bota nie zostanie ponowione automatycznie.';

  @override
  String ng_shared_receipt(int rows, int tokens, int attachments) {
    return 'Migawka źródła: $rows zapisanych wierszy · ~$tokens szacowanych tokenów · $attachments załączników';
  }

  @override
  String get ng_shared_truncated =>
      'Pominięto wcześniejszą historię, aby zmieścić się w limicie migawki źródła.';

  @override
  String ng_shared_omitted(int count) {
    return 'Wiadomości publiczne pominięte z powodu limitów kontekstu: $count';
  }

  @override
  String get ng_shared_preview_error =>
      'Nie można odczytać ani zweryfikować dozwolonego załącznika. Sprawdź ponownie dostęp do serwera.';

  @override
  String get whats_new_530_rooms =>
      'Pokoje otwierają się jako rozmowy z agentami na żywo, z publiczną aktywnością, przypiętym polem wiadomości, starszą historią i wyborem agentów pokoju przez @.';

  @override
  String get whats_new_530_browser =>
      'Korzystaj z przeglądarki agenta, przypinaj adnotacje stron do czatu i lokalnie powiększaj widok przeglądarki hosta.';

  @override
  String get whats_new_530_discover =>
      'Odkrywaj umiejętności i wtyczki, zarządzaj serwerami MCP i sprawdzaj aktualizacje z czytelniejszymi informacjami o ponownych próbach.';

  @override
  String get whats_new_530_workspace =>
      'Znajduj pozycje i ustawienia w sekcji Więcej, porządkuj czaty agentów i przeskakuj przez długie rozmowy za pomocą odnośników i osi czasu.';

  @override
  String get whats_new_530_voice =>
      'Korzystaj ze strumieniowego dyktowania i odpowiedzi głosowych, jeśli obsługuje je brama, z zastępczym odtwarzaniem mowy.';

  @override
  String get whats_new_530_models =>
      'Przeglądaj bezpłatne modele i monitoruj ich dostępność; modele na urządzeniu nadal zależą od urządzenia i wersji aplikacji.';

  @override
  String get whats_new_530_tailnet =>
      'Skonfiguruj wbudowane połączenie Tailscale tam, gdzie dostępny jest składnik natywny.';

  @override
  String get attachment_audio_failed =>
      'Tego dźwięku nie udało się odtworzyć. Format lub kodek mogą nie być obsługiwane albo przekroczono limit rozmiaru podglądu. Spróbuj ponownie lub zapisz albo udostępnij oryginalny plik.';

  @override
  String get ng_chat_toolbar_actions => 'Akcje paska narzędzi czatu';

  @override
  String get ng_chat_toolbar_actions_hint =>
      'Wybierz, które narzędzia czatu mają być widoczne jako ikony. Pozostałe dostępne narzędzia zostaną w menu Więcej narzędzi czatu.';

  @override
  String get ng_shell_toolbar_show_title =>
      'Pokazuj tytuł czatu na pasku narzędzi';

  @override
  String get ng_shell_toolbar_show_title_hint =>
      'Zostawia miejsce na tytuł przed dodaniem ikon narzędzi. Po wyłączeniu ikony mogą zająć to miejsce.';

  @override
  String get ng_shell_toolbar_customisable =>
      'Konfigurowalny pasek narzędzi czatu';

  @override
  String get ng_shell_toolbar_customisable_hint =>
      'Wybierz ikony poniżej. Po wyłączeniu każde dostępne narzędzie jest ikoną, dopóki się mieści, jak wcześniej.';

  @override
  String get ng_shell_scale_icons => 'Skaluj ikony razem z rozmiarem tekstu';

  @override
  String get ng_shell_scale_icons_hint =>
      'Większy tekst powiększa też ikony i ich obszary dotyku, maksymalnie 1,3 razy.';

  @override
  String get ng_shell_show_password => 'Pokaż hasło';

  @override
  String get ng_shell_hide_password => 'Ukryj hasło';

  @override
  String get ng_shell_show_token => 'Pokaż token';

  @override
  String get ng_shell_hide_token => 'Ukryj token';

  @override
  String get ng_shell_star_model => 'Oznacz model gwiazdką';

  @override
  String get ng_shell_unstar_model => 'Usuń gwiazdkę';

  @override
  String get ng_shell_remove_parent_link =>
      'Usuń powiązanie z zadaniem nadrzędnym';

  @override
  String get ng_shell_gateway_label => 'Nazwa';

  @override
  String get ng_shell_gateway_label_hint =>
      'Widoczna na liście bram i w przełączniku. Używa jej tylko ten telefon.';

  @override
  String get ng_shell_gateway_rename => 'Zmień nazwę bramy';

  @override
  String get ng_shell_gateway_rename_title => 'Zmień nazwę bramy';

  @override
  String get ng_shell_gateway_label_required => 'Wpisz nazwę';

  @override
  String get ng_shell_gateway_label_duplicate =>
      'Inna brama ma już tę nazwę. Możesz ją zostawić, ale będą wyglądać tak samo.';

  @override
  String get ng_shell_gateway_rename_failed =>
      'Nie udało się zapisać nowej nazwy. Spróbuj ponownie.';

  @override
  String get attachment_audio_seek => 'Pozycja dźwięku';

  @override
  String get maintenance_core_verified_awaiting_voice =>
      'Core zaktualizowany i zweryfikowany. Voice nadal jest wstrzymany; jawnie go przywróć, aby zakończyć.';

  @override
  String get maintenance_reconcile_voice => 'Sprawdź oczekującą akcję Voice';

  @override
  String get maintenance_reconcile_voice_consent =>
      'Obserwuj oczekujące zatrzymanie lub przywrócenie Voice bez powtarzania. Żadna usługa nie zostanie zatrzymana ani uruchomiona, a pliki Core nie zostaną zmienione. Przy niepewnej weryfikacji akcja pozostaje zablokowana.';

  @override
  String get whats_new_531_inline_bots =>
      'Oznaczaj boty w zwykłych czatach, aby uzyskać osobne odpowiedzi z użyciem własnego modelu i zwykłego limitu każdego bota; główny model nadal odpowiada.';

  @override
  String get whats_new_531_bot_limits =>
      'Starsze tury tylko lokalne nie otrzymują wcześniejszej historii ani załączników. Ich powiązania pozostają wyłącznie na tym urządzeniu, poza historią i eksportami serwera źródłowego.';

  @override
  String get whats_new_531_shared_context =>
      'Za zgodą i przy zgodnym, opublikowanym serwerze udostępniaj wybranym botom publiczną historię, obrazy oraz tekst UTF-8/Markdown/CSV/JSON i synchronizuj powiązania między urządzeniami. Obowiązuje dodatkowe zużycie modelu; pliki PDF i Office, dźwięk oraz wideo są odrzucane.';

  @override
  String get whats_new_531_group_feedback =>
      'Czaty grupowe zyskują sekcje paska bocznego, tekst formatowany, wspólne pole wiadomości i informacje o bieżącym agencie; dokładne powiązania sesji i zadań wymagają zgodnego serwera. Stan ustalony nie oznacza ukończenia projektu.';

  @override
  String get whats_new_531_maintenance =>
      'Aktualizuj zgodne istniejące serwery w Ustawieniach przez zweryfikowane SSH. Zatrzymanie i zastosowanie zmian, ponowne uruchomienie oraz wycofanie wymagają osobnych wyraźnych zgód.';

  @override
  String get whats_new_531_picker_polish =>
      'Polskie tłumaczenia, ulepszona pamięć podręczna katalogu oraz czytelniejsze i bardziej dostępne sterowanie wyborem modeli.';

  @override
  String get whats_new_531_discover_feedback =>
      'Odkrywanie przyspiesza działanie katalogu i pokazuje postęp instalacji i aktualizacji, wymagania konfiguracji oraz niepewne wyniki.';

  @override
  String get ng_inline_bot_text_only => 'Osobna tura bota · tylko tekst';

  @override
  String get workspace_workers => 'Aktywne workery';

  @override
  String get workers_unattached =>
      'Tylko liczby. Aby sterować workerem, wybierz Aktywne workery w powiązanym czacie nadrzędnym.';

  @override
  String get ng_cards_workers_stale =>
      'Czat lub połączenie zmieniły się od odczytania tej listy. Stuknij Odśwież, aby wczytać ją ponownie.';

  @override
  String get ng_cards_workers_mismatch =>
      'Brama zgłosiła inną sesję, profil lub folder dla tego czatu. Stuknij Odśwież; jeśli to się powtarza, otwórz czat ponownie.';

  @override
  String get slash_local_arguments =>
      'Ten skrót nie przyjmuje tu argumentów. Użyj kontrolek aplikacji; twój szkic został zachowany.';

  @override
  String get fallback_title => 'Modele zapasowe';

  @override
  String get fallback_notice =>
      'Wypróbowywane po kolei, gdy główny model jest niedostępny. Zmiany dotyczą tylko tego profilu; zapisz pełną listę jawnie.';

  @override
  String get fallback_unavailable =>
      'Ustawienia modeli zapasowych są niedostępne lub nieprawidłowe. Sprawdź połączenie, wybrany profil i wersję hosta, a potem spróbuj ponownie.';

  @override
  String get fallback_discovery_unavailable =>
      'Wykrywanie providerów jest niedostępne. Istniejące wpisy zostały zachowane; spróbuj ponownie, aby wybrać providerów i modele.';

  @override
  String get fallback_empty => 'Brak wpisów na tej liście modeli zapasowych.';

  @override
  String get fallback_incomplete =>
      'Wybierz providera i model dla każdego wpisu albo usuń niekompletne wpisy przed zapisaniem.';

  @override
  String get fallback_add => 'Dodaj model zapasowy';

  @override
  String get fallback_save => 'Zapisz listę zapasową';

  @override
  String get fallback_save_failed =>
      'Nie udało się potwierdzić zapisanej listy zapasowej. Twój szkic został zachowany. Spróbuj ponownie zapisać lub odśwież, aby wczytać ustawienia hosta.';

  @override
  String get fallback_saved => 'Lista zapasowa zapisana i potwierdzona.';

  @override
  String get fallback_legacy_title =>
      'Zastane modele zapasowe (tylko do odczytu)';

  @override
  String get fallback_legacy_notice =>
      'Host używa po tej liście także fallback_model, pomijając zduplikowane trasy. Te zastane wpisy są zachowane, nawet gdy lista powyżej jest pusta. Edytuj je na hoście.';

  @override
  String fallback_priority(String position) {
    return 'Priorytet $position';
  }

  @override
  String get fallback_move_up => 'Przenieś w górę';

  @override
  String get fallback_move_down => 'Przenieś w dół';

  @override
  String get fallback_routing_read_only =>
      'Szczegóły routingu lub niewymieniony provider zostają zachowane. Edytuj tego providera i model na hoście; nadal możesz zmienić kolejność wpisu lub go usunąć.';

  @override
  String get cron_model_default => 'Zgodnie z domyślnym';

  @override
  String get cron_model_notice =>
      'Dotyczy tylko tego zadania cron. Bez przypięcia Hermes używa domyślnego modelu cron, a potem modelu głównego. Własnymi modelami zarządzaj na hoście.';

  @override
  String get model_management_unavailable =>
      'Nie udało się wczytać ani zapisać ustawień modeli. Odśwież i spróbuj ponownie.';

  @override
  String get model_management_subtitle =>
      'Model główny, modele zapasowe i pomocnicze dla tego profilu';

  @override
  String get usage => 'Użycie';

  @override
  String get nous_portal => 'Nous Portal';

  @override
  String get portal_menu_subtitle => 'Status gatewaya i zarejestrowane użycie';

  @override
  String get portal_read_only =>
      'Dane gatewaya tylko do odczytu. Uwierzytelnianiem Nous zarządzaj na hoście Hermes. Te endpointy nie udostępniają sald subskrypcji ani kredytów.';

  @override
  String get portal_status => 'Status portalu gatewaya';

  @override
  String get portal_free_tier =>
      'Dostęp w darmowym planie (bez zalogowanego konta)';

  @override
  String get portal_signed_in => 'Zalogowano';

  @override
  String get portal_signed_out => 'Nie zalogowano';

  @override
  String get portal_account_tier => 'Poziom konta';

  @override
  String get portal_recorded_usage => 'Zarejestrowane użycie';

  @override
  String get portal_all_providers =>
      'Wszyscy providerzy w wybranym profilu gatewaya. Zarejestrowany zerowy koszt nie oznacza, że model jest darmowy.';

  @override
  String portal_period(String days) {
    return 'Ostatnie $days dni';
  }

  @override
  String get portal_sessions => 'Sesje';

  @override
  String get portal_input => 'Tokeny wejściowe';

  @override
  String get portal_output => 'Tokeny wyjściowe';

  @override
  String get portal_estimated => 'Szacowany zarejestrowany koszt';

  @override
  String get portal_actual => 'Rzeczywisty zarejestrowany koszt';

  @override
  String get portal_recorded_models => 'Zarejestrowane modele';

  @override
  String get portal_no_models => 'Brak zarejestrowanych modeli.';

  @override
  String get portal_unavailable =>
      'Niedostępne. Sprawdź połączenie, wybrany profil i wersję gatewaya, a potem spróbuj ponownie.';

  @override
  String get paste_attachment_failed_text_kept =>
      'Nie udało się dodać wklejonej treści jako załącznika. Tekst pozostał w wiadomości.';

  @override
  String get background_task_report => 'Zadanie w tle';

  @override
  String get background_process_report => 'Proces w tle';

  @override
  String get background_report_issues =>
      'Zgłoszono problemy — rozwiń, aby zobaczyć szczegóły.';

  @override
  String get background_report_expand => 'Rozwiń raport';

  @override
  String get background_report_collapse => 'Zwiń raport';

  @override
  String get ng_brand_open_chat => 'Otwórz czat';

  @override
  String get ng_brand_recent => 'Ostatnie';

  @override
  String get ng_brand_sidebar_hint => 'albo wybierz czat z paska bocznego';

  @override
  String get copy_session_id => 'Kopiuj ID sesji';

  @override
  String get copy_session_id_failed => 'Nie udało się skopiować ID sesji.';

  @override
  String get setup_interface_title => 'Wybierz interfejs';

  @override
  String get setup_interface_classic => 'Klasyczny';

  @override
  String get setup_interface_nextgen => 'NextGen';

  @override
  String get setup_interface_classic_description =>
      'Oryginalny workspace Ares, z pełnymi kontrolkami połączenia i wszystkimi ustawieniami trybu klasycznego.';

  @override
  String get setup_interface_nextgen_description =>
      'Nowy wygląd z jednym logowaniem do dashboardu, planami na żywo, podagentami i powiadomieniami.';

  @override
  String get setup_interface_switch_later =>
      'Możesz przełączyć się w każdej chwili w Ustawieniach.';

  @override
  String get ng_confirm_model_switch => 'Przełączyć model?';

  @override
  String get ng_switch => 'Przełącz';

  @override
  String get ng_model_confirmation_required =>
      'Ten model wymaga potwierdzenia przed wybraniem.';

  @override
  String ng_model_switches_next_turn(String model) {
    return 'Przełączy na $model w następnej turze.';
  }

  @override
  String get ng_model_switch_not_connected =>
      'Czat nie jest gotowy na przełączenie modelu. Otwórz go ponownie i spróbuj jeszcze raz.';

  @override
  String ng_gateway_kept_default_model(String model) {
    return 'Gateway zachował $model dla tego czatu. Wybierz model ponownie przed wysłaniem.';
  }

  @override
  String get hands_free_title => 'Tryb głośnomówiący';

  @override
  String get hands_free_start => 'Uruchom tryb głośnomówiący';

  @override
  String get hands_free_stop => 'Zatrzymaj tryb głośnomówiący';

  @override
  String get hands_free_preparing =>
      'Przygotowywanie głosu — poczekaj na gotowość';

  @override
  String get hands_free_listening => 'Powiedz „Hey Hermes”';

  @override
  String get hands_free_recording => 'Gotowe — mów teraz';

  @override
  String get hands_free_waiting => 'Czekam na Hermesa';

  @override
  String get hands_free_speaking => 'Mówi — mikrofon wyłączony';

  @override
  String hands_free_followup(int seconds) {
    return 'Słuchaj do $seconds s';
  }

  @override
  String get hands_free_error => 'Tryb głośnomówiący zatrzymany';

  @override
  String get hands_free_setup => 'Konfiguracja trybu głośnomówiącego';

  @override
  String hands_free_preview(String transcript) {
    return 'Podgląd głosu: $transcript';
  }

  @override
  String get hands_free_short_disclosure =>
      'Tylko gdy ten czat jest otwarty na pierwszym planie. Wykrywanie słowa aktywującego działa offline; mowa może korzystać z sieci. Zużywa baterię.';

  @override
  String get hands_free_error_action =>
      'Sprawdź uprawnienie do mikrofonu, usługę mowy, głos odpowiedzi i połączenie, a potem naciśnij Zatrzymaj i Uruchom, aby spróbować ponownie. Nic nie zostanie wysłane ponownie.';

  @override
  String get hands_free_disclosure =>
      'Wykrywanie słowa aktywującego działa offline na CPU. Rozpoznawanie mowy Androida, wybrany głos odpowiedzi i gateway mogą korzystać z sieci. Nasłuch zużywa baterię i możliwe są fałszywe aktywacje. Zatrzymuje się, gdy ten czat zostanie zasłonięty, zamknięty lub przestanie być na pierwszym planie; ponowne otwarcie nigdy go nie wznawia. Ręczne dyktowanie pozostaje edytowalnym szkicem.';

  @override
  String get hands_free_ready_cue =>
      'Powiedz „Hey Hermes”, poczekaj na „Gotowe — mów teraz”, a potem mów. Bez nagrywania na jednym oddechu i bez bufora wstępnego. Jeśli konfiguracja uprawnień opuści aplikację, po przyznaniu uprawnienia naciśnij ponownie Uruchom.';

  @override
  String get hands_free_settings_title => 'Głos trybu głośnomówiącego';

  @override
  String get hands_free_settings_subtitle =>
      'Pokazuj w czatach kontrolkę startu „Hey Hermes”. Wyłączenie zatrzymuje działającą sesję trybu głośnomówiącego.';

  @override
  String get hands_free_timing_limit =>
      'Okno dopytywania to maksimum, a nie minimum. Android może zatrzymać się wcześniej. Cisza wraca do lokalnego nasłuchu słowa aktywującego bez powtarzanych restartów rozpoznawania.';

  @override
  String get hands_free_followup_off =>
      'Dopytywanie wyłączone — mów „Hey Hermes” przy każdym prompcie';

  @override
  String get hands_free_start_blocked =>
      'Uruchomienie wymaga pustego szkicu, braku załączników, bezczynnego połączonego czatu i włączonych odpowiedzi głosowych. Najpierw dokończ ręczną akcję głosową.';

  @override
  String get hands_free_setup_complete =>
      'Konfiguracja mikrofonu zakończona. Naciśnij ponownie Uruchom.';

  @override
  String message_time_recorded(String time) {
    return 'Zarejestrowano na serwerze: $time (czas lokalny)';
  }

  @override
  String message_time_sent(String time) {
    return 'Wysłanie zaobserwowane na tym urządzeniu: $time (czas lokalny)';
  }

  @override
  String message_time_received(String time) {
    return 'Pierwsze odebranie na tym urządzeniu: $time (czas lokalny)';
  }

  @override
  String get stop_and_send => 'Zatrzymaj i wyślij';

  @override
  String get message_queued_for_running_turn =>
      'Wiadomość zakolejkowana do bieżącego przebiegu.';

  @override
  String get running_message_not_accepted =>
      'Hermes nie mógł przyjąć tej wiadomości. Twój szkic został zachowany; zatrzymaj odpowiedź lub poczekaj, a potem wyślij ponownie.';

  @override
  String get running_message_delivery_unknown =>
      'Nie udało się potwierdzić dostarczenia wiadomości. Twój szkic został zachowany. Sprawdź czat przed ponowną próbą.';

  @override
  String get attachment_tap_to_preview => 'Dotknij, aby zobaczyć podgląd';

  @override
  String get attachment_save => 'Zapisz';

  @override
  String get attachment_share => 'Udostępnij';

  @override
  String get attachment_saved => 'Plik zapisany';

  @override
  String get attachment_save_cancelled => 'Zapisywanie anulowane';

  @override
  String get attachment_save_failed =>
      'Nie udało się zapisać tego pliku. Spróbuj ponownie.';

  @override
  String get attachment_share_failed =>
      'Nie udało się udostępnić tego pliku. Spróbuj ponownie.';

  @override
  String get attachment_download_failed =>
      'Nie udało się wczytać tego pliku. Sprawdź połączenie i spróbuj ponownie.';

  @override
  String get attachment_no_inline_preview =>
      'Dla tego typu pliku nie ma podglądu w miejscu. Zapisz lub udostępnij oryginalny plik, aby otworzyć go w innej aplikacji.';

  @override
  String get attachment_image_failed =>
      'Nie udało się zdekodować tego obrazu. Nadal możesz zapisać lub udostępnić oryginalny plik.';

  @override
  String get attachment_text_truncated =>
      'Podgląd skrócony. Zapisz lub udostępnij plik, aby przeczytać go w całości.';

  @override
  String get attachment_text_unavailable =>
      'Nie udało się wyświetlić tego pliku jako tekstu. Zapisz lub udostępnij oryginalny plik.';

  @override
  String get attachment_pdf_failed =>
      'Nie udało się wyświetlić podglądu tego PDF-a. Zapisz lub udostępnij oryginalny plik.';

  @override
  String get attachment_pdf_unavailable =>
      'Podgląd PDF nie jest dostępny na tej platformie. Nadal możesz zapisać lub udostępnić ten plik.';

  @override
  String attachment_pdf_page(int page, int total) {
    return 'Strona $page z $total';
  }

  @override
  String get attachment_previous_page => 'Poprzednia strona';

  @override
  String get attachment_next_page => 'Następna strona';

  @override
  String get attachment_loading => 'Ładowanie podglądu…';

  @override
  String get attachment_document_text_notice =>
      'Podgląd tekstowy. Układ, obrazy i formatowanie mogą różnić się od oryginału.';

  @override
  String get attachment_document_failed =>
      'Nie udało się wyświetlić podglądu tego dokumentu. Zapisz lub udostępnij oryginalny plik.';

  @override
  String get attachment_document_empty =>
      'W tym dokumencie nie znaleziono czytelnego tekstu.';

  @override
  String get attachment_video_failed =>
      'Nie udało się odtworzyć tego wideo. Format lub kodek mogą nie być obsługiwane. Zapisz lub udostępnij oryginalny plik.';

  @override
  String get attachment_video_play => 'Odtwórz';

  @override
  String get attachment_video_pause => 'Wstrzymaj';

  @override
  String get attachment_video_mute => 'Wycisz';

  @override
  String get attachment_video_unmute => 'Włącz dźwięk';

  @override
  String get attachment_video_seek => 'Pozycja wideo';

  @override
  String get attachment_close => 'Zamknij podgląd';

  @override
  String get attachment_retry => 'Spróbuj ponownie';

  @override
  String get saved_history_heading => 'Zapisana historia';

  @override
  String get received_output_heading =>
      'Odebrane dane wyjściowe — zgodność z zapisaną historią niepotwierdzona';

  @override
  String get received_output_details => 'O odebranych danych wyjściowych';

  @override
  String get received_output_explanation =>
      'Może to pojawić się również w zapisanej historii. Aplikacja nie może potwierdzić zgodności.';

  @override
  String get local_prompt_context => 'Lokalny kontekst promptu';

  @override
  String get received_output_badge => 'Odebrano · zgodność niepotwierdzona';

  @override
  String get received_output_lifetime =>
      'Odebrane dane wyjściowe są tymczasowo przechowywane w tej sesji aplikacji i mogą zostać skrócone lub usunięte po osiągnięciu limitów. Mogą być niedostępne po zamknięciu aplikacji lub połączenia.';

  @override
  String get theme_palette => 'Motyw kolorystyczny';

  @override
  String get theme_palette_gold => 'Złoty';

  @override
  String get theme_palette_purple => 'Fioletowy';

  @override
  String get theme_palette_orange => 'Pomarańczowy';

  @override
  String get theme_palette_green => 'Zielony';

  @override
  String get theme_palette_blue => 'Niebieski';

  @override
  String get theme_palette_red => 'Czerwony';

  @override
  String get theme_palette_teal => 'Morski';

  @override
  String get theme_palette_pink => 'Różowy';

  @override
  String get theme_palette_indigo => 'Indygo';

  @override
  String get theme_palette_cyan => 'Cyjan';

  @override
  String get assets_recent_subtitle =>
      'Znajdź pliki udostępnione przez Hermesa w zapisanych czatach';

  @override
  String get assets_scope_notice =>
      'Pliki wygenerowane i wyraźnie udostępnione przez Hermesa w zapisanych odpowiedziach. To częściowy widok historii czatów, a nie pełny katalog plików czy załączników. Przywołane pliki mogą już nie istnieć.';

  @override
  String get assets_download_limit =>
      'Pliki są wczytywane dopiero po dotknięciu. Podglądy i pobierania są ograniczone do 25 MiB każdy; w przypadku większych plików skorzystaj ze dashboardu.';

  @override
  String get assets_search_hint =>
      'Szukaj w znalezionych plikach lub czatach źródłowych';

  @override
  String get assets_all => 'Wszystko';

  @override
  String get assets_images => 'Obrazy';

  @override
  String get assets_audio => 'Dźwięk';

  @override
  String get assets_video => 'Wideo';

  @override
  String get assets_documents => 'Dokumenty i inne pliki';

  @override
  String get assets_empty =>
      'Nie znaleziono zasobów w przeskanowanych wiadomościach';

  @override
  String get assets_empty_detail =>
      'Przeskanuj więcej czatów lub starszych wiadomości, aby cofnąć się dalej. Zwykłe załączniki i niepowiązane pliki nie są tu indeksowane.';

  @override
  String get assets_no_matches => 'Brak pasujących zasobów';

  @override
  String get assets_load_more_chats => 'Skanuj więcej czatów';

  @override
  String get assets_load_older_messages => 'Skanuj starsze wiadomości';

  @override
  String get assets_load_failed =>
      'Nie udało się odczytać części historii. Wyniki są niekompletne. Sprawdź połączenie z dashboardem i spróbuj ponownie.';

  @override
  String get assets_retry_failed => 'Ponów nieudane odczyty historii';

  @override
  String get assets_partial =>
      'Serwer zgłosił niekompletną historię. Odśwież po sprawdzeniu dashboardu.';

  @override
  String assets_scan_summary(int files, int chats) {
    return 'Odwołania do plików: $files · przeskanowane czaty: $chats';
  }

  @override
  String assets_open_chat(String title) {
    return 'Otwórz czat: $title';
  }

  @override
  String get assets_file_too_large =>
      'Ten plik przekracza limit pobierania. Otwórz dashboard, aby go pobrać.';

  @override
  String get a_one_off_question_archives_itself_after_72_hours_anything =>
      'Jednorazowe pytanie. Archiwizuje się po 72 godzinach; wszystko, co warto zachować, nadal jest zapamiętywane.';

  @override
  String get archive_chat => 'Archiwizuj czat';

  @override
  String get unarchive_chat => 'Przywróć czat z archiwum';

  @override
  String get chat_archived => 'Czat zarchiwizowany';

  @override
  String get chat_unarchived => 'Czat przywrócony z archiwum';

  @override
  String could_not_update_chat_archive(Object error) {
    return 'Nie udało się zaktualizować archiwum czatu: $error';
  }

  @override
  String get quick_chat_description => 'Jednorazowe pytanie.';

  @override
  String get ai_full_text => 'AI + pełny tekst';

  @override
  String get ai_search_model => 'Model wyszukiwania AI';

  @override
  String ai_searched_for(Object aiRewrittenQuery) {
    return 'AI szukało: $aiRewrittenQuery';
  }

  @override
  String get ai_assisted_filing => 'Porządkowanie z pomocą AI';

  @override
  String get api_key => 'Klucz API';

  @override
  String get api_server_key_from_hermes_env =>
      'API_SERVER_KEY z ~/.hermes/.env';

  @override
  String get active => 'Aktywne';

  @override
  String get activity => 'Aktywność';

  @override
  String get activity_reads_the_durable_turn_journal_to_know_what_hermes =>
      'Aktywność czyta trwały dziennik tur, aby wiedzieć, co robi Hermes. Sprawdź, czy gateway jest osiągalny, i spróbuj ponownie.';

  @override
  String get add => 'Dodaj';

  @override
  String get add_connection => 'Dodaj połączenie';

  @override
  String get add_cron_job => 'Dodaj zadanie cron';

  @override
  String get add_gateway_connection => 'Dodaj połączenie z gatewayem';

  @override
  String get add_and_update_connections_from_the_backup_keep_the_rest =>
      'Dodaj i zaktualizuj połączenia z kopii zapasowej, resztę zachowaj.';

  @override
  String get add_attachment => 'Dodaj załącznik';

  @override
  String get add_new_cron_job => 'Dodaj nowe zadanie cron';

  @override
  String get add_to_chat => 'Dodaj do czatu';

  @override
  String get all_chats => 'Wszystkie czaty';

  @override
  String get all_stored_message_content => 'Cała zapisana treść wiadomości';

  @override
  String get allow_for_this_session => 'Zezwól w tej sesji';

  @override
  String get allow_matching_commands_until_this_hermes_session_ends =>
      'Zezwalaj na pasujące komendy do końca tej sesji Hermesa.';

  @override
  String get allow_folder_until_sandbox_off =>
      'Zezwól na ten folder do wyłączenia piaskownicy.';

  @override
  String get allow_once => 'Zezwól raz';

  @override
  String get allow_website_until_sandbox_off =>
      'Zezwól na tę witrynę do wyłączenia piaskownicy.';

  @override
  String get always_allow => 'Zawsze zezwalaj';

  @override
  String get apply_to_this_chat => 'Zastosuj do tego czatu';

  @override
  String get approval_needed => 'Wymagane zatwierdzenie';

  @override
  String get approval_needed_description =>
      'Komenda czeka na twoje zatwierdzenie lub odmowę.';

  @override
  String get approve => 'Zatwierdź';

  @override
  String get archive => 'Archiwizuj';

  @override
  String get archive_project => 'Archiwizuj projekt';

  @override
  String archive_2(Object projectName) {
    return 'Zarchiwizować $projectName?';
  }

  @override
  String archive_3(Object name) {
    return 'Zarchiwizować $name?';
  }

  @override
  String get archived => 'Zarchiwizowane';

  @override
  String get archived_conversations_appear_here =>
      'Tu pojawiają się tylko zarchiwizowane rozmowy. Starsze czaty pozostają w Wszystkich czatach.';

  @override
  String get archived_quick_chats => 'Zarchiwizowane szybkie czaty';

  @override
  String get artifacts_attachments_and_generated_media =>
      'Artefakty, załączniki i wygenerowane multimedia';

  @override
  String get ask_ai_to_find_a_conversation => 'Poproś AI o znalezienie rozmowy';

  @override
  String get assets => 'Zasoby';

  @override
  String get assets_need_a_server_authoritative_assets_index_in_the_hermes =>
      'Zasoby wymagają indeksu zarządzanego przez serwer w gatewayu Hermes, zanim będzie można pokazać je w podziale na projekty.';

  @override
  String get assets_unavailable => 'Zasoby niedostępne';

  @override
  String get attach_image_or_file => 'Dołącz obraz lub plik';

  @override
  String get attachment_drafts => 'Szkice załączników';

  @override
  String get recover_text_draft => 'Odzyskaj szkic tekstu';

  @override
  String get undo_draft_recovery => 'Cofnij';

  @override
  String get draft_session_exists =>
      'Ten czat nadal istnieje. Otwórz go, aby kontynuować szkic.';

  @override
  String get draft_recovery_unavailable =>
      'Nie udało się zweryfikować tego szkicu. Nic nie zostało zmienione.';

  @override
  String attachment_of(Object index, Object total) {
    return 'Załącznik $index z $total';
  }

  @override
  String get auto_device_default => 'Automatycznie (domyślne urządzenia)';

  @override
  String get agent => 'Agent';

  @override
  String get autonomous_agents => 'Autonomiczni agenci';

  @override
  String get background_recovery_unavailable_legacy_transport =>
      'Odzyskiwanie w tle niedostępne — starszy transport';

  @override
  String get background_task_completed => 'Zadanie w tle ukończone';

  @override
  String get background_task_completed_description =>
      'Zakończono komendę terminala działającą w tle.';

  @override
  String get backup_restore => 'Kopia zapasowa i przywracanie';

  @override
  String backup_exported(Object destination) {
    return 'Kopia zapasowa wyeksportowana — $destination';
  }

  @override
  String get base_url => 'Bazowy URL';

  @override
  String get binary_preview_is_unavailable_download_the_file_to_open_it =>
      'Podgląd binarny jest niedostępny. Pobierz plik, aby go otworzyć.';

  @override
  String get branch => 'Gałąź';

  @override
  String get branch_chat => 'Rozgałęź czat';

  @override
  String get branch_created_in_hermes_history =>
      'Utworzono gałąź w historii Hermesa.';

  @override
  String get browse_and_manage_your_hermes_agent_sessions_from_your_phone =>
      'Przeglądaj sesje Hermes Agent i zarządzaj nimi z telefonu. Łączy się z dashboardem Hermes działającym w twojej sieci lokalnej.';

  @override
  String get browse_server_files => 'Przeglądaj pliki serwera';

  @override
  String get browse_the_miniserver_folders_behind_your_projects =>
      'Przeglądaj foldery miniserver stojące za twoimi projektami';

  @override
  String get cancel => 'Anuluj';

  @override
  String get cancel_voice_input => 'Anuluj wprowadzanie głosowe';

  @override
  String cannot_reach(Object host, Object port) {
    return 'Brak połączenia z $host:$port.';
  }

  @override
  String cannot_reach_check_the_host_and_port(Object host, Object port) {
    return 'Brak połączenia z $host:$port. Sprawdź host i port.';
  }

  @override
  String get change_ai_search_model => 'Zmień model wyszukiwania AI';

  @override
  String changes_the_default_for_use_the_selector_in_a_chat(Object label) {
    return 'Zmienia wartość domyślną dla $label. Użyj selektora w czacie, aby zmienić ją tylko w tej rozmowie.';
  }

  @override
  String get chat_actions => 'Akcje czatu';

  @override
  String get chats => 'Czaty';

  @override
  String get chats_from_this_gateway_are_not_grouped_yet_grouping_stays =>
      'Czaty z tego gatewaya nie są jeszcze grupowane. Grupowanie pozostaje na tym telefonie, dopóki gateway nie będzie obsługiwać projektów.';

  @override
  String chats_from_this_gateway_are_not_grouped_yet_grouping_stays_desktop(
    String device,
  ) {
    return 'Czaty z tego gatewaya nie są jeszcze grupowane. Grupowanie pozostaje na tym $device, dopóki gateway nie będzie obsługiwać projektów.';
  }

  @override
  String get chats_in_this_project_will_show_their_state_and_last =>
      'Czaty w tym projekcie będą tutaj pokazywać swój stan i ostatnią aktywność.';

  @override
  String get chats_that_are_not_assigned_to_a_project =>
      'Czaty, które nie są przypisane do projektu';

  @override
  String get chats_you_start_in_this_project_will_appear_here_on =>
      'Czaty rozpoczęte w tym projekcie pojawią się tutaj, na każdym urządzeniu zalogowanym do tego Hermesa.';

  @override
  String get check_that_the_gateway_is_running_and_reachable_then_try =>
      'Sprawdź, czy gateway działa i jest osiągalny, a następnie spróbuj ponownie.';

  @override
  String get check_the_dashboard_connection_and_try_again =>
      'Sprawdź połączenie z dashboardem i spróbuj ponownie.';

  @override
  String get check_the_connection_and_try_again =>
      'Sprawdź połączenie i spróbuj ponownie.';

  @override
  String get choose_a_small_model_to_rewrite_queries =>
      'Wybierz mały model do przepisywania zapytań';

  @override
  String get choose_an_ai_search_model_before_using_ai_search =>
      'Wybierz model wyszukiwania AI przed użyciem wyszukiwania AI.';

  @override
  String get choose_an_active_project_next =>
      'Następnie wybierz aktywny projekt';

  @override
  String get choose_chat_model => 'Wybierz model czatu';

  @override
  String get choose_files => 'Wybierz pliki';

  @override
  String get choose_image => 'Wybierz obraz';

  @override
  String get choose_images => 'Wybierz obrazy';

  @override
  String get choose_its_destination_space => 'Wybierz przestrzeń docelową';

  @override
  String get clear_search => 'Wyczyść wyszukiwanie';

  @override
  String get close => 'Zamknij';

  @override
  String get code_copied => 'Skopiowano kod';

  @override
  String get code_format => 'Kod';

  @override
  String get coming_next => 'Wkrótce';

  @override
  String get command => 'Polecenie';

  @override
  String get command_palette => 'Paleta poleceń';

  @override
  String get command_palette_hint => 'Wpisz polecenie';

  @override
  String get command_palette_no_results => 'Nie znaleziono poleceń';

  @override
  String get command_palette_new_chat => 'Nowy czat';

  @override
  String get command_palette_search_chats => 'Szukaj czatów';

  @override
  String get command_palette_toggle_theme => 'Przełącz motyw';

  @override
  String get command_palette_copy_last_code => 'Kopiuj ostatni blok kodu';

  @override
  String get command_line_chats => 'Czaty z wiersza poleceń';

  @override
  String get compatibility_mode => 'Tryb zgodności';

  @override
  String get configure_a_valid_desktop_gateway_url_before_attaching_files =>
      'Skonfiguruj poprawny adres URL Desktop Gateway, zanim dołączysz pliki.';

  @override
  String get confirm_always_allow => 'Potwierdź stałe zezwolenie';

  @override
  String get confirm_passphrase => 'Potwierdź frazę hasłową';

  @override
  String connecting_to(Object baseUrl) {
    return 'Łączenie z $baseUrl…';
  }

  @override
  String get connection_issue => 'Problem z połączeniem';

  @override
  String
  get connection_switched_the_running_reply_continues_on_the_server_and =>
      'Połączenie zostało przełączone – trwająca odpowiedź jest kontynuowana na serwerze i zostanie automatycznie podłączona ponownie.';

  @override
  String get connection_appearance_and_device_preferences =>
      'Połączenie, wygląd i preferencje urządzenia';

  @override
  String context_tokens(Object effectiveContextLength) {
    return 'Kontekst: $effectiveContextLength tokenów';
  }

  @override
  String get continue_label => 'Kontynuuj';

  @override
  String get continue_working => 'Kontynuuj pracę';

  @override
  String get conversations_in_this_project => 'Rozmowy w tym projekcie';

  @override
  String get copy_code => 'Kopiuj kod';

  @override
  String get copy_message => 'Kopiuj wiadomość';

  @override
  String could_not_branch_chat(Object error) {
    return 'Nie udało się rozgałęzić czatu: $error';
  }

  @override
  String could_not_delete_session(Object error) {
    return 'Nie udało się usunąć sesji: $error';
  }

  @override
  String could_not_deny_the_command(Object error) {
    return 'Nie udało się odmówić wykonania polecenia: $error';
  }

  @override
  String could_not_load_ai_search_models(Object error) {
    return 'Nie udało się wczytać modeli wyszukiwania AI: $error';
  }

  @override
  String get could_not_load_conversations => 'Nie udało się wczytać rozmów';

  @override
  String get could_not_load_files => 'Nie udało się wczytać plików';

  @override
  String could_not_load_models_for_this_profile(Object error) {
    return 'Nie udało się wczytać modeli dla tego profilu: $error';
  }

  @override
  String could_not_load_more_chats(Object error) {
    return 'Nie udało się wczytać kolejnych czatów: $error';
  }

  @override
  String get could_not_open_link => 'Nie udało się otworzyć tego linku.';

  @override
  String get could_not_open_the_hermes_dashboard =>
      'Nie udało się otworzyć dashboardu Hermesa.';

  @override
  String get could_not_open_this_project =>
      'Nie udało się otworzyć tego projektu';

  @override
  String get could_not_preview_file =>
      'Nie udało się wyświetlić podglądu pliku';

  @override
  String get could_not_reach_hermes => 'Brak połączenia z Hermesem';

  @override
  String could_not_reach_authenticate_the_dashboard_at_check_the_port(
    Object dashboardPort,
    Object host,
  ) {
    return 'Nie udało się połączyć z dashboardem pod $host:$dashboardPort ani go uwierzytelnić. Sprawdź port i dane logowania.';
  }

  @override
  String get could_not_read_activity => 'Nie udało się odczytać aktywności';

  @override
  String could_not_rename_chat(Object error) {
    return 'Nie udało się zmienić nazwy czatu: $error';
  }

  @override
  String could_not_send_the_approval(Object error) {
    return 'Nie udało się wysłać zatwierdzenia: $error';
  }

  @override
  String get could_not_skip_the_hermes_question =>
      'Nie udało się pominąć pytania Hermesa.';

  @override
  String could_not_the_project(Object action, Object error) {
    return 'Nie udało się wykonać czynności „$action” na projekcie: $error';
  }

  @override
  String get couldn_t_delete_project => 'Nie udało się usunąć projektu';

  @override
  String couldn_t_load_runs(Object error) {
    return 'Nie udało się wczytać uruchomień: $error';
  }

  @override
  String get couldn_t_move_conversation => 'Nie udało się przenieść rozmowy';

  @override
  String couldn_t_move_to(Object label, Object reason) {
    return 'Nie udało się przenieść do $label: $reason';
  }

  @override
  String get couldn_t_prepare_the_shared_files =>
      'Nie udało się przygotować udostępnionych plików.';

  @override
  String get couldn_t_promote_conversation =>
      'Nie udało się przenieść rozmowy do projektu';

  @override
  String couldn_t_project(Object action) {
    return 'Nie udało się wykonać czynności „$action” na projekcie';
  }

  @override
  String get create => 'Utwórz';

  @override
  String get create_a_project => 'Utwórz projekt';

  @override
  String get create_a_project_first_then_chats_can_live_inside_it =>
      'Najpierw utwórz projekt – wtedy czaty będą mogły się w nim znajdować.';

  @override
  String get create_a_space_to_separate_related_conversations =>
      'Utwórz przestrzeń, aby oddzielić powiązane rozmowy.';

  @override
  String get create_branch => 'Utwórz gałąź';

  @override
  String get credit_notifications => 'Powiadomienia o kredytach';

  @override
  String get credit_notifications_description =>
      'Zużycie kredytów zostało wstrzymane lub przywrócone.';

  @override
  String get cron => 'Cron';

  @override
  String get crons => 'Zadania cron';

  @override
  String get cron_conversations_empty =>
      'Tutaj pojawiają się rozmowy z zaplanowanych zadań, także starsze uruchomienia.';

  @override
  String get search_cron_conversations => 'Szukaj rozmów cron';

  @override
  String get cron_jobs => 'Zadania cron';

  @override
  String cron_schedule_timezone(Object zone) {
    return 'Strefa czasowa harmonogramu: $zone';
  }

  @override
  String get crons_upcoming => 'Nadchodzące';

  @override
  String get crons_history => 'Historia';

  @override
  String cron_time_with_zone(Object time, Object zone) {
    return '$time ($zone)';
  }

  @override
  String cron_time_zone_unknown(Object time) {
    return '$time (nieznana strefa czasowa)';
  }

  @override
  String get cron_no_next_run => 'Brak zaplanowanego kolejnego uruchomienia';

  @override
  String get cron_status_scheduled => 'Zaplanowane';

  @override
  String get cron_status_paused => 'Wstrzymane';

  @override
  String cron_delivers_to(Object target) {
    return 'Dostarcza do $target';
  }

  @override
  String get cron_upcoming_empty_title => 'Brak zaplanowanych zadań';

  @override
  String get cron_upcoming_empty_message =>
      'Nic nie jest zaplanowane. Utwórz zadanie w Zadaniach cron albo poproś agenta o zaplanowanie.';

  @override
  String get cron_upcoming_unavailable => 'Zaplanowane zadania niedostępne';

  @override
  String get cron_upcoming_needs_dashboard =>
      'Zaplanowane zadania wymagają połączenia z dashboardem. Ten adres nie udostępnia harmonogramu cron. Sprawdź adres dashboardu i obsługę na hoście.';

  @override
  String get cron_upcoming_needs_dashboard_auth =>
      'Zaplanowane zadania wymagają uwierzytelnienia w dashboardzie. Dodaj nazwę użytkownika i hasło dashboardu dla tego połączenia albo włącz tryb proxy.';

  @override
  String get cron_upcoming_dashboard_unreachable =>
      'Nie można połączyć się z dashboardem. Sprawdź host, port dashboardu i sieć, a następnie spróbuj ponownie.';

  @override
  String get cron_upcoming_load_failed =>
      'Nie udało się odczytać zaplanowanych zadań. Sprawdź połączenie z dashboardem i spróbuj ponownie.';

  @override
  String get cron_upcoming_refresh_failed =>
      'Nie udało się odświeżyć harmonogramu. Pokazano ostatni udany odczyt.';

  @override
  String get cron_job_added => 'Dodano zadanie cron';

  @override
  String get cron_job_updated => 'Zaktualizowano zadanie cron';

  @override
  String get cron_run => 'Uruchomienie cron';

  @override
  String get cross_device_ordering_and_reversible_bulk_organization =>
      'Kolejność na wszystkich urządzeniach i odwracalna organizacja zbiorcza';

  @override
  String get current_profile_default => 'Domyślne w bieżącym profilu';

  @override
  String get custom_proxy_and_dashboard_details =>
      'Niestandardowe ustawienia proxy i dashboardu';

  @override
  String get dark => 'Ciemny';

  @override
  String get dashboard_proxy_settings => 'Ustawienia dashboardu / proxy';

  @override
  String get dashboard_password_optional => 'Hasło dashboardu (opcjonalne)';

  @override
  String get dashboard_port => 'Port dashboardu';

  @override
  String get dashboard_username_optional =>
      'Nazwa użytkownika dashboardu (opcjonalne)';

  @override
  String get dashboard_behind_proxy => 'Dashboard za proxy';

  @override
  String get dashboard_path_prefix => 'Prefiks ścieżki dashboardu';

  @override
  String delegated_task(Object goal) {
    return 'Zadanie zlecone: $goal';
  }

  @override
  String get delete => 'Usuń';

  @override
  String delete_2(Object name) {
    return 'Usunąć „$name”?';
  }

  @override
  String delete_from_the_remote_hermes_history_this_cannot_be_undone(
    Object title,
  ) {
    return 'Usunąć „$title” ze zdalnej historii Hermesa? Tej operacji nie można cofnąć.';
  }

  @override
  String get delete_cron_job => 'Usuń zadanie cron';

  @override
  String get delete_connections_that_are_not_in_the_backup =>
      'Usuń połączenia, których nie ma w kopii zapasowej.';

  @override
  String delete_failed(Object error) {
    return 'Usuwanie nie powiodło się: $error';
  }

  @override
  String get delete_project => 'Usuń projekt';

  @override
  String get delete_session => 'Usunąć sesję?';

  @override
  String delete_3(Object projectName) {
    return 'Usunąć $projectName?';
  }

  @override
  String deleted(Object name) {
    return 'Usunięto „$name”';
  }

  @override
  String get delivery_is_uncertain_recovering_without_resending =>
      'Dostarczenie jest niepewne; odzyskiwanie bez ponownego wysyłania…';

  @override
  String get desktop_gateway_url_optional =>
      'Adres URL Desktop Gateway (opcjonalny)';

  @override
  String get desktop_gateway_is_not_configured_for_this_connection =>
      'Desktop Gateway nie jest skonfigurowany dla tego połączenia.';

  @override
  String get desktop_app => 'Aplikacja desktopowa';

  @override
  String get developer_tool_calls => 'Wywołania narzędzi deweloperskich';

  @override
  String get discord_chats => 'Czaty Discord';

  @override
  String get dismiss => 'Odrzuć';

  @override
  String get do_not_run_this_command => 'Nie uruchamiaj tego polecenia.';

  @override
  String get documents_archives_audio_video_or_data =>
      'Dokumenty, archiwa, audio, wideo lub dane';

  @override
  String get download => 'Pobierz';

  @override
  String download_failed(Object error) {
    return 'Pobieranie nie powiodło się: $error';
  }

  @override
  String get durable_facts_hermes_keeps_about_you =>
      'Trwałe fakty, które Hermes przechowuje o tobie';

  @override
  String get durable_work_inside_one_of_your_projects_shared_with_desktop =>
      'Trwała praca wewnątrz jednego z twoich projektów, współdzielona z Desktopem.';

  @override
  String get edit => 'Edytuj';

  @override
  String get edit_connection => 'Edytuj połączenie';

  @override
  String get edit_cron_job => 'Edytuj zadanie cron';

  @override
  String get edit_gateway_connection => 'Edytuj połączenie z gatewayem';

  @override
  String get edit_and_resend => 'Edytuj i wyślij ponownie';

  @override
  String get enable_notifications => 'Włącz powiadomienia';

  @override
  String get enable_notifications_description =>
      'Wyłączenie tej opcji wyłącza wszystkie powiadomienia poniżej.';

  @override
  String get enables_file_attachments_through_the_desktop_remote_gateway =>
      'Włącza załączniki plików przez zdalny gateway Desktop.';

  @override
  String get enter_a_name => 'Wpisz nazwę';

  @override
  String get enter_a_passphrase => 'Wpisz frazę hasłową.';

  @override
  String get enter_the_passphrase_for_this_backup =>
      'Wpisz frazę hasłową tej kopii zapasowej.';

  @override
  String get every_conversation_is_already_assigned_to_a_project =>
      'Każda rozmowa jest już przypisana do projektu.';

  @override
  String get everything_not_yet_native_in_the_authenticated_web_dashboard =>
      'Wszystko, co nie jest jeszcze natywne, w uwierzytelnionym dashboardzie webowym';

  @override
  String get explain_the_attached_content_clearly =>
      'Wyjaśnij jasno załączoną treść.';

  @override
  String explain_this_content_clearly(Object text) {
    return 'Wyjaśnij jasno tę treść:\n\n$text';
  }

  @override
  String
  get explicit_choices_adjust_android_accessibility_text_size_system_leaves_it =>
      'Jawne wybory zmieniają rozmiar tekstu dostępności w Androidzie; opcja System pozostawia go bez zmian.';

  @override
  String get export_label => 'Eksportuj';

  @override
  String get export_share => 'Eksportuj / udostępnij';

  @override
  String get external_api_clients => 'Zewnętrzni klienci API';

  @override
  String get extra_high => 'Bardzo wysoki';

  @override
  String get extract_tasks => 'Wyodrębnij zadania';

  @override
  String
  get extract_the_decisions_deadlines_owners_and_actionable_action_items_from =>
      'Wyodrębnij z załączonej treści decyzje, terminy, właścicieli i wykonalne zadania.';

  @override
  String
  extract_the_decisions_deadlines_owners_and_actionable_action_items_from_2(
    Object text,
  ) {
    return 'Wyodrębnij z tej treści decyzje, terminy, właścicieli i wykonalne zadania:\n\n$text';
  }

  @override
  String failed_to_add_job(Object error) {
    return 'Nie udało się dodać zadania: $error';
  }

  @override
  String get failed_to_load_cron_jobs => 'Nie udało się wczytać zadań cron';

  @override
  String get failed_to_load_memory => 'Nie udało się wczytać pamięci';

  @override
  String get failed_to_load_messages => 'Nie udało się wczytać wiadomości';

  @override
  String get failed_to_load_settings => 'Nie udało się wczytać ustawień';

  @override
  String get failed_to_load_skills => 'Nie udało się wczytać umiejętności';

  @override
  String failed_to_update_job(Object error) {
    return 'Nie udało się zaktualizować zadania: $error';
  }

  @override
  String failed(Object error) {
    return 'Niepowodzenie: $error';
  }

  @override
  String get file_attached_document_catalog_registration_is_pending =>
      'Plik dołączony; rejestracja w katalogu dokumentów jest w toku.';

  @override
  String get file_reference_added_to_chat =>
      'Dodano odniesienie do pliku w czacie';

  @override
  String get files => 'Pliki';

  @override
  String get fill_from_document => 'Wypełnij z dokumentu';

  @override
  String get folder_is_empty => 'Folder jest pusty';

  @override
  String get folders => 'Foldery';

  @override
  String get full_text => 'Pełny tekst';

  @override
  String get gateway_api_access => 'Dostęp do API gatewaya';

  @override
  String get gateway_connected_but_the_dashboard_could_not_be_reached_or =>
      'Gateway połączony, ale nie udało się połączyć z dashboardem ani go uwierzytelnić. Sprawdź dane dashboardu albo wyczyść je, aby pominąć.';

  @override
  String get gateway_path_prefix => 'Prefiks ścieżki gatewaya';

  @override
  String get go_to_end => 'Przejdź do końca';

  @override
  String get hermes_agent => 'Ares – dawniej Hermes Android';

  @override
  String get hermes_agent_for_android => 'Ares – dawniej Hermes Android';

  @override
  String get hermes_could_not_accept_the_answer_please_try_again =>
      'Hermes nie mógł przyjąć odpowiedzi. Spróbuj ponownie.';

  @override
  String get hermes_could_not_load_your_saved_connections =>
      'Hermes nie mógł wczytać twoich zapisanych połączeń';

  @override
  String get hermes_did_not_accept_the_response_please_try_again =>
      'Hermes nie przyjął odpowiedzi. Spróbuj ponownie.';

  @override
  String get hermes_is_responding => 'Hermes odpowiada…';

  @override
  String get hermes_is_waiting_for_input => 'Hermes czeka na dane…';

  @override
  String get hermes_keeps_android_accessibility_text_scaling_active =>
      'Ares utrzymuje aktywne skalowanie tekstu dostępności w Androidzie.';

  @override
  String get hermes_needs_your_input => 'Hermes potrzebuje twojej odpowiedzi';

  @override
  String get hermes_profile_optional => 'Profil Hermesa (opcjonalny)';

  @override
  String get hermes_profile_must_be_a_plain_profile_name_such_as =>
      'Nazwa profilu Hermesa musi być prostą nazwą profilu, np. „sol”, a nie ścieżką.';

  @override
  String get hermes_reasoning_details => 'Szczegóły rozumowania Hermesa';

  @override
  String hermes_recovery_is_unavailable(Object error) {
    return 'Odzyskiwanie przez Hermesa jest niedostępne: $error';
  }

  @override
  String get hermes_stopped_recovery_safely_no_prompt_was_resent =>
      'Hermes bezpiecznie zatrzymał odzyskiwanie. Żaden prompt nie został wysłany ponownie.';

  @override
  String get hide_passphrase => 'Ukryj frazę hasłową';

  @override
  String get home_needs_your_recent_chats_to_know_what_deserves_your =>
      'Ekran główny potrzebuje twoich ostatnich czatów, aby wiedzieć, co wymaga twojej uwagi. Sprawdź, czy gateway jest osiągalny, i spróbuj ponownie.';

  @override
  String get host => 'Host';

  @override
  String get image_selection_was_interrupted_try_again =>
      'Wybór obrazu został przerwany. Spróbuj ponownie.';

  @override
  String get import_label => 'Importuj';

  @override
  String get inbox => 'Skrzynka';

  @override
  String get inbox_is_clear => 'Skrzynka jest pusta';

  @override
  String get input_needed => 'Wymagane dane';

  @override
  String get input_needed_description =>
      'Hermes zadał pytanie albo potrzebuje hasła lub sekretu.';

  @override
  String get insert_a_remote_file_reference => 'Wstaw zdalne odniesienie @file';

  @override
  String get invalid_port_number => 'Nieprawidłowy numer portu.';

  @override
  String get job_paused => 'Zadanie wstrzymane';

  @override
  String get job_resumed => 'Zadanie wznowione';

  @override
  String get job_triggered => 'Zadanie uruchomione';

  @override
  String get label => 'Etykieta';

  @override
  String last_activity(Object day, Object month, Object year) {
    return 'Ostatnia aktywność $day/$month/$year';
  }

  @override
  String last(Object lastRun) {
    return 'Ostatnio: $lastRun';
  }

  @override
  String get leave_blank_for_default_8642_443_with_https =>
      'Pozostaw puste, aby użyć domyślnego (8642; 443 z https)';

  @override
  String get leave_blank_for_default_9119 =>
      'Pozostaw puste, aby użyć domyślnego (9119)';

  @override
  String get light => 'Jasny';

  @override
  String listening(Object elapsed) {
    return 'Słucham • $elapsed';
  }

  @override
  String listening_elapsed(Object elapsed) {
    return 'Słucham, upłynęło $elapsed';
  }

  @override
  String get load_more => 'Wczytaj więcej…';

  @override
  String get loading => 'Ładowanie';

  @override
  String get location => 'Lokalizacja';

  @override
  String get make_sure_the_gateway_api_server_is_running_hermes_gateway =>
      'Upewnij się, że serwer API gatewaya działa\n(hermes gateway status)';

  @override
  String matches(Object assigned, Object name) {
    return 'Pasuje do $name · $assigned';
  }

  @override
  String get memory => 'Pamięć';

  @override
  String get memory_about_you => 'O tobie';

  @override
  String get memory_agent_notes => 'Notatki agenta';

  @override
  String get memory_builtin_scope =>
      'Zapisane fakty z plików USER.md i MEMORY.md tego profilu. Zewnętrzni dostawcy pamięci (w tym MemPalace) nie są tu pokazywani.';

  @override
  String get memory_read_only =>
      'Tylko do odczytu. Poproś Hermesa w czacie o poprawienie lub zapomnienie faktu.';

  @override
  String get memory_unavailable =>
      'Ten gateway lub profil nie może udostępnić zapisanych faktów pamięci. Sprawdź wybrany profil i w razie potrzeby zaktualizuj Hermesa.';

  @override
  String get memory_load_error =>
      'Sprawdź połączenie z dashboardem i uwierzytelnianie, a następnie spróbuj ponownie.';

  @override
  String get memory_read_full_fact => 'Odczytaj cały fakt';

  @override
  String get memory_full_fact_requires_update =>
      'Pełne fakty wymagają nowszego gatewaya Hermes. Zaktualizuj Hermesa i odśwież.';

  @override
  String get memory_fact_detail_error =>
      'Nie udało się wczytać pełnego faktu. Mógł się zmienić; odśwież listę i spróbuj ponownie.';

  @override
  String get memory_entries_are_cross_session_facts_the_agent_remembers_they =>
      'Zapisane fakty pojawią się tutaj, gdy Hermes je zapamięta.';

  @override
  String get merge => 'Scal';

  @override
  String get message => 'Wiadomość';

  @override
  String get message_hermes => 'Napisz do Hermesa…';

  @override
  String get message_actions => 'Akcje wiadomości';

  @override
  String get message_copied => 'Skopiowano wiadomość';

  @override
  String get migrating => 'Migrowanie…';

  @override
  String get migration_complete => 'Migracja zakończona';

  @override
  String get migration_failed_local_spaces_were_kept_unchanged =>
      'Migracja nie powiodła się. Lokalne przestrzenie pozostały bez zmian.';

  @override
  String get migration_incomplete => 'Migracja nieukończona';

  @override
  String get migration_preview => 'Podgląd migracji';

  @override
  String get model => 'Model';

  @override
  String get model_and_thinking_for_this_chat =>
      'Model i myślenie dla tego czatu';

  @override
  String model_was_not_changed(Object error) {
    return 'Model nie został zmieniony: $error';
  }

  @override
  String get move_attachment_next => 'Przenieś załącznik dalej';

  @override
  String get move_attachment_previous => 'Przenieś załącznik wstecz';

  @override
  String get move_chat => 'Przenieś czat';

  @override
  String get move_conversation => 'Przenieś rozmowę';

  @override
  String get move_to_project => 'Przenieś do projektu';

  @override
  String get move_to_space => 'Przenieś do przestrzeni';

  @override
  String get moved_to_a_project => 'Przeniesiono do projektu';

  @override
  String moved_to(Object label) {
    return 'Przeniesiono do $label';
  }

  @override
  String get name => 'Nazwa';

  @override
  String get name_prompt_and_schedule_are_required =>
      'Nazwa, prompt i harmonogram są wymagane';

  @override
  String get nav_activity => 'Aktywność';

  @override
  String get nav_projects => 'Projekty';

  @override
  String get needs_a_correction_aware_filing_contract_in_the_hermes_gateway =>
      'Wymaga kontraktu zapisu uwzględniającego korekty w Hermes Gateway.';

  @override
  String get needs_a_reachable_hermes_dashboard_check_the_host_port_and =>
      'Wymaga dostępnego dashboardu Hermes. Sprawdź host, port i dane logowania tego połączenia.';

  @override
  String get needs_a_server_authoritative_assets_index_in_the_hermes_gateway =>
      'Wymaga indeksu zasobów prowadzonego po stronie serwera w Hermes Gateway.';

  @override
  String get needs_durable_pin_ordering_batch_mutation_and_undo_contracts_in =>
      'Wymaga trwałego porządkowania przypięć, operacji wsadowych i kontraktów cofania w Hermes Gateway.';

  @override
  String get needs_you => 'Wymaga ciebie';

  @override
  String get new_label => 'Nowe';

  @override
  String get new_chat => 'Nowy czat';

  @override
  String get new_chat_2 => 'Nowy czat';

  @override
  String new_chat_3(Object projectName) {
    return 'Nowy czat · $projectName';
  }

  @override
  String get new_project => 'Nowy projekt';

  @override
  String get new_space => 'Nowa przestrzeń';

  @override
  String next(Object nextRun) {
    return 'Następne: $nextRun';
  }

  @override
  String get nginx_injects_auth_app_sends_clean_requests =>
      'Nginx dodaje uwierzytelnianie – aplikacja wysyła czyste żądania';

  @override
  String get no_tts_voices_found_ninstall_google_text_to_speech_and =>
      'Nie znaleziono głosów TTS.\nZainstaluj Google Text-to-Speech i pobierz dane głosów.';

  @override
  String get no_active_projects_on_this_gateway =>
      'Brak aktywnych projektów w tym gatewayu';

  @override
  String get no_activity_yet => 'Brak aktywności';

  @override
  String get no_chat_is_blocked_running_or_waiting_to_be_resumed =>
      'Żaden czat nie jest zablokowany, uruchomiony ani nie czeka na wznowienie. Zacznij nowy, kiedy będziesz gotowy.';

  @override
  String no_chats_in_this_project_match(Object searchQuery) {
    return 'Żaden czat w tym projekcie nie pasuje do „$searchQuery”.';
  }

  @override
  String get no_chats_in_this_space_yet_tap_to_start_one =>
      'W tej przestrzeni nie ma jeszcze czatów. Dotknij +, aby zacząć nowy.';

  @override
  String get no_chats_yet => 'Brak czatów';

  @override
  String get no_connections => 'Brak połączeń';

  @override
  String get no_conversation_matches_this_view =>
      'Żadna rozmowa nie pasuje do tego widoku.';

  @override
  String get no_cron_jobs => 'Brak zadań cron';

  @override
  String get no_folders_yet => 'Brak folderów';

  @override
  String get no_local_spaces_were_found_for_this_connection_so_projects =>
      'Dla tego połączenia nie znaleziono lokalnych przestrzeni, więc projekty są tu już jedyną formą organizacji.';

  @override
  String get no_matches => 'Brak dopasowań';

  @override
  String get no_memory_entries => 'Brak wpisów w pamięci';

  @override
  String get no_message_content_matches => 'Brak dopasowań w treści wiadomości';

  @override
  String get no_new_messages => 'Brak nowych wiadomości';

  @override
  String get no_projects_yet => 'Brak projektów';

  @override
  String get no_runs_yet => 'Brak uruchomień.';

  @override
  String no_server_project_matches_this_name(Object assigned) {
    return 'Żaden projekt na serwerze nie pasuje do tej nazwy · $assigned';
  }

  @override
  String get no_sessions_yet => 'Brak sesji';

  @override
  String get no_skills_found => 'Nie znaleziono umiejętności';

  @override
  String get no_spaces_on_this_device => 'Brak przestrzeni na tym urządzeniu';

  @override
  String get no_text_shared => 'Nie udostępniono tekstu';

  @override
  String get no_turn_is_blocked_in_flight_or_recently_finished_work =>
      'Żadna tura nie jest zablokowana, w toku ani niedawno zakończona. Praca, którą zaczniesz, pojawi się tutaj.';

  @override
  String get no_turn_needs_your_input_or_has_failed =>
      'Żadna tura nie czeka na twoje dane wejściowe ani nie zakończyła się błędem.';

  @override
  String get no_unassigned_chats => 'Brak nieprzypisanych czatów.';

  @override
  String get nothing_changed_in_the_last_seven_days =>
      'Nic nie zmieniło się w ciągu ostatnich siedmiu dni.';

  @override
  String get nothing_has_moved_yet_this_is_only_what_a_migration =>
      'Nic jeszcze nie zostało przeniesione – to tylko podgląd tego, co zrobiłaby migracja.';

  @override
  String get nothing_here => 'Nic tu nie ma';

  @override
  String get nothing_is_running => 'Nic nie jest uruchomione';

  @override
  String get nothing_needs_you => 'Nic nie wymaga ciebie';

  @override
  String get nothing_to_migrate => 'Nie ma czego migrować';

  @override
  String get notifications => 'Powiadomienia';

  @override
  String get windows_notifications_blocked =>
      'Powiadomienia są niedostępne. Użyj zainstalowanej aplikacji Ares i sprawdź Ustawienia → System → Powiadomienia w Windows.';

  @override
  String get windows_notification_diagnostics =>
      'Co Ares przekazał systemowi Windows';

  @override
  String get chat_activity_share => 'Udostępniaj aktywność czatu';

  @override
  String get chat_activity_share_hint =>
      'Informuj zgodny podłączony gateway, gdy używasz tego czatu, aby jego wtyczka powiadomień na telefon mogła unikać duplikatów alertów. Klucze ani treść wiadomości nie są wysyłane.';

  @override
  String get completion_sound => 'Dźwięk zakończenia';

  @override
  String get completion_sound_system => 'Domyślny systemowy';

  @override
  String get completion_sound_mail => 'Poczta';

  @override
  String get completion_sound_reminder => 'Przypomnienie';

  @override
  String get completion_sound_silent => 'Wyciszony';

  @override
  String get completion_sound_scope =>
      'Odgrywa się przy zakończonych odpowiedziach, w powiadomieniu testowym i w aplikacji. Zatwierdzenia i inne alerty zachowują dotychczasowy dźwięk.';

  @override
  String get completion_sound_scope_android =>
      'Odgrywa się przy zakończonych odpowiedziach, w powiadomieniu testowym i w aplikacji. Zatwierdzenia, inne alerty, powiadomienia w tle z serwera i wiadomości Android Auto zachowują dotychczasowy dźwięk.';

  @override
  String get notification_open_action => 'Otwórz';

  @override
  String get app_sounds_mute => 'Wycisz dźwięki aplikacji';

  @override
  String get app_sounds_mute_hint =>
      'Zatrzymuje dźwięk zakończenia odtwarzany przez Ares, gdy jest otwarty. Powiadomienia zachowują własny dźwięk.';

  @override
  String get notifications_permission_denied =>
      'Powiadomienia są zablokowane na poziomie systemu. Włącz je dla tej aplikacji w ustawieniach Androida.';

  @override
  String get off_no_thinking => 'Wyłączone (bez myślenia)';

  @override
  String get offline_showing_the_last_known_activity =>
      'Offline – pokazywana jest ostatnia znana aktywność.';

  @override
  String get offline_showing_the_last_known_chats =>
      'Offline – pokazywane są ostatnie znane czaty';

  @override
  String get offline_showing_the_last_known_projects =>
      'Offline – pokazywane są ostatnie znane projekty.';

  @override
  String get on_this_device => 'Na tym urządzeniu';

  @override
  String get on_device => 'Na urządzeniu';

  @override
  String get open_inbox => 'Otwórz skrzynkę';

  @override
  String open_inbox_2(Object count) {
    return 'Otwórz skrzynkę ($count)';
  }

  @override
  String get open_the_hermes_dashboard => 'Otwórz dashboard Hermes';

  @override
  String get optional_for_the_memory_cron_skills_settings_tabs_leave_blank =>
      'Opcjonalne. Dla zakładek Pamięć/Cron/Umiejętności/Ustawienia. Zostaw puste, aby użyć domyślnego portu dashboardu (9119) bez logowania.';

  @override
  String get organization => 'Organizacja';

  @override
  String get other_answer => 'Inna odpowiedź';

  @override
  String get overview => 'Przegląd';

  @override
  String get passphrase => 'Fraza hasła';

  @override
  String get password_optional => 'Hasło (opcjonalne)';

  @override
  String get phone_or_tablet => 'Telefon lub tablet';

  @override
  String get pin_batch_and_undo => 'Przypinanie, operacje wsadowe i cofanie';

  @override
  String get plugin_notifications => 'Powiadomienia wtyczki';

  @override
  String get plugin_notifications_description =>
      'Gateway wysłał powiadomienie, gdy aplikacja działała w tle.';

  @override
  String get port => 'Port';

  @override
  String get preparing_attachments => 'Przygotowywanie załączników…';

  @override
  String get preview_truncated => 'Podgląd skrócony';

  @override
  String get preview_unavailable => 'Podgląd niedostępny';

  @override
  String get profile => 'Profil';

  @override
  String get profile_default_model => 'Domyślny model profilu';

  @override
  String profile_default_set_to_chats_with_their_own_model_keep(
    Object selectedModel,
  ) {
    return 'Ustawiono domyślny model profilu: $selectedModel. Czaty z własnym modelem zachowują to nadpisanie.';
  }

  @override
  String
  get profile_this_connection_chats_as_when_the_dashboard_serves_several =>
      'Profil, jako który rozmawia to połączenie, gdy dashboard obsługuje kilka profili. Zostaw puste dla izolowanego dashboardu na profil.';

  @override
  String get project => 'Projekt';

  @override
  String get project_actions => 'Akcje projektu';

  @override
  String get project_chat => 'Czat projektu';

  @override
  String get project_chats_unavailable => 'Czaty projektu niedostępne';

  @override
  String get projects => 'Projekty';

  @override
  String get projects_group_related_chats_files_and_activity_and_stay_in =>
      'Projekty grupują powiązane czaty, pliki i aktywność oraz synchronizują się z Hermesem na twoim komputerze.';

  @override
  String
  get projects_need_a_desktop_gateway_connection_add_the_desktop_gateway =>
      'Projekty wymagają połączenia z Desktop Gateway. Dodaj adres URL Desktop Gateway do tego połączenia, aby porządkować czaty na wszystkich urządzeniach.';

  @override
  String get projects_unavailable => 'Projekty niedostępne';

  @override
  String get projects_activity_new_navigation =>
      'Projekty, Aktywność – nowa nawigacja';

  @override
  String get promote_to_project => 'Awansuj na projekt';

  @override
  String get prompt => 'Prompt';

  @override
  String get protect_this_backup => 'Zabezpiecz tę kopię zapasową';

  @override
  String get provider => 'Provider';

  @override
  String get proxy_injects_auth_app_sends_clean_requests =>
      'Proxy dodaje uwierzytelnianie; aplikacja wysyła czyste żądania';

  @override
  String get quick_chat => 'Szybki czat';

  @override
  String get quick_chats_appear_here_after_their_retention_period =>
      'Szybkie czaty pojawiają się tutaj po upływie okresu przechowywania.';

  @override
  String get read_aloud => 'Czytaj na głos';

  @override
  String get read_aloud_is_unavailable_on_this_device =>
      'Czytanie na głos jest niedostępne na tym urządzeniu';

  @override
  String get reading_response_aloud => 'Czytanie odpowiedzi na głos';

  @override
  String get ready_to_upload => 'Gotowe do przesłania';

  @override
  String get reasoning => 'Rozumowanie';

  @override
  String get recently_completed => 'Niedawno ukończone';

  @override
  String get recently_active => 'Niedawno aktywne';

  @override
  String get recovering_hermes => 'Odzyskiwanie Hermesa…';

  @override
  String get refresh => 'Odśwież';

  @override
  String get regenerate_response => 'Wygeneruj odpowiedź ponownie';

  @override
  String get remove_attachment => 'Usuń załącznik';

  @override
  String get rename => 'Zmień nazwę';

  @override
  String get rename_chat => 'Zmień nazwę czatu';

  @override
  String get rename_project => 'Zmień nazwę projektu';

  @override
  String get rename_space => 'Zmień nazwę przestrzeni';

  @override
  String rename_2(Object projectName) {
    return 'Zmień nazwę $projectName';
  }

  @override
  String rename_3(Object name) {
    return 'Zmień nazwę $name';
  }

  @override
  String get replace => 'Zastąp';

  @override
  String get repositories => 'Repozytoria';

  @override
  String
  get research_the_attached_content_verify_the_important_claims_and_cite =>
      'Zbadaj załączoną treść, zweryfikuj ważne twierdzenia i podaj źródła.';

  @override
  String research_this_content_verify_the_important_claims_and_cite_sources(
    Object text,
  ) {
    return 'Zbadaj tę treść, zweryfikuj ważne twierdzenia i podaj źródła:\n\n$text';
  }

  @override
  String reset_failed_the_secure_storage_may_need_reinstall(Object retryError) {
    return 'Reset nie powiódł się: $retryError. Bezpieczny magazyn może wymagać ponownej instalacji.';
  }

  @override
  String get reset_saved_connections => 'Zresetuj zapisane połączenia';

  @override
  String get responding => 'Odpowiadanie…';

  @override
  String response_closed_locally_gateway_stop_failed(Object error) {
    return 'Odpowiedź zamknięta lokalnie; zatrzymanie gatewaya nie powiodło się: $error';
  }

  @override
  String get response_closed_locally_no_active_gateway_turn_was_found =>
      'Odpowiedź zamknięta lokalnie; nie znaleziono aktywnej tury gatewaya.';

  @override
  String get response_complete => 'Odpowiedź ukończona';

  @override
  String get response_complete_description =>
      'Tura zakończyła się, gdy aplikacja działała w tle.';

  @override
  String get response_ready => 'Odpowiedź gotowa';

  @override
  String get response_stopped => 'Zatrzymano odpowiedź.';

  @override
  String get restore => 'Przywróć';

  @override
  String get restore_configuration => 'Przywróć konfigurację';

  @override
  String get restore_project => 'Przywróć projekt';

  @override
  String get retry => 'Spróbuj ponownie';

  @override
  String retry_failed_for_the_draft_and_prompt_were_kept(Object name) {
    return 'Ponowna próba nie powiodła się dla $name. Szkic i prompt zostały zachowane.';
  }

  @override
  String get retry_upload => 'Ponów przesyłanie';

  @override
  String retrying(Object name) {
    return 'Ponawiam $name…';
  }

  @override
  String get review_local_spaces => 'Przejrzyj lokalne przestrzenie';

  @override
  String get review_or_promote_quick_chats_past_their_retention_period =>
      'Przejrzyj lub awansuj szybkie czaty po upływie okresu przechowywania';

  @override
  String get review_the_attached_content => 'Przejrzyj załączoną treść.';

  @override
  String get run_only_this_command => 'Uruchom tylko to polecenie.';

  @override
  String get running_now => 'Działa teraz';

  @override
  String get save => 'Zapisz';

  @override
  String get save_changes => 'Zapisz zmiany';

  @override
  String get save_a_permanent_rule_in_the_hermes_configuration =>
      'Zapisz stałą regułę w konfiguracji Hermesa.';

  @override
  String get save_the_durable_facts_from_the_attached_content_to_memory =>
      'Zapisz trwałe fakty z załączonej treści w pamięci, a następnie potwierdź, co zostało zachowane.';

  @override
  String save_the_durable_facts_from_this_content_to_memory_then(Object text) {
    return 'Zapisz trwałe fakty z tej treści w pamięci, a następnie potwierdź, co zostało zachowane:\n\n$text';
  }

  @override
  String get save_your_connections_and_settings_to_an_encrypted_file_then =>
      'Zapisz połączenia i ustawienia w zaszyfrowanym pliku, a następnie przywróć je po ponownej instalacji lub na innym urządzeniu.';

  @override
  String save_2(Object filename) {
    return 'Zapisz $filename';
  }

  @override
  String get schedule => 'Harmonogram';

  @override
  String get scheduled_jobs_and_their_last_runs =>
      'Zaplanowane zadania i ich ostatnie uruchomienia';

  @override
  String get scheduled_tasks => 'Zaplanowane zadania';

  @override
  String get script_only_no_agent => 'Tylko skrypt (bez agenta)';

  @override
  String get scroll_horizontally => 'Przewiń w poziomie';

  @override
  String get search_all_chats => 'Szukaj we wszystkich czatach';

  @override
  String get search_all_message_content => 'Szukaj w całej treści wiadomości';

  @override
  String get search_chats => 'Szukaj czatów';

  @override
  String get search_conversations => 'Szukaj rozmów';

  @override
  String get search_loaded_chats => 'Szukaj w wczytanych czatach';

  @override
  String get search_mode => 'Tryb wyszukiwania';

  @override
  String get select_one_option_or_enter_another_answer =>
      'Wybierz jedną opcję lub wpisz inną odpowiedź.';

  @override
  String get select_one_or_more_options_then_continue =>
      'Wybierz jedną lub więcej opcji, a następnie kontynuuj.';

  @override
  String get select_text => 'Zaznacz tekst';

  @override
  String get send => 'Wyślij';

  @override
  String send_failed(Object error) {
    return 'Nie udało się wysłać: $error';
  }

  @override
  String send_failed_api_only_permission_denied(Object error) {
    return 'Nie udało się wysłać: $error. Serwer odrzucił ten zapis dla podmiotu klucza API. Jeśli ten czat należy do dashboardu, dodanie nazwy użytkownika i hasła dashboardu do tego połączenia może umożliwić wysyłanie; serwer może też odrzucać to celowo.';
  }

  @override
  String get send_message => 'Wyślij wiadomość';

  @override
  String get send_test_notification => 'Wyślij powiadomienie testowe';

  @override
  String get session_sources => 'Źródła sesji';

  @override
  String get session_deleted_from_remote_hermes =>
      'Sesja usunięta ze zdalnego Hermesa.';

  @override
  String session_search_failed(Object error) {
    return 'Wyszukiwanie sesji nie powiodło się: $error';
  }

  @override
  String get set_profile_default => 'Ustaw domyślne profilu';

  @override
  String get settings => 'Ustawienia';

  @override
  String get share_to_hermes => 'Udostępnij do Hermesa';

  @override
  String get show_passphrase => 'Pokaż frazę hasła';

  @override
  String get show_tool_calls_thinking_and_message_metadata =>
      'Pokazuj narzędzia, rozumowanie, zadania i szczegóły wiadomości w zwiniętych sekcjach. Wyłączenie pokazuje tylko rozmowę.';

  @override
  String get signal_messages => 'Wiadomości Signal';

  @override
  String get skills => 'Umiejętności';

  @override
  String skills_2(Object count) {
    return 'Umiejętności ($count)';
  }

  @override
  String get skills_and_tools => 'Umiejętności i narzędzia';

  @override
  String get skip => 'Pomiń';

  @override
  String get slack_chats => 'Czaty Slack';

  @override
  String source(Object source) {
    return 'Źródło: $source';
  }

  @override
  String get space_actions => 'Akcje przestrzeni';

  @override
  String get spaces => 'Przestrzenie';

  @override
  String get speak_to_hermes => 'Mów do Hermesa';

  @override
  String get speech_recognition_is_unavailable =>
      'Rozpoznawanie mowy jest niedostępne';

  @override
  String get spoken_replies => 'Odpowiedzi głosowe';

  @override
  String get spoken_replies_off => 'Odpowiedzi głosowe wyłączone';

  @override
  String get spoken_replies_on => 'Odpowiedzi głosowe włączone';

  @override
  String get stalled_no_update_from_hermes =>
      'Zawieszone – brak aktualizacji od Hermesa';

  @override
  String get start_something_new => 'Zacznij coś nowego';

  @override
  String get start_voice_input => 'Rozpocznij wprowadzanie głosowe';

  @override
  String get starting_hermes => 'Uruchamianie Hermesa…';

  @override
  String get media_card_download => 'Pobierz plik';

  @override
  String get media_card_tap_to_download => 'Dotknij, aby pobrać';

  @override
  String get still_loading_your_projects =>
      'Nadal wczytywane są twoje projekty.';

  @override
  String get stop => 'Zatrzymaj';

  @override
  String get stop_response => 'Zatrzymaj odpowiedź';

  @override
  String get stop_voice_input => 'Zatrzymaj wprowadzanie głosowe';

  @override
  String get submitted_waiting_for_hermes =>
      'Przesłano, oczekiwanie na Hermesa';

  @override
  String get suggest_projects_and_learn_from_your_corrections =>
      'Sugeruj projekty i ucz się na twoich korektach';

  @override
  String get summarize_the_attached_content => 'Podsumuj załączoną treść.';

  @override
  String summarize_this_content(Object text) {
    return 'Podsumuj tę treść:\n\n$text';
  }

  @override
  String get switch_profile => 'Przełącz profil';

  @override
  String get system => 'System';

  @override
  String get take_photo => 'Zrób zdjęcie';

  @override
  String get tap_to_add_a_remote_hermes_gateway_api_server_port =>
      'Dotknij +, aby dodać zdalny gateway Hermes\n(serwer API, port 8642)';

  @override
  String get tap_the_button_to_start_a_new_chat =>
      'Dotknij przycisku +, aby rozpocząć nowy czat';

  @override
  String get telegram_messages => 'Wiadomości Telegram';

  @override
  String get terminal_sessions => 'Sesje terminala';

  @override
  String get test_notification_body =>
      'Jeśli widzisz tę wiadomość, powiadomienia natywne działają.';

  @override
  String get test_notification_sent => 'Wysłano powiadomienie testowe.';

  @override
  String get test_notification_title => 'Test powiadomień Hermes';

  @override
  String get test_notification_unsupported =>
      'Nie udało się wysłać powiadomienia – sprawdź, czy system pozwala na powiadomienia.';

  @override
  String get text_size => 'Rozmiar tekstu';

  @override
  String get text_size_preview => 'Podgląd rozmiaru tekstu';

  @override
  String text_size_2(Object label) {
    return 'Rozmiar tekstu: $label';
  }

  @override
  String get the_api_key_could_not_be_stored_securely =>
      'Nie udało się bezpiecznie zapisać klucza API.';

  @override
  String get the_project_will_move_to_archived_its_chats_and_files =>
      'Projekt trafi do archiwum. Jego czaty i pliki pozostaną nietknięte, a możesz go przywrócić w dowolnym momencie.';

  @override
  String get the_project_will_move_to_archived_its_chats_and_files_2 =>
      'Projekt trafi do archiwum. Jego czaty i pliki pozostaną nietknięte, a możesz go przywrócić później.';

  @override
  String get the_active_profile_did_not_return_any_selectable_models =>
      'Aktywny profil nie zwrócił żadnych modeli do wyboru.';

  @override
  String get the_backup_could_not_be_exported =>
      'Nie udało się wyeksportować kopii zapasowej.';

  @override
  String get the_backup_could_not_be_restored =>
      'Nie udało się przywrócić kopii zapasowej.';

  @override
  String get the_connection_could_not_be_deleted_safely =>
      'Nie udało się bezpiecznie usunąć połączenia.';

  @override
  String get the_connection_could_not_be_stored_securely =>
      'Nie udało się bezpiecznie zapisać połączenia.';

  @override
  String get the_dashboard_credentials_could_not_be_stored_securely =>
      'Nie udało się bezpiecznie zapisać danych logowania do dashboardu.';

  @override
  String get the_detached_reply_failed =>
      'Nie udało się odebrać odpowiedzi z oderwanej tury.';

  @override
  String the_detached_reply_failed_2(Object error) {
    return 'Nie udało się odebrać odpowiedzi z oderwanej tury: $error';
  }

  @override
  String get the_file_contains_your_api_keys_and_dashboard_password_so =>
      'Plik zawiera twoje klucze API i hasło do dashboardu, więc jest zaszyfrowany. Bez tego hasła nie można przywrócić kopii zapasowej.';

  @override
  String get the_last_turn_failed => 'Ostatnia tura nie powiodła się';

  @override
  String the_local_connection_store_looks_damaged_you_can_reset_the(
    Object errorType,
  ) {
    return 'Lokalny magazyn połączeń wygląda na uszkodzony ($errorType). Możesz zresetować zapisane połączenia i zacząć od nowa. Czaty na twoim gatewayu nie ucierpią.';
  }

  @override
  String get the_model_only_rewrites_your_question_into_a_short_full =>
      'Model jedynie przepisuje twoje pytanie na krótkie zapytanie pełnotekstowe. Hermes używa poświadczeń providera skonfigurowanych już na hoście.';

  @override
  String get the_server_has_not_reported_folders_for_this_project_yet =>
      'Serwer nie zgłosił jeszcze folderów dla tego projektu. Pliki globalne pozostają dostępne w Więcej.';

  @override
  String get the_turn_failed => 'Tura nie powiodła się';

  @override
  String get the_two_passphrases_do_not_match => 'Hasła nie są identyczne.';

  @override
  String get the_value_is_sent_directly_to_the_active_hermes_gateway =>
      'Wartość jest wysyłana bezpośrednio do aktywnego gatewaya Hermes i nie jest zapisywana przez tę aplikację na Androida.';

  @override
  String get there_are_no_visible_files_in_this_server_folder =>
      'W tym folderze na serwerze nie ma widocznych plików.';

  @override
  String get thinking_effort => 'Poziom rozumowania';

  @override
  String get this_hermes_gateway_does_not_support_opening_a_project_yet =>
      'Ten gateway Hermes nie obsługuje jeszcze otwierania projektu. Zaktualizuj Hermes na serwerze, aby przeglądać projekt z telefonu.';

  @override
  String this_hermes_gateway_does_not_support_opening_a_project_yet_desktop(
    String device,
  ) {
    return 'Ten gateway Hermes nie obsługuje jeszcze otwierania projektu. Zaktualizuj Hermes na serwerze, aby przeglądać projekt z tego urządzenia ($device).';
  }

  @override
  String get this_hermes_gateway_is_older_than_server_side_projects_so =>
      'Ten gateway Hermes jest starszy niż projekty po stronie serwera, więc czaty są grupowane tylko na tym urządzeniu. Zaktualizuj Hermes, aby udostępniać te same projekty na wszystkich urządzeniach.';

  @override
  String get this_project_has_no_folder_to_open_the_chat_in =>
      'Ten projekt wymaga folderu, zanim rozpoczniesz w nim czat. Dodaj folder i spróbuj ponownie.';

  @override
  String get this_chat_has_no_messages_available_in_the_desktop_session =>
      'Ten czat nie ma jeszcze dostępnych wiadomości w sesji Desktop.';

  @override
  String get this_creates_a_permanent_rule_in_hermes_review_the_full =>
      'Spowoduje to utworzenie stałej reguły w Hermes. Przed potwierdzeniem przejrzyj całą komendę.';

  @override
  String get this_gateway_does_not_host_projects_yet_update_the_gateway =>
      'Ten gateway nie obsługuje jeszcze projektów. Zaktualizuj gateway, aby porządkować czaty na wszystkich urządzeniach.';

  @override
  String get this_permanently_deletes_the_project_chats_will_not_be_deleted =>
      'Spowoduje to trwałe usunięcie projektu. Czaty nie zostaną usunięte – wrócą do Nieprzypisanych.';

  @override
  String get this_server_doesn_t_offer_background_recovery_chats_run_live =>
      'Ten serwer nie oferuje odzyskiwania w tle – czaty działają na żywo';

  @override
  String get this_week => 'W tym tygodniu';

  @override
  String get titles_previews_and_models => 'Tytuły, podglądy i modele';

  @override
  String get tool_activity => 'Aktywność narzędzi';

  @override
  String get trigger_now => 'Uruchom teraz';

  @override
  String get received_outcome_unknown =>
      'Tura zakończona – wynik niepotwierdzony';

  @override
  String get turn_completed => 'Tura ukończona';

  @override
  String get turn_failed => 'Tura nie powiodła się';

  @override
  String get turn_failed_description => 'Tura w tle zakończyła się błędem.';

  @override
  String get turn_recovery_failed => 'Nie udało się odzyskać tury';

  @override
  String get unable_to_prepare_this_file_try_another_one =>
      'Nie udało się przygotować tego pliku. Spróbuj innego pliku.';

  @override
  String get unable_to_prepare_this_image_try_another_one =>
      'Nie udało się przygotować tego obrazu. Spróbuj innego obrazu.';

  @override
  String unable_to_prepare(Object name) {
    return 'Nie udało się przygotować: $name.';
  }

  @override
  String get unable_to_read_the_selected_image_the_selection_was_kept =>
      'Nie udało się odczytać wybranego obrazu. Wybór został zachowany.';

  @override
  String get unassigned => 'Nieprzypisane';

  @override
  String get unassigned_chats => 'Nieprzypisane czaty';

  @override
  String get untitled_chat => 'Czat bez tytułu';

  @override
  String get untitled_session => 'Sesja bez tytułu';

  @override
  String get update_api_key => 'Zaktualizuj klucz API';

  @override
  String get upload_failed => 'Przesyłanie nie powiodło się';

  @override
  String get upload_failed_tap_retry =>
      'Przesyłanie nie powiodło się • dotknij, aby ponowić';

  @override
  String uploading(Object index, Object name, Object total) {
    return 'Przesyłanie $index/$total: $name';
  }

  @override
  String get use_as_is => 'Użyj bez zmian';

  @override
  String get use_at_least_8_characters => 'Użyj co najmniej 8 znaków.';

  @override
  String get use_for_cron_jobs_backed_by_scripts =>
      'Używane dla zadań cron opartych na skryptach.';

  @override
  String get use_on_device => 'Użyj na urządzeniu';

  @override
  String get use_the_attached_content_to_identify_and_fill_the_relevant =>
      'Użyj załączonej treści, aby rozpoznać i wypełnić odpowiednie pola dokumentu lub formularza. Zapytaj przed wysłaniem czegokolwiek.';

  @override
  String use_this_content_to_identify_and_fill_the_relevant_document(
    Object text,
  ) {
    return 'Użyj tej treści, aby rozpoznać i wypełnić odpowiednie pola dokumentu lub formularza. Zapytaj przed wysłaniem czegokolwiek:\n\n$text';
  }

  @override
  String get used_for_hosted_path_prefixes_and_for_the_settings_memory =>
      'Używane dla prefiksów ścieżek hostowanych oraz zakładek Ustawienia, Pamięć, Umiejętności i Cron. Pozostaw nazwę użytkownika i hasło puste dla otwartego dashboardu albo włącz tryb proxy, gdy reverse proxy wstrzykuje uwierzytelnianie dashboardu.';

  @override
  String get username_optional => 'Nazwa użytkownika (opcjonalnie)';

  @override
  String using(Object displayName) {
    return 'Używam $displayName…';
  }

  @override
  String get verbose_mode => 'Tryb szczegółowy';

  @override
  String get message_metadata => 'Szczegóły wiadomości';

  @override
  String get voice => 'Głos';

  @override
  String voice_setup_failed(Object error) {
    return 'Konfiguracja głosu nie powiodła się: $error';
  }

  @override
  String get waiting_for_your_input => 'Czeka na twoją odpowiedź';

  @override
  String get what_hermes_knows_how_to_do => 'Co potrafi Hermes';

  @override
  String get what_should_the_agent_do => 'Co ma zrobić agent?';

  @override
  String get whatsapp_messages => 'Wiadomości WhatsApp';

  @override
  String get which_project => 'Który projekt?';

  @override
  String get workspace => 'Workspace';

  @override
  String get wrap_lines => 'Zawijaj wiersze';

  @override
  String you_can_attach_up_to_items(Object maxRemoteAttachmentDrafts) {
    return 'Maksymalna liczba elementów: $maxRemoteAttachmentDrafts.';
  }

  @override
  String get your_answer => 'Twoja odpowiedź';

  @override
  String get e_g_dashboard => 'np. /dashboard';

  @override
  String get e_g_dashboard_proxy_path_before_api =>
      'np. /dashboard (ścieżka proxy przed /api/)';

  @override
  String get e_g_profile_peter => 'np. /profile/peter';

  @override
  String get e_g_sol => 'np. sol';

  @override
  String get e_g_0_9_or_every_2h => 'np. 0 9 * * * lub co 2h';

  @override
  String get e_g_daily_backup => 'np. Codzienna kopia zapasowa';

  @override
  String downloaded(Object filename) {
    return 'Pobrano $filename';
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
      '192.168.1.50, 100.x.y.z lub hermes-machine.tailnet.ts.net';

  @override
  String get example_profile_prefix_hint_full =>
      'np. /profile/peter (ścieżka proxy przed /api/ i /v1/)';

  @override
  String and_more(Object count) {
    return 'i $count więcej';
  }

  @override
  String chats_count(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count czatu',
      many: '$count czatów',
      few: '$count czaty',
      one: '$count czat',
    );
    return '$_temp0';
  }

  @override
  String on_this_device_only(Object chats) {
    return '$chats · tylko na tym urządzeniu';
  }

  @override
  String spaces_count(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count przestrzeni',
      many: '$count przestrzeni',
      few: '$count przestrzenie',
      one: '$count przestrzeń',
    );
    return '$_temp0';
  }

  @override
  String get no_new_projects_needed => 'nie trzeba tworzyć nowych projektów';

  @override
  String projects_to_create(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count projektu do utworzenia',
      many: '$count projektów do utworzenia',
      few: '$count projekty do utworzenia',
      one: '$count projekt do utworzenia',
    );
    return '$_temp0';
  }

  @override
  String chats_migrated_projects_created(
    Object createdProjects,
    Object linkedSessions,
  ) {
    return 'Zmigrowane czaty: $linkedSessions · Utworzone projekty: $createdProjects';
  }

  @override
  String chats_stayed_in_local_spaces(Object unlinkedSessions) {
    return 'Czaty pozostałe w lokalnych przestrzeniach: $unlinkedSessions. Możesz bezpiecznie ponowić próbę.';
  }

  @override
  String model_recommended(Object provider) {
    return '$provider • Zalecany: mały i tani';
  }

  @override
  String session_meta(Object count, Object model, Object time) {
    return '$count wiad. • $model • $time';
  }

  @override
  String model_scope_label(Object model, Object scope) {
    return '$model • $scope';
  }

  @override
  String get this_chat => 'ten czat';

  @override
  String get profile_default => 'domyślny profil';

  @override
  String minutes_ago(Object count) {
    return '$count min temu';
  }

  @override
  String hours_ago(Object count) {
    return '$count godz. temu';
  }

  @override
  String days_ago(Object count) {
    return '$count dni temu';
  }

  @override
  String get now_label => 'teraz';

  @override
  String get latest_label => 'Najnowsze';

  @override
  String new_count_indicator(Object count) {
    return 'Nowe: $count';
  }

  @override
  String new_messages(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count nowej wiadomości',
      many: '$count nowych wiadomości',
      few: '$count nowe wiadomości',
      one: '$count nowa wiadomość',
    );
    return '$_temp0';
  }

  @override
  String activity_failed_summary(Object failures, Object total) {
    return 'Niepowodzenia: $failures • Razem: $total';
  }

  @override
  String activity_completed_summary(Object count) {
    return 'Ukończone: $count';
  }

  @override
  String tool_start_observed(Object time) {
    return 'Zaobserwowano start $time (czas lokalny)';
  }

  @override
  String tool_last_observed(Object time) {
    return 'Ostatnio zaobserwowano $time (czas lokalny)';
  }

  @override
  String tool_result_recorded(Object time) {
    return 'Zapisano wynik $time (czas lokalny)';
  }

  @override
  String get tool_time_unavailable => 'Brak informacji o czasie';

  @override
  String get hermes_is_using_a_tool => 'Hermes używa narzędzia';

  @override
  String hermes_is_using_tools(Object count) {
    return 'Hermes używa narzędzi: $count';
  }

  @override
  String delegated_tasks_completed(Object count) {
    return 'Ukończone zadania delegowane: $count';
  }

  @override
  String delegated_tasks_active(Object count) {
    return 'Aktywne zadania delegowane: $count';
  }

  @override
  String branch_main(Object label) {
    return '$label · main';
  }

  @override
  String get you_heading => '## Ty';

  @override
  String get hermes_heading => '## Hermes';

  @override
  String get action_label => 'Akcja';

  @override
  String get destination_label => 'Cel';

  @override
  String get markdown_source => 'Źródło';

  @override
  String get preview_label => 'Podgląd';

  @override
  String get share_action_summarize => 'Podsumuj';

  @override
  String get share_action_explain => 'Wyjaśnij';

  @override
  String get share_action_research => 'Zbadaj';

  @override
  String get share_action_remember => 'Zapamiętaj';

  @override
  String get text_size_small => 'Mały';

  @override
  String get text_size_default => 'Domyślny';

  @override
  String get text_size_large => 'Duży';

  @override
  String get text_size_extra_large => 'Bardzo duży';

  @override
  String get text_size_use_system_description =>
      'Używaj dokładnie rozmiaru tekstu z ułatwień dostępu Androida.';

  @override
  String text_size_percent_description(Object percent) {
    return '$percent% rozmiaru tekstu Androida.';
  }

  @override
  String text_size_label_description(Object description, Object label) {
    return '$label – $description';
  }

  @override
  String files_skipped(Object count) {
    return 'Pominięto pliki ($count): limit, rozmiar, brak możliwości odczytu lub wrażliwa nazwa pliku.';
  }

  @override
  String model_scope_applied(Object effort, Object model) {
    return '$model • $effort – od teraz tylko w tym czacie.';
  }

  @override
  String get reasoning_minimal => 'Minimalny';

  @override
  String get reasoning_low => 'Niski';

  @override
  String get reasoning_medium => 'Średni';

  @override
  String get reasoning_high => 'Wysoki';

  @override
  String get reasoning_max => 'Maksymalny';

  @override
  String get reasoning_ultra => 'Ultra';

  @override
  String get status_running => 'Działa';

  @override
  String get status_failed => 'Niepowodzenie';

  @override
  String get status_done => 'Gotowe';

  @override
  String get status_idle => 'Bezczynny';

  @override
  String get upload_status_uploading => 'Przesyłanie';

  @override
  String get upload_status_uploaded => 'Przesłano';

  @override
  String attachment_count(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count załącznika',
      many: '$count załączników',
      few: '$count załączniki',
      one: '$count załącznik',
    );
    return '$_temp0';
  }

  @override
  String get action_create => 'utworzyć';

  @override
  String get action_rename => 'zmienić nazwę';

  @override
  String get action_archive => 'zarchiwizować';

  @override
  String get action_restore => 'przywrócić';

  @override
  String get action_delete => 'usunąć';

  @override
  String get migrate => 'Migruj';

  @override
  String assigned_chats(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count przypisanego czatu',
      many: '$count przypisanych czatów',
      few: '$count przypisane czaty',
      one: '$count przypisany czat',
    );
    return '$_temp0';
  }

  @override
  String get date_today => 'Dzisiaj';

  @override
  String get date_yesterday => 'Wczoraj';

  @override
  String get date_earlier => 'Wcześniej';

  @override
  String get nav_home => 'Główna';

  @override
  String get nav_more => 'Więcej';

  @override
  String get status_completed => 'Ukończone';

  @override
  String get filter_all => 'Wszystkie';

  @override
  String get filter_recent => 'Ostatnie';

  @override
  String connection_address_key(Object address, Object status) {
    return '$address  •  Klucz: $status';
  }

  @override
  String model_via_provider(Object model, Object provider) {
    return '$model  \nprzez `$provider`';
  }

  @override
  String get deny => 'Odmów';

  @override
  String get connect => 'Połącz';

  @override
  String get appearance => 'Wygląd';

  @override
  String get connection_section => 'Połączenie';

  @override
  String get about => 'O aplikacji';

  @override
  String version_label(Object version) {
    return 'Wersja $version';
  }

  @override
  String get matched => 'Dopasowany';

  @override
  String get search => 'Szukaj';

  @override
  String get on => 'Włączone';

  @override
  String get off => 'Wyłączone';

  @override
  String get reasoning_off => 'Wyłączone';

  @override
  String get hermes_response_ready => 'Odpowiedź Hermesa gotowa';

  @override
  String get admin_password_needed => 'Wymagane hasło administratora';

  @override
  String get hermes_needs_a_sudo_password_for_the_pending_terminal_command =>
      'Hermes potrzebuje hasła sudo do oczekującej komendy w terminalu.';

  @override
  String get sudo_password => 'Hasło sudo';

  @override
  String get secret_needed => 'Wymagany sekret';

  @override
  String get hermes_needs_a_secret_for_the_pending_skill =>
      'Hermes potrzebuje sekretu dla oczekującej umiejętności.';

  @override
  String get secret_value => 'Wartość sekretu';

  @override
  String get attached_file => 'Załączony plik';

  @override
  String get pin_chat => 'Przypnij czat';

  @override
  String get unpin_chat => 'Odepnij czat';

  @override
  String get pinned_chats => 'Przypięte';

  @override
  String could_not_update_chat_pin(Object error) {
    return 'Nie udało się zaktualizować przypięcia czatu: $error';
  }

  @override
  String get could_not_save_chat_spaces =>
      'Nie udało się zapisać przestrzeni czatu na tym urządzeniu';

  @override
  String get chat_density => 'Gęstość czatu';

  @override
  String chat_density_2(Object label) {
    return 'Gęstość czatu: $label';
  }

  @override
  String get chat_density_comfortable => 'Wygodna';

  @override
  String get chat_density_compact => 'Kompaktowa';

  @override
  String get chat_density_comfortable_description =>
      'Przestronne bąbelki z etykietą nadawcy nad każdą wiadomością.';

  @override
  String get chat_density_compact_description =>
      'Ciasniejsze bąbelki bez etykiet, dzięki czemu mieści się więcej wiadomości.';

  @override
  String chat_density_label_description(Object description, Object label) {
    return '$label – $description';
  }

  @override
  String
  get compact_removes_the_you_and_hermes_labels_and_trims_bubble_padding_spacing_and_side_margins =>
      'Tryb kompaktowy usuwa etykiety Ty i Hermes oraz zmniejsza odstępy w bąbelkach, między nimi i marginesy boczne.';

  @override
  String get client_certificate_mtls => 'Certyfikat klienta (mTLS)';

  @override
  String get tailnet_title => 'Wbudowany Tailscale';

  @override
  String get tailnet_subtitle =>
      'Przez węzeł działający w procesie kierowany jest tylko ten zapisany host i port Hermesa. Nie używa się VPN-a Androida.';

  @override
  String get tailnet_enable =>
      'Używaj wbudowanego Tailscale dla tego połączenia';

  @override
  String get tailnet_unavailable =>
      'Ta kompilacja nie obsługuje natywnego Tailscale. Połączenie pozostaje bez zmian.';

  @override
  String get tailnet_auth_key => 'Klucz uwierzytelniający Tailscale';

  @override
  String get tailnet_auth_key_hint =>
      'Wymagany przy pierwszej rejestracji; usuwany po powodzeniu';

  @override
  String get tailnet_auth_key_masked =>
      'Klucz uwierzytelniający zapisany bezpiecznie: ';

  @override
  String get tailnet_control_url =>
      'Adres URL serwera kontroli (opcjonalnie, dla Headscale)';

  @override
  String get tailnet_control_url_hint => 'https://headscale.example';

  @override
  String get tailnet_hostname => 'Nazwa hosta w tailnecie';

  @override
  String get tailnet_ephemeral => 'Węzeł efemeryczny';

  @override
  String get tailnet_ephemeral_hint =>
      'Usuń ten węzeł automatycznie po przejściu w tryb offline.';

  @override
  String get tailnet_status => 'Stan węzła';

  @override
  String get tailnet_retry => 'Ponów uruchomienie';

  @override
  String get tailnet_forget => 'Zapomnij węzeł';

  @override
  String get tailnet_forget_title => 'Zapomnieć ten węzeł Tailscale?';

  @override
  String get tailnet_forget_body =>
      'Ares wyloguje węzeł, zamknie jego proxy, wyłączy zgodę dla tego połączenia i usunie zapisany klucz uwierzytelniający. Po udanym wylogowaniu nie można przywrócić stanu węzła do ponownego użycia.';

  @override
  String get tailnet_forget_confirm => 'Zapomnij węzeł';

  @override
  String get tailnet_cancel => 'Anuluj';

  @override
  String get tailnet_acl_guidance =>
      'Użyj klucza uwierzytelniania z tagiem, wielokrotnego użytku, ograniczonego do tego urządzenia. ACL tailnetu musi zezwalać temu węzłowi na połączenie wyłącznie z hostem i portem Hermesa. Zewnętrzne adresy URL, logowanie w przeglądarce, WebRTC i radio nie są kierowane.';

  @override
  String get tailnet_validation =>
      'Sprawdź nazwę hosta, control URL i klucz uwierzytelniania tskey-. Control URL nie może zawierać danych logowania, zapytania ani fragmentu.';

  @override
  String get tailnet_save_first =>
      'Zapisz to połączenie przed skonfigurowaniem wbudowanego Tailscale.';

  @override
  String get tailnet_operation_failed =>
      'Nie udało się zmienić ustawień Tailscale. Nie włączono awaryjnego połączenia bezpośredniego.';

  @override
  String get tailnet_registration_failed =>
      'Tailscale nie zaakceptował tego telefonu. Klucz uwierzytelniający mógł zostać już użyty, wygasnąć lub zostać unieważniony. Utwórz nowy klucz w konsoli administracyjnej Tailscale i spróbuj ponownie.';

  @override
  String get client_certificate_mtls_description =>
      'Przedstaw certyfikat, gdy proxy HTTPS wymaga wzajemnego TLS.';

  @override
  String get client_certificate_https_only =>
      'Certyfikaty klienta są używane tylko dla połączeń HTTPS.';

  @override
  String get choose_certificate => 'Wybierz certyfikat';

  @override
  String get certificate_password => 'Hasło certyfikatu';

  @override
  String get this_certificate_is_password_protected =>
      'Ten certyfikat jest chroniony hasłem. Odszyfrowuje się w miarę wpisywania.';

  @override
  String get enter_the_certificate_password_to_finish_loading_it =>
      'Wpisz hasło certyfikatu, aby dokończyć wczytywanie wybranego certyfikatu.';

  @override
  String get client_certificate_required =>
      'Wczytaj certyfikat klienta lub wyłącz opcję certyfikatu klienta.';

  @override
  String client_certificate_loaded(String label) {
    return 'Wczytano: $label';
  }

  @override
  String get remove_certificate => 'Usuń certyfikat';

  @override
  String get certificate_import_failed =>
      'Nie udało się wczytać tego certyfikatu.';

  @override
  String get background_work => 'Praca w tle';

  @override
  String get keep_chats_active_in_background => 'Utrzymuj czaty aktywne w tle';

  @override
  String get background_work_description =>
      'Utrzymuj czaty rozpoczęte przez użytkownika połączone, gdy aplikacja działa w tle. Bezczynne połączenia mogą się rozłączyć. Zużywa więcej baterii i danych. Wyłączenie tej opcji nie zatrzymuje pracy na serwerze.';

  @override
  String get background_work_limits =>
      'Android może nadal wstrzymywać połączenia w trybie Doze lub zakończyć proces aplikacji. Powiadomienia po zakończeniu procesu wymagają osobnej konfiguracji push. Wymuszone zatrzymanie nie jest obsługiwane.';

  @override
  String get background_work_disclosure =>
      'Gdy ochrona w tle jest aktywna, wymagane powiadomienie usługi pozostaje widoczne, nawet jeśli opcjonalne powiadomienia czatów są wyłączone.';

  @override
  String get battery_optimisation_settings =>
      'Ustawienia optymalizacji baterii';

  @override
  String get battery_optimisation_description =>
      'Otwórz ustawienia Androida, aby sprawdzić ograniczenia baterii. Aplikacja nie prosi automatycznie o wyjątek, a zmiana ustawień nie gwarantuje dostarczania.';

  @override
  String get battery_settings_unavailable =>
      'Nie udało się otworzyć ustawień baterii na tym urządzeniu.';

  @override
  String get background_work_save_failed =>
      'Nie udało się zapisać ustawienia pracy w tle.';

  @override
  String get ongoing_chat_channel_name => 'Aktywne czaty';

  @override
  String get ongoing_chat_channel_description =>
      'Ciche aktualizacje stanu nierozwiązanych czatów rozpoczętych przez użytkownika';

  @override
  String get task_timeline => 'Oś czasu zadania';

  @override
  String get task_refresh_history => 'Odśwież historię zadania';

  @override
  String get task_live_preview => 'Podgląd na żywo ze zdarzeń nadrzędnych';

  @override
  String get task_preview_explanation =>
      'Tylko ostatni udostępniony podgląd; to nie jest zapisany wiersz transkrypcji.';

  @override
  String get task_preview => 'Podgląd';

  @override
  String get task_recorded_history => 'Zapisana historia zadania';

  @override
  String get task_loading_history => 'Ładowanie historii zadania…';

  @override
  String get task_empty_history =>
      'Brak zapisanych wiadomości. Zadanie mogło jeszcze nie zapisać historii; nie oznacza to, że nie wykonało żadnej pracy.';

  @override
  String get task_load_older => 'Wczytaj starsze';

  @override
  String get task_default_goal => 'Zadanie delegowane';

  @override
  String task_status(Object status) {
    return 'Status: $status';
  }

  @override
  String task_identity(Object id) {
    return 'Zadanie: $id';
  }

  @override
  String task_stored_session(Object id) {
    return 'Zapisana sesja: $id';
  }

  @override
  String task_delegation(Object id) {
    return 'Delegowanie: $id';
  }

  @override
  String get task_read_only_notice =>
      'Tylko do odczytu · zapisana historia może pojawić się po zapisaniu jej przez zadanie. Odśwież, aby sprawdzić ponownie.';

  @override
  String task_row_label(Object id, Object role) {
    return '$role · wiersz $id';
  }

  @override
  String get task_role_assistant => 'Asystent';

  @override
  String get task_role_user => 'Użytkownik';

  @override
  String get task_role_tool => 'Narzędzie';

  @override
  String task_tool_call(Object name) {
    return 'Wywołanie narzędzia · $name';
  }

  @override
  String task_tool_result(Object name) {
    return 'Wynik narzędzia · $name';
  }

  @override
  String task_call_details(Object arguments, Object id) {
    return 'ID wywołania: $id\nArgumenty\n$arguments';
  }

  @override
  String task_result_details(Object id, Object result) {
    return 'ID wywołania: $id\nWynik\n$result';
  }

  @override
  String get task_not_supplied => 'Nie podano';

  @override
  String get task_missing_arguments => 'Serwer nie zachował argumentów.';

  @override
  String get task_image_placeholder => '[obraz]';

  @override
  String get task_invalid_reference =>
      'Transkrypcja zadania niedostępna: nieprawidłowe odwołanie do zapisanej sesji.';

  @override
  String get task_auth_required =>
      'Transkrypcja zadania niedostępna: skonfiguruj uwierzytelnianie dashboardu dla tego gatewaya. Klucz serwera API nie może odczytać rozumowania zadania.';

  @override
  String get task_auth_rejected =>
      'Transkrypcja zadania niedostępna: uwierzytelnianie dashboardu zostało odrzucone. Sprawdź ustawienia dashboardu tego gatewaya.';

  @override
  String get task_incompatible_history =>
      'Transkrypcja zadania niedostępna: ten dashboard nie udostępnia zgodnej, ograniczonej surowej historii dla wybranego profilu.';

  @override
  String get task_identity_unproven =>
      'Transkrypcja zadania niedostępna: dashboard nie mógł potwierdzić dokładnej zapisanej sesji ani jej pochodzenia kompresji. Nie pokazano transkrypcji z innej sesji.';

  @override
  String get task_partial_compression =>
      'Częściowa historia: zadanie było kontynuowane po kompresji, ale ten gateway nie udostępnił nowszego, weryfikowalnego odwołania. Ostatecznej odpowiedzi może brakować. Automatyczne odświeżanie jest wstrzymane; użyj Odśwież, aby spróbować ponownie.';

  @override
  String get task_partial_ancestors =>
      'Częściowa historia: ten gateway pomija przodków kompresji tego zadania. Wcześniejsze segmenty zadania mogą brakować. Znane wiersze są zachowane; użyj Odśwież, aby spróbować ponownie.';

  @override
  String get task_missing_reference =>
      'Transkrypcja zadania niedostępna: ten serwer nie zachował odwołania do sesji.';

  @override
  String get task_missing_row_identity =>
      'Transkrypcja zadania niedostępna: ten serwer nie podał trwałych identyfikatorów wierszy wiadomości.';

  @override
  String get task_history_not_ready =>
      'Historia zadania nie jest jeszcze dostępna (HTTP 404). Zadanie mogło nie zapisać historii lub ten dashboard nie obsługuje historii zadań. Spróbuj ponownie, aby sprawdzić.';

  @override
  String get task_refresh_failed =>
      'Nie udało się odświeżyć historii zadania. Sprawdź połączenie i spróbuj ponownie.';

  @override
  String get task_status_interrupted => 'Przerwane';

  @override
  String get task_status_cancelled => 'Anulowane';

  @override
  String get task_status_requested => 'Zgłoszone';

  @override
  String get task_status_thinking => 'Myśli';

  @override
  String get task_status_tool => 'Korzysta z narzędzia';

  @override
  String get task_status_pending => 'Oczekuje';

  @override
  String get task_status_dispatched => 'Wysłane';

  @override
  String task_status_unknown(Object status) {
    return 'Nieznany status: $status';
  }

  @override
  String task_tasks_finished(Object count) {
    return 'Ukończone zadania delegowane: $count';
  }

  @override
  String get activity_status_unconfirmed => 'Status niepotwierdzony';

  @override
  String get activity_recently_updated => 'Niedawno zaktualizowano';

  @override
  String get activity_reconnecting =>
      'Ponowne łączenie – sprawdzanie statusu tury';

  @override
  String get activity_outcome_unknown =>
      'Nie udało się potwierdzić wyniku tury. Otwórz czat, aby sprawdzić.';

  @override
  String get activity_chat_updated_detail =>
      'Aktywność czatu zapisana przez gatewaya; bieżący status tury jest niedostępny.';

  @override
  String get activity_updated => 'Zaktualizowano';

  @override
  String get activity_empty_title => 'Brak ostatniej aktywności';

  @override
  String get activity_empty_detail =>
      'Tutaj pojawiają się tury rozpoczęte w tej aplikacji oraz czaty gatewaya zaktualizowane w ciągu ostatnich 7 dni.';

  @override
  String get activity_read_error =>
      'Nie udało się odczytać rekordów tur ani czatów gatewaya. Sprawdź połączenie i spróbuj ponownie.';

  @override
  String get activity_chat_unavailable =>
      'Ten czat nie jest już dostępny lub nie udało się połączyć z gatewayem.';

  @override
  String get activity_partial_title => 'Aktywność wczytana częściowo';

  @override
  String get activity_partial_detail =>
      'Wyświetlany jest ograniczony zakres aktywności gatewaya. Może istnieć więcej czatów; pociągnij, aby odświeżyć.';

  @override
  String get provider_usage => 'Zarejestrowane zużycie';

  @override
  String get provider_usage_notice =>
      'Zużycie Hermesa z ostatnich 30 dni – nie środki na koncie ani ceny modeli. Dane uwierzytelniające providerów skonfiguruj na serwerze Hermesa; ta aplikacja nie przechowuje kluczy API providerów.';

  @override
  String get provider_usage_failed =>
      'Nie udało się wczytać zarejestrowanego zużycia.';

  @override
  String get provider_usage_empty =>
      'Brak zarejestrowanego zużycia dla tego providera.';

  @override
  String provider_usage_counts(String sessions, String input, String output) {
    return 'Sesje: $sessions · Wejście: $input · Wyjście: $output';
  }

  @override
  String provider_usage_costs(String estimated, String actual) {
    return 'Szacowane: $estimated · Zgłoszone: $actual';
  }

  @override
  String get provider_quota_codex => 'Subskrypcja OpenAI Codex';

  @override
  String get provider_quota_claude => 'Subskrypcja Claude';

  @override
  String get provider_quota_openai_api => 'Zarejestrowane zużycie OpenAI API';

  @override
  String get provider_quota_notice =>
      'Okna subskrypcji zgłaszane przez providera, niezależne od zarejestrowanego zużycia Hermesa i rozliczeń API. Konta są pokazywane osobno; limity modeli nie oznaczają, że całe konto zostało wyczerpane.';

  @override
  String get provider_quota_windows_notice =>
      'Subskrypcje Codex i Claude korzystają z limitów sesji pięciogodzinnej i tygodniowej. Pokazywane są tylko okna zgłaszane przez providera; brakujące limity i czasy resetu pozostają niedostępne. Limity tygodniowe mogą dotyczyć konta lub konkretnych modeli.';

  @override
  String get provider_quota_five_hour_session => 'Sesja 5-godzinna';

  @override
  String get provider_quota_unavailable =>
      'Limit subskrypcji jest niedostępny.';

  @override
  String get provider_quota_failed =>
      'Nie udało się odświeżyć limitu subskrypcji. Zachowane wartości pochodzą z poprzedniego odczytu.';

  @override
  String get provider_quota_account => 'Konto';

  @override
  String get provider_quota_unknown => 'nieznany';

  @override
  String provider_quota_state(String state) {
    return 'Stan konta: $state';
  }

  @override
  String provider_quota_scope(String scope) {
    return 'Zakres: $scope';
  }

  @override
  String provider_quota_percent(String used, String remaining) {
    return 'Wykorzystano $used% · pozostało $remaining%';
  }

  @override
  String provider_quota_reset(String reset) {
    return 'Reset: $reset';
  }

  @override
  String get provider_quota_reset_unknown => 'Czas resetu niedostępny.';

  @override
  String get auxiliary_models => 'Modele pomocnicze';

  @override
  String get auxiliary_notice =>
      'Wybierz modele dla poszczególnych zadań. Niestandardowe punkty końcowe trzeba skonfigurować na serwerze. Auto stosuje zasady dziedziczenia zadania.';

  @override
  String get auxiliary_inherit => 'Auto (dziedzicz)';

  @override
  String get auxiliary_unavailable => 'Ustawienia pomocnicze są niedostępne.';

  @override
  String get provider_oauth_title => 'Logowanie do providera';

  @override
  String get provider_oauth_more_subtitle =>
      'Zarządzaj logowaniem do providerów na swoim hoście Hermesa';

  @override
  String get provider_oauth_settings_subtitle =>
      'Zaloguj się na hoście Hermesa; tokeny providera pozostają poza tym urządzeniem';

  @override
  String get provider_oauth_intro =>
      'Zaloguj się u swojego providera w zewnętrznej przeglądarce. Tokeny są przechowywane tylko na hoście Hermesa, nie na tym urządzeniu. Zalogowanie się nie wybiera modelu czatu w tej aplikacji.';

  @override
  String provider_oauth_browser_instruction(String provider) {
    return 'Zautoryzuj $provider w przeglądarce. Jeśli Ares nie otworzy się ponownie automatycznie, skopiuj pełny adres URL przekierowania lub kod autoryzacji i wklej go poniżej.';
  }

  @override
  String get provider_oauth_anthropic_instruction =>
      'Po autoryzacji skopiuj pełny kod pokazany przez Anthropic, wraz z # i całym tekstem po nim, i wklej go poniżej.';

  @override
  String get provider_oauth_paste_label =>
      'Adres URL przekierowania lub kod autoryzacji';

  @override
  String get provider_oauth_submit_code => 'Dokończ logowanie';

  @override
  String get provider_oauth_connected => 'Połączono. Lista modeli odświeżona.';

  @override
  String get provider_oauth_model_refresh_failed =>
      'Połączono, ale nie udało się odświeżyć listy modeli. Spróbuj ponownie.';

  @override
  String get provider_oauth_code_required =>
      'Najpierw wklej adres URL przekierowania lub kod autoryzacji.';

  @override
  String get provider_oauth_done => 'Gotowe';

  @override
  String provider_oauth_computer_required(String command) {
    return 'Ten provider wymaga swojego CLI na komputerze: $command';
  }

  @override
  String get provider_oauth_qwen_discontinued =>
      'Logowanie OAuth przez starsze CLI Qwen zostało wycofane. Na tym telefonie dodaj klucz API Qwen w sekcji Providerzy w chmurze → Klucze API, a następnie wybierz model Qwen.';

  @override
  String provider_oauth_qwen_discontinued_desktop(String device) {
    return 'Logowanie OAuth przez starsze CLI Qwen zostało wycofane. Na tym urządzeniu ($device) dodaj klucz API Qwen w sekcji Providerzy w chmurze → Klucze API, a następnie wybierz model Qwen.';
  }

  @override
  String get provider_oauth_claude_code_required =>
      'Ta karta wymaga CLI Claude Code na komputerze. Uruchom tam claude setup-token, aby utworzyć dane logowania. Do logowania w przeglądarce telefonu użyj zamiast tego opcji Konto Anthropic.';

  @override
  String get provider_oauth_defaults_notice =>
      'Niektóre przepływy hosta, w tym zastąpienie konta w darmowym planie Nous, mogą zaktualizować ustawienia domyślne hosta. Po zalogowaniu sprawdź ustawienia hosta.';

  @override
  String get provider_oauth_transport_init_failed =>
      'Nie udało się zainicjować wybranego bezpiecznego transportu dashboardu. Sprawdź jego tożsamość TLS i ustawienia połączenia.';

  @override
  String get provider_oauth_https_required =>
      'Logowanie do providera wymaga połączenia HTTPS z dashboardem Hermesa.';

  @override
  String get provider_oauth_auth_required =>
      'Przed zalogowaniem skonfiguruj uwierzytelnianie hasłem dashboardu lub zaufane proxy.';

  @override
  String get provider_oauth_catalog_failed =>
      'Logowanie do providera jest niedostępne na tym hoście. Sprawdź uwierzytelnianie dashboardu i zaktualizuj hosta, jeśli nie obsługuje OAuth providerów.';

  @override
  String get provider_oauth_expired => 'Logowanie wygasło. Zacznij ponownie.';

  @override
  String get provider_oauth_start_failed =>
      'Nie udało się rozpocząć bezpiecznego logowania do providera. Spróbuj ponownie.';

  @override
  String get provider_oauth_denied =>
      'Logowanie zostało odrzucone. Zacznij ponownie.';

  @override
  String get provider_oauth_cancelled => 'Logowanie anulowane.';

  @override
  String get provider_oauth_host_failed =>
      'Host nie mógł dokończyć logowania. Zacznij ponownie.';

  @override
  String get provider_oauth_poll_failed =>
      'Nie udało się sprawdzić statusu logowania. Zacznij ponownie.';

  @override
  String provider_oauth_cancellation_unconfirmed(String message) {
    return '$message Nie udało się potwierdzić anulowania; sesja hosta może trwać do wygaśnięcia.';
  }

  @override
  String get provider_oauth_browser_failed =>
      'Nie udało się otworzyć zewnętrznej przeglądarki. Spróbuj ponownie lub anuluj logowanie.';

  @override
  String get provider_oauth_retry => 'Spróbuj ponownie';

  @override
  String provider_oauth_complete(String provider) {
    return 'Dokończ logowanie do $provider';
  }

  @override
  String get provider_oauth_code_instruction =>
      'Wpisz ten tymczasowy kod na stronie providera:';

  @override
  String get provider_oauth_waiting =>
      'Oczekiwanie na zatwierdzenie. Ta sesja wygaśnie automatycznie.';

  @override
  String get provider_oauth_open_browser => 'Otwórz providera w przeglądarce';

  @override
  String get provider_oauth_cancel => 'Anuluj logowanie';

  @override
  String get provider_oauth_signed_out => 'Nie zalogowano na hoście';

  @override
  String get provider_oauth_sign_in_again => 'Zaloguj się ponownie';

  @override
  String get provider_oauth_sign_in => 'Zaloguj się';

  @override
  String get provider_oauth_cli_required =>
      'Zaloguj się za pomocą CLI providera na hoście Hermesa. Ten host nie oferuje logowania w aplikacji dla tego providera.';

  @override
  String get provider_oauth_checking_account =>
      'Otrzymano zatwierdzenie. Sprawdzanie konta hosta…';

  @override
  String get provider_oauth_verification_unavailable =>
      'Otrzymano zatwierdzenie; weryfikacja konta jest niedostępna. Otwórz Zużycie, aby odświeżyć zużycie konta.';

  @override
  String provider_oauth_verified_account(String email) {
    return 'Zalogowano na hoście Hermesa jako $email. Otwórz Zużycie, aby odświeżyć zużycie konta.';
  }

  @override
  String get provider_oauth_credentials_unverified =>
      'Host zgłasza dostępne dane logowania; tożsamość konta niezweryfikowana.';

  @override
  String get provider_oauth_account_status_unknown =>
      'Status konta na hoście niedostępny.';

  @override
  String get app_language => 'Język aplikacji';

  @override
  String get app_language_system => 'Jak w telefonie';

  @override
  String get auto_archives_after_72_hours =>
      'Automatyczna archiwizacja po 72 godzinach';

  @override
  String get automation => 'Automatyzacja';

  @override
  String get voice_recording_start => 'Nagraj wiadomość głosową';

  @override
  String get voice_recording_pause => 'Wstrzymaj nagrywanie';

  @override
  String get voice_recording_preview => 'Odtwórz nagranie';

  @override
  String get voice_recording_resume => 'Kontynuuj nagrywanie';

  @override
  String get voice_recording_send => 'Wyślij wiadomość głosową';

  @override
  String get voice_recording_discard => 'Odrzuć nagranie';

  @override
  String get voice_recording_processing =>
      'Przygotowywanie wiadomości głosowej…';

  @override
  String voice_recording_elapsed(String time) {
    return 'Nagrywanie $time';
  }

  @override
  String voice_recording_draft(String time) {
    return 'Wiadomość głosowa $time';
  }

  @override
  String get voice_recording_permission =>
      'Zezwól na dostęp do mikrofonu, aby nagrać wiadomość głosową.';

  @override
  String get voice_recording_limit =>
      'To nagranie osiągnęło limit dziesięciu minut.';

  @override
  String get voice_recording_empty =>
      'Nie nagrano żadnego dźwięku. Spróbuj ponownie.';

  @override
  String get voice_recording_failed =>
      'Nie udało się przetworzyć nagrania. Zachowano wszystkie zapisane fragmenty.';

  @override
  String get voice_recording_unconfirmed =>
      'Nie potwierdzono dostarczenia. Nagranie zostało zapisane. Sprawdź czat, zanim spróbujesz ponownie.';

  @override
  String get voice_recording_submit_failed =>
      'Nie udało się wysłać wiadomości głosowej. Nagranie zostało zapisane. Sprawdź połączenie, dostęp do dashboardu i ustawienia transkrypcji na serwerze.';

  @override
  String get voice_recording_pause_playback => 'Wstrzymaj odtwarzanie';

  @override
  String get projects_root_title => 'Folder projektów na serwerze';

  @override
  String get projects_root_more_subtitle =>
      'Gdzie powstają nowe foldery projektów po stronie serwera';

  @override
  String get projects_root_description =>
      'Projekty utworzone na tym telefonie mają tu swój folder. Wskaż folder, którego używa sam Hermes, aby telefon i serwer miały te same projekty.';

  @override
  String projects_root_description_desktop(String device) {
    return 'Projekty utworzone na tym urządzeniu ($device) mają tu swój folder. Wskaż folder, którego używa sam Hermes, aby to urządzenie ($device) i serwer miały te same projekty.';
  }

  @override
  String get projects_root_label => 'Ścieżka główna projektów';

  @override
  String projects_root_default_hint(String path) {
    return 'Domyślna ścieżka serwera: $path';
  }

  @override
  String get projects_root_locked_title => 'Ustawione przez serwer';

  @override
  String get projects_root_locked_explanation =>
      'Ten serwer ogranicza dostęp do plików do jednego katalogu głównego, więc folderu projektów nie można zmienić z aplikacji.';

  @override
  String get projects_root_saved => 'Folder projektów zapisany.';

  @override
  String get projects_root_reset => 'Użyj domyślnej ścieżki serwera';

  @override
  String get projects_root_invalid_empty => 'Wpisz ścieżkę folderu.';

  @override
  String get projects_root_invalid_absolute =>
      'Wpisz ścieżkę bezwzględną rozpoczynającą się od ukośnika.';

  @override
  String get projects_root_invalid_segments =>
      'Usuń ze ścieżki segmenty z kropkami i znaki sterujące.';

  @override
  String get projects_root_unsupported =>
      'Nieobsługiwane na tym połączeniu. Do odczytania lub zmiany folderu projektów na serwerze wymagane jest połączenie Desktop Gateway z dostępem do dashboardu.';

  @override
  String get projects_root_unavailable =>
      'Nie udało się odczytać folderu projektów na serwerze. Sprawdź połączenie z dashboardem, a potem spróbuj ponownie.';

  @override
  String get adopt_folder_action => 'Dodaj istniejący folder';

  @override
  String adopt_folder_description(String root) {
    return 'Foldery w $root, które nie są jeszcze zarejestrowane jako projekt.';
  }

  @override
  String adopt_folder_registered(String name) {
    return 'Już jest projektem: $name';
  }

  @override
  String get adopt_folder_none =>
      'Każdy folder w tej ścieżce jest już projektem.';

  @override
  String get adopt_folder_unsupported =>
      'To połączenie nie może wyświetlić folderów serwera. Wpisz zamiast tego bezwzględną ścieżkę istniejącego folderu.';

  @override
  String adopt_folder_failed(String error) {
    return 'Nie udało się wyświetlić folderów serwera: $error';
  }

  @override
  String get adopt_folder_manual_label => 'Ścieżka istniejącego folderu';

  @override
  String get adopt_folder_name_label => 'Nazwa projektu';

  @override
  String get adopt_folder_add => 'Dodaj jako projekt';

  @override
  String adopt_folder_added(String name, String path) {
    return '$name używa teraz $path';
  }

  @override
  String adopt_folder_error(String error) {
    return 'Nie udało się dodać folderu: $error';
  }

  @override
  String adopt_folder_folderless(String name) {
    return 'Utworzono $name, ale nie podłączono folderu. Podłącz go z poziomu Hermesa na serwerze.';
  }

  @override
  String get slash_commands => 'Polecenia ukośnika';

  @override
  String get slash_commands_loading => 'Ładowanie poleceń…';

  @override
  String get slash_commands_empty => 'Brak pasujących poleceń';

  @override
  String slash_command_info_alias(String alias, String command) {
    return '$alias to alias polecenia $command';
  }

  @override
  String get slash_command_info_no_description => 'Brak opisu.';

  @override
  String get slash_command_info_arguments_options =>
      'Przyjmuje jedną opcję ze stałej listy.';

  @override
  String get slash_command_info_arguments_text =>
      'Przyjmuje tekst po poleceniu.';

  @override
  String get slash_command_info_arguments_mixed =>
      'Przyjmuje opcję lub tekst po poleceniu.';

  @override
  String get slash_command_output => 'Dane wyjściowe polecenia';

  @override
  String get slash_command_no_output =>
      'Polecenie zakończyło się bez danych wyjściowych.';

  @override
  String get slash_command_delivery_unknown =>
      'Polecenie zostało wysłane, ale jego odpowiedź nigdy nie dotarła. Może nadal działać na gatewayu, więc zachowano twój szkic. Sprawdź gateway przed ponowną próbą.';

  @override
  String get slash_command_failed => 'Nie udało się uruchomić polecenia.';

  @override
  String get slash_command_unsupported =>
      'To polecenie nie jest dostępne na tym serwerze.';

  @override
  String get slash_sessions_inline =>
      'Otwórz listę sesji, aby wybrać czat. Zachowano twój szkic.';

  @override
  String get composer_snippets => 'Fragmenty promptów';

  @override
  String get composer_snippets_description =>
      'Wybierz prompt startowy, aby wstawić go do pola wiadomości.';

  @override
  String get composer_snippet_review => 'Przegląd kodu';

  @override
  String get composer_snippet_review_body =>
      'Sprawdź bieżącą zmianę pod kątem regresji, pominiętych przypadków brzegowych i brakujących testów.';

  @override
  String get composer_snippet_review_text =>
      'Przejrzyj to pod kątem błędów, regresji i brakujących testów.';

  @override
  String get composer_snippet_plan => 'Plan implementacji';

  @override
  String get composer_snippet_plan_body =>
      'Nakreśl podejście przed dotknięciem kodu, aby diff pozostał skupiony.';

  @override
  String get composer_snippet_plan_text =>
      'Przygotuj zwięzły plan implementacji przed zmianą kodu.';

  @override
  String get composer_snippet_explain => 'Wyjaśnij to';

  @override
  String get composer_snippet_explain_body =>
      'Przejdź przez działanie wybranego kodu i wskaż kluczowe pliki.';

  @override
  String get composer_snippet_explain_text =>
      'Wyjaśnij, jak to działa, i wskaż mi kluczowe pliki.';

  @override
  String get composer_status => 'Status';

  @override
  String get composer_status_context => 'Kontekst';

  @override
  String get composer_status_cache => 'Trafienie pamięci podręcznej';

  @override
  String get composer_status_throughput => 'Tokeny wyjściowe/s';

  @override
  String get composer_status_running => 'Działa';

  @override
  String get composer_status_session => 'Sesja';

  @override
  String get composer_status_not_reported => 'Nie zgłoszono';

  @override
  String get composer_status_empty => 'Nie zgłoszono podziału kontekstu.';

  @override
  String get composer_status_loading => 'Ładowanie podziału kontekstu';

  @override
  String get composer_status_reset => 'Resetuj pasek statusu';

  @override
  String get composer_resume_title => 'Wznów czat';

  @override
  String get composer_resume_search => 'Szukaj po tytułach i identyfikatorach';

  @override
  String get composer_resume_empty => 'Brak pasujących czatów.';

  @override
  String get composer_resume_unavailable =>
      'To okno nie ma listy czatów do przeszukania.';

  @override
  String get composer_failure_retry => 'Spróbuj ponownie';

  @override
  String composer_failure_retry_at(String time) {
    return 'Ponów o $time';
  }

  @override
  String get composer_failure_compress => 'Kompresuj';

  @override
  String get composer_failure_switch_model => 'Zmień model';

  @override
  String composer_failure_switch_to(String model) {
    return 'Przełącz na $model';
  }

  @override
  String get composer_failure_new_chat => 'Nowy czat';

  @override
  String get composer_failure_edit => 'Edytuj wiadomość';

  @override
  String get composer_failure_details => 'Szczegóły';

  @override
  String get composer_failure_hide_details => 'Ukryj szczegóły';

  @override
  String get composer_failure_copy => 'Kopiuj diagnostykę';

  @override
  String get composer_failure_account =>
      'Drugie rozwiązanie jest na koncie gatewaya. Ten czat nie może tego zrobić.';

  @override
  String get composer_failure_account_only =>
      'To trzeba naprawić na koncie gatewaya. Ten czat nie może tego zrobić.';

  @override
  String get composer_failure_confirm_compress =>
      'Skompresować ten czat? Gateway skróci zapis rozmowy.';

  @override
  String composer_failure_confirm_model(String model) {
    return 'Przełączyć ten czat na $model?';
  }

  @override
  String get composer_drop_attach => 'Upuść, aby dołączyć';

  @override
  String get composer_drop_folder_unsupported =>
      'Nie można dołączać folderów. Upuść pliki.';

  @override
  String get composer_drop_reference => 'Upuść, aby dodać odwołanie';

  @override
  String get composer_reference_copy => 'Kopiuj odwołanie';

  @override
  String get composer_reference_remove => 'Usuń odwołanie';

  @override
  String get composer_btw_usage =>
      'Użycie: /btw <pytanie> – odpowiedź na podstawie migawki tej rozmowy, bez przerywania jej.';

  @override
  String get composer_background_usage =>
      'Użycie: /background <prompt> – zadanie działa osobno, a wynik wraca tutaj.';

  @override
  String get composer_handoff_usage =>
      'Użycie: /handoff <platform> – przenieś ten czat na tę platformę komunikatora.';

  @override
  String get composer_command_needs_session =>
      'Ta komenda wymaga otwartego czatu.';

  @override
  String get composer_retry_not_found =>
      'Tej tury nie ma w zapisanej historii, więc „Spróbuj ponownie” nie może jej zastąpić. Nic nie zostało wysłane ponownie. Edytuj wiadomość i wyślij ją jeszcze raz.';

  @override
  String get composer_retry_unavailable =>
      'Na tym połączeniu „Spróbuj ponownie” nie może zastąpić tury, więc nic nie zostało wysłane ponownie. Edytuj wiadomość i wyślij ją jeszcze raz.';

  @override
  String get composer_failure_switch_no_retry =>
      'Przełączenie zmienia tylko model: to połączenie nie może ponownie uruchomić nieudanej tury. Wyślij ją ponownie po przełączeniu.';

  @override
  String get composer_command_needs_gateway_session =>
      'Ten czat nie ma jeszcze sesji gatewaya. Najpierw wyślij wiadomość, potem uruchom komendę ponownie.';

  @override
  String get composer_side_question =>
      'btw – odpowiadam na podstawie migawki rozmowy';

  @override
  String composer_side_question_id(String id) {
    return 'btw $id – odpowiadam na podstawie migawki rozmowy';
  }

  @override
  String get composer_background_started =>
      'Zadanie w tle uruchomione. Możesz dalej rozmawiać. Wynik pojawi się tutaj.';

  @override
  String composer_background_started_id(String id) {
    return 'Zadanie w tle $id uruchomione. Możesz dalej rozmawiać. Wynik pojawi się tutaj.';
  }

  @override
  String composer_handoff_requested(String platform) {
    return 'Poproszono o przekazanie czatu do $platform.';
  }

  @override
  String composer_handoff_done(String platform) {
    return 'Przekazano ten czat do $platform.';
  }

  @override
  String get composer_handoff_failed => 'Przekazanie nie powiodło się.';

  @override
  String get composer_handoff_timeout =>
      'Przekazanie nie zakończyło się. Może nadal trwać na gatewayu.';

  @override
  String get composer_compress_done => 'Skompresowano ten czat.';

  @override
  String get composer_file_missing => 'Tego pliku nie ma na tym urządzeniu.';

  @override
  String get composer_attach_busy =>
      'Załączniki będzie można dodać, gdy ta odpowiedź się zakończy.';

  @override
  String get nextgen_toggle => 'Interfejs NextGen';

  @override
  String get nextgen_toggle_subtitle =>
      'Nowy wygląd z jednym logowaniem, czatami na żywo i wykrywaniem sieci. Twoje gatewaye i czaty są współdzielone z tym interfejsem.';

  @override
  String get nextgen_single_login => 'Zaloguj się jednym loginem';

  @override
  String get nextgen_single_login_subtitle =>
      'Dodaj gateway, podając tylko adres jego dashboardu i jedno logowanie.';

  @override
  String get ng_allow_this_command => 'Zezwolić na tę komendę?';

  @override
  String ng_hermes_wants_to_run_this_with(Object tool) {
    return 'Hermes chce to uruchomić za pomocą $tool.';
  }

  @override
  String get ng_hermes_wants_to_run_this => 'Hermes chce to uruchomić.';

  @override
  String get ng_hermes_has_a_question => 'Hermes ma pytanie';

  @override
  String get ng_hermes_has_questions => 'Hermes ma pytania';

  @override
  String get ng_password_for_sudo => 'Hasło do sudo';

  @override
  String get ng_hermes_needs_your_sudo_password_to =>
      'Hermes potrzebuje twojego hasła sudo, aby uruchomić tę komendę.';

  @override
  String get ng_a_secret_value => 'Wartość poufna';

  @override
  String ng_value_for(Object variable) {
    return 'Wartość dla $variable';
  }

  @override
  String get ng_your_password_manager => 'twój menedżer haseł';

  @override
  String ng_unlock(Object name) {
    return 'Odblokuj $name';
  }

  @override
  String ng_hermes_needs_unlocked_to_sign_in(Object name) {
    return 'Hermes potrzebuje odblokowanego $name, aby zalogować się za ciebie.';
  }

  @override
  String get ng_sign_in_code => 'Kod logowania';

  @override
  String get ng_enter_the_sign_in_code => 'Wpisz kod logowania.';

  @override
  String ng_enter_the_sign_in_code_for(Object site) {
    return 'Wpisz kod logowania dla $site.';
  }

  @override
  String get ng_save_a_login => 'Zapisać dane logowania?';

  @override
  String ng_save_your_login(Object site) {
    return 'Zapisać twoje dane logowania do $site?';
  }

  @override
  String ng_couldn_t_load_this_chat(Object error) {
    return 'Nie udało się wczytać tego czatu: $error';
  }

  @override
  String ng_live_updates_are_unavailable(Object error) {
    return 'Aktualizacje na żywo są niedostępne: $error';
  }

  @override
  String ng_preparing(Object name) {
    return 'przygotowywanie $name…';
  }

  @override
  String get ng_the_turn_failed => 'Tura nie powiodła się.';

  @override
  String get ng_turn_changed =>
      'ta tura już się zakończyła albo zaczęła się nowsza';

  @override
  String get ng_steer_rejected => 'bieżąca tura tego nie przyjęła';

  @override
  String get ng_turn_not_known_yet =>
      'bieżąca tura nie jest jeszcze znana; spróbuj ponownie za chwilę';

  @override
  String ng_couldn_t_stop(Object error) {
    return 'Nie udało się zatrzymać: $error';
  }

  @override
  String get ng_server_access => 'Dostęp do serwera';

  @override
  String get ng_sign_in => 'Logowanie';

  @override
  String get ng_live_connection => 'Połączenie na żywo';

  @override
  String get ng_check_that_tailscale_is_on_on =>
      'Sprawdź, czy Tailscale jest włączony na tym telefonie i na serwerze.';

  @override
  String ng_check_that_tailscale_is_on_on_desktop(String device) {
    return 'Sprawdź, czy Tailscale jest włączony na tym urządzeniu ($device) i na serwerze.';
  }

  @override
  String get ng_check_the_address_and_that_the =>
      'Sprawdź adres i to, czy proxy przekazuje ruch do dashboardu.';

  @override
  String get ng_use_the_same_network_as_the =>
      'Użyj tej samej sieci co serwer i uruchom dashboard z opcją --host 0.0.0.0, aby inne urządzenia mogły się z nim połączyć.';

  @override
  String get ng_check_the_address_vpn_or_tailscale =>
      'Sprawdź adres, VPN lub połączenie Tailscale.';

  @override
  String get ng_misc_tailnet_not_running =>
      'Wbudowany Tailscale nie działa dla tego połączenia, więc Ares nie próbował zwykłej sieci. Uruchom go ponownie w Ustawienia → Połączenia.';

  @override
  String get ng_not_checked_yet => 'Jeszcze nie sprawdzono.';

  @override
  String get ng_checking => 'Sprawdzanie…';

  @override
  String ng_hermes_answers_at(Object version, Object address) {
    return 'Hermes $version odpowiada pod adresem $address.';
  }

  @override
  String get ng_something_answered_but_not_a_hermes =>
      'Coś odpowiedziało, ale to nie dashboard Hermesa.';

  @override
  String ng_something_answered_http_but_not_a(Object status) {
    return 'Coś odpowiedziało (HTTP $status), ale to nie dashboard Hermesa.';
  }

  @override
  String get ng_use_the_dashboard_s_address_and =>
      'Użyj adresu i portu dashboardu (domyślnie 9119), a nie serwera API.';

  @override
  String get ng_cloudflare_access_turned_the_service_token =>
      'Cloudflare Access odrzucił token usługi.';

  @override
  String get ng_cloudflare_access_is_in_front_of =>
      'Przed tym adresem stoi Cloudflare Access.';

  @override
  String get ng_check_the_service_token_and_its =>
      'Sprawdź token usługi i jego zasady Service Auth.';

  @override
  String get ng_add_a_cloudflare_access_service_token =>
      'Dodaj token usługi Cloudflare Access dla tego adresu.';

  @override
  String get ng_the_server_asks_for_a_client =>
      'Serwer prosi o certyfikat klienta.';

  @override
  String get ng_pick_the_client_certificate_for_this =>
      'Wybierz certyfikat klienta dla tego gatewaya, a potem przetestuj ponownie.';

  @override
  String get ng_needs_server_access_first =>
      'Najpierw potrzebny jest dostęp do serwera.';

  @override
  String get ng_needs_a_sign_in_first => 'Najpierw trzeba się zalogować.';

  @override
  String ng_signed_in_as(Object name) {
    return 'Zalogowano jako $name.';
  }

  @override
  String get ng_this_dashboard_doesn_t_need_a =>
      'Ten dashboard nie wymaga logowania.';

  @override
  String get ng_the_saved_sign_in_has_expired => 'Zapisane logowanie wygasło.';

  @override
  String get ng_sign_in_again => 'Zaloguj się ponownie.';

  @override
  String get ng_too_many_sign_in_attempts => 'Zbyt wiele prób logowania.';

  @override
  String get ng_wait_a_minute_then_check_again =>
      'Odczekaj minutę i sprawdź ponownie.';

  @override
  String ng_the_gateway_answered(Object message) {
    return 'Gateway odpowiedział: $message.';
  }

  @override
  String get ng_sign_in_again_or_update_hermes =>
      'Zaloguj się ponownie lub zaktualizuj Hermesa.';

  @override
  String ng_couldn_t_check_the_sign_in(Object error) {
    return 'Nie udało się sprawdzić logowania: $error';
  }

  @override
  String ng_the_gateway_wouldn_t_issue_a(Object message) {
    return 'Gateway nie chciał wydać biletu czatu ($message).';
  }

  @override
  String get ng_the_chat_connection_opened_and_the =>
      'Połączenie czatu się otworzyło, a gateway zgłosił gotowość.';

  @override
  String get ng_the_gateway_never_said_it_was =>
      'Gateway nigdy nie zgłosił gotowości.';

  @override
  String get ng_check_that_the_agent_is_running =>
      'Sprawdź, czy agent działa na serwerze.';

  @override
  String get ng_the_gateway_refused_the_chat_connection =>
      'Gateway odrzucił połączenie czatu (HTTP 403).';

  @override
  String get ng_this_dashboard_has_no_chat_endpoint =>
      'Ten dashboard nie ma endpointu czatu (/api/ws).';

  @override
  String ng_the_chat_connection_failed(Object detail) {
    return 'Połączenie czatu nie powiodło się: $detail';
  }

  @override
  String get ng_use_the_exact_address_the_dashboard =>
      'Użyj dokładnie tego adresu, na który skonfigurowano dashboard.';

  @override
  String get ng_update_hermes => 'Zaktualizuj Hermesa.';

  @override
  String get ng_make_sure_the_proxy_allows_websocket =>
      'Upewnij się, że proxy zezwala na aktualizacje WebSocket pod /api/ws.';

  @override
  String get ng_offline => 'Offline';

  @override
  String get ng_connecting => 'Łączenie…';

  @override
  String get ng_connected => 'Połączono';

  @override
  String get ng_reconnecting => 'Ponowne łączenie…';

  @override
  String get ng_signed_out => 'Wylogowano';

  @override
  String get ng_connection_failed => 'Połączenie nie powiodło się';

  @override
  String get ng_rate_limited_by_gateway => 'Gateway ograniczył liczbę żądań';

  @override
  String ng_couldn_t_open_the_chat_connection(Object message) {
    return 'Nie udało się otworzyć połączenia czatu: $message';
  }

  @override
  String get ng_the_gateway_returned_no_websocket_ticket =>
      'Gateway nie zwrócił biletu WebSocket.';

  @override
  String get ng_connection_lost => 'Utracono połączenie';

  @override
  String get ng_this_dashboard_has_no_chat_endpoint_2 =>
      'Ten dashboard nie ma endpointu czatu (/api/ws). Zaktualizuj Hermesa.';

  @override
  String get ng_the_gateway_refused_the_chat_connection_2 =>
      'Gateway odrzucił połączenie czatu. Sprawdź, czy adres zgadza się z hostem skonfigurowanym w dashboardzie i czy osadzony czat jest włączony.';

  @override
  String ng_the_gateway_refused(Object method) {
    return 'Gateway odrzucił $method.';
  }

  @override
  String ng_couldn_t_read_your_saved_gateways(Object error) {
    return 'Nie udało się odczytać zapisanych gatewayów: $error';
  }

  @override
  String get ng_applies_to_new_chats => 'Dotyczy nowych czatów';

  @override
  String ng_couldn_t_change(Object label, Object error) {
    return 'Nie udało się zmienić $label: $error';
  }

  @override
  String get ng_capabilities => 'Możliwości';

  @override
  String get ng_skills => 'Umiejętności';

  @override
  String get ng_toolsets => 'Zestawy narzędzi';

  @override
  String get ng_search => 'Szukaj';

  @override
  String get ng_couldn_t_load => 'Nie udało się wczytać';

  @override
  String get ng_try_again => 'Spróbuj ponownie';

  @override
  String get ng_no_skills => 'Brak umiejętności';

  @override
  String get ng_no_toolsets => 'Brak zestawów narzędzi';

  @override
  String get ng_no_mcp_servers => 'Brak serwerów MCP';

  @override
  String get ng_that_file_is_too_large_to =>
      'Ten plik jest za duży, by być certyfikatem.';

  @override
  String ng_the_certificate_couldn_t_be_imported(Object error) {
    return 'Nie udało się zaimportować certyfikatu: $error';
  }

  @override
  String get ng_now_pick_its_private_key =>
      'Teraz wybierz jego klucz prywatny.';

  @override
  String get ng_now_pick_its_certificate => 'Teraz wybierz jego certyfikat.';

  @override
  String get ng_that_file_isn_t_a_certificate =>
      'Ten plik nie jest certyfikatem ani kluczem prywatnym.';

  @override
  String get ng_if_a_proxy_in_front_of =>
      'Jeśli proxy przed tym adresem prosi o certyfikat klienta, wybierz go tutaj, aby test, logowanie i czat przedstawiały go za każdym razem.';

  @override
  String get ng_client_certificates_are_only_used_with =>
      'Certyfikaty klienta są używane tylko z adresami https://.';

  @override
  String get ng_remove => 'Usuń';

  @override
  String get ng_certificate_password => 'Hasło certyfikatu';

  @override
  String get ng_importing => 'Importowanie…';

  @override
  String get ng_pick_certificate => 'Wybierz certyfikat';

  @override
  String get ng_pick_a_different_certificate => 'Wybierz inny certyfikat';

  @override
  String get ng_accepts_p12_pfx_or_pem_certificate =>
      'Przyjmuje pliki .p12/.pfx albo certyfikat PEM i pliki kluczy. Klucz pozostaje w prywatnej pamięci aplikacji.';

  @override
  String get ng_photos => 'Zdjęcia';

  @override
  String get ng_camera => 'Aparat';

  @override
  String get ng_files => 'Pliki';

  @override
  String ng_you_can_attach_up_to_files(Object count) {
    return 'Możesz dołączyć maksymalnie $count plików.';
  }

  @override
  String ng_couldn_t_read(Object name) {
    return 'Nie udało się odczytać $name.';
  }

  @override
  String ng_couldn_t_prepare_that_file(Object error) {
    return 'Nie udało się przygotować tego pliku: $error';
  }

  @override
  String get ng_hermes_is_still_working => 'Hermes nadal pracuje';

  @override
  String get ng_steer => 'Nakieruj';

  @override
  String get ng_adds_this_to_the_running_turn =>
      'Dodaje to do bieżącej tury przy jej następnym kroku';

  @override
  String get ng_queue => 'Do kolejki';

  @override
  String get ng_sends_it_when_the_turn_finishes =>
      'Wysyła to po zakończeniu tury';

  @override
  String get ng_stop_and_send => 'Zatrzymaj i wyślij';

  @override
  String get ng_stops_the_turn_then_sends_this =>
      'Zatrzymuje turę, a potem wysyła to';

  @override
  String ng_dictation_stopped(Object message) {
    return 'Dyktowanie zatrzymane: $message';
  }

  @override
  String get ng_speech_recognition_isn_t_available =>
      'Rozpoznawanie mowy jest niedostępne.';

  @override
  String get ng_working => 'Pracuje';

  @override
  String get ng_ready => 'Gotowe';

  @override
  String get ng_chats => 'Czaty';

  @override
  String get ng_new_chat => 'Nowy czat';

  @override
  String get ng_usage => 'Użycie';

  @override
  String get ng_rename_chat => 'Zmień nazwę czatu';

  @override
  String ng_couldn_t_rename(Object error) {
    return 'Nie udało się zmienić nazwy: $error';
  }

  @override
  String get ng_this_chat => 'Ten czat';

  @override
  String get ng_input_tokens => 'Tokeny wejściowe';

  @override
  String get ng_output_tokens => 'Tokeny wyjściowe';

  @override
  String get ng_reasoning_tokens => 'Tokeny rozumowania';

  @override
  String get ng_cache_reads => 'Odczyty z pamięci podręcznej';

  @override
  String get ng_api_calls => 'Wywołania API';

  @override
  String get ng_cost => 'Koszt';

  @override
  String get ng_context => 'Kontekst';

  @override
  String get ng_your_sign_in_expired => 'Twoje logowanie wygasło.';

  @override
  String get ng_sign_in_2 => 'Zaloguj się';

  @override
  String get ng_retry => 'Spróbuj ponownie';

  @override
  String get ng_project_home => 'Katalog domowy';

  @override
  String get ng_choose_project => 'Wybierz projekt';

  @override
  String ng_project_cwd_fallback(String path) {
    return 'Folder projektu był niedostępny, więc ten czat działa w $path.';
  }

  @override
  String get ng_project_create_uncertain =>
      'Gateway mógł utworzyć ten czat, ale tego nie potwierdził. Sprawdź Czaty, zanim zaczniesz kolejny; to żądanie nie zostanie ponowione automatycznie.';

  @override
  String get ng_what_should_we_work_on => 'Nad czym pracujemy?';

  @override
  String get ng_ask_hermes_anything_it_can_run =>
      'Zapytaj Hermesa o cokolwiek. Może uruchamiać narzędzia, przeglądać sieć i pracować na twoich plikach na serwerze.';

  @override
  String ng_working_2(Object frame) {
    return 'Pracuje · $frame';
  }

  @override
  String get ng_default_model => 'Domyślny model';

  @override
  String get ng_listening => 'Słuchanie…';

  @override
  String get ng_steer_or_queue_a_message =>
      'Nakieruj lub dodaj wiadomość do kolejki';

  @override
  String get ng_message_hermes => 'Wiadomość do Hermesa';

  @override
  String get ng_attach => 'Dołącz';

  @override
  String get ng_stop_dictation => 'Zatrzymaj dyktowanie';

  @override
  String get ng_dictate => 'Dyktuj';

  @override
  String get ng_stop => 'Zatrzymaj';

  @override
  String get ng_send => 'Wyślij';

  @override
  String ng_slash_command_alias(String alias, String command) {
    return '$alias to alias $command';
  }

  @override
  String get ng_slash_command_no_description => 'Brak opisu.';

  @override
  String get ng_slash_command_arguments_options =>
      'Przyjmuje jedną opcję ze stałej listy.';

  @override
  String get ng_slash_command_arguments_text => 'Przyjmuje tekst po komendzie.';

  @override
  String get ng_slash_command_arguments_mixed =>
      'Przyjmuje opcję lub tekst po komendzie.';

  @override
  String get ng_slash_command_sent_as_message =>
      'NextGen wysyła to do Hermesa jako zwykłą wiadomość; sama komenda nie jest uruchamiana.';

  @override
  String get ng_slash_command_output => 'Dane wyjściowe komendy';

  @override
  String get ng_slash_command_running => 'Uruchamianie komendy…';

  @override
  String get ng_slash_command_done => 'Gotowe.';

  @override
  String ng_slash_command_failed(Object error) {
    return 'Nie udało się uruchomić komendy: $error';
  }

  @override
  String get ng_slash_command_refused =>
      'Hermes nie może uruchomić tej komendy tutaj.';

  @override
  String get ng_slash_command_delivery_unknown =>
      'Komenda została wysłana, ale nie przyszła odpowiedź. Może nadal działać na gatewayu, więc nie wysłano jej ponownie, a twój szkic został zachowany.';

  @override
  String get ng_slash_command_nothing_running => 'Nic nie jest uruchomione.';

  @override
  String get ng_slash_discard =>
      'Odrzuć tury utracone podczas ponownego uruchomienia Hermes, aby wiadomości w kolejce mogły kontynuować';

  @override
  String get ng_slash_queue_usage =>
      'Wpisz /queue, a po nim wiadomość do dodania do kolejki.';

  @override
  String get ng_slash_discard_nothing => 'Nie ma utraconych tur do odrzucenia.';

  @override
  String ng_slash_discard_done(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Odrzucono $count utraconych tur bez ponownego uruchamiania; wiadomości w kolejce mogą kontynuować.',
      one:
          'Odrzucono 1 utraconą turę bez ponownego uruchamiania; wiadomości w kolejce mogą kontynuować.',
    );
    return '$_temp0';
  }

  @override
  String get ng_steered => 'Nakierowano';

  @override
  String get ng_copied => 'Skopiowano';

  @override
  String ng_not_sent(Object reason) {
    return 'Nie wysłano: $reason';
  }

  @override
  String get ng_thinking => 'Myślenie…';

  @override
  String get ng_thought => 'Rozumowanie';

  @override
  String ng_used(Object name) {
    return 'Użyto $name';
  }

  @override
  String ng_used_tools(Object count) {
    return 'Użyto $count narzędzi';
  }

  @override
  String get ng_copy => 'Kopiuj';

  @override
  String get ng_read_aloud => 'Czytaj na głos';

  @override
  String get ng_the_gateway_connection_dropped_try_again =>
      'Połączenie z gatewayem zostało przerwane. Spróbuj ponownie.';

  @override
  String get ng_allow_once => 'Zezwól raz';

  @override
  String get ng_allow_until_sandbox_off => 'Do wyłączenia piaskownicy';

  @override
  String get ng_folder_access => 'Dostęp do folderu';

  @override
  String get ng_folder_access_unspecified =>
      'Gateway nie określił, czy dostęp jest tylko do odczytu, czy do odczytu i zapisu.';

  @override
  String get ng_folder_read_only => 'Tylko odczyt';

  @override
  String get ng_folder_read_write => 'Odczyt i zapis';

  @override
  String get ng_website_access => 'Dostęp do witryn';

  @override
  String get ng_allow_for_this_chat => 'Zezwól dla tego czatu';

  @override
  String get ng_always_allow => 'Zawsze zezwalaj';

  @override
  String get ng_deny => 'Odmów';

  @override
  String get ng_your_answer => 'Twoja odpowiedź';

  @override
  String get ng_or_type_an_answer => 'Albo wpisz odpowiedź';

  @override
  String get ng_skip => 'Pomiń';

  @override
  String get ng_answer => 'Odpowiedz';

  @override
  String get ng_cancel => 'Anuluj';

  @override
  String get ng_username_or_email => 'Nazwa użytkownika lub e-mail';

  @override
  String get ng_password => 'Hasło';

  @override
  String get ng_not_now => 'Nie teraz';

  @override
  String get ng_save => 'Zapisz';

  @override
  String get ng_enter_both_the_client_id_and =>
      'Podaj zarówno Client ID, jak i Client Secret, albo żadne z nich.';

  @override
  String get ng_enter_your_username_and_password =>
      'Podaj nazwę użytkownika i hasło.';

  @override
  String ng_couldn_t_save_the_sign_in(Object error) {
    return 'Nie udało się zapisać danych logowania: $error';
  }

  @override
  String get ng_wrong_username_or_password =>
      'Nieprawidłowa nazwa użytkownika lub hasło.';

  @override
  String get ng_too_many_attempts_wait_a_moment =>
      'Zbyt wiele prób. Odczekaj chwilę i spróbuj ponownie.';

  @override
  String get ng_welcome_to_hermes => 'Witaj w Ares';

  @override
  String get ng_add_a_gateway => 'Dodaj gateway';

  @override
  String get ng_connect_to_your_hermes_agent_dashboard =>
      'Połącz się z dashboardem swojego Hermes Agent. Jeden adres i jedno logowanie dają dostęp do czatów, narzędzi i ustawień. Nic nie jest wysyłane, dopóki się nie zalogujesz.';

  @override
  String get ng_connect_to_another_hermes_agent_dashboard =>
      'Połącz się z innym dashboardem Hermes Agent. W zapisanych pozostajesz zalogowany.';

  @override
  String get ng_dashboard_address => 'Adres dashboardu';

  @override
  String get ng_testing => 'Testowanie…';

  @override
  String get ng_test => 'Testuj';

  @override
  String get ng_where_your_hermes_dashboard_runs_lan =>
      'Gdzie działa twój dashboard Hermesa: LAN, Tailscale czy HTTPS.';

  @override
  String get ng_find_on_my_network => 'Znajdź w mojej sieci';

  @override
  String get ng_which_address_do_i_use => 'Którego adresu użyć?';

  @override
  String get ng_behind_cloudflare_access => 'Za Cloudflare Access?';

  @override
  String get ng_need_a_client_certificate =>
      'Potrzebujesz certyfikatu klienta?';

  @override
  String get ng_this_address_isn_t_private_and =>
      'Ten adres nie jest prywatny i nie używa https://, więc twoje hasło i czaty przejdą przez internet bez szyfrowania. Użyj https://, Tailscale lub własnej sieci.';

  @override
  String get ng_continue_to_sign_in => 'Przejdź do logowania';

  @override
  String get ng_use_the_classic_interface_instead =>
      'Użyj klasycznego interfejsu';

  @override
  String get ng_if_cloudflare_access_protects_this_address =>
      'Jeśli Cloudflare Access chroni ten adres, utwórz service token w Cloudflare Zero Trust (Access, Service credentials) i dodaj do aplikacji Access politykę Service Auth dla tego tokenu.';

  @override
  String get ng_a_service_token_is_saved_for =>
      'Dla tego adresu zapisano service token';

  @override
  String get ng_forget => 'Zapomnij';

  @override
  String get ng_client_id => 'Client ID';

  @override
  String get ng_client_secret => 'Client Secret';

  @override
  String get ng_stored_encrypted_on_this_phone_and =>
      'Przechowywane zaszyfrowane na tym telefonie i wysyłane tylko na ten adres.';

  @override
  String ng_stored_encrypted_on_this_phone_and_desktop(String device) {
    return 'Przechowywane zaszyfrowane na tym urządzeniu ($device) i wysyłane tylko na ten adres.';
  }

  @override
  String get ng_hermes_is_reachable => 'Hermes jest osiągalny';

  @override
  String ng_hermes_is_reachable_2(Object version) {
    return 'Hermes $version jest osiągalny';
  }

  @override
  String get ng_sign_in_is_tested_next_then =>
      'Następnie testowane jest logowanie, a potem czat';

  @override
  String get ng_agent_gateway => 'Gateway agenta';

  @override
  String get ng_running => 'Działa';

  @override
  String get ng_stopped => 'Zatrzymany';

  @override
  String get ng_username_password => 'Nazwa użytkownika i hasło';

  @override
  String get ng_browser => 'Przeglądarka';

  @override
  String get ng_in_the_browser_sso => 'W przeglądarce (SSO)';

  @override
  String get ng_profiles => 'Profile';

  @override
  String get ng_this_dashboard_offers_neither_a_username =>
      'Ten dashboard nie oferuje ani providera logowania nazwą użytkownika i hasłem, ani logowania przez przeglądarkę. Zaktualizuj Hermesa lub skonfiguruj na serwerze providera logowania nazwą użytkownika i hasłem.';

  @override
  String get ng_the_auth_gate_is_off_on =>
      'Uwierzytelnianie na tym dashboardzie jest wyłączone. Każdy, kto ma do niego dostęp, może używać twojego agenta.';

  @override
  String get ng_couldn_t_reach_the_dashboard =>
      'Nie udało się połączyć z dashboardem';

  @override
  String ng_check_the_address_and_port_9119(Object reason) {
    return '$reason\n\nSprawdź adres i port (domyślnie 9119). Jeśli dashboard jeszcze nie działa, uruchom na serwerze:\nhermes dashboard --host 0.0.0.0';
  }

  @override
  String get ng_that_isn_t_a_hermes_dashboard =>
      'To nie jest dashboard Hermesa';

  @override
  String get ng_something_answered_but_not_a_hermes_2 =>
      'Coś odpowiedziało, ale to nie dashboard Hermesa. Użyj adresu dashboardu, a nie serwera API (port 8642).';

  @override
  String ng_something_answered_http_but_not_a_2(Object status) {
    return 'Coś odpowiedziało (HTTP $status), ale to nie dashboard Hermesa. Użyj adresu dashboardu, a nie serwera API (port 8642).';
  }

  @override
  String get ng_cloudflare_access_stopped_the_request =>
      'Cloudflare Access zatrzymał żądanie';

  @override
  String ng_cloudflare_access_turned_down_the_service(Object status) {
    return 'Cloudflare Access odrzucił service token (HTTP $status). Sprawdź Client ID i Secret oraz politykę Service Auth.';
  }

  @override
  String get ng_add_a_cloudflare_access_service_token_2 =>
      'Dodaj poniżej service token Cloudflare Access, a następnie przetestuj ponownie.';

  @override
  String get ng_a_client_certificate_is_needed =>
      'Wymagany jest certyfikat klienta';

  @override
  String get ng_this_server_asks_for_a_client =>
      'Ten serwer wymaga certyfikatu klienta, zanim zacznie odpowiadać. Wybierz poniżej ten, który otrzymałeś, i przetestuj ponownie.';

  @override
  String get ng_this_dashboard_doesn_t_ask_for =>
      'Ten dashboard nie wymaga logowania.';

  @override
  String ng_use_the_dashboard_username_and_password(Object address) {
    return 'Użyj nazwy użytkownika i hasła dashboardu skonfigurowanych na $address albo zaloguj się w przeglądarce.';
  }

  @override
  String ng_use_the_dashboard_username_and_password_2(Object address) {
    return 'Użyj nazwy użytkownika i hasła dashboardu skonfigurowanych na $address.';
  }

  @override
  String ng_sign_in_to_in_your_browser(Object address) {
    return 'Zaloguj się do $address w przeglądarce, kontem którego używa jego dashboard.';
  }

  @override
  String ng_gateway(Object address) {
    return 'Gateway $address';
  }

  @override
  String get ng_profile => 'Profil';

  @override
  String get ng_server_default => 'Domyślne serwera';

  @override
  String get ng_continue => 'Kontynuuj';

  @override
  String get ng_username => 'Nazwa użytkownika';

  @override
  String get ng_signing_in => 'Logowanie…';

  @override
  String get ng_waiting_for_the_browser => 'Czekanie na przeglądarkę…';

  @override
  String get ng_sign_in_with_browser => 'Zaloguj się przez przeglądarkę';

  @override
  String get ng_sign_in_use_default_browser =>
      'Zamiast tego użyj domyślnej przeglądarki';

  @override
  String get ng_finish_signing_in_on_the_page =>
      'Dokończ logowanie na otwartej stronie. Hermes wróci sam, gdy skończysz.';

  @override
  String get ng_use_a_different_gateway => 'Użyj innego gatewaya';

  @override
  String get ng_same_wi_fi_or_local_network =>
      'Ta sama sieć Wi-Fi lub sieć lokalna';

  @override
  String get ng_use_the_server_s_local_address =>
      'Użyj lokalnego adresu i portu serwera, np. 192.168.1.20:9119. Uruchom dashboard z --host 0.0.0.0, aby inne urządzenia mogły go osiągnąć.';

  @override
  String get ng_tailscale => 'Tailscale';

  @override
  String get ng_turn_on_tailscale_on_this_phone =>
      'Włącz Tailscale na tym telefonie i użyj adresu Tailscale serwera, np. 100.64.0.1:9119 lub jego nazwy .ts.net. Działa też poza domem.';

  @override
  String ng_turn_on_tailscale_on_this_phone_desktop(String device) {
    return 'Włącz Tailscale na tym urządzeniu ($device) i użyj adresu Tailscale serwera, np. 100.64.0.1:9119 lub jego nazwy .ts.net. Działa też poza domem.';
  }

  @override
  String get ng_use_your_https_address_when_the =>
      'Użyj swojego adresu https://, gdy dashboard stoi za proxy z certyfikatem. Proxy musi też przekazywać aktualizacje WebSocket na /api/ws.';

  @override
  String get ng_start_the_dashboard_on_the_server =>
      'Uruchom dashboard na serwerze:';

  @override
  String get ng_enter_a_port_from_1_to => 'Podaj port z zakresu od 1 do 65535.';

  @override
  String get ng_looks_for_hermes_dashboards_on_port =>
      'Szuka dashboardów Hermesa na porcie 9119 w tej sieci Wi-Fi i sprawdza komputery, które już zapisałeś.';

  @override
  String ng_looks_for_hermes_dashboards_on_ports(Object port) {
    return 'Szuka dashboardów Hermesa na portach 9119 i $port w tej sieci Wi-Fi i sprawdza komputery, które już zapisałeś.';
  }

  @override
  String get ng_other_port_optional => 'Inny port (opcjonalnie)';

  @override
  String get ng_no_dashboards_answered_start_one_with =>
      'Żaden dashboard nie odpowiedział. Uruchom go poleceniem hermes dashboard --host 0.0.0.0 albo wpisz jego adres.';

  @override
  String get ng_using_tailscale_or_a_vpn_those =>
      'Używasz Tailscale lub VPN? Takich sieci nie można przeszukiwać. Wpisz adres komputera 100.x lub jego nazwę .ts.net.';

  @override
  String get ng_search_again => 'Szukaj ponownie';

  @override
  String get ng_insights => 'Statystyki';

  @override
  String get ng_couldn_t_load_insights => 'Nie udało się wczytać statystyk';

  @override
  String get ng_sessions => 'Sesje';

  @override
  String get ng_tokens => 'Tokeny';

  @override
  String get ng_est_cost => 'Szac. koszt';

  @override
  String get ng_daily_tokens => 'Tokeny dziennie';

  @override
  String get ng_models => 'Modele';

  @override
  String get ng_tools => 'Narzędzia';

  @override
  String get ng_hermes_is_waiting_for_you => 'Hermes czeka na ciebie.';

  @override
  String get ng_hermes_replied => 'Hermes odpowiedział';

  @override
  String get ng_the_turn_finished => 'Tura zakończona.';

  @override
  String get ng_off => 'Wyłączone';

  @override
  String get ng_minimal => 'Minimalny';

  @override
  String get ng_low => 'Niski';

  @override
  String get ng_medium => 'Średni';

  @override
  String get ng_high => 'Wysoki';

  @override
  String get ng_extra_high => 'Bardzo wysoki';

  @override
  String get ng_max => 'Maks.';

  @override
  String get ng_ultra => 'Ultra';

  @override
  String get ng_default => 'Domyślny';

  @override
  String ng_couldn_t_switch_model(Object error) {
    return 'Nie udało się zmienić modelu: $error';
  }

  @override
  String get ng_model => 'Model';

  @override
  String get ng_thinking_2 => 'Myślenie';

  @override
  String get ng_wheel_providers_hint => 'Przesuń w bok · dotknij providera';

  @override
  String get ng_wheel_models_hint =>
      'Przesuń w bok · dotknij modelu, aby go wybrać';

  @override
  String get ng_highlight_replies => 'Wyróżniaj czaty z odpowiedziami';

  @override
  String get ng_highlight_replies_hint =>
      'Wyróżniaj nieprzeczytane odpowiedzi i aktualizacje. Prośby o dane lub zatwierdzenie i wskaźniki działania pozostają widoczne.';

  @override
  String get ng_render_typeset_maths => 'Składaj wzory matematyczne (LaTeX)';

  @override
  String get ng_render_typeset_maths_hint =>
      'Pokazuje \$…\$ i \$\$…\$\$ w odpowiedziach jako sformatowane wzory. Po wyłączeniu widać kod źródłowy bez zmian.';

  @override
  String get ng_render_session_links => 'Otwieraj linki do sesji w czacie';

  @override
  String get ng_render_session_links_hint =>
      'Sprawia, że wzmianki @session: i linki do sesji w odpowiedziach można stuknąć. Otwierają się tylko na tej bramie i w tym profilu.';

  @override
  String ng_render_session_other_profile(String profile) {
    return 'Ta sesja jest w profilu $profile. Przełącz się na ten profil, aby ją otworzyć.';
  }

  @override
  String get ng_render_session_not_available =>
      'Ta sesja nie jest jeszcze dostępna. Jeśli nadal trwa, spróbuj ponownie po jej zakończeniu.';

  @override
  String get ng_scroll_reply_start_title =>
      'Pokazuj początek nowych odpowiedzi';

  @override
  String get ng_scroll_reply_start_hint =>
      'Gdy odpowiedź napływa, widok przestaje za nią podążać, gdy jej pierwszy wiersz dotrze do góry, aby czytać ją od początku. Wyłączone: widok podąża do końca odpowiedzi.';

  @override
  String get ng_bubbles_title => 'Bąbelki agentów';

  @override
  String get ng_bubbles_subtitle =>
      'Pokazuj pływające bąbelki przypiętych agentów, gdy Ares jest zminimalizowany. Dotknij bąbelka, aby otworzyć szybki czat nad innymi aplikacjami.';

  @override
  String get ng_bubbles_none_pinned =>
      'Nie przypięto jeszcze żadnych agentów. Przypnij agentów w menu Agentów, aby pokazywać ich jako bąbelki.';

  @override
  String ng_bubbles_pinned_count(int count, int max) {
    return 'Przypięte bąbelki ($count/$max)';
  }

  @override
  String get ng_bubbles_android_allowed =>
      'Bąbelki Androida są dozwolone dla Ares.';

  @override
  String get ng_bubbles_android_allow =>
      'Zezwól na bąbelki w ustawieniach powiadomień Androida, aby przypięci agenci mogli unosić się nad innymi aplikacjami.';

  @override
  String get ng_bubbles_android_settings => 'Ustawienia bąbelków';

  @override
  String get ng_bubbles_hide => 'Ukryj bąbelki';

  @override
  String get ng_bubbles_working => 'Pracuje…';

  @override
  String get ng_bubbles_open_in_ares => 'Otwórz w Ares';

  @override
  String get ng_bubbles_collapse => 'Zwiń';

  @override
  String ng_bubbles_start_chat(String name) {
    return 'Zacznij szybki czat z $name';
  }

  @override
  String ng_bubbles_message_hint(String name) {
    return 'Napisz do $name…';
  }

  @override
  String get ng_bubbles_send => 'Wyślij';

  @override
  String get ng_bubbles_pin => 'Przypnij jako bąbelek';

  @override
  String get ng_bubbles_unpin => 'Odepnij bąbelek';

  @override
  String ng_bubbles_pin_limit(int max) {
    return 'Możesz przypiąć maksymalnie $max bąbelków agentów.';
  }

  @override
  String ng_bubbles_pinned_toast(String name) {
    return 'Przypięto $name do bąbelków agentów';
  }

  @override
  String ng_bubbles_unpinned_toast(String name) {
    return 'Odpięto $name od bąbelków agentów';
  }

  @override
  String get ng_bubbles_not_connected => 'Brak połączenia z gatewayem Hermesa.';

  @override
  String get ng_bubbles_turn_failed => 'Tura nie powiodła się';

  @override
  String get ng_wheel_model_picker => 'Wybierak modeli w kole';

  @override
  String get ng_wheel_model_picker_summary =>
      'Przewijaj połączonych providerów i ich modele. Wyłącz, aby wrócić do klasycznej listy.';

  @override
  String get ng_search_models => 'Szukaj modeli';

  @override
  String get ng_no_models_match => 'Żaden model nie pasuje do tych filtrów.';

  @override
  String get privacy_policy => 'Polityka prywatności';

  @override
  String get report_ai_output => 'Zgłoś treść AI';

  @override
  String ng_couldn_t_load_models(Object error) {
    return 'Nie udało się wczytać modeli: $error';
  }

  @override
  String get ng_no_providers_are_set_up_on =>
      'Na tym gatewayu nie skonfigurowano jeszcze żadnych providerów.';

  @override
  String get ng_starred => 'Ulubione';

  @override
  String get ng_recent => 'Ostatnie';

  @override
  String get ng_more => 'Więcej';

  @override
  String get ng_more_search => 'Przeszukaj sekcję Więcej';

  @override
  String get ng_more_search_empty => 'Brak pasujących pozycji';

  @override
  String get ng_history_line => 'Linia historii';

  @override
  String get ng_history_line_right => 'Po prawej';

  @override
  String get ng_history_line_left => 'Po lewej';

  @override
  String get ng_archived_chats => 'Zarchiwizowane czaty';

  @override
  String get ng_projects => 'Projekty';

  @override
  String get ng_chats_grouped_by_project_and_workspace =>
      'Czaty pogrupowane według projektu i workspace';

  @override
  String get ng_agent => 'Agent';

  @override
  String get ng_memory => 'Pamięć';

  @override
  String get ng_what_hermes_remembers_about_you => 'Co Hermes o tobie pamięta';

  @override
  String get ng_skills_library => 'Biblioteka umiejętności';

  @override
  String get ng_browse_and_read_installed_skills =>
      'Przeglądaj i czytaj zainstalowane umiejętności';

  @override
  String get ng_cron_editor => 'Edytor cron';

  @override
  String get ng_edit_schedules_prompts_and_delivery =>
      'Edytuj harmonogramy, prompty i dostarczanie';

  @override
  String get ng_config_file => 'Plik konfiguracji';

  @override
  String get ng_edit_config_yaml_on_the_gateway =>
      'Edytuj config.yaml na gatewayu';

  @override
  String get ng_models_and_providers => 'Modele i providerzy';

  @override
  String get ng_model_management => 'Zarządzanie modelami';

  @override
  String get ng_default_fallback_and_auxiliary_models =>
      'Modele domyślne, zapasowe i pomocnicze';

  @override
  String get ng_provider_sign_in => 'Logowanie do providerów';

  @override
  String get ng_connect_provider_accounts_with_oauth =>
      'Połącz konta providerów przez OAuth';

  @override
  String get ng_nous_portal => 'Nous Portal';

  @override
  String get ng_subscription_credits_and_usage =>
      'Subskrypcja, kredyty i zużycie';

  @override
  String get ng_interface => 'Interfejs';

  @override
  String get ng_switch_to_the_classic_interface =>
      'Przełącz na klasyczny interfejs';

  @override
  String get ng_turns_nextgen_off_you_can_turn =>
      'Wyłącza NextGen. Możesz włączyć go ponownie w Ustawieniach.';

  @override
  String get ng_restored => 'Przywrócono';

  @override
  String get ng_archived => 'Zarchiwizowano';

  @override
  String get ng_couldn_t_load_archived_chats =>
      'Nie udało się wczytać zarchiwizowanych czatów';

  @override
  String get ng_nothing_archived => 'Nic nie zarchiwizowano';

  @override
  String get ng_restore => 'Przywróć';

  @override
  String get ng_saved_new_chats_use_it =>
      'Zapisano. Nowe czaty będą z tego korzystać.';

  @override
  String ng_couldn_t_save(Object error) {
    return 'Nie udało się zapisać: $error';
  }

  @override
  String get ng_saving => 'Zapisywanie…';

  @override
  String ng_today(Object time) {
    return 'Dzisiaj $time';
  }

  @override
  String get ng_mon => 'pon.';

  @override
  String get ng_tue => 'wt.';

  @override
  String get ng_wed => 'śr.';

  @override
  String get ng_thu => 'czw.';

  @override
  String get ng_fri => 'pt.';

  @override
  String get ng_sat => 'sob.';

  @override
  String get ng_sun => 'niedz.';

  @override
  String get ng_scheduled => 'Zaplanowane';

  @override
  String get ng_new_job => 'Nowe zadanie';

  @override
  String get ng_couldn_t_load_scheduled_jobs =>
      'Nie udało się wczytać zaplanowanych zadań';

  @override
  String get ng_nothing_scheduled => 'Nic nie zaplanowano';

  @override
  String get ng_ask_hermes_to_do_something_on =>
      'Poproś Hermesa o zrobienie czegoś według harmonogramu albo dodaj zadanie tutaj.';

  @override
  String get ng_active => 'Aktywne';

  @override
  String get ng_paused => 'Wstrzymane';

  @override
  String ng_next(Object when) {
    return 'Następne $when';
  }

  @override
  String ng_last(Object when) {
    return 'Ostatnie $when';
  }

  @override
  String ng_last_2(Object when, Object result) {
    return 'Ostatnie $when · $result';
  }

  @override
  String ng_job(Object id) {
    return 'Zadanie $id';
  }

  @override
  String get ng_delete => 'Usuń';

  @override
  String get ng_delete_this_job => 'Usunąć to zadanie?';

  @override
  String get ng_it_stops_running_past_runs_stay =>
      'Przestanie działać. Poprzednie uruchomienia pozostaną w twoich czatach.';

  @override
  String ng_next_run(Object when) {
    return 'Następne uruchomienie $when';
  }

  @override
  String ng_delivers_to(Object target) {
    return 'Dostarcza do $target';
  }

  @override
  String get ng_run_now => 'Uruchom teraz';

  @override
  String get ng_started => 'Uruchomiono';

  @override
  String get ng_pause => 'Wstrzymaj';

  @override
  String get ng_resume => 'Wznów';

  @override
  String get ng_resumed => 'Wznowiono';

  @override
  String get ng_prompt => 'Prompt';

  @override
  String get ng_runs => 'Uruchomienia';

  @override
  String get ng_no_runs_yet => 'Brak uruchomień.';

  @override
  String get ng_enter_a_schedule_and_a_prompt => 'Podaj harmonogram i prompt.';

  @override
  String get ng_name_optional => 'Nazwa (opcjonalnie)';

  @override
  String get ng_schedule => 'Harmonogram';

  @override
  String get ng_every_1h_0_9_or_30m => 'co 1h, 0 9 * * * lub 30m';

  @override
  String get ng_create => 'Utwórz';

  @override
  String get ng_unpin => 'Odepnij';

  @override
  String get ng_pin => 'Przypnij';

  @override
  String get ng_rename => 'Zmień nazwę';

  @override
  String get ng_archive => 'Archiwizuj';

  @override
  String get ng_delete_this_chat => 'Usunąć ten czat?';

  @override
  String get ng_it_is_removed_from_the_gateway =>
      'Zostanie usunięty z gatewaya na wszystkich urządzeniach.';

  @override
  String get ng_search_chats => 'Szukaj czatów';

  @override
  String get ng_pinned => 'Przypięte';

  @override
  String get ng_no_chats_match => 'Brak pasujących czatów.';

  @override
  String get ng_no_chats_yet => 'Brak czatów.';

  @override
  String get ng_nothing_is_running => 'Nic nie działa.';

  @override
  String get ng_nothing_is_waiting_on_you => 'Nic nie czeka na ciebie.';

  @override
  String get ng_settings => 'Ustawienia';

  @override
  String get ng_all => 'Wszystkie';

  @override
  String ng_needs_you(Object count) {
    return 'Wymaga ciebie · $count';
  }

  @override
  String get ng_needs_you_2 => 'Wymaga ciebie';

  @override
  String get ng_gateways => 'Gatewaye';

  @override
  String ng_classic_connection(Object address) {
    return '$address · klasyczne połączenie';
  }

  @override
  String get ng_gateway_2 => 'Gateway';

  @override
  String get ng_signed_in => 'Zalogowano';

  @override
  String get ng_classic_connection_2 => 'Klasyczne połączenie';

  @override
  String get ng_in_the_browser => 'W przeglądarce';

  @override
  String ng_in_the_browser_as(Object name) {
    return 'W przeglądarce jako $name';
  }

  @override
  String get ng_not_required => 'Niewymagane';

  @override
  String get ng_test_connection => 'Testuj połączenie';

  @override
  String get ng_sign_in_again_2 => 'Zaloguj się ponownie';

  @override
  String get ng_sign_out => 'Wyloguj się';

  @override
  String get ng_saved_gateways => 'Zapisane gatewaye';

  @override
  String get ng_in_use => 'W użyciu';

  @override
  String get ng_appearance => 'Wygląd';

  @override
  String get ng_theme => 'Motyw';

  @override
  String get ng_system => 'Systemowy';

  @override
  String get ng_light => 'Jasny';

  @override
  String get ng_dark => 'Ciemny';

  @override
  String get ng_accent => 'Akcent';

  @override
  String get ng_misc_accent_match_system => 'Jak w systemie';

  @override
  String get ng_misc_accent_match_system_unavailable =>
      'Opcja „Jak w systemie” nie jest tu dostępna: to urządzenie nie udostępnia koloru systemowego, więc używany jest domyślny akcent.';

  @override
  String get ng_pure_black => 'Czysta czerń';

  @override
  String get ng_dark_theme_uses_true_black_oled =>
      'Ciemny motyw używa prawdziwej czerni (OLED)';

  @override
  String get ng_glow => 'Poświata';

  @override
  String get ng_soft_accent_light_behind_each_screen =>
      'Delikatna poświata akcentu za każdym ekranem';

  @override
  String get ng_the_new_interface_turn_off_to =>
      'Nowy interfejs. Wyłącz, aby wrócić do klasycznego; twoje gatewaye i czaty są wspólne.';

  @override
  String get ng_more_settings => 'Więcej ustawień';

  @override
  String get ng_voice_notifications_language_backups_and_the =>
      'Głos, powiadomienia, język, kopie zapasowe i konfiguracja gatewaya';

  @override
  String get ng_licences => 'Licencje';

  @override
  String ng_sign_out_of(Object name) {
    return 'Wylogować się z $name?';
  }

  @override
  String get ng_this_gateway_and_its_saved_sign =>
      'Ten gateway i zapisane logowanie zostaną usunięte z tego telefonu, w obu interfejsach. Twoje czaty zostają na gatewayu.';

  @override
  String ng_this_gateway_and_its_saved_sign_desktop(String device) {
    return 'Ten gateway i zapisane logowanie zostaną usunięte z tego $device, w obu interfejsach. Twoje czaty zostają na gatewayu.';
  }

  @override
  String get ng_password_or_browser => 'Hasło lub przeglądarka';

  @override
  String get ng_unsupported => 'Nieobsługiwane';

  @override
  String get ng_background_task_finished => 'Zadanie w tle ukończone';

  @override
  String get ng_background_process_finished => 'Proces w tle ukończony';

  @override
  String get ng_system_message => 'Komunikat systemowy';

  @override
  String get ng_summary => 'Podsumowanie';

  @override
  String get classic_interface_only => 'Tylko klasyczny interfejs';

  @override
  String get classic_only_settings_hint =>
      'Sekcje oznaczone jako „Tylko klasyczny interfejs” zmieniają klasyczny wygląd i czat, a nie NextGen. NextGen ma własne opcje wyglądu w swoich ustawieniach.';

  @override
  String get attachment_preview_too_large =>
      'Za duży, by pokazać tu podgląd. „Zapisz” lub „Udostępnij” pobierze go na telefon (do 1 GB).';

  @override
  String attachment_preview_too_large_desktop(String device) {
    return 'Za duży, by pokazać tu podgląd. „Zapisz” lub „Udostępnij” pobierze go na to $device (do 1 GB).';
  }

  @override
  String get attachment_over_phone_limit =>
      'Ten plik ma ponad 1 GB i przekracza limit pobierania. Otwórz dashboard, aby go pobrać.';

  @override
  String attachment_downloading_percent(int percent) {
    return 'Pobieranie… $percent%';
  }

  @override
  String attachment_downloading_mb(int megabytes) {
    return 'Pobieranie… $megabytes MB';
  }

  @override
  String ng_attachment_too_large_for_gateway(String name) {
    return '$name jest większy niż 12 MB, czyli maksimum, jakie przyjmuje ten gateway. Zaktualizuj Hermes, aby wysyłać pliki do 100 MB.';
  }

  @override
  String ng_couldn_t_upload(String name) {
    return 'Nie udało się przesłać $name.';
  }

  @override
  String ng_uploading_percent(int percent) {
    return 'Przesyłanie… $percent%';
  }

  @override
  String get ng_show_tasks => 'Pokaż zadania';

  @override
  String get ng_hide_tasks => 'Ukryj zadania';

  @override
  String get ng_goal => 'Cel';

  @override
  String get ng_loop => 'Pętla';

  @override
  String get ng_heartbeat => 'Puls';

  @override
  String get ng_goal_working => 'W toku';

  @override
  String get ng_goal_waiting => 'Czeka';

  @override
  String get ng_goal_blocked => 'Zablokowany';

  @override
  String get ng_goal_done => 'Gotowe';

  @override
  String ng_goal_turns_of(int used, int max) {
    return '$used z $max tur';
  }

  @override
  String ng_goal_turn(int used) {
    return 'tura $used';
  }

  @override
  String get ng_loop_held => 'Wstrzymana przez cel';

  @override
  String get ng_loop_finished => 'Zakończona';

  @override
  String get ng_loop_running => 'Działa';

  @override
  String ng_loop_runs_of(int fired, int times) {
    return '$fired z $times uruchomień';
  }

  @override
  String ng_loop_runs(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count uruchomienia',
      many: '$count uruchomień',
      few: '$count uruchomienia',
      one: '$count uruchomienie',
    );
    return '$_temp0';
  }

  @override
  String ng_loop_next(String time) {
    return 'następne $time';
  }

  @override
  String get ng_loop_due_now => 'teraz';

  @override
  String ng_every_seconds(int seconds) {
    return 'co $seconds s';
  }

  @override
  String ng_every_minutes(int minutes) {
    return 'co $minutes min';
  }

  @override
  String ng_every_hours(int hours) {
    return 'co $hours godz.';
  }

  @override
  String ng_every_hours_minutes(int hours, int minutes) {
    return 'co $hours godz. $minutes min';
  }

  @override
  String ng_heartbeat_fired(int count) {
    return 'uruchomienia: $count';
  }

  @override
  String ng_heartbeat_last_fired(String time) {
    return 'Ostatnio o $time';
  }

  @override
  String ng_wait_until(String time) {
    return 'Czeka do $time';
  }

  @override
  String get ng_wait_resume => 'Czeka na wznowienie';

  @override
  String get ng_wait_other_chat => 'Czeka na inny czat';

  @override
  String ng_wait_process(String pid) {
    return 'Czeka na proces $pid';
  }

  @override
  String get ng_control_open => 'Otwórz cel i automatyzację';

  @override
  String get ng_control_title => 'Cel i automatyzacja';

  @override
  String get ng_control_subtitle =>
      'Do czego dąży ten czat i co uruchamia się samo.';

  @override
  String get ng_contract_outcome => 'Wynik';

  @override
  String get ng_contract_verification => 'Weryfikacja';

  @override
  String get ng_contract_constraints => 'Ograniczenia';

  @override
  String get ng_contract_boundaries => 'Granice';

  @override
  String get ng_contract_stop_when => 'Zatrzymaj, gdy';

  @override
  String get ng_subgoals => 'Podcele';

  @override
  String get ng_subgoal_add_placeholder => 'Dodaj podcel';

  @override
  String get ng_add => 'Dodaj';

  @override
  String get ng_subgoal_remove => 'Usuń podcel';

  @override
  String get ng_goal_checks => 'Sprawdzenia';

  @override
  String get ng_gate_not_run => 'Jeszcze nie uruchomiono';

  @override
  String ng_gate_attempts(int attempts, int tries) {
    return '$attempts z $tries prób';
  }

  @override
  String ng_gate_exit(int code) {
    return 'kod wyjścia $code';
  }

  @override
  String get ng_resume_now => 'Wznów teraz';

  @override
  String get ng_goal_clear => 'Wyczyść cel';

  @override
  String get ng_goal_clear_title => 'Wyczyścić ten cel?';

  @override
  String get ng_goal_clear_message =>
      'Agent przestanie do niego dążyć. Jego podcele i sprawdzenia znikną razem z nim.';

  @override
  String get ng_subgoal_remove_title => 'Usunąć ten podcel?';

  @override
  String ng_subgoal_remove_message(String text) {
    return '„$text” nie będzie już częścią celu.';
  }

  @override
  String get ng_subgoals_clear_title => 'Wyczyścić wszystkie podcele?';

  @override
  String get ng_subgoals_clear_message =>
      'Cel zachowa tytuł, ale straci wszystkie podcele.';

  @override
  String get ng_clear_all => 'Wyczyść wszystko';

  @override
  String get ng_clear => 'Wyczyść';

  @override
  String get ng_dismiss => 'Odrzuć';

  @override
  String get ng_loop_stop_title => 'Zatrzymać tę pętlę?';

  @override
  String get ng_heartbeat_clear_title => 'Wyczyścić ten puls?';

  @override
  String get ng_wont_fire_again => 'Nie uruchomi się ponownie.';

  @override
  String get ng_loop_self_paced => 'We własnym tempie';

  @override
  String ng_loop_until(String condition) {
    return 'Do: $condition';
  }

  @override
  String get ng_loop_waits_for_goal => 'Czeka, gdy cel jest w toku.';

  @override
  String get ng_loop_awaiting_reply => 'Czeka na odpowiedź agenta.';

  @override
  String ng_loop_stopped_reason(String reason) {
    return 'Zatrzymano: $reason';
  }

  @override
  String get ng_hide_subagents => 'Ukryj podagentów';

  @override
  String get ng_show_subagents => 'Pokaż podagentów';

  @override
  String get ng_subagent => 'Podagent';

  @override
  String get ng_subagent_queued => 'W kolejce';

  @override
  String get ng_subagent_starting => 'Uruchamianie…';

  @override
  String get ng_cards_subagent_status_unverified =>
      'Zakończono · status niepotwierdzony, status na żywo niedostępny';

  @override
  String get ng_subagent_running => 'Działa';

  @override
  String get ng_subagent_done => 'Gotowe';

  @override
  String get ng_subagent_failed => 'Niepowodzenie';

  @override
  String get ng_subagent_stopped => 'Zatrzymano';

  @override
  String get ng_subagent_stop => 'Zatrzymaj podagenta';

  @override
  String ng_subagent_tools(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count narzędzia',
      many: '$count narzędzi',
      few: '$count narzędzia',
      one: '$count narzędzie',
    );
    return '$_temp0';
  }

  @override
  String get ng_mark_as_read => 'Oznacz jako przeczytane';

  @override
  String get ng_mark_as_unread => 'Oznacz jako nieprzeczytane';

  @override
  String ng_chats_unread(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Czaty: $count nieprzeczytanego',
      many: 'Czaty: $count nieprzeczytanych',
      few: 'Czaty: $count nieprzeczytane',
      one: 'Czaty: $count nieprzeczytany',
    );
    return '$_temp0';
  }

  @override
  String get ng_unread_finished => 'Zakończono, nieprzeczytana odpowiedź';

  @override
  String get ng_unread_updates => 'Działa, nieprzeczytane aktualizacje';

  @override
  String get ng_notifications => 'Powiadomienia';

  @override
  String get ng_notifications_hint =>
      'Odpowiedzi i prośby, gdy Ares działa w tle';

  @override
  String get ng_notify_replies => 'Odpowiedzi';

  @override
  String get ng_notify_replies_hint =>
      'Gdy tura w otwartym czacie zakończy się lub nie powiedzie';

  @override
  String get ng_notify_requests => 'Zatwierdzenia i pytania';

  @override
  String get ng_notify_requests_hint =>
      'Sygnał, gdy agent czeka na ciebie, z „Zezwól raz” i „Odmów”';

  @override
  String get ng_keep_running => 'Pozostań połączony, gdy trwa odpowiedź';

  @override
  String get ng_keep_running_hint =>
      'Utrzymuje połączenie w tle do końca odpowiedzi, z cichym powiadomieniem';

  @override
  String get ng_misc_push_shortcut_title =>
      'Powiadomienia, gdy Ares jest zamknięty';

  @override
  String get ng_misc_push_shortcut_hint =>
      'Przełącznik powyżej tylko podtrzymuje rozpoczętą przez Ciebie odpowiedź. Aby dostawać powiadomienia po zamknięciu Ares, skonfiguruj push z serwera w sekcji Powiadomienia.';

  @override
  String get ng_battery_settings => 'Optymalizacja baterii';

  @override
  String get ng_battery_settings_hint =>
      'Pozwól Aresowi działać w tle, aby powiadomienia przychodziły na czas';

  @override
  String get ng_send_test_notification => 'Wyślij testowe powiadomienie';

  @override
  String get ng_test_notification_title => 'Powiadomienia Ares działają';

  @override
  String get ng_test_notification_body =>
      'Odpowiedzi i prośby będą się pojawiać w ten sposób.';

  @override
  String get ng_test_notification_sent => 'Wysłano testowe powiadomienie';

  @override
  String get ng_notifications_blocked =>
      'Powiadomienia są zablokowane. Zezwól na nie w ustawieniach Androida.';

  @override
  String get ng_notifications_off_hint =>
      'Powiadomienia są wyłączone, więc nic nie pojawia się, gdy Ares działa w tle.';

  @override
  String get ng_insights_building =>
      'Budowanie raportu. Przy długim okresie pierwsze zbudowanie może zająć do minuty.';

  @override
  String get ng_insights_timed_out =>
      'Gateway zbyt długo budował ten raport. Spróbuj ponownie lub wybierz krótszy okres.';

  @override
  String get ng_dock_goal_active => 'Cel aktywny';

  @override
  String get ng_dock_goal_paused => 'Cel wstrzymany';

  @override
  String get ng_dock_goal_waiting => 'Cel czeka';

  @override
  String get ng_dock_goal_blocked => 'Cel zablokowany';

  @override
  String get ng_dock_goal_done => 'Cel ukończony';

  @override
  String ng_dock_turn_of(int used, int max) {
    return 'Tura $used/$max';
  }

  @override
  String ng_dock_turn(int used) {
    return 'Tura $used';
  }

  @override
  String ng_dock_subagents(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count podagenta',
      many: '$count podagentów',
      few: '$count podagenty',
      one: '$count podagent',
    );
    return '$_temp0';
  }

  @override
  String ng_dock_subagents_done(int count) {
    return 'Ukończone: $count';
  }

  @override
  String ng_dock_tasks(int done, int total) {
    return 'Zadania $done/$total';
  }

  @override
  String ng_dock_previous_tasks(int done, int total) {
    return 'Poprzednie zadania $done/$total';
  }

  @override
  String get ng_dock_manage => 'Zarządzaj';

  @override
  String get ng_recent_notifications => 'Ostatnie powiadomienia';

  @override
  String get ng_recent_notifications_hint =>
      'Co Ares próbował opublikować i czy Android to pokazał';

  @override
  String get ng_recent_notifications_empty =>
      'Nic jeszcze. Próby pojawią się tutaj, gdy odpowiedź, pytanie lub błąd miałyby cię powiadomić.';

  @override
  String get ng_notify_permission_granted => 'Przyznano uprawnienie';

  @override
  String get ng_notify_permission_denied => 'Odmówiono uprawnienia';

  @override
  String get ng_notify_master_on => 'Powiadomienia włączone';

  @override
  String get ng_notify_master_off => 'Powiadomienia wyłączone';

  @override
  String get ng_models_default => 'Domyślny model';

  @override
  String get ng_models_change => 'Zmień';

  @override
  String get ng_models_custom_endpoint =>
      'Działa na niestandardowym endpoincie. Zmień go na gatewayu.';

  @override
  String get ng_models_context_window => 'Okno kontekstu';

  @override
  String ng_models_token_count(String count) {
    return '$count tokenów';
  }

  @override
  String ng_models_context_override(String count) {
    return 'Ustawione na gatewayu. Wykryto automatycznie: $count tokenów.';
  }

  @override
  String get ng_models_max_output => 'Maksymalne wyjście';

  @override
  String get ng_models_input_price => 'Cena wejścia';

  @override
  String get ng_models_output_price => 'Cena wyjścia';

  @override
  String get ng_models_cache_price => 'Cena wejścia z cache';

  @override
  String ng_models_per_million(String price) {
    return '$price za 1 mln tokenów';
  }

  @override
  String ng_models_price_pair(String input, String output) {
    return '$input wej. · $output wyj. za 1 mln tokenów';
  }

  @override
  String get ng_models_free => 'Bezpłatny';

  @override
  String get ng_models_vision => 'Wizja';

  @override
  String get ng_models_reasoning => 'Rozumowanie';

  @override
  String get ng_models_fast => 'Tryb szybki';

  @override
  String get ng_models_in_use => 'W użyciu';

  @override
  String ng_models_count(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count modelu',
      many: '$count modeli',
      few: '$count modele',
      one: '$count model',
    );
    return '$_temp0';
  }

  @override
  String get ng_models_rate_limited => 'Limit zapytań';

  @override
  String get ng_models_plan_locked => 'Nie w twoim planie';

  @override
  String get ng_models_unsaved => 'Niezapisane zmiany';

  @override
  String get ng_models_discard => 'Odrzuć';

  @override
  String get ng_models_aux_hint =>
      'Zadania pomocnicze używają domyślnego modelu, chyba że przydzielisz im własny.';

  @override
  String get ng_models_uses_default => 'Używa domyślnego modelu';

  @override
  String get ng_models_thinking_level => 'Poziom rozumowania';

  @override
  String get ng_models_providers => 'Providerzy';

  @override
  String get ng_models_saved => 'Zapisano';

  @override
  String get ng_aux_vision => 'Wizja';

  @override
  String get ng_aux_vision_hint => 'Czyta obrazy i zrzuty ekranu';

  @override
  String get ng_aux_compression => 'Kompresja';

  @override
  String get ng_aux_compression_hint =>
      'Skraca długi czat, aby zmieścił się w oknie kontekstu';

  @override
  String get ng_aux_approval => 'Zatwierdzanie';

  @override
  String get ng_aux_approval_hint =>
      'Decyduje, czy polecenie można bezpiecznie uruchomić bez pytania';

  @override
  String get ng_aux_mcp => 'MCP';

  @override
  String get ng_aux_mcp_hint => 'Wybiera, których narzędzi MCP użyć';

  @override
  String get ng_aux_title_generation => 'Tytuły czatów';

  @override
  String get ng_aux_title_generation_hint => 'Nadaje nazwy nowym czatom';

  @override
  String get ng_aux_review => 'Przegląd';

  @override
  String get ng_aux_review_hint => 'Sprawdza pracę, gdy uruchomisz /review';

  @override
  String get ng_aux_voice_chat => 'Czat głosowy';

  @override
  String get ng_aux_voice_chat_hint => 'Odpowiada w trybie głosowym';

  @override
  String get ng_aux_triage_specifier => 'Wstępna ocena';

  @override
  String get ng_aux_triage_specifier_hint =>
      'Rozwija jednolinijkową kartę Kanbana w specyfikację';

  @override
  String get ng_aux_kanban_decomposer => 'Podział Kanbana';

  @override
  String get ng_aux_kanban_decomposer_hint =>
      'Dzieli kartę Kanbana na mniejsze zadania';

  @override
  String get ng_aux_profile_describer => 'Opisy profili';

  @override
  String get ng_aux_profile_describer_hint =>
      'Pisze krótki opis każdego profilu';

  @override
  String get ng_aux_curator => 'Kurator';

  @override
  String get ng_aux_curator_hint => 'Sprawdza, jak używane są umiejętności';

  @override
  String get appearance_save_failed => 'Nie udało się zapisać tej zmiany.';

  @override
  String get appearance_keep_which_theme => 'Który motyw zachować?';

  @override
  String get appearance_tour_back => 'Wstecz';

  @override
  String get appearance_tour_finish => 'Zakończ';

  @override
  String get appearance_tour_next => 'Dalej';

  @override
  String get appearance_tour_close => 'Zamknij samouczek';

  @override
  String get appearance_dismiss_tip => 'Odrzuć podpowiedź';

  @override
  String get appearance_search_settings => 'Szukaj w ustawieniach';

  @override
  String get appearance_search_show => 'Pokaż';

  @override
  String get appearance_no_matching_setting => 'Brak pasującego ustawienia.';

  @override
  String get appearance_replay_tour => 'Odtwórz samouczek';

  @override
  String get appearance_show_tips_again => 'Pokaż podpowiedzi ponownie';

  @override
  String get appearance_window_translucency_unavailable =>
      'Przezroczystość okna nie jest dostępna na tym hoście. Linux jej nie udostępnia, a wersje na Apple i Windows rysują nieprzezroczysty widok Fluttera.';

  @override
  String get appearance_imported_themes => 'Zaimportowane motywy';

  @override
  String get appearance_import_theme_file => 'Importuj plik motywu';

  @override
  String get appearance_remove_theme => 'Usuń motyw';

  @override
  String get appearance_chat_font => 'Czcionka czatu';

  @override
  String get appearance_terminal_font => 'Czcionka terminala';

  @override
  String get appearance_font_platform => 'Platforma';

  @override
  String get appearance_automatic => 'Automatycznie';

  @override
  String get appearance_force_left_to_right =>
      'Wymuś kierunek od lewej do prawej';

  @override
  String get appearance_force_right_to_left =>
      'Wymuś kierunek od prawej do lewej';

  @override
  String get appearance_user_bubble_opacity => 'Krycie bąbelka użytkownika';

  @override
  String get appearance_inline_embeds => 'Osadzenia w treści';

  @override
  String get appearance_inline_embeds_hint =>
      'Bogate podglądy ładują się z witryn zewnętrznych (YouTube, X, …). „Pytaj” pokazuje zastępnik, dopóki nie zezwolisz na każdy z nich; „Zawsze” ładuje je automatycznie; „Wyłączone” zostawia zwykłe linki.';

  @override
  String get appearance_embeds_ask => 'Pytaj';

  @override
  String get appearance_embeds_always => 'Zawsze';

  @override
  String get appearance_embeds_off => 'Wyłączone';

  @override
  String appearance_embeds_reset(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Zresetuj $count dozwolonej usługi',
      many: 'Zresetuj $count dozwolonych usług',
      few: 'Zresetuj $count dozwolone usługi',
      one: 'Zresetuj $count dozwoloną usługę',
    );
    return '$_temp0';
  }

  @override
  String get appearance_embed_load => 'Wczytaj';

  @override
  String appearance_embed_always_allow(String service) {
    return 'Zawsze zezwalaj na $service';
  }

  @override
  String get appearance_embed_loading => 'Ładowanie podglądu…';

  @override
  String appearance_embed_image_failed(String host) {
    return 'Nie udało się wczytać obrazu z $host. Dotknij, aby go otworzyć.';
  }

  @override
  String get appearance_embed_preview_unavailable => 'Podgląd niedostępny';

  @override
  String get appearance_emoji_reactions => 'Reakcje emoji';

  @override
  String get appearance_celebration_hearts => 'Świętowanie serduszkami';

  @override
  String get appearance_celebration_hearts_hint =>
      'Serduszko pojawia się, gdy odpowiedź przychodzi, kiedy cię nie ma.';

  @override
  String get appearance_pop_out_companion => 'Osobne okienko towarzysza';

  @override
  String get appearance_mosskip => 'Mosskip';

  @override
  String get appearance_emberbun => 'Emberbun';

  @override
  String get appearance_tideling => 'Tideling';

  @override
  String get appearance_my_hatchling => 'Mój wyklutek';

  @override
  String get appearance_at_rest => 'W spoczynku';

  @override
  String get appearance_working => 'Pracuje';

  @override
  String get appearance_thinking => 'Myśli';

  @override
  String get appearance_waiting_for_you => 'Czeka na ciebie';

  @override
  String get appearance_reply_ready => 'Odpowiedź gotowa';

  @override
  String get appearance_turn_failed => 'Tura nieudana';

  @override
  String get appearance_small => 'Mały';

  @override
  String get appearance_medium => 'Średni';

  @override
  String get appearance_large => 'Duży';

  @override
  String get appearance_hello => 'Cześć!';

  @override
  String get appearance_unread_reply => 'Nieprzeczytana odpowiedź';

  @override
  String get appearance_compose => 'Napisz';

  @override
  String get appearance_say_hello => 'Przywitaj się';

  @override
  String get appearance_pet_image_failed =>
      'Nie udało się otworzyć tego obrazu. Wybierz mniejszy plik PNG lub JPEG.';

  @override
  String get appearance_pet_companion => 'Towarzysz';

  @override
  String get appearance_pet_companion_hint =>
      'Pokazuj towarzysza podczas rozmowy.';

  @override
  String get appearance_adopt_a_companion => 'Adoptuj towarzysza';

  @override
  String get appearance_roam_when_idle => 'Wędrówki podczas bezczynności';

  @override
  String get appearance_pet_size => 'Rozmiar towarzysza';

  @override
  String get appearance_hatch_from_a_local_picture =>
      'Wykluj z lokalnego zdjęcia';

  @override
  String get appearance_pet_image_limits =>
      'Wybierz plik PNG lub JPEG (do 4 MiB, 4096 px na bok i 8 MP). Najpierw obejrzyj podgląd. Wyklucie zapisuje jeden portret 24 × 24 piksele i zastępuje poprzedniego wyklutka.';

  @override
  String get appearance_choose_picture => 'Wybierz zdjęcie';

  @override
  String get appearance_hatchling_preview => 'Podgląd wyklutka';

  @override
  String get appearance_hatch_and_adopt => 'Wykluj i adoptuj';

  @override
  String get appearance_discard_draft => 'Odrzuć szkic';

  @override
  String get appearance_forget_saved_hatchling =>
      'Zapomnij zapisanego wyklutka';

  @override
  String get appearance_radio => 'Radio';

  @override
  String appearance_radio_hint(String stations) {
    return 'Strumienie pochodzą prosto z $stations i startują dopiero po naciśnięciu Odtwórz. Wyszukiwanie stacji pozostaje na tym urządzeniu.';
  }

  @override
  String get appearance_radio_save_failed =>
      'Nie udało się zapisać ustawień radia.';

  @override
  String get appearance_choose_a_station => 'Wybierz stację';

  @override
  String get appearance_pause_radio => 'Wstrzymaj radio';

  @override
  String get appearance_play_radio => 'Odtwórz radio';

  @override
  String get appearance_next_station => 'Następna stacja';

  @override
  String get appearance_radio_trace_semantics =>
      'Aktywność strumienia. Poziomy dźwięku są niedostępne, więc ta linia pozostaje płaska.';

  @override
  String get appearance_radio_is_off => 'Radio jest wyłączone';

  @override
  String get appearance_paused => 'Wstrzymano';

  @override
  String get appearance_connecting => 'Łączenie…';

  @override
  String get appearance_live => 'Na żywo';

  @override
  String get appearance_stream_unavailable => 'Strumień niedostępny';

  @override
  String appearance_now_playing(String credit) {
    return 'Teraz gra: $credit';
  }

  @override
  String get appearance_audio_only_waveform_unavailable =>
      'Tylko dźwięk · przebieg niedostępny';

  @override
  String get appearance_volume => 'Głośność';

  @override
  String get appearance_search_presets => 'Gotowe wyszukiwania';

  @override
  String get appearance_no_stations_found => 'Nie znaleziono stacji';

  @override
  String appearance_unpin_station(String station) {
    return 'Odepnij stację: $station';
  }

  @override
  String appearance_pin_station(String station) {
    return 'Przypnij stację: $station';
  }

  @override
  String get appearance_radio_picker_metadata_notice =>
      'Gdy ten wybór jest otwarty, odtwarzane stacje mogą przekazywać szczegóły utworu bezpośrednio od nadawcy.';

  @override
  String get appearance_message_from_your_companion =>
      'Wiadomość od twojego towarzysza';

  @override
  String get appearance_send_to_the_open_chat => 'Wyślij do otwartego czatu';

  @override
  String get appearance_tour_theme_body =>
      'Zaimportuj motyw kolorów VS Code z pliku na tym urządzeniu, a potem wybierz wariant, który chcesz zachować.';

  @override
  String get appearance_tour_fonts_title => 'Czcionki do czytania';

  @override
  String get appearance_tour_fonts_body =>
      'Proza w czacie i kod w terminalu używają osobnych krojów dołączonych do Ares.';

  @override
  String get appearance_tour_direction_title => 'Kierunek transkrypcji';

  @override
  String get appearance_tour_direction_body =>
      'Zostaw to na automatycznym albo wymuś kierunek transkrypcji od lewej do prawej lub od prawej do lewej.';

  @override
  String get appearance_tour_pet_title => 'Towarzysz';

  @override
  String get appearance_tour_pet_body =>
      'Towarzysz jest wyłączony, dopóki kogoś nie adoptujesz. Osobne okienko dodaje małe pole wiadomości.';

  @override
  String get appearance_tour_radio_body =>
      'Radio pozostaje wyłączone, dopóki go nie włączysz. Strumień otwiera dopiero odtwarzanie.';

  @override
  String get appearance_tip_theme =>
      'Zaimportowane motywy zastępują wbudowaną paletę, dopóki nie wyczyścisz wyboru. Zachowywane są tylko kolory.';

  @override
  String get appearance_tip_pet =>
      'Towarzysz zapisuje na tym urządzeniu jeden mały portret. Nie wysyła zdjęcia, z którego wykluwasz.';

  @override
  String get appearance_theme_import_failed =>
      'Nie udało się zaimportować tego motywu. Wybierz motyw kolorów VS Code zapisany w pliku .vsix, .json lub .jsonc.';

  @override
  String get render_widget_file_truncated =>
      'Odczytano tylko początek tego pliku, więc widget może być niekompletny.';

  @override
  String get setup_beat_title => 'Konfiguracja';

  @override
  String setup_beat_use_name(String name) {
    return 'Użyj $name';
  }

  @override
  String get setup_beat_name_hint => 'Jak Hermes ma się do ciebie zwracać?';

  @override
  String get setup_beat_on_computer =>
      'Ten krok wykonuje się w Hermesie na komputerze, na którym działa. Dalej zachowuje to, co tam ustawiono.';

  @override
  String get setup_beat_not_waiting =>
      'Ta karta konfiguracji nie czeka już na odpowiedź.';

  @override
  String get catalog_kind_plugin => 'Wtyczka';

  @override
  String get catalog_kind_skill => 'Umiejętność';

  @override
  String get catalog_kind_mcp => 'Serwer MCP';

  @override
  String get catalog_tier_official => 'Oficjalna';

  @override
  String get catalog_tier_verified => 'Zweryfikowana';

  @override
  String get catalog_tier_community => 'Społecznościowa';

  @override
  String get catalog_install => 'Zainstaluj';

  @override
  String get catalog_waiting => 'Czeka na twój wybór';

  @override
  String get catalog_installed => 'Zainstalowano';

  @override
  String get catalog_installed_off => 'Zainstalowano, nie włączono';

  @override
  String get catalog_skipped => 'Pominięto';

  @override
  String get catalog_not_installed => 'Nie zainstalowano';

  @override
  String catalog_target_profile(String profile) {
    return 'Instaluje się w profilu $profile';
  }

  @override
  String catalog_source(String repo, String sha) {
    return '$repo przy $sha';
  }

  @override
  String catalog_scan(String status, String summary) {
    return 'Skan bezpieczeństwa: $status. $summary';
  }

  @override
  String catalog_requires_hermes(String range) {
    return 'Wymaga Hermesa $range';
  }

  @override
  String catalog_skill_ready(String name) {
    return 'Umiejętność $name jest gotowa do użycia';
  }

  @override
  String catalog_missing_env(String names) {
    return 'Nadal wymaga: $names';
  }

  @override
  String catalog_server_error(String name, String error) {
    return '$name nie połączył się: $error';
  }

  @override
  String get catalog_send_failed =>
      'Nie wysłano twojego wyboru. Spróbuj ponownie.';

  @override
  String get attachment_video_speed => 'Szybkość odtwarzania';

  @override
  String get catalog_installing => 'Instalowanie…';

  @override
  String get catalog_phase_downloading => 'Pobieranie…';

  @override
  String get catalog_phase_python_packages => 'Instalowanie pakietów Pythona…';

  @override
  String get catalog_phase_loading_tools => 'Wczytywanie narzędzi…';

  @override
  String get setup_beat_send_failed =>
      'Nie wysłano twojej odpowiedzi. Spróbuj ponownie.';

  @override
  String catalog_tool_count(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count narzędzia',
      many: '$count narzędzi',
      few: '$count narzędzia',
      one: '$count narzędzie',
    );
    return '$_temp0';
  }

  @override
  String get render_svg_not_drawn => 'Ten SVG nie został narysowany.';

  @override
  String get render_notes_directive => 'Dyrektywa notatek';

  @override
  String get render_maths_source => 'Źródło wzoru';

  @override
  String get render_inline_maths_source => 'Źródło wzoru w tekście';

  @override
  String get render_sequence_outline => 'Zarys sekwencji';

  @override
  String get render_diagram_outline => 'Zarys diagramu';

  @override
  String render_revision_of(int index, int count) {
    return 'Wersja $index z $count';
  }

  @override
  String get render_previous_revision => 'Poprzednia wersja';

  @override
  String get render_next_revision => 'Następna wersja';

  @override
  String get render_show_rendered => 'Wyrenderowane';

  @override
  String get render_show_source => 'Źródło';

  @override
  String render_copied_file(String name) {
    return 'Skopiowano $name';
  }

  @override
  String render_copy_file(String name) {
    return 'Kopiuj $name';
  }

  @override
  String get render_artifact_too_long =>
      'Ten artefakt jest za długi, aby pokazać go tu jako stronę.';

  @override
  String get render_active_content_removed =>
      'Usunięto skrypty, ramki i zewnętrzne adresy.';

  @override
  String render_widget_file(String file) {
    return 'Widget $file';
  }

  @override
  String get render_widget_runs_as_text =>
      'Działa jako tekst w tym czacie. Skrypty i zewnętrzne ramki są usuwane.';

  @override
  String get render_load_widget => 'Wczytaj widget';

  @override
  String get render_widget_open_browser => 'Otwórz w przeglądarce';

  @override
  String get render_widget_browser_failed =>
      'Nie udało się otworzyć przeglądarki.';

  @override
  String get render_not_html_widget => 'Ten plik nie jest widgetem HTML.';

  @override
  String get render_widget_sent => 'Wysłano do tego czatu';

  @override
  String get render_widget_not_sent => 'Nie wysłano do tego czatu';

  @override
  String get render_widget_throttled =>
      'Odczekaj chwilę przed ponownym wysłaniem';

  @override
  String get render_widget_too_long =>
      'To żądanie jest za długie, aby je wysłać';

  @override
  String get render_widget_no_gesture => 'Dotknij elementu widgetu, aby wysłać';

  @override
  String get render_widget_invalid => 'Nie udało się wysłać tego żądania';

  @override
  String get render_inspected_image => 'Obejrzany obraz';

  @override
  String get render_contributions => 'Kontrybucje';

  @override
  String get render_contributions_intro =>
      'Tylko kontrybucje wkompilowane w Ares mogą dodać coś do odpowiedzi. Tekst z czatu nie może żadnej zarejestrować, a przyznanie obowiązuje tylko w tym połączeniu.';

  @override
  String render_grant_plugin(String name) {
    return 'Przyznaj $name';
  }

  @override
  String render_revoke_plugin(String name) {
    return 'Odbierz $name';
  }

  @override
  String render_plugin_slots(String directive) {
    return 'karty odpowiedzi dla ::$directive';
  }

  @override
  String get render_plugin_notes => 'Notatki';

  @override
  String get catalog_scan_passed => 'zaliczony';

  @override
  String get catalog_scan_warnings => 'znaleziono ostrzeżenia';

  @override
  String get catalog_scan_failed => 'nieudany';

  @override
  String get deployment_token_label => 'Token wdrożenia (opcjonalnie)';

  @override
  String get deployment_token_helper =>
      'Dla tokenów sesji Hermes Dashboard wysyłanych jako X-Hermes-Session-Token. Nie jest przechowywany w preferencjach jawnym tekstem.';

  @override
  String get deployment_token_hint => 'Token sesji dashboardu';

  @override
  String get custom_headers_label => 'Własne nagłówki (opcjonalnie)';

  @override
  String get custom_headers_helper =>
      'Po jednym w wierszu, np. X-Custom: value. Zabronione nagłówki są odrzucane.';

  @override
  String get custom_headers_hint => 'np. X-Custom-Header: value';

  @override
  String get desktop_tray_open => 'Otwórz Ares';

  @override
  String get desktop_tray_new_chat => 'Nowy czat';

  @override
  String get desktop_tray_quick_entry => 'Szybkie wprowadzanie…';

  @override
  String get desktop_tray_pause_notifications => 'Wstrzymaj powiadomienia';

  @override
  String get desktop_tray_quit => 'Zakończ Ares';

  @override
  String get desktop_integration_title => 'Integracja z pulpitem';

  @override
  String get desktop_tray_setting =>
      'Pokazuj Ares w zasobniku lub na pasku menu';

  @override
  String get desktop_tray_setting_help =>
      'Otwórz Ares, zacznij czat, otwórz szybkie wprowadzanie, wstrzymaj powiadomienia lub zakończ z ikony.';

  @override
  String get desktop_close_to_tray_setting =>
      'Działaj dalej w zasobniku po zamknięciu okna';

  @override
  String get desktop_tray_unsupported =>
      'Ten pulpit nie ma zasobnika systemowego, z którego Ares może korzystać.';

  @override
  String get quick_entry_title => 'Szybkie wprowadzanie';

  @override
  String get quick_entry_hint => 'Wpisz prompt dla Aresa…';

  @override
  String get quick_entry_submit => 'Wstaw do pola wiadomości';

  @override
  String get quick_entry_never_sends =>
      'Enter wstawia tekst do pola wiadomości czatu. Nic nie zostanie wysłane, dopóki nie naciśniesz Wyślij.';

  @override
  String get quick_entry_unavailable =>
      'Nie udało się otworzyć szybkiego wprowadzania. Spróbuj ponownie.';

  @override
  String get desktop_hotkey_setting => 'Skrót szybkiego wprowadzania';

  @override
  String desktop_hotkey_help(String shortcut) {
    return 'Naciśnij $shortcut w dowolnym miejscu, aby otworzyć szybkie wprowadzanie.';
  }

  @override
  String desktop_hotkey_conflict(String shortcut) {
    return 'Inna aplikacja używa już $shortcut. Wybierz inny skrót.';
  }

  @override
  String get desktop_hotkey_unsupported =>
      'Ten pulpit nie pozwala aplikacjom rejestrować skrótu globalnego (na przykład na Waylandzie).';

  @override
  String get desktop_hotkey_no_modifier => 'Dodaj Cmd, Ctrl lub Alt.';

  @override
  String get desktop_hotkey_super_key =>
      'Klawisz Windows lub Super jest zarezerwowany dla systemu.';

  @override
  String get desktop_hotkey_reserved => 'System używa już tego skrótu.';

  @override
  String desktop_hotkey_in_app(String action) {
    return 'Ares używa już tego skrótu do akcji „$action”.';
  }

  @override
  String get desktop_hotkey_change => 'Zmień';

  @override
  String get desktop_hotkey_reset => 'Przywróć domyślny';

  @override
  String get capture_screen_action => 'Przechwyć ekran';

  @override
  String get capture_screen_help =>
      'Dodaje zrzut ekranu do wiadomości jako szkic. Nic nie zostanie wysłane, dopóki nie naciśniesz Wyślij.';

  @override
  String get capture_screen_unavailable =>
      'Przechwytywanie ekranu nie jest dostępne na tym pulpicie.';

  @override
  String get capture_screen_failed =>
      'Nie udało się przechwycić ekranu. Spróbuj ponownie.';

  @override
  String get capture_permission_title => 'Zezwól na nagrywanie ekranu';

  @override
  String get capture_permission_body =>
      'Aby przechwycić okno, Ares potrzebuje uprawnienia do nagrywania ekranu. Włącz Ares w Ustawieniach systemowych > Prywatność i bezpieczeństwo > Nagrywanie ekranu, a potem spróbuj ponownie.';

  @override
  String get capture_open_settings => 'Otwórz Ustawienia systemowe';

  @override
  String get keep_awake_title => 'Nie pozwól komputerowi zasnąć';

  @override
  String get keep_awake_title_mobile => 'Nie wygaszaj ekranu';

  @override
  String get keep_awake_mode_off => 'Wyłączone';

  @override
  String get keep_awake_mode_while_working => 'Podczas pracy';

  @override
  String get keep_awake_mode_always => 'Zawsze';

  @override
  String get keep_awake_off_help =>
      'Nigdy nie blokuj usypiania systemu (domyślnie).';

  @override
  String get keep_awake_while_working_help =>
      'Blokuj usypianie z bezczynności tylko podczas trwania tury agenta.';

  @override
  String get keep_awake_always_help =>
      'Blokuj usypianie z bezczynności, gdy Ares jest otwarty na tym urządzeniu.';

  @override
  String get keep_awake_off_help_mobile =>
      'Pozwól ekranowi wygasać jak zwykle (domyślnie).';

  @override
  String get keep_awake_while_working_help_mobile =>
      'Nie wygaszaj ekranu, gdy trwa tura agenta i Ares jest otwarty.';

  @override
  String get keep_awake_always_help_mobile =>
      'Nie wygaszaj ekranu, gdy Ares jest otwarty.';

  @override
  String get ng_token_gateway_has_no_sign_in =>
      'Ten gateway nie ma logowania, więc nie może sprawdzić tokenu wdrożenia. Włącz uwierzytelnianie dashboardu na hoście (lub zaktualizuj Hermesa), a potem spróbuj ponownie.';

  @override
  String get palette_open => 'Paleta poleceń aplikacji';

  @override
  String get palette_no_matches => 'Brak pasujących akcji';

  @override
  String get palette_filter_hint => 'Wpisz, aby filtrować akcje…';

  @override
  String get palette_keys_move => '↑↓ – poruszanie';

  @override
  String get palette_keys_run => 'Enter – uruchom';

  @override
  String get palette_keys_close => 'Esc – zamknij';

  @override
  String get palette_search_sessions => 'Szukaj sesji';

  @override
  String get palette_scheduled_crons => 'Zaplanowane / zadania cron';

  @override
  String get palette_capabilities_skills => 'Możliwości i umiejętności';

  @override
  String get palette_insights_usage => 'Statystyki i zużycie';

  @override
  String get palette_more_projects => 'Więcej i projekty';

  @override
  String get deeplink_chat_not_found =>
      'Nie znaleziono czatu na liście. Możliwe, że jeszcze się nie wczytał.';

  @override
  String get keyboard_shortcuts_title => 'Skróty klawiszowe';

  @override
  String get shortcuts_reset_all => 'Przywróć wszystkie';

  @override
  String get shortcuts_reset_to_default => 'Przywróć domyślny';

  @override
  String get composer_enter_newline_title => 'Enter dodaje nowy wiersz';

  @override
  String composer_enter_newline_subtitle(String shortcut) {
    return 'Wysyłaj skrótem $shortcut. Shift+Enter zawsze dodaje nowy wiersz.';
  }

  @override
  String get shortcut_action_command_palette => 'Paleta poleceń';

  @override
  String get shortcut_action_new_chat => 'Nowy czat';

  @override
  String get shortcut_action_search => 'Szukaj';

  @override
  String get shortcut_action_settings => 'Ustawienia';

  @override
  String shortcut_action_go_to_tab(int number) {
    return 'Przejdź do karty $number';
  }

  @override
  String shortcuts_conflict(String first, String second, String chord) {
    return 'Konflikt: „$first” i „$second” używają skrótu $chord. Skrót niestandardowy zachowuje wartość domyślną, dopóki nie zmienisz jednego z nich.';
  }

  @override
  String shortcuts_editor_title(String action) {
    return 'Skrót: $action';
  }

  @override
  String get shortcuts_editor_help =>
      'Naciśnij kombinację klawiszy albo wybierz modyfikatory i klawisz poniżej:';

  @override
  String get shortcuts_editor_needs_modifier =>
      'Wybierz przynajmniej Cmd/Meta, Ctrl lub Alt, aby pisanie w polu wiadomości pozostało bez zmian.';

  @override
  String shortcuts_text_editing_warning(String chord) {
    return '$chord to skrót edycji tekstu (kopiowanie, wklejanie, wycinanie, cofanie, ponawianie lub zaznaczanie wszystkiego). Przypisanie go tutaj odbiera go polom tekstowym.';
  }

  @override
  String shortcuts_text_editing_in_use(String action, String chord) {
    return '„$action” używa $chord, skrótu edycji tekstu. Pola tekstowe tracą go, dopóki jest tu przypisany.';
  }

  @override
  String custom_headers_problem_format(int line) {
    return 'Wiersz $line: oczekiwano „Nazwa: Wartość”';
  }

  @override
  String custom_headers_problem_missing_name(int line) {
    return 'Wiersz $line: brak nazwy nagłówka';
  }

  @override
  String custom_headers_problem_invalid_name(int line, String name) {
    return 'Wiersz $line: nieprawidłowa nazwa nagłówka „$name”';
  }

  @override
  String custom_headers_problem_reserved(int line, String name) {
    return 'Wiersz $line: „$name” jest zarezerwowany i nie może być przekazany';
  }

  @override
  String custom_headers_problem_empty_value(int line) {
    return 'Wiersz $line: pusta wartość nagłówka';
  }

  @override
  String get ng_enter_a_deployment_token => 'Wpisz token sesji wdrożenia.';

  @override
  String get ng_custom_headers => 'Własne nagłówki';

  @override
  String get ng_custom_headers_help =>
      'Dodatkowe nagłówki HTTP dla tego gatewaya (Nazwa: Wartość, po jednym w wierszu), wysyłane w jego wywołaniach REST i WebSocket. Są przechowywane w bezpiecznym magazynie poświadczeń. Nagłówki uwierzytelniania i nagłówki hop-by-hop są odrzucane.';

  @override
  String get ng_use_a_deployment_token => 'Użyj tokenu sesji wdrożenia';

  @override
  String get ng_sign_in_with_deployment_token =>
      'Zaloguj się tokenem wdrożenia';

  @override
  String get ng_signed_in_with_deployment_token =>
      'Zalogowano tokenem wdrożenia.';

  @override
  String get auto_speak_replies_title =>
      'Automatycznie czytaj odpowiedzi na głos';

  @override
  String get auto_speak_replies_subtitle =>
      'Czyta każdą nową odpowiedź na głos po zakończeniu tury. Domyślnie wyłączone; przełącznik czytania odpowiedzi w czacie nadal działa.';

  @override
  String get ng_auto_read_replies_title => 'Automatyczne czytanie odpowiedzi';

  @override
  String get ng_auto_read_replies_subtitle =>
      'Czyta każdą nową odpowiedź na głos po zakończeniu tury. Domyślnie wyłączone.';

  @override
  String get barge_in_title => 'Wtrącanie się';

  @override
  String get barge_in_subtitle =>
      'Mów przez odpowiedź, aby ją przerwać. Mikrofon pozostaje włączony, gdy odpowiedzi są czytane na głos.';

  @override
  String get barge_in_mic_live =>
      'Mikrofon włączony: mów, aby przerwać odpowiedź';

  @override
  String get ng_barge_in_title => 'Przerywanie';

  @override
  String get ng_barge_in_subtitle =>
      'Mów w trakcie odpowiedzi, aby ją przerwać. Mikrofon pozostaje włączony, gdy odpowiedzi są czytane na głos.';

  @override
  String get ng_barge_in_mic_live =>
      'Mikrofon włączony: mów, aby przerwać odpowiedź';

  @override
  String get wake_word_title => 'Słowo aktywujące';

  @override
  String get wake_word_subtitle =>
      'Wykrywanie słowa aktywującego w trybie głośnomówiącym na gatewayu. Domyślnie wyłączone; dźwięk z mikrofonu jest przesyłany tylko wtedy, gdy aktywne jest przechwytywanie po stronie klienta.';

  @override
  String wake_word_listening(String phrase) {
    return 'Nasłuchiwanie słowa aktywującego „$phrase”';
  }

  @override
  String wake_word_paused(String phrase) {
    return 'Słowo aktywujące „$phrase” – wstrzymane';
  }

  @override
  String wake_word_off(String phrase) {
    return 'Słowo aktywujące „$phrase” – wyłączone';
  }

  @override
  String get wake_word_arming => 'Uzbrajanie słowa aktywującego…';

  @override
  String get wake_word_stop => 'Zatrzymaj słowo aktywujące';

  @override
  String get wake_word_rearm => 'Uzbrój ponownie';

  @override
  String get wake_word_capture_mode => 'Tryb przechwytywania';

  @override
  String get wake_word_capture_auto => 'Automatyczny';

  @override
  String get wake_word_capture_client => 'Mikrofon tego urządzenia';

  @override
  String get wake_word_capture_local => 'Mikrofon hosta gatewaya';

  @override
  String get wake_word_capture_unavailable =>
      'Ten gateway nie pozwala aplikacjom zmieniać trybu przechwytywania. Ustaw wake_word.capture w konfiguracji Hermesa na hoście gatewaya.';

  @override
  String get wake_word_input_device => 'Mikrofon wejściowy';

  @override
  String get wake_word_default_device => 'Domyślne urządzenie systemowe';

  @override
  String get ng_wake_word_title => 'Słowo aktywujące';

  @override
  String get ng_wake_word_subtitle =>
      'Wykrywanie słowa aktywującego w trybie głośnomówiącym na gatewayu. Domyślnie wyłączone.';

  @override
  String get voice_engine_title => 'Silnik rozmów głosowych';

  @override
  String get voice_engine_subtitle =>
      'Wybierz, jak rozmowy głosowe w trybie głośnomówiącym działają w tym profilu gatewaya.';

  @override
  String get voice_engine_chained =>
      'Kaskadowy (rozpoznawanie mowy → Hermes → mowa)';

  @override
  String get voice_engine_chained_short => 'Kaskadowy';

  @override
  String get voice_engine_live => 'GPT-Live (głos w czasie rzeczywistym)';

  @override
  String get voice_engine_live_short => 'GPT-Live';

  @override
  String get voice_engine_live_needs_key =>
      'Skonfiguruj klucz API OpenAI na hoście gatewaya, aby włączyć GPT-Live.';

  @override
  String voice_engine_fallback_chained(String reason) {
    return 'GPT-Live niedostępny ($reason) – używany jest głos kaskadowy.';
  }

  @override
  String get voice_live_start => 'Rozpocznij rozmowę głosową';

  @override
  String get voice_live_stop => 'Zakończ rozmowę głosową';

  @override
  String get voice_live_mute => 'Wycisz mikrofon';

  @override
  String get voice_live_unmute => 'Wyłącz wyciszenie';

  @override
  String get voice_live_interrupt => 'Przerwij lub odpowiedz teraz';

  @override
  String get voice_live_listening => 'Nasłuchiwanie';

  @override
  String get voice_live_speaking => 'Mówienie';

  @override
  String get voice_live_thinking => 'Myślenie';

  @override
  String get voice_live_muted => 'Wyciszony';

  @override
  String get voice_live_ended_connection_lost =>
      'Sesja głosowa na żywo utraciła połączenie.';

  @override
  String get voice_live_ended_closed =>
      'Sesja głosowa na żywo została zamknięta przez usługę.';

  @override
  String wake_word_other_profile(String profile) {
    return 'To słowo aktywujące należy do profilu „$profile”. Otwórz połączenie z tym profilem, aby na nie odpowiedzieć.';
  }

  @override
  String get wake_word_reason_disabled => 'Wyłączone – dotknij, aby włączyć';

  @override
  String get wake_word_reason_surface =>
      'Ograniczone do innej powierzchni (konfiguracja wake_word.surface)';

  @override
  String get wake_word_reason_owned =>
      'Inna powierzchnia przejęła nasłuchiwanie słowa aktywującego';

  @override
  String wake_word_reason_owned_by(String surface) {
    return 'Inna powierzchnia ($surface) przejęła nasłuchiwanie słowa aktywującego';
  }

  @override
  String get wake_word_reason_unavailable =>
      'Słowo aktywujące niedostępne na tym gatewayu';

  @override
  String get wake_word_reason_permission_denied =>
      'Odmowa dostępu do mikrofonu';

  @override
  String get wake_word_reason_permission_required =>
      'Wymagane uprawnienie do mikrofonu – dotknij, aby włączyć';

  @override
  String get voice_live_not_enabled =>
      'GPT-Live nie jest włączony dla tego profilu.';

  @override
  String get voice_live_not_available => 'GPT-Live jest niedostępny';

  @override
  String voice_live_start_failed(String error) {
    return 'Nie udało się uruchomić GPT-Live: $error';
  }

  @override
  String voice_direct_stt_timeout(String seconds, String provider) {
    return 'Transkrypcja przekroczyła limit czasu po $seconds s ($provider nie odpowiedział)';
  }

  @override
  String voice_direct_stt_error(String provider, String status) {
    return 'Błąd STT $provider (HTTP $status)';
  }

  @override
  String voice_direct_tts_failed(String provider) {
    return 'Żądanie TTS $provider nie powiodło się';
  }

  @override
  String voice_direct_tts_error(String provider, String status) {
    return 'Błąd TTS $provider (HTTP $status)';
  }

  @override
  String ng_voice_tts_timeout(String provider, String seconds) {
    return '$provider nie odpowiedział w ciągu $seconds s, więc czytanie na głos zostało zatrzymane';
  }

  @override
  String ng_voice_tts_unreachable(String provider) {
    return 'Nie można połączyć się z $provider, aby czytać na głos. Sprawdź połączenie tego urządzenia.';
  }

  @override
  String ng_voice_tts_key_rejected(String provider, String status) {
    return '$provider odrzucił klucz API głosu (HTTP $status). Sprawdź klucz na serwerze Hermes.';
  }

  @override
  String ng_voice_tts_rate_limited(String provider) {
    return '$provider ogranicza teraz żądania głosowe (HTTP 429). Spróbuj ponownie za chwilę.';
  }

  @override
  String get ng_voice_stream_segments_title => 'Zaczynaj mówić szybciej';

  @override
  String get ng_voice_stream_segments_subtitle =>
      'Czytaj długie odpowiedzi fragmentami, aby odtwarzanie zaczęło się, zanim reszta będzie gotowa';

  @override
  String get ng_voice_highlight_title => 'Wyróżniaj czytane zdanie';

  @override
  String get ng_voice_highlight_subtitle =>
      'Podczas czytania długiej odpowiedzi pokazuj pod nią aktualnie czytany fragment';

  @override
  String ng_voice_segment_progress(String current, String total) {
    return 'Część $current z $total';
  }

  @override
  String ng_wake_status_listening(String phrase) {
    return 'Nasłuchiwanie („$phrase”)';
  }

  @override
  String ng_wake_status_off(String phrase) {
    return 'Wyłączone („$phrase”)';
  }

  @override
  String ng_wire_setting_unavailable(Object setting) {
    return 'Zmiana $setting nie jest jeszcze dostępna na współdzielonym gatewayu';
  }

  @override
  String ng_wire_method_unavailable(Object method) {
    return '$method nie jest jeszcze obsługiwana na współdzielonym gatewayu';
  }

  @override
  String ng_wire_session_options_unsupported(Object options) {
    return 'Kanoniczny gateway nie obsługuje jawnych opcji sesji: $options';
  }

  @override
  String get ng_wire_prompt_stale =>
      'Prompt jest nieaktualny lub niedostępny; połącz się ponownie przed odpowiedzią';

  @override
  String get ng_wire_revision_unavailable =>
      'Wersja sesji niedostępna; otwórz sesję ponownie przed edycją metadanych';

  @override
  String get ng_wire_generation_unavailable =>
      'Tożsamość wykonania sesji niedostępna; połącz się ponownie przed tym poleceniem';

  @override
  String get ng_wire_message_not_saved =>
      'Ta wiadomość nie jest jeszcze zapisana; poczekaj, aż zostanie utrwalona, i spróbuj ponownie utworzyć od niej gałąź';

  @override
  String get ng_wire_not_available =>
      'Jeszcze niedostępne na współdzielonym gatewayu';

  @override
  String get edit_turn_title => 'Edytować ten prompt?';

  @override
  String get edit_turn_body =>
      'Prompt zostanie uruchomiony ponownie od tego miejsca. Późniejsze tury zostaną zarchiwizowane.';

  @override
  String get edit_turn_send => 'Wyślij';

  @override
  String get restore_turn_title => 'Przywrócić do tego punktu kontrolnego?';

  @override
  String get restore_turn_body =>
      'Wszystko po tym prompcie zostanie usunięte z rozmowy, a prompt zostanie uruchomiony ponownie od tego miejsca.';

  @override
  String get restore_turn_confirm => 'Przywróć i uruchom ponownie';

  @override
  String get edit_turn_later_turns_body =>
      'Spowoduje to zarchiwizowanie późniejszych tur w rozmowie. Kontynuować?';

  @override
  String get session_history => 'Historia sesji';

  @override
  String get import_claude_or_codex => 'Importuj z Claude lub Codex';

  @override
  String get ng_session_history => 'Historia sesji';

  @override
  String get ng_import_claude_or_codex => 'Importuj z Claude lub Codex';

  @override
  String get ng_edit_and_resend => 'Edytuj i wyślij ponownie';

  @override
  String get ng_restore_turn_confirm => 'Przywróć i uruchom ponownie';

  @override
  String get rewind_target_unsaved =>
      'Ta wiadomość nie jest jeszcze zapisana. Poczekaj, aż zostanie utrwalona, i edytuj ją ponownie.';

  @override
  String get rewind_turn_busy =>
      'Bieżąca odpowiedź jeszcze się nie zatrzymała, więc nic nie wysłano. Spróbuj ponownie za chwilę.';

  @override
  String get rewind_session_changed =>
      'Ten czat zmienił się od czasu otwarcia go tutaj, więc nic nie usunięto ani nie wysłano. Otwórz go ponownie i spróbuj jeszcze raz.';

  @override
  String get history_lineage => 'Powiązane czaty';

  @override
  String get history_lineage_none =>
      'Ten czat nie ma odgałęzień ani gałęzi równorzędnych.';

  @override
  String get history_lineage_unavailable =>
      'Nie udało się odczytać powiązanych czatów z tego gatewaya.';

  @override
  String get history_lineage_parent => 'Nadrzędny';

  @override
  String get history_lineage_sibling => 'Równorzędny';

  @override
  String get history_lineage_fork => 'Odgałęzienie';

  @override
  String get history_messages => 'Wiadomości';

  @override
  String get history_messages_hint =>
      'Wybierz zapisaną wiadomość, aby się od niej odgałęzić lub przewinąć do niej.';

  @override
  String get history_messages_none => 'Brak zapisanych wiadomości.';

  @override
  String get history_messages_unavailable =>
      'Nie udało się odczytać zapisanych wiadomości. Otwórz ten czat i odśwież.';

  @override
  String get history_role_user => 'Ty';

  @override
  String get history_role_assistant => 'Hermes';

  @override
  String get history_branch_here => 'Odgałęź tutaj';

  @override
  String get history_rewind_here => 'Przewiń do tego miejsca';

  @override
  String get history_branch_title => 'Odgałęź od tej wiadomości';

  @override
  String get history_branch_body =>
      'Utworzy to nowy czat zawierający historię do wybranej wiadomości włącznie. Bieżący czat pozostaje bez zmian.';

  @override
  String get history_rewind_title => 'Przewiń do tej wiadomości';

  @override
  String get history_rewind_body =>
      'Wiadomości od wybranej włącznie zostaną usunięte z tego czatu. Pliki na komputerze nie zostaną zmienione. Ich przywrócenie to osobna akcja punktu kontrolnego.';

  @override
  String history_branched(String id) {
    return 'Utworzono odgałęzienie $id';
  }

  @override
  String get history_open_chat => 'Otwórz czat';

  @override
  String get history_mutate_unsupported =>
      'Odgałęzianie i przewijanie wymagają Hermesa 0.23 lub nowszego na tym gatewayu.';

  @override
  String get history_checkpoints => 'Punkty kontrolne';

  @override
  String get history_checkpoints_none =>
      'Ta sesja nie ma punktów kontrolnych systemu plików.';

  @override
  String get history_checkpoints_unavailable =>
      'Punkty kontrolne nie są dostępne na tym gatewayu.';

  @override
  String get history_diff_none => 'Brak różnic.';

  @override
  String get history_diff_loading => 'Ładowanie zmian…';

  @override
  String get history_diff_failed =>
      'Nie udało się wczytać zmian, więc nie można jeszcze przywrócić tego punktu kontrolnego.';

  @override
  String get history_restore_checkpoint => 'Przywróć punkt kontrolny';

  @override
  String get history_restore_title => 'Przywróć ten punkt kontrolny';

  @override
  String get history_restore_body =>
      'Pliki zmienione przez agenta od tego punktu kontrolnego wrócą do stanu z tamtego momentu. Twoje własne zmiany zostaną zachowane. Późniejsze wiadomości czatu również mogą zostać usunięte. Rozmowa nie jest odgałęziana.';

  @override
  String get history_restore_body_all =>
      'Każdy plik w folderze sesji wróci do tego punktu kontrolnego, łącznie z twoimi własnymi zmianami. Późniejsze wiadomości czatu również mogą zostać usunięte. Rozmowa nie jest odgałęziana.';

  @override
  String get history_restore_own_edits => 'Przywróć także moje własne zmiany';

  @override
  String get history_restored => 'Przywrócono punkt kontrolny.';

  @override
  String history_restored_removed(int count) {
    return 'Przywrócono punkt kontrolny. Usunięto wiadomości czatu: $count.';
  }

  @override
  String get history_export => 'Eksportuj';

  @override
  String get history_export_redact => 'Zamaskuj tokeny';

  @override
  String get history_export_action => 'Eksportuj transkrypcję';

  @override
  String get history_export_saved => 'Zapisano transkrypcję.';

  @override
  String get history_export_unsupported =>
      'Eksport wymaga Hermesa 0.23 lub nowszego na tym gatewayu.';

  @override
  String get history_import_unsupported =>
      'Ten gateway nie obsługuje importu z Claude i Codex.';

  @override
  String history_import_destination(String profile) {
    return 'Profil docelowy: $profile.';
  }

  @override
  String history_import_reading(String host, String profile, int count) {
    return 'Odczytywanie z $host · Profil docelowy: $profile. Nie udało się odczytać logów: $count.';
  }

  @override
  String get history_import_all => 'Wszystkie';

  @override
  String history_import_scan_failed(String reason) {
    return 'Nie udało się przeskanować sesji hosta: $reason';
  }

  @override
  String get history_import_none =>
      'Nie znaleziono sesji Claude Code ani Codex na tym hoście.';

  @override
  String get history_import_no_match => 'Brak pasujących sesji hosta.';

  @override
  String history_import_preview_failed(String reason) {
    return 'Nie udało się wyświetlić podglądu sesji: $reason';
  }

  @override
  String get history_import_open => 'Otwórz zaimportowaną sesję';

  @override
  String get history_import_action => 'Importuj wybraną sesję';

  @override
  String get history_import_title => 'Importuj tę sesję';

  @override
  String history_import_body(String profile) {
    return 'Skopiuj tę sesję Claude lub Codex do profilu „$profile” na tym gatewayu.';
  }

  @override
  String history_import_body_existing(String profile) {
    return 'Ta sesja została już zaimportowana do profilu „$profile”. Kontynuuj z istniejącą kopią.';
  }

  @override
  String history_imported(String id) {
    return 'Zaimportowano jako $id';
  }

  @override
  String history_imported_already(String id) {
    return 'Już zaimportowano jako $id';
  }

  @override
  String history_import_directory(String path) {
    return 'Katalog: $path';
  }

  @override
  String history_import_preview_partial(int shown, int total) {
    return 'Podgląd pokazuje $shown z $total.';
  }

  @override
  String history_failed(String reason) {
    return 'Nie udało się ukończyć: $reason';
  }

  @override
  String get history_error_unavailable =>
      'Gateway nie mógł teraz tego wykonać. Spróbuj ponownie.';

  @override
  String get history_error_unsupported => 'Ten gateway tego nie obsługuje.';

  @override
  String get history_error_denied => 'Ten gateway odrzucił żądanie.';

  @override
  String get history_error_changed =>
      'Ten czat zmienił się, gdy ta strona była otwarta. Odśwież i spróbuj ponownie.';

  @override
  String get history_error_unbound =>
      'Ten czat nie jest otwarty na gatewayu. Otwórz go i spróbuj ponownie.';

  @override
  String get history_error_invalid =>
      'Gateway wysłał odpowiedź, której ta aplikacja nie mogła odczytać.';

  @override
  String ng_dock_kanban(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count karty Kanban',
      many: '$count kart Kanban',
      few: '$count karty Kanban',
      one: '$count karta Kanban',
    );
    return '$_temp0';
  }

  @override
  String ng_dock_kanban_done(int count) {
    return '$count ukończone';
  }

  @override
  String get ng_show_kanban => 'Pokaż karty Kanban';

  @override
  String get ng_hide_kanban => 'Ukryj karty Kanban';

  @override
  String get ng_kanban_status_triage => 'Segregacja';

  @override
  String get ng_kanban_status_todo => 'Do zrobienia';

  @override
  String get ng_kanban_status_scheduled => 'Zaplanowane';

  @override
  String get ng_kanban_status_ready => 'Gotowe';

  @override
  String get ng_kanban_status_running => 'W toku';

  @override
  String get ng_kanban_status_blocked => 'Zablokowane';

  @override
  String get ng_kanban_status_review => 'W przeglądzie';

  @override
  String get ng_kanban_status_done => 'Ukończone';

  @override
  String get ng_kanban_status_archived => 'Zarchiwizowane';

  @override
  String ng_kanban_open_card(String title) {
    return 'Otwórz $title w Kanbanie';
  }

  @override
  String ng_kanban_show_all(int count) {
    return 'Pokaż wszystkie $count';
  }

  @override
  String ng_kanban_this_chat(int count) {
    return 'Ten czat ($count)';
  }

  @override
  String get ng_kanban_close => 'Zamknij Kanban';

  @override
  String get ng_kanban_block_no_dashboard =>
      'To połączenie nie ma dostępu do dashboardu, więc status kart nie jest odświeżany na bieżąco i nie można otworzyć tablicy.';

  @override
  String get ng_kanban_block_unsupported =>
      'Kanban nie jest włączony na tym gatewayu. Włącz jego wtyczkę kanban, aby widzieć status na żywo i otwierać tablicę.';

  @override
  String get ng_kanban_block_denied =>
      'Zaloguj się do dashboardu, aby widzieć status kart na żywo i otworzyć tablicę.';

  @override
  String get ng_kanban_block_insecure =>
      'Kanban wymaga HTTPS lub połączenia lokalnego, więc status kart nie jest odświeżany na bieżąco i nie można otworzyć tablicy.';

  @override
  String get ng_kanban_block_unreachable =>
      'Nie udało się połączyć z Kanbanem na tym gatewayu. Status kart może być nieaktualny.';

  @override
  String get ng_kanban_block_stale =>
      'Połączenie się zmieniło. Otwórz ten czat ponownie, aby widzieć status kart na żywo.';

  @override
  String get ng_cards_kanban_notice_dismiss =>
      'Ukryj to powiadomienie w tym czacie';

  @override
  String get ng_cards_kanban_notice_setting_title =>
      'Ostrzegaj, gdy Kanban jest niedostępny';

  @override
  String get ng_cards_kanban_notice_setting_subtitle =>
      'Pokazuje w czatach wiersz wyjaśniający, dlaczego status kart Kanban nie jest aktualizowany na żywo.';

  @override
  String get ng_sidebar_attention_first_title =>
      'Najpierw czaty, które na ciebie czekają';

  @override
  String get ng_sidebar_attention_first_subtitle =>
      'Na pasku bocznym najpierw pokazuje czaty czekające na zatwierdzenie lub odpowiedź i podaje, czego każdy potrzebuje.';

  @override
  String get ng_bots_tab_roster => 'Agenci';

  @override
  String get ng_bots_tab_rooms => 'Pokoje';

  @override
  String get ng_bots_tab_screen => 'Ekran';

  @override
  String get ng_bots_tab_routines => 'Rutyny';

  @override
  String ng_bots_rooms_load_failed(String error) {
    return 'Nie udało się wczytać pokoi: $error';
  }

  @override
  String ng_bots_routines_load_failed(String error) {
    return 'Nie udało się wczytać rutyn: $error';
  }

  @override
  String ng_bots_desktop_failed(String error) {
    return 'Bot Desktop: $error';
  }

  @override
  String get ng_bots_install_not_started => 'Gateway nie rozpoczął instalacji.';

  @override
  String ng_bots_install_failed_error(String error) {
    return 'Instalacja nie powiodła się: $error';
  }

  @override
  String get ng_bots_install_cancelled => 'Instalacja została anulowana.';

  @override
  String get ng_bots_install_no_sudo =>
      'sudo nie jest dostępne na hoście gatewaya. Uruchom powyższe polecenie tam i odśwież.';

  @override
  String ng_bots_install_exit_code(String code) {
    return 'Instalacja nie powiodła się (kod wyjścia $code).';
  }

  @override
  String ng_bots_install_done(String bot) {
    return 'Bot Desktop zainstalowany dla $bot';
  }

  @override
  String get ng_bots_start_failed => 'Uruchomienie nie powiodło się';

  @override
  String ng_bots_stop_title(String bot) {
    return 'Zatrzymać Bot Desktop dla $bot?';
  }

  @override
  String get ng_bots_stop_human_held =>
      'Ktoś kontroluje ten ekran. Zatrzymanie zakończy jego sesję i zamknie wszystko, co na nim otwarto.';

  @override
  String get ng_bots_stop_body =>
      'Wszystko otwarte na ekranie bota zostanie zamknięte.';

  @override
  String get ng_bots_stop_refused => 'Odmowa zatrzymania';

  @override
  String get ng_bots_take_over_reason => 'Przejmij od Ares';

  @override
  String ng_bots_take_over_failed(String error) {
    return 'Przejmowanie nie powiodło się: $error';
  }

  @override
  String ng_bots_force_hand_back_title(String bot) {
    return 'Oddać ekran bota $bot botowi?';
  }

  @override
  String get ng_bots_force_hand_back_body =>
      'Osoba trzyma ten ekran. Jeśli nadal go używa, straci kontrolę.';

  @override
  String get ng_bots_hand_back => 'Oddaj';

  @override
  String get ng_bots_hand_back_failed => 'Oddawanie nie powiodło się';

  @override
  String get ng_bots_adopt_title => 'Przyjąć nowy obraz sandboxa?';

  @override
  String ng_bots_adopt_body(String bot, String current, String target) {
    return '$bot przechodzi z $current na $target. Jego kontener zostanie odtworzony przy następnym wywołaniu terminala; wszystko, co zachowano tylko w bieżącym kontenerze, zostanie utracone.';
  }

  @override
  String get ng_bots_adopt_image => 'Przyjmij obraz';

  @override
  String get ng_bots_image_switch_failed => 'Zmiana obrazu nie powiodła się';

  @override
  String get ng_bots_keep_refused => 'Odmowa zachowania';

  @override
  String ng_bots_chat_open_failed(String error) {
    return 'Nie udało się otworzyć czatu bota: $error';
  }

  @override
  String ng_bots_title(String connection) {
    return 'Boty · $connection';
  }

  @override
  String get ng_bots_protocol_tooltip =>
      'Gateway sam wstrzykuje protokół komunikacji między członkami zespołu – nie jest wysyłany żadny dodatkowy protokół SOUL.md.';

  @override
  String ng_bots_unavailable(String reason) {
    return 'Boty niedostępne ($reason)';
  }

  @override
  String get ng_bots_account_changed =>
      'Konto się zmieniło. Połącz się ponownie lub odśwież.';

  @override
  String get ng_bots_try_refresh =>
      'Spróbuj odświeżyć. Jeśli problem się utrzymuje, gateway może nie obsługiwać botów.';

  @override
  String get ng_bots_search => 'Szukaj botów';

  @override
  String get ng_bots_none_found => 'Nie znaleziono botów.';

  @override
  String get ng_bots_no_model => 'brak modelu';

  @override
  String ng_bots_skill_count(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count umiejętności',
      many: '$count umiejętności',
      few: '$count umiejętności',
      one: '$count umiejętność',
    );
    return '$_temp0';
  }

  @override
  String get ng_bots_bot_chat => 'Czat bota';

  @override
  String ng_bots_install_id(String id, String protocol) {
    return 'Gateway zgłasza identyfikator instalacji $id · bot_mode_protocol: $protocol';
  }

  @override
  String get ng_bots_protocol_note =>
      'Gateway wstrzykuje protokół komunikacji między członkami zespołu, gdy ustawiono bot_mode_protocol. Obsługa: default→hermes, w przeciwnym razie nazwa profilu.';

  @override
  String get ng_bots_no_rooms => 'Brak pokoi. Utwórz jeden z listy agentów.';

  @override
  String ng_bots_member_count(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count członka',
      many: '$count członków',
      few: '$count członków',
      one: '$count członek',
    );
    return '$_temp0';
  }

  @override
  String get ng_bots_room_disbanded => 'rozwiązany';

  @override
  String get ng_bots_room_adopted => 'przyjęty';

  @override
  String get ng_bots_rooms_gateway => 'Pokoje gatewaya';

  @override
  String get ng_bots_rooms_desktop => 'Pokoje sterowane przez Desktop';

  @override
  String ng_bots_rooms_gateway_body(String methods) {
    return 'Pokoje należą do gatewaya. Metody: $methods.';
  }

  @override
  String get ng_bots_rooms_no_seat =>
      'Ten gateway może nie obsadzać pokoi (wymagany proces trwały).';

  @override
  String get ng_bots_rooms_fallback =>
      'Klasyczny mechanizm zapasowy: Desktop prowadzi rundy grupowe (nie tworzy ich tutaj).';

  @override
  String get ng_bots_create_room => 'Utwórz pokój';

  @override
  String get ng_bots_refresh_rooms => 'Odśwież pokoje';

  @override
  String get ng_bots_room_created => 'Utworzono pokój';

  @override
  String ng_bots_room_refused(String reason) {
    return 'Odmowa utworzenia pokoju ($reason)';
  }

  @override
  String ng_bots_room_failed(String error) {
    return 'Utworzenie pokoju nie powiodło się: $error';
  }

  @override
  String get ng_bots_bot => 'Bot';

  @override
  String get ng_bots_screen_unavailable => 'Status ekranu niedostępny';

  @override
  String get ng_bots_screen_unavailable_body =>
      'Uruchom ekran bota, aby oglądać jego miniaturę, albo przejmij go, aby używać go samodzielnie.';

  @override
  String get ng_bots_take_over_note =>
      'Przejęcie otwiera ekran na żywo i daje ci nad nim kontrolę. Kontrola wraca do bota, gdy zamkniesz ekran na żywo, opuścisz tę stronę lub przeniesiesz aplikację do tła.';

  @override
  String get ng_bots_not_installed => 'Niezainstalowany';

  @override
  String get ng_bots_unsupported_host => 'Nieobsługiwany host';

  @override
  String ng_bots_pid(String pid) {
    return 'pid $pid';
  }

  @override
  String ng_bots_missing(String items) {
    return 'brakuje: $items';
  }

  @override
  String ng_bots_blocked(String reason) {
    return 'zablokowane: $reason';
  }

  @override
  String get ng_bots_no_switch => 'Nie ma oczekującej zmiany obrazu sandboxa.';

  @override
  String ng_bots_switch_image(String current, String target) {
    return 'zmiana obrazu: $current → $target';
  }

  @override
  String get ng_bots_bot_in_control => 'bot ma kontrolę';

  @override
  String get ng_bots_person_in_control => 'osoba ma kontrolę';

  @override
  String get ng_bots_installing =>
      'Instalowanie Bot Desktop na hoście gatewaya…';

  @override
  String get ng_bots_install_unfinished => 'Instalacja nie została ukończona';

  @override
  String get ng_bots_install => 'Zainstaluj';

  @override
  String get ng_bots_start => 'Uruchom';

  @override
  String get ng_bots_take_over => 'Przejmij';

  @override
  String get ng_bots_keep_image => 'Zostaw bieżący obraz';

  @override
  String ng_bots_missing_pieces(String items) {
    return 'Gateway zgłasza brakujące elementy: $items';
  }

  @override
  String get ng_bots_install_missing => 'Zainstaluj brakujące elementy';

  @override
  String get ng_bots_thumbnail_unavailable => 'Miniatura niedostępna';

  @override
  String get ng_bots_thumbnail_title => 'Miniatura ekranu (na żywo)';

  @override
  String get ng_bots_thumbnail_suppressed =>
      'Miniatura ukryta, gdy ekran kontroluje osoba.';

  @override
  String get ng_bots_thumbnail_pending => 'Miniatura jeszcze niedostępna.';

  @override
  String ng_bots_routines_of(String bot) {
    return '$bot · rutyny';
  }

  @override
  String get ng_bots_add_routine => 'Dodaj rutynę';

  @override
  String get ng_bots_no_routines => 'Ten bot nie ma rutyn.';

  @override
  String get ng_bots_routines_note =>
      'Rutyny to zadania oznaczone [bot:<nazwa>], należące do magazynu profilu bota. Starsze, delegowane rutyny są przy wczytywaniu wstrzymywane na siłę.';

  @override
  String ng_bots_routine_last(String status) {
    return 'ostatnio: $status';
  }

  @override
  String ng_bots_routine_next(String time) {
    return 'następne: $time';
  }

  @override
  String ng_bots_routine_error(String error) {
    return 'błąd: $error';
  }

  @override
  String ng_bots_remove_routine_title(String routine) {
    return 'Usunąć rutynę $routine?';
  }

  @override
  String ng_bots_remove_routine_body(String bot) {
    return 'Rutyna zostanie usunięta z harmonogramu bota $bot. Tej operacji nie można cofnąć.';
  }

  @override
  String ng_bots_routine_action_failed(String action, String error) {
    return 'Akcja $action nie powiodła się: $error';
  }

  @override
  String get ng_bots_not_connected => 'Brak połączenia.';

  @override
  String ng_bots_add_failed(String error) {
    return 'Dodawanie nie powiodło się: $error';
  }

  @override
  String get ng_bots_routine_added => 'Dodano rutynę';

  @override
  String get ng_bots_routine_enabled => 'włączona';

  @override
  String get ng_bots_routine_paused => 'wstrzymana';

  @override
  String ng_bots_path(String path) {
    return 'Ścieżka: $path';
  }

  @override
  String get ng_bots_chat_present => 'Czat bota obecny';

  @override
  String get ng_bots_chat_missing => 'Brak czatu bota';

  @override
  String ng_bots_last_session(String preview) {
    return 'Ostatnia sesja: $preview';
  }

  @override
  String get ng_bots_open_chat => 'Otwórz czat bota';

  @override
  String get ng_bots_desktop => 'Bot Desktop';

  @override
  String get ng_bots_room_name => 'Nazwa pokoju';

  @override
  String get ng_bots_select_member => 'Wybierz co najmniej jednego członka.';

  @override
  String get ng_bots_sudo_title => 'Hasło administratora';

  @override
  String ng_bots_sudo_body(String bot) {
    return 'Instalacja Bot Desktop dla $bot wymaga sudo na hoście gatewaya. Hasło jest wysyłane tylko do tego gatewaya, na potrzeby tej instalacji, i nie jest zapisywane.';
  }

  @override
  String get ng_bots_sudo_password => 'hasło sudo';

  @override
  String get ng_bots_new_routine => 'Nowa rutyna';

  @override
  String get ng_bots_routine_title => 'Tytuł';

  @override
  String get ng_bots_routine_instruction => 'Instrukcja';

  @override
  String get ng_bots_cron => 'Wyrażenie cron';

  @override
  String get ng_bots_interval => 'Interwał';

  @override
  String get ng_bots_cron_help => '0 9 * * * uruchamia codziennie o 09:00';

  @override
  String get ng_bots_every => 'Co';

  @override
  String get ng_bots_unit_minutes => 'minut';

  @override
  String get ng_bots_unit_hours => 'godzin';

  @override
  String get ng_bots_unit_days => 'dni';

  @override
  String get ng_bots_stop_after => 'Zatrzymaj po (uruchomieniach)';

  @override
  String get ng_bots_stop_after_help => 'Zostaw puste, aby działało bez końca';

  @override
  String get ng_bots_send_results => 'Wysyłaj wyniki do';

  @override
  String get ng_bots_run_history => 'Tylko historia uruchomień';

  @override
  String get ng_bots_continuity => 'Kontynuuj od poprzedniego uruchomienia';

  @override
  String get ng_bots_account_changed_refresh =>
      'Konto się zmieniło. Odśwież przed kontynuowaniem.';

  @override
  String ng_bots_room_load_failed(String error) {
    return 'Nie udało się wczytać pokoju: $error';
  }

  @override
  String ng_bots_send_failed(String error) {
    return 'Wysyłanie nie powiodło się: $error';
  }

  @override
  String ng_bots_stop_failed(String error) {
    return 'Zatrzymywanie nie powiodło się: $error';
  }

  @override
  String get ng_bots_stop_room => 'Zatrzymaj pokój';

  @override
  String get ng_bots_send_message => 'Wyślij wiadomość';

  @override
  String get ng_bots_room_hint =>
      'Napisz do pokoju (członków przywołuj przez @nazwa)';

  @override
  String get ng_bots_history => 'Historia';

  @override
  String ng_bots_revision(String revision) {
    return 'wersja $revision';
  }

  @override
  String ng_bots_last_error(String error) {
    return 'ostatni błąd: $error';
  }

  @override
  String get ng_bots_members => 'Członkowie';

  @override
  String get ng_bots_room_context => 'Kontekst pokoju';

  @override
  String ng_bots_purpose(String purpose) {
    return 'Cel: $purpose';
  }

  @override
  String ng_bots_notes(String notes) {
    return 'Notatki: $notes';
  }

  @override
  String ng_bots_routing(String routing) {
    return 'Routing: $routing';
  }

  @override
  String ng_bots_lead(String member) {
    return 'prowadzi $member';
  }

  @override
  String get ng_bots_viewer_you_control =>
      'Kontrolujesz ten ekran. Bot czeka, aż mu go oddasz.';

  @override
  String get ng_bots_viewer_handed_back => 'Kontrola wróciła do bota.';

  @override
  String get ng_bots_viewer_background =>
      'Kontrola wróciła do bota, bo aplikacja przeszła w tło.';

  @override
  String get ng_bots_viewer_taken =>
      'Ktoś inny przejął kontrolę nad tym ekranem.';

  @override
  String get ng_bots_viewer_lost =>
      'Podgląd na żywo został utracony, więc kontrola wróciła do bota.';

  @override
  String ng_bots_viewer_title(String bot) {
    return 'Bot Desktop · $bot';
  }

  @override
  String get ng_bots_viewer_type_hint => 'Pisz na ekranie bota';

  @override
  String get ng_bots_viewer_type => 'Wpisz';

  @override
  String get ng_bots_viewer_enter => 'Enter';

  @override
  String get ng_bots_viewer_backspace => 'Backspace';

  @override
  String get ng_more_kanban => 'Kanban';

  @override
  String get ng_more_kanban_subtitle =>
      'Tablice, zależności zadań, przydzielanie workerów i logi';

  @override
  String get ng_agents => 'Agenci';

  @override
  String ng_agents_title(String connection) {
    return 'Agenci · $connection';
  }

  @override
  String get ng_pantheon_change => 'Zmień awatar';

  @override
  String get ng_pantheon_tone_theme => 'Twój motyw';

  @override
  String get ng_pantheon_tone_mono => 'Mono';

  @override
  String get ng_pantheon_suggested => 'Sugerowane';

  @override
  String get ng_pantheon_publish =>
      'Zapisz też jako obraz dla innych aplikacji';

  @override
  String get ng_pantheon_saved_local =>
      'Zapisano tylko na tym urządzeniu. Ten gateway nie przechowuje awatarów.';

  @override
  String get ng_pantheon_save_failed => 'Nie udało się zapisać awatara.';

  @override
  String ng_agents_count(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count agenta',
      many: '$count agentów',
      few: '$count agentów',
      one: '$count agent',
    );
    return '$_temp0';
  }

  @override
  String get ng_agents_pick => 'Wybierz agenta, aby otworzyć jego czat.';

  @override
  String get ng_agents_details => 'Szczegóły agenta';

  @override
  String get ng_more_bots => 'Boty';

  @override
  String get ng_more_bots_subtitle =>
      'Lista botów, pokoje, rutyny i Bot Desktop';

  @override
  String get ng_slash_kanban => 'Otwórz tablicę Kanban';

  @override
  String get ng_slash_bots => 'Otwórz swoje boty';

  @override
  String ng_board_card_count(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count karty',
      many: '$count kart',
      few: '$count karty',
      one: '$count karta',
    );
    return '$_temp0';
  }

  @override
  String ng_board_event_toast(String task, String event) {
    return 'Kanban $task: $event';
  }

  @override
  String get ng_board_task => 'zadanie';

  @override
  String ng_board_refused_http(String status) {
    return 'Akcja odrzucona (HTTP $status).';
  }

  @override
  String get ng_board_err_unsupported =>
      'Wtyczka Kanban nie jest włączona na tym gatewayu.';

  @override
  String get ng_board_err_denied =>
      'Ten gateway wymaga zalogowania lub uprawnienia.';

  @override
  String get ng_board_err_stale =>
      'Właściciel gatewaya się zmienił. Odśwież przed kontynuowaniem.';

  @override
  String get ng_board_err_insecure =>
      'Operacje na workspace Kanbana wymagają HTTPS (lub połączenia lokalnego).';

  @override
  String get ng_board_err_unreachable =>
      'Nie udało się połączyć z usługą Kanban na tym gatewayu.';

  @override
  String get ng_board_err_failed =>
      'Operacja nie powiodła się. Odśwież i spróbuj ponownie.';

  @override
  String ng_board_block_title(String task) {
    return 'Zablokuj $task';
  }

  @override
  String get ng_board_block_reason => 'Powód blokady';

  @override
  String get ng_board_block_hint => 'Co blokuje tę kartę?';

  @override
  String ng_board_review_title(String task) {
    return 'Poproś o przegląd: $task';
  }

  @override
  String get ng_board_review_summary => 'Podsumowanie przeglądu';

  @override
  String get ng_board_review_hint => 'Co zostało zrobione i sprawdzone?';

  @override
  String ng_board_move_title(String cards, String column) {
    return 'Przenieść $cards do kolumny $column?';
  }

  @override
  String ng_board_move_body(String board) {
    return 'Każda wybrana karta na tablicy $board zmieni kolumnę. Karta, która się wykonuje, zostanie zatrzymana.';
  }

  @override
  String get ng_board_move => 'Przenieś';

  @override
  String ng_board_moved(String column) {
    return 'Przeniesiono karty do kolumny $column';
  }

  @override
  String ng_board_unassign_title(String cards) {
    return 'Usunąć przypisanie: $cards?';
  }

  @override
  String ng_board_assign_title(String cards, String profile) {
    return 'Przypisać $cards do @$profile?';
  }

  @override
  String get ng_board_assign_body =>
      'Karty, które się wykonują, są odbierane jako pierwsze: ich workery zostają zatrzymane.';

  @override
  String get ng_board_unassign => 'Usuń przypisanie';

  @override
  String get ng_board_assign => 'Przypisz';

  @override
  String get ng_board_unassigned_done => 'Usunięto przypisanie wybranym kartom';

  @override
  String ng_board_assigned_done(String profile) {
    return 'Przypisano do @$profile';
  }

  @override
  String ng_board_archive_title(String cards) {
    return 'Zarchiwizować $cards?';
  }

  @override
  String ng_board_archive_body(String board) {
    return 'Zarchiwizowane karty znikną z tablicy $board. Włącz „Zarchiwizowane”, aby je znów zobaczyć.';
  }

  @override
  String get ng_board_archived_done => 'Zarchiwizowano wybrane karty';

  @override
  String ng_board_delete_title(String cards) {
    return 'Usunąć $cards?';
  }

  @override
  String ng_board_delete_body(String board) {
    return 'Spowoduje to trwałe usunięcie wybranych kart z tablicy $board.';
  }

  @override
  String ng_board_deleted(String cards) {
    return 'Usunięto $cards.';
  }

  @override
  String ng_board_partial_failure(String failed, String total, String reason) {
    return '$failed z $total nie powiodło się: $reason';
  }

  @override
  String get ng_board_refused => 'odmowa';

  @override
  String ng_board_dispatched(
    String spawned,
    String promoted,
    String reclaimed,
  ) {
    return 'Rozdysponowano: uruchomiono $spawned, awansowano $promoted, odzyskano $reclaimed.';
  }

  @override
  String ng_board_board_archived(String board) {
    return 'Zarchiwizowano tablicę $board';
  }

  @override
  String ng_board_board_archived_to(String path) {
    return 'Zarchiwizowano do $path';
  }

  @override
  String ng_board_exported(String board, String archive) {
    return 'Wyeksportowano $board do $archive';
  }

  @override
  String ng_board_imported(String board, String warnings) {
    return 'Zaimportowano tablicę $board$warnings';
  }

  @override
  String ng_board_created(String task) {
    return 'Utworzono $task';
  }

  @override
  String get ng_board_orchestration_saved => 'Zapisano orkiestrację Kanbana';

  @override
  String get ng_board_auto_describe_unavailable =>
      'Automatyczny opis niedostępny';

  @override
  String ng_board_description_updated(String profile) {
    return 'Zaktualizowano opis @$profile';
  }

  @override
  String ng_board_title(String board) {
    return 'Kanban · $board';
  }

  @override
  String ng_board_active(String count) {
    return '$count aktywnych';
  }

  @override
  String get ng_board_dispatch => 'Rozdysponuj gotowe zadania teraz';

  @override
  String get ng_board_orchestration => 'Orkiestracja i workery';

  @override
  String get ng_board_new_task => 'Nowe zadanie';

  @override
  String get ng_board_enable_plugin =>
      'Włącz wbudowaną wtyczkę „kanban” w sekcji Możliwości → Wtyczki na tym gatewayu, aby aktywować jej router tablic.';

  @override
  String get ng_board_filter => 'Filtruj zadania…';

  @override
  String get ng_board_all_assignees => 'Wszyscy przypisani';

  @override
  String get ng_board_unassigned => 'Bez przypisania';

  @override
  String get ng_board_running_by_profile => 'Uruchomione według profilu';

  @override
  String get ng_board_select => 'Wybierz';

  @override
  String ng_board_selected_chip(String count) {
    return 'Wybrane ($count)';
  }

  @override
  String get ng_board_locked_column =>
      'Kolumna zarządzana — przeciąganie wyłączone';

  @override
  String ng_board_add_to(String column) {
    return 'Dodaj do kolumny $column';
  }

  @override
  String ng_board_collapse(String column) {
    return 'Zwiń $column';
  }

  @override
  String ng_board_column_empty(String column) {
    return 'Brak zadań w kolumnie $column';
  }

  @override
  String get ng_board_drop_here => 'Upuść lub + zadanie';

  @override
  String get ng_board_card_actions => 'Akcje karty';

  @override
  String get ng_board_open_details => 'Otwórz szczegóły';

  @override
  String get ng_board_select_card => 'Wybierz kartę';

  @override
  String ng_board_move_to(String column) {
    return 'Przenieś do kolumny $column';
  }

  @override
  String get ng_board_parked => 'Odłożona';

  @override
  String ng_board_blocked_by(String count) {
    return 'Blokowana przez $count';
  }

  @override
  String get ng_board_goal_loop => 'Pętla celu';

  @override
  String ng_board_selected(String count) {
    return 'Wybrano: $count';
  }

  @override
  String get ng_board_move_menu => 'Przenieś…';

  @override
  String get ng_board_assign_menu => 'Przypisz…';

  @override
  String get ng_board_new_board_title => 'Nowa tablica Kanban';

  @override
  String get ng_board_slug => 'Slug (małe litery, np. release-v5)';

  @override
  String get ng_board_display_name => 'Nazwa wyświetlana';

  @override
  String get ng_board_linked_project => 'Powiązany projekt (opcjonalnie)';

  @override
  String get ng_board_none => 'Brak';

  @override
  String get ng_board_default_workdir =>
      'Domyślny katalog roboczy na hoście (opcjonalnie)';

  @override
  String get ng_board_import_title => 'Importuj archiwum tablicy';

  @override
  String get ng_board_import_path => 'Ścieżka archiwum .tar.gz na hoście';

  @override
  String get ng_board_import => 'Importuj';

  @override
  String ng_board_edit_board(String board) {
    return 'Edytuj $board';
  }

  @override
  String get ng_board_name => 'Nazwa';

  @override
  String get ng_board_description => 'Opis';

  @override
  String get ng_board_workdir_clear =>
      'Domyślny katalog roboczy (puste czyści)';

  @override
  String get ng_board_boards => 'Tablice Kanban';

  @override
  String get ng_board_new_board => 'Nowa tablica';

  @override
  String get ng_board_search_boards => 'Szukaj tablic…';

  @override
  String get ng_board_unpin => 'Odepnij zakładkę';

  @override
  String get ng_board_pin => 'Przypnij zakładkę';

  @override
  String ng_board_archive_board_title(String board) {
    return 'Zarchiwizować tablicę $board?';
  }

  @override
  String ng_board_archive_board_body(String cards) {
    return 'Tablica i jej $cards znikną z listy tablic. Gateway zachowuje archiwum na swoim hoście.';
  }

  @override
  String get ng_board_edit_metadata => 'Edytuj metadane';

  @override
  String get ng_board_export => 'Eksportuj .tar.gz na hoście';

  @override
  String get ng_board_move_pin_left => 'Przesuń przypiętą zakładkę w lewo';

  @override
  String get ng_board_archive_board => 'Archiwizuj tablicę';

  @override
  String get ng_board_new_task_title => 'Nowe zadanie Kanban';

  @override
  String get ng_board_title_required => 'Tytuł *';

  @override
  String get ng_board_spec => 'Specyfikacja i kryteria akceptacji';

  @override
  String get ng_board_estimate => 'Szacunek';

  @override
  String ng_board_estimate_draft(String complexity, String tokens) {
    return 'Złożoność $complexity (~$tokens tok — to tylko szacunek tokenów, nie koszt w dolarach)';
  }

  @override
  String get ng_board_estimate_unavailable => 'Szacunek niedostępny';

  @override
  String get ng_board_initial_column => 'Kolumna początkowa';

  @override
  String get ng_board_worker_assignee => 'Przypisany worker';

  @override
  String get ng_board_parked_unassigned => 'Odłożone (bez przypisania)';

  @override
  String get ng_board_priority => 'Priorytet';

  @override
  String get ng_board_workspace => 'Workspace';

  @override
  String get ng_board_scratch => 'Tymczasowy';

  @override
  String get ng_board_worktree => 'Worktree Git';

  @override
  String get ng_board_shared_dir => 'Wspólny katalog';

  @override
  String get ng_board_workspace_path => 'Ścieżka workspace na hoście';

  @override
  String get ng_board_parent => 'Zależność nadrzędna (opcjonalnie)';

  @override
  String get ng_board_skills =>
      'Przypięte umiejętności (rozdzielone przecinkami, opcjonalnie)';

  @override
  String get ng_board_provider_override => 'Nadpisanie providera';

  @override
  String get ng_board_model_override => 'Nadpisanie modelu';

  @override
  String get ng_board_reasoning => 'Poziom rozumowania';

  @override
  String get ng_board_profile_default => 'Domyślne profilu';

  @override
  String get ng_board_xhigh => 'Bardzo wysoki';

  @override
  String get ng_board_goal_mode => 'Tryb pętli celu';

  @override
  String get ng_board_goal_turns => 'Maks. tur celu (puste = domyślne)';

  @override
  String get ng_board_create_task => 'Utwórz zadanie';

  @override
  String get ng_board_orchestration_title => 'Orkiestracja i profile workerów';

  @override
  String ng_board_orchestrator(String profile) {
    return 'Profil orkiestratora (rozwiązany: $profile)';
  }

  @override
  String get ng_board_inherit_default => 'Dziedzicz aktywne domyślne';

  @override
  String ng_board_default_assignee(String profile) {
    return 'Domyślnie przypisany (rozwiązany: $profile)';
  }

  @override
  String get ng_board_auto_decompose => 'Automatycznie rozbijaj karty triage';

  @override
  String get ng_board_auto_decompose_help =>
      'Używa skonfigurowanego modelu kanban_decomposer w zadaniach triage';

  @override
  String get ng_board_save_orchestration => 'Zapisz orkiestrację';

  @override
  String get ng_board_worker_descriptions => 'Opisy specjalizacji workerów';

  @override
  String ng_board_worker_label(String profile, String model, String skills) {
    return '@$profile ($model · $skills)';
  }

  @override
  String get ng_board_default_model => 'domyślny model';

  @override
  String get ng_board_save_description => 'Zapisz opis';

  @override
  String get ng_board_auto_describe =>
      'Automatyczny opis na podstawie umiejętności i persony';

  @override
  String get ng_board_manual_block => 'Ręczna blokada operatora';

  @override
  String get ng_board_requested_review => 'Poproszono o przegląd';

  @override
  String ng_board_requeue_title(String task) {
    return 'Zwrócić $task do kolejki?';
  }

  @override
  String get ng_board_requeue_body =>
      'Worker wykonujący tę kartę zostanie zatrzymany, a karta wróci do kolejki.';

  @override
  String get ng_board_requeue => 'Zakolejkuj ponownie';

  @override
  String ng_board_reassign_title(String task, String profile) {
    return 'Przypisać $task do @$profile?';
  }

  @override
  String get ng_board_reassign_body =>
      'Ta karta jest w trakcie działania: najpierw zatrzymany zostanie jej worker.';

  @override
  String get ng_board_reassign => 'Przypisz ponownie';

  @override
  String ng_board_saved_task(String task) {
    return 'Zapisano zadanie $task';
  }

  @override
  String get ng_board_commented_requeued =>
      'Dodano komentarz i zakolejkowano zadanie ponownie';

  @override
  String get ng_board_commented => 'Dodano komentarz';

  @override
  String ng_board_requeued(String task) {
    return 'Zakolejkowano ponownie $task';
  }

  @override
  String get ng_board_decompose_failed => 'Nie udało się rozbić zadania.';

  @override
  String ng_board_decompose_failed_reason(String reason) {
    return 'Nie udało się rozbić zadania: $reason';
  }

  @override
  String ng_board_decomposed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Rozbito na $count zadania podrzędnego',
      many: 'Rozbito na $count zadań podrzędnych',
      few: 'Rozbito na $count zadania podrzędne',
      one: 'Rozbito na $count zadanie podrzędne',
    );
    return '$_temp0';
  }

  @override
  String get ng_board_no_children => 'Nie utworzono żadnych zadań podrzędnych.';

  @override
  String ng_board_no_children_reason(String reason) {
    return 'Nie utworzono żadnych zadań podrzędnych: $reason';
  }

  @override
  String ng_board_uploaded(String file) {
    return 'Przesłano $file';
  }

  @override
  String ng_board_linked_parent(String task) {
    return 'Powiązano z zadaniem nadrzędnym $task';
  }

  @override
  String ng_board_unlinked_parent(String task) {
    return 'Usunięto powiązanie z zadaniem nadrzędnym $task';
  }

  @override
  String get ng_board_task_load_failed => 'Nie udało się wczytać zadania';

  @override
  String get ng_board_refresh_task => 'Odśwież zadanie';

  @override
  String get ng_board_tab_overview => 'Przegląd';

  @override
  String get ng_board_tab_comments => 'Komentarze i powiązania';

  @override
  String get ng_board_tab_runs => 'Uruchomienia i log';

  @override
  String get ng_board_tab_events => 'Zdarzenia';

  @override
  String get ng_board_decompose => 'Rozbij';

  @override
  String get ng_board_attach => 'Dołącz plik';

  @override
  String ng_board_estimate_task(
    String complexity,
    String tokens,
    String rationale,
  ) {
    return 'Szacunek: $complexity · ~$tokens tokenów ($rationale) — to nie jest deklaracja kosztu w dolarach.';
  }

  @override
  String get ng_board_no_rationale => 'bez uzasadnienia';

  @override
  String get ng_board_status => 'Status';

  @override
  String get ng_board_assignee => 'Przypisany';

  @override
  String get ng_board_title_label => 'Tytuł';

  @override
  String get ng_board_body => 'Treść / specyfikacja';

  @override
  String get ng_board_save_changes => 'Zapisz zmiany';

  @override
  String get ng_board_clear_model => 'Wyczyść nadpisanie modelu';

  @override
  String ng_board_blocked_reason(String reason) {
    return 'Powód blokady: $reason';
  }

  @override
  String ng_board_result(String result) {
    return 'Wynik: $result';
  }

  @override
  String ng_board_parents(String count) {
    return 'Blokowane przez (nadrzędne · $count)';
  }

  @override
  String get ng_board_add_parent => '+ Dodaj nadrzędne';

  @override
  String ng_board_children(String count) {
    return 'Blokuje (podrzędne · $count)';
  }

  @override
  String ng_board_attachments(String count) {
    return 'Załączniki ($count)';
  }

  @override
  String get ng_board_worker => 'worker';

  @override
  String ng_board_comments(String count) {
    return 'Komentarze ($count)';
  }

  @override
  String get ng_board_comment_hint => 'Dodaj komentarz / wskazówki dla workera';

  @override
  String get ng_board_post_comment => 'Opublikuj komentarz';

  @override
  String get ng_board_comment_requeue => 'Komentarz i ponów';

  @override
  String ng_board_runs(String count) {
    return 'Uruchomienia ($count)';
  }

  @override
  String get ng_board_no_runs =>
      'Nie zapisano jeszcze żadnych uruchomień workera.';

  @override
  String ng_board_run_error(String error) {
    return 'Błąd: $error';
  }

  @override
  String ng_board_log_tail_truncated(String bytes) {
    return 'Koniec logu workera ($bytes B, obcięty)';
  }

  @override
  String ng_board_log_tail(String bytes) {
    return 'Koniec logu workera ($bytes B)';
  }

  @override
  String get ng_board_refresh_log => 'Odśwież log';

  @override
  String get ng_board_no_log => 'Brak wyjścia logu workera.';

  @override
  String get ng_board_no_events => 'Nie zapisano żadnych zdarzeń.';

  @override
  String get ng_bots_room_unknown => 'nieznany';

  @override
  String get ng_bots_room_blocked => 'zablokowany';

  @override
  String get ng_bots_room_working => 'pracuje';

  @override
  String get ng_bots_room_running => 'działa';

  @override
  String get ng_bots_room_idle => 'bezczynny';

  @override
  String ng_board_run_title(String id, String profile, String outcome) {
    return 'Uruchomienie #$id · @$profile · $outcome';
  }

  @override
  String get ng_bots_new_bot => 'Nowy bot';

  @override
  String get ng_bots_new_bot_hint =>
      'Nazwany współpracownik z własną pamięcią, umiejętnościami i czatem. Może pisać do twoich innych agentów.';

  @override
  String get ng_bots_field_name => 'Nazwa';

  @override
  String get ng_bots_field_title => 'Tytuł';

  @override
  String get ng_bots_field_description => 'Opis';

  @override
  String get ng_bots_description_hint => 'W czym ten bot ma pomagać?';

  @override
  String get ng_bots_name_invalid =>
      'Używaj małych liter, cyfr, myślników lub podkreśleń, zaczynając od litery lub cyfry (maksymalnie 64 znaki).';

  @override
  String ng_bots_name_taken(String name) {
    return 'Agent o nazwie „$name” już istnieje.';
  }

  @override
  String ng_bots_profile_id(String id) {
    return 'Identyfikator profilu: $id';
  }

  @override
  String get ng_bots_advanced =>
      'Zaawansowane — model, umiejętności, zestawy narzędzi, SOUL.md';

  @override
  String get ng_bots_clone_from => 'Sklonuj z profilu';

  @override
  String get ng_bots_clone_main => 'Profil główny (domyślny)';

  @override
  String get ng_bots_fresh_profile => 'Nowy profil (dołączone umiejętności)';

  @override
  String get ng_bots_create_empty =>
      'Utwórz pusty (pomiń dołączone umiejętności)';

  @override
  String get ng_bots_share_keys =>
      'Udostępnij klucze i konta profilowi głównemu';

  @override
  String get ng_bots_provider => 'Provider';

  @override
  String get ng_bots_model => 'Model';

  @override
  String get ng_bots_model_pair => 'Podaj providera i model.';

  @override
  String get ng_bots_fallback_hint =>
      'Próbowane kolejno, gdy model tego agenta jest niedostępny.';

  @override
  String ng_bots_fallback_create_failed(String name) {
    return 'Utworzono $name, ale nie zapisano modeli zastępczych. Dodaj je w edycji profilu.';
  }

  @override
  String get ng_bots_soul =>
      'SOUL.md (opcjonalne — zastępuje wygenerowaną personę)';

  @override
  String get ng_bots_soul_edit => 'SOUL.md';

  @override
  String get ng_bots_creating => 'Tworzenie…';

  @override
  String get ng_bots_create_bot => 'Utwórz bota';

  @override
  String ng_bots_created(String name) {
    return 'Utworzono bota „$name”';
  }

  @override
  String get ng_bots_look_failed =>
      'Jego wygląd nie został zapisany na gatewayu; ustaw go w Edytuj profil.';

  @override
  String ng_bots_request_failed(String reason) {
    return 'Gateway tego nie przyjął ($reason).';
  }

  @override
  String get ng_bots_avatar_shape => 'Kształt';

  @override
  String ng_bots_avatar_shape_n(int n) {
    return 'Kształt $n';
  }

  @override
  String get ng_bots_avatar_colour => 'Kolor';

  @override
  String ng_bots_avatar_colour_n(int n) {
    return 'Kolor $n';
  }

  @override
  String get ng_bots_avatar_match_name => 'Dopasuj do nazwy';

  @override
  String get ng_bots_avatar_upload => 'Wybierz obraz…';

  @override
  String get ng_bots_avatar_remove => 'Usuń obraz — użyj kształtu';

  @override
  String get ng_bots_avatar_too_large => 'Obraz jest za duży (maks. 15 MB).';

  @override
  String get ng_bots_avatar_unreadable => 'Nie udało się odczytać tego obrazu.';

  @override
  String get ng_bots_edit_profile => 'Edytuj profil';

  @override
  String ng_bots_edit_description(String name, String profile) {
    return 'Wygląd i rola dla $name ($profile).';
  }

  @override
  String ng_bots_advanced_failed(String reason) {
    return 'Nie udało się wczytać ustawień profilu ($reason).';
  }

  @override
  String get ng_bots_skills => 'Umiejętności';

  @override
  String get ng_bots_toolsets => 'Zestawy narzędzi';

  @override
  String get ng_bots_toolsets_hint =>
      'Zaznaczenie wszystkich (lub żadnego) zachowuje domyślne działanie zestawu narzędzi.';

  @override
  String get ng_bots_mcp_servers => 'Serwery MCP';

  @override
  String get ng_bots_saving => 'Zapisywanie…';

  @override
  String get ng_bots_confirm_changes_title => 'Zapisać te zmiany?';

  @override
  String get ng_bots_change_remove_image => 'Usuń obraz bota';

  @override
  String get ng_bots_change_soul => 'Zastąp jego SOUL.md';

  @override
  String ng_bots_change_turn_off(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Wyłącz $count umiejętności, zestawu narzędzi lub serwera MCP',
      many: 'Wyłącz $count umiejętności, zestawów narzędzi lub serwerów MCP',
      few: 'Wyłącz $count umiejętności, zestawy narzędzi lub serwery MCP',
      one: 'Wyłącz $count umiejętność, zestaw narzędzi lub serwer MCP',
    );
    return '$_temp0';
  }

  @override
  String ng_bots_updated(String name) {
    return 'Zaktualizowano $name';
  }

  @override
  String ng_bots_sections_failed(String sections) {
    return 'Niektóre sekcje nie zostały zapisane: $sections';
  }

  @override
  String get ng_bots_model_confirm_title => 'Przełączyć model?';

  @override
  String get ng_bots_model_confirm_ok => 'Przełącz';

  @override
  String get ng_bots_model_not_switched => 'Model nie został przełączony.';

  @override
  String get ng_bots_section_new => 'Nowa sekcja';

  @override
  String get ng_bots_section_new_ellipsis => 'Nowa sekcja…';

  @override
  String get ng_bots_section_name => 'Nazwa sekcji';

  @override
  String get ng_bots_section_name_hint => 'np. Klienci';

  @override
  String get ng_bots_section_create => 'Utwórz';

  @override
  String get ng_bots_section_rename => 'Zmień nazwę sekcji';

  @override
  String get ng_bots_section_delete => 'Usuń sekcję';

  @override
  String get ng_bots_section_move_up => 'Przenieś w górę';

  @override
  String get ng_bots_section_move_down => 'Przenieś w dół';

  @override
  String get ng_bots_section_unassigned => 'Nieprzypisane';

  @override
  String ng_bots_section_options(String name) {
    return 'Opcje sekcji $name';
  }

  @override
  String get ng_bots_section_empty =>
      'Nie ma tu jeszcze botów. Użyj opcji „Przenieś do sekcji” na bocie.';

  @override
  String get ng_bots_section_move_to => 'Przenieś do sekcji';

  @override
  String get ng_bots_section_remove => 'Usuń z sekcji';

  @override
  String ng_bots_section_deleted(String name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Usunięto „$name” — $count bota przeniesionego do „Nieprzypisane”',
      many: 'Usunięto „$name” — $count botów przeniesionych do „Nieprzypisane”',
      few: 'Usunięto „$name” — $count boty przeniesione do „Nieprzypisane”',
      one: 'Usunięto „$name” — $count bot przeniesiony do „Nieprzypisane”',
      zero: 'Usunięto „$name”',
    );
    return '$_temp0';
  }

  @override
  String get ng_bots_undo => 'Cofnij';

  @override
  String ng_bots_section_move_failed(String reason) {
    return 'Nie udało się przenieść bota ($reason).';
  }

  @override
  String ng_bots_bot_actions(String name) {
    return 'Działania bota $name';
  }

  @override
  String ng_bots_section_toggle(String name) {
    return 'Pokaż lub ukryj $name';
  }

  @override
  String
  get release_core_transcript_reader_this_passage_is_no_longer_in_the_loaded =>
      'Ten fragment nie znajduje się już we wczytanym oknie.';

  @override
  String get release_core_transcript_reader_loaded_prompts =>
      'Wczytane prompty';

  @override
  String get release_core_transcript_reader_jump_to_latest =>
      'Przejdź do najnowszego';

  @override
  String get release_core_transcript_reader_no_prompts_loaded =>
      'Nie wczytano promptów';

  @override
  String get release_core_transcript_reader_find_in_loaded_messages =>
      'Szukaj we wczytanych wiadomościach';

  @override
  String get release_core_transcript_reader_previous_match =>
      'Poprzednie trafienie';

  @override
  String get release_core_transcript_reader_next_match => 'Następne trafienie';

  @override
  String get release_core_transcript_reader_prompt_timeline =>
      'Oś czasu promptów';

  @override
  String get release_core_transcript_reader_close_find =>
      'Zamknij wyszukiwanie';

  @override
  String get release_core_session_organisation_organise_chats =>
      'Porządkuj czaty';

  @override
  String get release_core_session_organisation_show_model_and_usage =>
      'Pokaż model i użycie';

  @override
  String
  get release_core_session_files_view_connection_changed_reopen_files_on_the_new_connection =>
      'Połączenie się zmieniło. Otwórz pliki ponownie na nowym połączeniu.';

  @override
  String
  get release_core_session_files_view_the_connection_or_session_changed_reopen_this_pane =>
      'Połączenie lub sesja się zmieniły. Otwórz ten panel ponownie.';

  @override
  String
  get release_core_session_files_view_no_verified_host_working_directory_for_this_session =>
      'Brak zweryfikowanego katalogu roboczego hosta dla tej sesji.';

  @override
  String
  get release_core_session_files_view_the_gateway_denied_this_operation =>
      'Gateway odrzucił tę operację.';

  @override
  String
  get release_core_session_files_view_this_gateway_does_not_support_this_operation =>
      'Ten gateway nie obsługuje tej operacji.';

  @override
  String
  get release_core_session_files_view_the_file_owner_or_working_directory_changed_reload =>
      'Plik, właściciel lub katalog roboczy się zmieniły. Wczytaj ponownie i sprawdź.';

  @override
  String
  get release_core_session_files_view_the_gateway_returned_an_unsafe_path_or_invalid =>
      'Gateway zwrócił niebezpieczną ścieżkę lub nieprawidłową odpowiedź dotyczącą pliku.';

  @override
  String
  get release_core_session_files_view_workspace_access_requires_a_secure_gateway_connection =>
      'Dostęp do workspace wymaga bezpiecznego połączenia z gatewayem.';

  @override
  String
  get release_core_session_files_view_gateway_unavailable_refresh_to_check_the_current_state =>
      'Gateway niedostępny. Odśwież, aby sprawdzić bieżący stan.';

  @override
  String
  get release_core_session_files_view_gateway_operation_could_not_be_confirmed =>
      'Nie udało się potwierdzić operacji na gatewayu.';

  @override
  String get release_core_session_files_view_git_status_unavailable =>
      'Status Git niedostępny.';

  @override
  String
  get release_core_session_files_view_change_this_chat_s_working_directory =>
      'Zmienić katalog roboczy tego czatu?';

  @override
  String get release_core_session_files_view_absolute_gateway_directory =>
      'Bezwzględna ścieżka katalogu na gatewayu';

  @override
  String get release_core_session_files_view_change_directory =>
      'Zmień katalog';

  @override
  String get release_core_session_files_view_replace_gateway_file =>
      'Zastąpić plik na gatewayu?';

  @override
  String
  release_core_session_files_view_only_if_the_file_still_matches_the_version(
    String path,
  ) {
    return '$path\n\nTylko jeśli plik nadal odpowiada wersji, którą sprawdzono. Zgodny host zachowuje zastąpiony plik do odzyskania.';
  }

  @override
  String get release_core_session_files_view_save_changes => 'Zapisz zmiany';

  @override
  String
  get release_core_session_files_view_saved_and_verified_on_the_gateway =>
      'Zapisano i zweryfikowano na gatewayu.';

  @override
  String
  get release_core_session_files_view_guarded_saving_is_unavailable_on_this_gateway_your =>
      'Chroniony zapis jest niedostępny na tym gatewayu. Twój szkic nadal tu jest.';

  @override
  String
  release_core_session_files_view_save_was_not_confirmed_your_draft_is_still(
    String reason,
  ) {
    return '$reason Nie potwierdzono zapisu. Twój szkic nadal tu jest.';
  }

  @override
  String get release_core_session_files_view_review_current_gateway_version =>
      'Sprawdź bieżącą wersję na gatewayu';

  @override
  String get release_core_session_files_view_discard_draft_and_reload =>
      'Odrzuć szkic i wczytaj ponownie';

  @override
  String get release_core_session_files_view_keep_draft_against_this_version =>
      'Zachowaj szkic w tej wersji';

  @override
  String get release_core_session_files_view_discard_unsaved_edits =>
      'Odrzucić niezapisane zmiany?';

  @override
  String get release_core_session_files_view_keep_editing => 'Kontynuuj edycję';

  @override
  String get release_core_session_files_view_discard_edits => 'Odrzuć zmiany';

  @override
  String get release_core_session_files_view_remote_working_directory =>
      'Zdalny katalog roboczy';

  @override
  String get release_core_session_files_view_change_working_directory =>
      'Zmień katalog roboczy';

  @override
  String get release_core_session_files_view_show_ignored_files =>
      'Pokaż ignorowane pliki';

  @override
  String
  get release_core_session_files_view_gateway_does_not_report_ignored_status =>
      'Gateway nie zgłasza statusu ignorowania.';

  @override
  String get release_core_session_files_view_no_visible_entries =>
      'Brak widocznych pozycji';

  @override
  String get release_core_session_files_view_changed => 'Zmieniony';

  @override
  String get release_core_session_files_view_ignored => 'Ignorowany';

  @override
  String release_core_session_files_view_actions_for(String name) {
    return 'Działania dla $name';
  }

  @override
  String get release_core_session_files_view_copy_relative_path =>
      'Kopiuj ścieżkę względną';

  @override
  String get release_core_session_files_view_copy_gateway_path =>
      'Kopiuj ścieżkę na gatewayu';

  @override
  String get release_core_session_files_view_attach_folder_reference =>
      'Dołącz odniesienie do folderu';

  @override
  String get release_core_session_files_view_attach_file_reference =>
      'Dołącz odniesienie do pliku';

  @override
  String
  get release_core_session_files_view_preview_truncated_editing_disabled =>
      'Podgląd obcięty — edycja wyłączona.';

  @override
  String get release_core_session_files_view_select_lines => 'Zaznacz wiersze';

  @override
  String get release_core_session_files_view_review_gateway_version =>
      'Sprawdź wersję na gatewayu';

  @override
  String get release_core_session_files_view_attach_selected_lines =>
      'Dołącz zaznaczone wiersze';

  @override
  String get release_core_session_files_view_binary_file_no_text_preview =>
      'Plik binarny — brak podglądu tekstu.';

  @override
  String get release_core_session_files_view_file_source => 'Źródło pliku';

  @override
  String get release_core_session_files_view_close_session_files =>
      'Zamknij pliki sesji';

  @override
  String get release_core_session_files_view_back_to_tree => 'Wróć do drzewa';

  @override
  String get release_core_session_files_view_session_files => 'Pliki sesji';

  @override
  String get release_core_session_files_view_git_review => 'Przegląd Git';

  @override
  String get release_core_session_files_view_refresh_tree => 'Odśwież drzewo';

  @override
  String
  get release_core_gateway_queue_screen_this_connection_changed_reopen_its_chat =>
      'To połączenie się zmieniło. Otwórz jego czat ponownie.';

  @override
  String
  get release_core_gateway_queue_screen_disconnected_reconnect_the_chat_then_refresh =>
      'Rozłączono. Połącz czat ponownie, a następnie odśwież.';

  @override
  String release_core_gateway_queue_screen_gateway_queue_unavailable(
    String reason,
  ) {
    return 'Kolejka gatewaya niedostępna: $reason.';
  }

  @override
  String release_core_gateway_queue_screen_not_confirmed_nothing_was_resent(
    String reason,
  ) {
    return 'Nie potwierdzono ($reason). Nic nie zostało wysłane ponownie.';
  }

  @override
  String get release_core_gateway_queue_screen_gateway_confirmed_admission =>
      'Gateway potwierdził przyjęcie.';

  @override
  String
  get release_core_gateway_queue_screen_edited_entry_admitted_at_the_end_of_the =>
      'Edytowana pozycja przyjęta na końcu kolejki.';

  @override
  String get release_core_gateway_queue_screen_discard_unknown_outcome =>
      'Odrzucić pozycję o nieznanym wyniku?';

  @override
  String get release_core_gateway_queue_screen_remove_this_entry =>
      'Usunąć tę pozycję?';

  @override
  String
  get release_core_gateway_queue_screen_the_lost_turn_will_not_be_retried_waiting =>
      'Utracona tura nie zostanie ponowiona. Oczekujące tury mogą teraz ruszyć.';

  @override
  String
  get release_core_gateway_queue_screen_if_the_gateway_has_just_started_this_entry =>
      'Jeśli gateway dopiero rozpoczął tę pozycję, jej usunięcie może zatrzymać tę turę.';

  @override
  String get release_core_gateway_queue_screen_keep => 'Zachowaj';

  @override
  String get release_core_gateway_queue_screen_discard_and_resume =>
      'Odrzuć i wznów';

  @override
  String get release_core_gateway_queue_screen_remove_entry => 'Usuń pozycję';

  @override
  String
  get release_core_gateway_queue_screen_lost_admission_resolved_it_was_not_resent =>
      'Utracone przyjęcie rozwiązane; nie zostało wysłane ponownie.';

  @override
  String get release_core_gateway_queue_screen_gateway_acknowledged_removal =>
      'Gateway potwierdził usunięcie.';

  @override
  String get release_core_gateway_queue_screen_gateway_queue =>
      'Kolejka gatewaya';

  @override
  String get release_core_gateway_queue_screen_refresh_queue =>
      'Odśwież kolejkę';

  @override
  String get release_core_gateway_queue_screen_queue_paused_unknown_outcome =>
      'Kolejka wstrzymana: nieznany wynik';

  @override
  String
  get release_core_gateway_queue_screen_review_the_lost_admission_before_resuming_nothing_is =>
      'Sprawdź utracone przyjęcie przed wznowieniem. Nic nie zostanie wysłane ponownie.';

  @override
  String get release_core_gateway_queue_screen_no_pending_admissions =>
      'Brak oczekujących przyjęć';

  @override
  String get release_core_gateway_queue_screen_discard => 'Odrzuć…';

  @override
  String
  get release_core_gateway_queue_screen_gateway_acknowledged_the_steering_request =>
      'Gateway potwierdził żądanie sterowania.';

  @override
  String get release_core_gateway_queue_screen_steer_running_turn =>
      'Steruj bieżącą turą';

  @override
  String get release_core_gateway_queue_screen_remove => 'Usuń…';

  @override
  String get release_core_gateway_queue_screen_next_prompt => 'Następny prompt';

  @override
  String get release_core_gateway_queue_screen_edit_queued_prompt =>
      'Edytuj prompt w kolejce';

  @override
  String get release_core_gateway_queue_screen_submit_to_gateway_queue =>
      'Wyślij do kolejki gatewaya';

  @override
  String get release_core_gateway_queue_screen_save_at_queue_end =>
      'Zapisz na końcu kolejki';

  @override
  String get release_core_gateway_queue_screen_cancel_edit => 'Anuluj edycję';

  @override
  String get release_core_git_review_pane_the_git_operation_did_not_complete =>
      'Operacja Git nie została ukończona.';

  @override
  String get release_core_git_review_pane_close_git_review =>
      'Zamknij przegląd Git';

  @override
  String get release_core_git_review_pane_pin_lane => 'Przypnij pas';

  @override
  String get release_core_git_review_pane_refresh_git_review =>
      'Odśwież przegląd Git';

  @override
  String get release_core_git_review_pane_uncommitted => 'Niezacommitowane';

  @override
  String get release_core_git_review_pane_last_turn => 'Ostatnia tura';

  @override
  String
  get release_core_git_review_pane_branch_and_last_turn_views_are_read_only =>
      'Widoki gałęzi i ostatniej tury są tylko do odczytu.';

  @override
  String get release_core_git_review_pane_mark_head_as_the_turn_baseline =>
      'Oznacz HEAD jako punkt odniesienia tury';

  @override
  String get release_core_git_review_pane_stage_all =>
      'Dodaj wszystko do indeksu';

  @override
  String get release_core_git_review_pane_discard_every_uncommitted_change =>
      'Odrzucić wszystkie niezacommitowane zmiany?';

  @override
  String
  get release_core_git_review_pane_tracked_files_return_to_head_and_untracked_files =>
      'Śledzone pliki wrócą do HEAD, a nieśledzone pliki w tym katalogu sesji zostaną usunięte.';

  @override
  String get release_core_git_review_pane_discard => 'Odrzuć';

  @override
  String get release_core_git_review_pane_discard_all => 'Odrzuć wszystko';

  @override
  String get release_core_git_review_pane_unstage => 'Usuń z indeksu';

  @override
  String get release_core_git_review_pane_stage => 'Dodaj do indeksu';

  @override
  String get release_core_git_review_pane_discard_file => 'Odrzuć plik';

  @override
  String release_core_git_review_pane_discard_2(String path) {
    return 'Odrzucić $path?';
  }

  @override
  String
  get release_core_git_review_pane_this_restores_the_committed_copy_or_removes_the =>
      'Przywróci to zacommitowaną kopię lub usunie nieśledzony plik.';

  @override
  String get release_core_git_review_pane_commit_message => 'Wiadomość commita';

  @override
  String get release_core_git_review_pane_nothing_in_the_diff_to_summarise =>
      'Brak zmian w diffie do podsumowania.';

  @override
  String get release_core_git_review_pane_generate_message =>
      'Wygeneruj wiadomość';

  @override
  String get release_core_git_review_pane_commit => 'Commituj';

  @override
  String get release_core_git_review_pane_commit_and_push =>
      'Commituj i wypchnij';

  @override
  String get release_core_git_review_pane_push => 'Wypchnij';

  @override
  String get release_core_git_review_pane_create_pull_request =>
      'Utwórz pull request';

  @override
  String get release_core_git_review_pane_pull_request_ready =>
      'Pull request gotowy';

  @override
  String get release_core_git_review_pane_ask_hermes_to_ship =>
      'Poproś Hermesa o wdrożenie';

  @override
  String get release_core_git_review_pane_gh_is_authenticated_on_this_gateway =>
      'gh jest uwierzytelnione na tym gatewayu.';

  @override
  String
  get release_core_git_review_pane_install_the_github_cli_gh_and_sign_in =>
      'Zainstaluj GitHub CLI (gh) i zaloguj się, aby otwierać PR-y';

  @override
  String get release_core_git_review_pane_worktrees => 'Worktree';

  @override
  String get release_core_git_review_pane_main => 'Główny';

  @override
  String release_core_git_review_pane_follow(String branch) {
    return 'Śledzić $branch?';
  }

  @override
  String
  get release_core_git_review_pane_the_session_working_directory_becomes_this_worktree_unless =>
      'Katalog roboczy sesji zmieni się na ten worktree, chyba że pas jest przypięty.';

  @override
  String get release_core_git_review_pane_follow_2 => 'Śledź';

  @override
  String release_core_git_review_pane_remove(String branch) {
    return 'Usunąć $branch?';
  }

  @override
  String get release_core_git_review_pane_the_worktree_directory_is_removed =>
      'Katalog worktree zostanie usunięty.';

  @override
  String get release_core_git_review_pane_remove_2 => 'Usuń';

  @override
  String get release_core_git_review_pane_new_worktree_name =>
      'Nazwa nowego worktree';

  @override
  String get release_core_git_review_pane_new_branch => 'Nowa gałąź';

  @override
  String get release_core_git_review_pane_base_branch => 'Gałąź bazowa';

  @override
  String get release_core_git_review_pane_create_worktree => 'Utwórz worktree';

  @override
  String get release_core_git_review_pane_existing_branch => 'Istniejąca gałąź';

  @override
  String get release_core_git_review_pane_convert_branch_to_worktree =>
      'Przekształć gałąź w worktree';

  @override
  String get release_core_git_review_pane_switch_branch => 'Przełącz gałąź';

  @override
  String
  get release_core_git_review_pane_this_gateway_does_not_support_that_git_operation =>
      'Ten gateway nie obsługuje tej operacji Git.';

  @override
  String
  get release_core_git_review_pane_git_needs_the_session_directory_on_the_local =>
      'Git wymaga katalogu sesji na lokalnym backendzie terminala.';

  @override
  String
  get release_core_git_review_pane_the_gateway_refused_the_git_operation =>
      'Gateway odrzucił operację Git.';

  @override
  String
  get release_core_git_review_pane_the_session_changed_refresh_and_try_again =>
      'Sesja się zmieniła. Odśwież i spróbuj ponownie.';

  @override
  String
  get release_core_git_review_pane_this_review_is_no_longer_the_selected_session =>
      'Ten przegląd nie dotyczy już wybranej sesji.';

  @override
  String
  get release_core_git_review_pane_the_gateway_returned_an_unexpected_git_result =>
      'Gateway zwrócił nieoczekiwany wynik Git.';

  @override
  String
  get release_core_git_review_pane_git_review_requires_the_gateway_transport =>
      'Przegląd Git wymaga transportu gatewaya.';

  @override
  String get release_core_client_held_queue_bar_resume => 'Wznów';

  @override
  String get release_core_client_held_queue_bar_send_queued_prompt =>
      'Wyślij prompt z kolejki';

  @override
  String get release_core_client_held_queue_bar_edit_unsent_prompt =>
      'Edytuj niewysłany prompt';

  @override
  String get release_core_client_held_queue_bar_remove_unsent_prompt =>
      'Usuń niewysłany prompt';

  @override
  String get release_core_workspace_discovery_view_repository_discovery =>
      'Wykrywanie repozytoriów';

  @override
  String get release_core_workspace_discovery_view_refresh_results =>
      'Odśwież wyniki';

  @override
  String release_core_workspace_discovery_view_hide(String path) {
    return 'Ukryj $path';
  }

  @override
  String
  get release_core_workspace_discovery_view_invalid_path_or_discovery_data_use_absolute_server =>
      'Nieprawidłowa ścieżka lub dane wykrywania. Używaj bezwzględnych ścieżek serwera bez elementów . ani ..';

  @override
  String
  get release_core_workspace_discovery_view_this_gateway_does_not_support_repository_discovery =>
      'Ten gateway nie obsługuje wykrywania repozytoriów.';

  @override
  String
  get release_core_workspace_discovery_view_the_gateway_denied_access_to_repository_discovery =>
      'Gateway odmówił dostępu do wykrywania repozytoriów.';

  @override
  String
  get release_core_workspace_discovery_view_the_connection_changed_reopen_discovery_on_the_current =>
      'Połączenie się zmieniło. Otwórz wykrywanie ponownie na bieżącym gatewayu.';

  @override
  String
  get release_core_workspace_discovery_view_the_displayed_settings_have_changed_refresh_before_trying =>
      'Wyświetlane ustawienia się zmieniły. Odśwież przed kolejną próbą.';

  @override
  String
  get release_core_workspace_discovery_view_could_not_load_or_verify_discovery_settings_refresh =>
      'Nie udało się wczytać ani zweryfikować ustawień wykrywania. Odśwież, aby spróbować ponownie.';

  @override
  String release_core_workspace_discovery_view_repositories_shown_of(
    int visible,
    int total,
  ) {
    return 'Pokazane repozytoria: $visible z $total';
  }

  @override
  String
  get release_core_workspace_discovery_view_the_gateway_returned_no_repositories =>
      'Gateway nie zwrócił żadnych repozytoriów.';

  @override
  String
  get release_core_workspace_discovery_view_no_repositories_match_your_device_filters =>
      'Żadne repozytorium nie pasuje do filtrów na tym urządzeniu.';

  @override
  String get release_core_workspace_discovery_view_gateway_scan_policy =>
      'Zasady skanowania gatewaya';

  @override
  String
  get release_core_workspace_discovery_view_this_gateway_did_not_report_a_scan_policy =>
      'Ten gateway nie zgłosił zasad skanowania.';

  @override
  String
  get release_core_workspace_discovery_view_to_scan_folders_configure_repository_scanning_in_the =>
      'Aby skanować foldery, skonfiguruj skanowanie repozytoriów w ustawieniach Desktop profilu gatewaya.';

  @override
  String
  get release_core_workspace_discovery_view_results_can_include_cached_repositories_and_repositories_with =>
      'Wyniki mogą obejmować repozytoria z pamięci podręcznej i repozytoria z sesjami. Skanowanie nie gwarantuje dotarcia do każdego folderu.';

  @override
  String get release_core_workspace_discovery_view_scan_gateway_roots =>
      'Skanuj katalogi główne gatewaya';

  @override
  String
  get release_core_workspace_discovery_view_filter_results_on_this_device =>
      'Filtruj wyniki na tym urządzeniu';

  @override
  String
  get release_core_workspace_discovery_view_only_this_discovery_list_changes_not_the_gateway =>
      'Zmienia się tylko ta lista wykrywania, nie skanowanie gatewaya.';

  @override
  String get release_core_workspace_discovery_view_include_subtrees_empty_all =>
      'Uwzględnij podkatalogi (puste = wszystkie)';

  @override
  String get release_core_workspace_discovery_view_exclude_subtrees =>
      'Wyklucz podkatalogi';

  @override
  String get release_core_workspace_discovery_view_apply_filters =>
      'Zastosuj filtry';

  @override
  String release_core_workspace_discovery_view_hidden_repositories(int count) {
    return 'Ukryte repozytoria ($count)';
  }

  @override
  String get release_core_workspace_discovery_view_undo_hide =>
      'Cofnij ukrycie';

  @override
  String
  get release_core_workspace_discovery_view_one_absolute_server_path_per_line =>
      'Jedna bezwzględna ścieżka serwera na wiersz';

  @override
  String get release_core_project_settings_view_project_settings =>
      'Ustawienia projektu';

  @override
  String
  get release_core_project_settings_view_the_gateway_did_not_confirm_the_selected_project =>
      'Gateway nie potwierdził wybranego projektu ani zmiany. Sprawdź ustawienia przed kolejną próbą.';

  @override
  String
  get release_core_project_settings_view_could_not_verify_these_settings_use_one_absolute =>
      'Nie udało się zweryfikować tych ustawień. Podaj jedną bezwzględną ścieżkę folderu serwera na wiersz, bez elementów . ani ..';

  @override
  String get release_core_project_settings_view_set_active =>
      'Ustaw jako aktywne';

  @override
  String get release_core_project_settings_view_icon => 'Ikona';

  @override
  String get release_core_project_settings_view_folder => 'Folder';

  @override
  String get release_core_project_settings_view_repository => 'Repozytorium';

  @override
  String get release_core_project_settings_view_rocket => 'Rakieta';

  @override
  String get release_core_project_settings_view_star => 'Gwiazdka';

  @override
  String get release_core_project_settings_view_book => 'Książka';

  @override
  String get release_core_project_settings_view_terminal => 'Terminal';

  @override
  String get release_core_project_settings_view_colour => 'Kolor';

  @override
  String get release_core_project_settings_view_primary_folder =>
      'Folder główny';

  @override
  String get release_core_project_settings_view_server_folder_paths =>
      'Ścieżki folderów serwera';

  @override
  String
  get release_core_project_settings_view_one_absolute_path_per_line_existing_folders_are =>
      'Jedna bezwzględna ścieżka na wiersz. Istniejące foldery są zachowywane.';

  @override
  String get release_core_project_settings_view_add_folders => 'Dodaj foldery';

  @override
  String release_core_project_settings_view_choose(String label) {
    return 'Wybierz $label';
  }

  @override
  String
  get release_core_prepared_image_recovery_wait_for_an_empty_draft_before_restoring =>
      'Poczekaj na pusty szkic przed przywróceniem.';

  @override
  String
  get release_core_prepared_image_recovery_no_unacknowledged_image_drafts_in_this_chat =>
      'Brak niepotwierdzonych szkiców obrazów w tym czacie.';

  @override
  String get release_core_prepared_image_recovery_unacknowledged_image_drafts =>
      'Niepotwierdzone szkice obrazów';

  @override
  String
  get release_core_prepared_image_recovery_the_gateway_may_already_have_received_these_restore =>
      'Gateway mógł już je odebrać. Przywróć, aby przejrzeć; nic nie zostanie wysłane.';

  @override
  String get release_core_prepared_image_recovery_image_draft => 'Szkic obrazu';

  @override
  String get release_core_prepared_image_recovery_discard_local_copy =>
      'Odrzuć lokalną kopię';

  @override
  String
  get release_core_prepared_image_recovery_discard_this_local_image_draft =>
      'Odrzucić ten lokalny szkic obrazu?';

  @override
  String
  get release_core_prepared_image_recovery_image_draft_recovery_is_unavailable =>
      'Odzyskiwanie szkiców obrazów jest niedostępne.';

  @override
  String get release_core_prepared_image_recovery_recover_image_draft =>
      'Odzyskaj szkic obrazu…';

  @override
  String get release_core_session_search_mode_menu_could_not_save_search_mode =>
      'Nie udało się zapisać trybu wyszukiwania.';

  @override
  String get release_core_projects_pane_discover_repositories =>
      'Wykryj repozytoria';

  @override
  String
  get release_core_projects_pane_project_created_but_the_gateway_did_not_confirm =>
      'Projekt utworzony, ale gateway nie potwierdził jego pomysłu.';

  @override
  String get release_core_projects_pane_project_idea_optional =>
      'Pomysł na projekt (opcjonalne)';

  @override
  String
  get release_core_projects_pane_saved_in_the_project_description_not_a_file =>
      'Zapisano w opisie projektu, nie w pliku.';

  @override
  String get release_core_project_detail_screen_new_chat_in_this_lane =>
      'Nowy czat na tym pasie';

  @override
  String get release_core_project_detail_screen_review_git => 'Przejrzyj Git';

  @override
  String get release_core_more_pane_gateway_fleet => 'Flota gatewayów';

  @override
  String
  get release_core_more_pane_connected_sessions_hermes_cloud_and_desktop_webapp =>
      'Połączone sesje, Hermes Cloud i Desktop Webapp';

  @override
  String get release_core_more_pane_use_dashboard_sign_in_for_a_named_profile =>
      'Użyj logowania przez dashboard dla nazwanego profilu. Ten starszy interfejs API nie potrafi potwierdzić, który profil jest właścicielem historii czatu.';

  @override
  String get release_core_more_pane_capabilities => 'Możliwości';

  @override
  String
  get release_core_more_pane_install_and_govern_skills_plugins_connectors_and_tool =>
      'Instaluj i kontroluj umiejętności, wtyczki, konektory i backendy narzędzi';

  @override
  String get release_core_more_pane_browser_vault => 'Sejf przeglądarki';

  @override
  String
  get release_core_more_pane_site_logins_addresses_cards_and_credential_sources =>
      'Loginy do stron, adresy, karty i źródła danych logowania';

  @override
  String get release_core_more_pane_agent_policy => 'Zasady agenta';

  @override
  String
  get release_core_more_pane_approvals_checkpoints_browser_access_and_shared_metrics =>
      'Zatwierdzenia, punkty kontrolne, dostęp do przeglądarki i wspólne metryki';

  @override
  String get release_core_more_pane_remote_logs_health_maintenance_and_update =>
      'Zdalne logi, kondycja, konserwacja i aktualizacje';

  @override
  String get release_core_more_pane_schedules => 'Harmonogramy';

  @override
  String get release_core_more_pane_all_profiles_blueprints_catch_up_and_stop =>
      'Wszystkie profile, blueprinty, nadrabianie i zatrzymywanie';

  @override
  String get release_core_more_pane_memory_graph => 'Graf pamięci';

  @override
  String get release_core_more_pane_timeline_edits_and_memory_providers =>
      'Os czasu, edycje i providery pamięci';

  @override
  String get release_core_more_pane_providers_and_routes => 'Providery i trasy';

  @override
  String get release_core_more_pane_keys_endpoints_delegation_and_mixtures =>
      'Klucze, endpointy, delegacja i mieszanki';

  @override
  String get release_core_more_pane_credits_and_plans => 'Kredyty i plany';

  @override
  String
  get release_core_more_pane_consented_nous_billing_when_the_account_allows_it =>
      'Rozliczanie Nous za zgodą, gdy konto na to pozwala';

  @override
  String
  get release_core_fleet_screen_this_gateway_does_not_offer_this_service =>
      'Ten gateway nie oferuje tej usługi.';

  @override
  String
  get release_core_fleet_screen_sign_in_or_permission_required_on_this_gateway =>
      'Wymagane jest zalogowanie lub uprawnienie na tym gatewayu.';

  @override
  String get release_core_fleet_screen_a_secure_gateway_address_is_required =>
      'Wymagany jest bezpieczny adres gatewaya.';

  @override
  String
  get release_core_fleet_screen_the_owner_changed_refresh_before_continuing =>
      'Właściciel się zmienił. Odśwież przed kontynuowaniem.';

  @override
  String
  get release_core_fleet_screen_could_not_verify_the_operation_check_the_gateway =>
      'Nie udało się zweryfikować operacji. Sprawdź gateway i odśwież.';

  @override
  String get release_core_fleet_screen_verified_ssh => 'Zweryfikowany SSH';

  @override
  String
  get release_core_fleet_screen_confirm_a_host_key_inspect_a_remote_service =>
      'Potwierdź klucz hosta, sprawdź zdalną usługę lub otwórz jej powłokę';

  @override
  String get release_core_fleet_screen_cloud_and_desktop_webapp =>
      'Cloud i Desktop Webapp';

  @override
  String get release_core_fleet_screen_register_an_existing_gateway_or_webapp =>
      'Zarejestruj istniejący gateway lub Webapp';

  @override
  String
  get release_core_fleet_screen_sign_in_to_its_address_nothing_is_hosted =>
      'Zaloguj się pod jego adresem. Nic nie jest hostowane na tym urządzeniu.';

  @override
  String get release_core_fleet_screen_fleet_updates => 'Aktualizacje floty';

  @override
  String get release_core_fleet_screen_refresh_roster => 'Odśwież listę hostów';

  @override
  String release_core_fleet_screen_disconnect(String gateway) {
    return 'Rozłącz $gateway';
  }

  @override
  String get release_core_fleet_screen_open_this_gateway_on_launch =>
      'Otwieraj ten gateway przy starcie';

  @override
  String
  get release_core_fleet_screen_primary_for_ares_does_not_change_the_last =>
      'Główny dla Aresa; nie zmienia ostatnio używanego gatewaya.';

  @override
  String get release_core_fleet_screen_reconnect_in_fleet_on_launch =>
      'Połącz ponownie we flocie przy starcie';

  @override
  String get release_core_fleet_screen_no_sessions_for_this_profile =>
      'Brak sesji dla tego profilu.';

  @override
  String get release_core_fleet_screen_more_sessions => 'Więcej sesji';

  @override
  String get release_core_fleet_screen_this_gateway_was_disconnected =>
      'Ten gateway został rozłączony.';

  @override
  String
  get release_core_fleet_screen_some_conversation_data_could_not_be_loaded =>
      'Nie udało się wczytać części danych rozmowy.';

  @override
  String get release_core_fleet_screen_message_this_session =>
      'Napisz do tej sesji';

  @override
  String get release_core_fleet_screen_send_to_this_session =>
      'Wyślij do tej sesji';

  @override
  String get release_core_fleet_updates_screen_update_these_remote_gateways =>
      'Zaktualizować te zdalne gatewaye?';

  @override
  String
  release_core_fleet_updates_screen_this_can_restart_the_backend_and_interrupt_other(
    String gateways,
  ) {
    return 'To może uruchomić ponownie backend i przerwać pracę innym użytkownikom. Nie zaktualizuje Aresa.\n\n$gateways';
  }

  @override
  String get release_core_fleet_updates_screen_update_listed_gateways =>
      'Zaktualizuj wymienione gatewaye';

  @override
  String
  get release_core_fleet_updates_screen_checks_connected_gateways_cloud_is_platform_managed_entries =>
      'Sprawdza połączone gatewaye. Cloud jest zarządzany przez platformę; wpisy bez pochodzenia rejestracji są pomijane.';

  @override
  String get release_core_fleet_updates_screen_check_connected_gateways =>
      'Sprawdź połączone gatewaye';

  @override
  String get release_core_fleet_updates_screen_read_update_receipt =>
      'Odczytaj potwierdzenie aktualizacji';

  @override
  String get release_core_fleet_updates_screen_review_eligible_updates =>
      'Przejrzyj kwalifikujące się aktualizacje';

  @override
  String
  get release_core_fleet_webapp_screen_account_changed_reopen_this_page =>
      'Konto się zmieniło. Otwórz tę stronę ponownie.';

  @override
  String
  get release_core_fleet_webapp_screen_set_the_webapp_s_primary_gateway =>
      'Ustawić główny gateway Webappa?';

  @override
  String
  release_core_fleet_webapp_screen_this_changes_the_shared_registry_not_the_last(
    String webapp,
    String gateway,
    String id,
  ) {
    return '$webapp → $gateway ($id)\nTo zmienia wspólny rejestr, a nie ostatnio używany gateway.';
  }

  @override
  String get release_core_fleet_webapp_screen_set_primary =>
      'Ustaw jako główny';

  @override
  String get release_core_fleet_webapp_screen_serving_profile =>
      'Profil obsługujący';

  @override
  String get release_core_fleet_webapp_screen_hermes_cloud => 'Hermes Cloud';

  @override
  String get release_core_fleet_webapp_screen_discover_signed_in_agents =>
      'Wykryj zalogowanych agentów';

  @override
  String release_core_fleet_webapp_screen_organisation(String organisation) {
    return 'Organizacja: $organisation';
  }

  @override
  String get release_core_fleet_webapp_screen_no_agents_available =>
      'Brak dostępnych agentów.';

  @override
  String get release_core_fleet_webapp_screen_existing_desktop_webapp =>
      'Istniejący Desktop Webapp';

  @override
  String
  get release_core_fleet_webapp_screen_check_gateway_and_web_access_status =>
      'Sprawdź status gatewaya i Web Access';

  @override
  String
  get release_core_fleet_webapp_screen_these_settings_belong_to_the_machine_serving_this =>
      'Te ustawienia należą do maszyny obsługującej tego Webappa. Publikowanie i ponowne uruchomienia nie są zdalnymi działaniami.';

  @override
  String get release_core_fleet_webapp_screen_read_webapp_gateway_registry =>
      'Odczytaj rejestr gatewayów Webappa';

  @override
  String get release_core_fleet_webapp_screen_last_used => 'Ostatnio używany';

  @override
  String get release_core_fleet_webapp_screen_primary => 'Główny';

  @override
  String release_core_fleet_webapp_screen_set_primary_2(String gateway) {
    return 'Ustaw jako główny: $gateway';
  }

  @override
  String get release_core_fleet_webapp_screen_read_shared_display_preferences =>
      'Odczytaj wspólne preferencje wyświetlania';

  @override
  String
  get release_core_fleet_webapp_screen_chat_text_direction_on_this_webapp_and_desktop =>
      'Kierunek tekstu czatu w tym Webappie i w aplikacji Desktop';

  @override
  String release_core_schedule_desk_screen_created_on(
    String job,
    String profile,
  ) {
    return 'Utworzono $job na profilu $profile.';
  }

  @override
  String
  get release_core_schedule_desk_screen_the_list_covers_every_profile_on_this_gateway =>
      'Lista obejmuje wszystkie profile na tym gatewayu. Zatrzymywanie, wstrzymywanie, nadrabianie, dostarczanie i blueprinty są wysyłane do profilu będącego właścicielem zadania.';

  @override
  String get release_core_schedule_desk_screen_a_run_is_in_progress =>
      'Uruchomienie w toku';

  @override
  String get release_core_schedule_desk_screen_no_current_run =>
      'Brak bieżącego uruchomienia';

  @override
  String release_core_schedule_desk_screen_stop_requested_for(String job) {
    return 'Zażądano zatrzymania $job.';
  }

  @override
  String release_core_schedule_desk_screen_no_run_was_in_flight_for(
    String job,
  ) {
    return 'Dla $job nie trwało żadne uruchomienie.';
  }

  @override
  String get release_core_schedule_desk_screen_stop_current_run =>
      'Zatrzymaj bieżące uruchomienie';

  @override
  String get release_core_schedule_desk_screen_pause_future_runs =>
      'Wstrzymaj przyszłe uruchomienia';

  @override
  String get release_core_schedule_desk_screen_resume_future_runs =>
      'Wznów przyszłe uruchomienia';

  @override
  String get release_core_schedule_desk_screen_catch_up_default =>
      'Domyślne nadrabianie';

  @override
  String get release_core_schedule_desk_screen_run_one_missed =>
      'Uruchom jedno pominięte';

  @override
  String get release_core_schedule_desk_screen_skip_missed => 'Pomiń pominięte';

  @override
  String get release_core_schedule_desk_screen_blueprint_recipes =>
      'Przepisy blueprintów';

  @override
  String get release_core_schedule_desk_screen_profile_for_the_new_job =>
      'Profil dla nowego zadania';

  @override
  String release_core_schedule_desk_screen_create(String blueprint) {
    return 'Utwórz $blueprint';
  }

  @override
  String get release_core_schedule_desk_screen_loading_delivery_targets =>
      'Wczytywanie celów dostarczania';

  @override
  String release_core_schedule_desk_screen_no_home_channel(String target) {
    return '$target (brak kanału głównego)';
  }

  @override
  String release_core_memory_graph_screen_edit(String label) {
    return 'Edytuj $label';
  }

  @override
  String get release_core_memory_graph_screen_content => 'Treść';

  @override
  String get release_core_memory_graph_screen_archive_skill =>
      'Archiwizuj umiejętność';

  @override
  String get release_core_memory_graph_screen_delete_memory => 'Usuń pamięć';

  @override
  String release_core_memory_graph_screen_archive_on_it_can_be_restored_on_the(
    String label,
    String profile,
  ) {
    return 'Zarchiwizować $label na profilu $profile? Można ją przywrócić na hoście w Curatorze.';
  }

  @override
  String release_core_memory_graph_screen_delete_from_this_removes_that_memory(
    String label,
    String profile,
  ) {
    return 'Usunąć $label z profilu $profile? Ta pamięć zostanie usunięta.';
  }

  @override
  String get release_core_memory_graph_screen_filter => 'Filtr';

  @override
  String get release_core_memory_graph_screen_timeline => 'Os czasu';

  @override
  String get release_core_memory_graph_screen_play_timeline =>
      'Odtwórz os czasu';

  @override
  String get release_core_memory_graph_screen_layout_code => 'Kod układu';

  @override
  String get release_core_memory_graph_screen_external_memory_providers =>
      'Zewnętrzni providerzy pamięci';

  @override
  String
  get release_core_memory_graph_screen_a_value_is_stored_leave_blank_to_keep =>
      'Wartość jest zapisana. Zostaw puste, aby ją zachować.';

  @override
  String get release_core_memory_graph_screen_save_provider =>
      'Zapisz providera';

  @override
  String release_core_workspace_profiles_screen_applies_to(String profile) {
    return 'Dotyczy: $profile';
  }

  @override
  String get release_core_workspace_profiles_screen_choose_another_profile =>
      'Wybierz inny profil';

  @override
  String
  get release_core_workspace_profiles_screen_could_not_verify_the_selected_profile_on_this =>
      'Nie udało się zweryfikować wybranego profilu na tym gatewayu.';

  @override
  String get release_core_workspace_profiles_screen_create_profile =>
      'Utwórz profil';

  @override
  String get release_core_workspace_profiles_screen_new_profile_id =>
      'Nowy identyfikator profilu';

  @override
  String get release_core_assets_screen_links => 'Linki';

  @override
  String get release_core_workspace_picker_no_matching_items =>
      'Brak pasujących elementów.';

  @override
  String get release_core_workspace_picker_save_layout => 'Zapisz układ';

  @override
  String get release_core_workspace_picker_layout_name => 'Nazwa układu';

  @override
  String
  get release_core_workspace_popout_this_chat_already_has_a_pop_out_window =>
      'Ten czat ma już osobne okno.';

  @override
  String
  get release_core_workspace_popout_could_not_open_this_saved_chat_check_the =>
      'Nie udało się otworzyć tego zapisanego czatu. Sprawdź połączenie i spróbuj ponownie.';

  @override
  String
  get release_core_popout_bootstrap_use_the_main_window_to_change_your_connection =>
      'Użyj głównego okna, aby zmienić połączenie.';

  @override
  String get release_core_guarded_save_refused =>
      'Gateway nie może zapisać tego pliku';

  @override
  String get release_core_guarded_save_unavailable =>
      'Chroniony zapis nie jest dostępny na tym gatewayu';

  @override
  String release_core_git_files_changed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Pliki zmienione w tej turze: $count',
      one: '1 plik zmieniony w tej turze',
    );
    return '$_temp0';
  }

  @override
  String release_core_git_entries_omitted(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Wpisy Git pominięte ze względów bezpieczeństwa: $count.',
      one: '1 wpis Git pominięty, bo nie można go było bezpiecznie pokazać.',
    );
    return '$_temp0';
  }

  @override
  String get release_core_git_staged => 'W indeksie';

  @override
  String get release_core_session_sort_recent => 'Ostatnia aktywność';

  @override
  String get release_core_session_sort_created => 'Najnowsze utworzone';

  @override
  String get release_core_session_sort_status => 'Najpierw uruchomione';

  @override
  String get release_core_session_sort_tokens => 'Najwięcej tokenów';

  @override
  String get release_core_session_sort_cost => 'Najwyższy koszt';

  @override
  String get release_core_session_group_standard => 'Domyślne grupowanie';

  @override
  String get release_core_session_group_status => 'Grupuj według statusu';

  @override
  String get release_core_session_group_project => 'Grupuj według projektu';

  @override
  String release_core_session_tokens(int count) {
    return '$count tokenów';
  }

  @override
  String release_core_search_gateway_mode(String mode) {
    return '$mode (gateway)';
  }

  @override
  String release_core_search_mode_tooltip(String label, String mode) {
    return '$label: $mode';
  }

  @override
  String get release_core_image_recovery_new_turn =>
      'Wysłanie rozpocznie nową turę';

  @override
  String release_core_image_recovery_metadata(int count, String date) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Obrazy: $count · $date',
      one: '1 obraz · $date',
    );
    return '$_temp0';
  }

  @override
  String release_core_discovery_scanning(String state) {
    return 'Skanowanie: $state';
  }

  @override
  String get release_core_discovery_enabled => 'włączone';

  @override
  String get release_core_discovery_disabled => 'wyłączone';

  @override
  String get release_core_discovery_none => 'brak';

  @override
  String release_core_discovery_roots(String paths) {
    return 'Katalogi skanowania: $paths';
  }

  @override
  String release_core_discovery_excluded(String paths) {
    return 'Wykluczone podkatalogi: $paths';
  }

  @override
  String release_core_discovery_repository_sessions(String path, int count) {
    return '$path\nSesje: $count';
  }

  @override
  String get release_core_projects_local_only =>
      'Ten gateway Hermes jest starszy niż projekty po stronie serwera, więc czaty są grupowane tylko na tym urządzeniu. Zaktualizuj Hermesa, aby udostępniać te same projekty na wszystkich urządzeniach.';

  @override
  String get release_core_fleet_no_address => 'Brak adresu gatewaya';

  @override
  String release_core_fleet_diagnostics(String version, String access) {
    return 'Gateway $version · $access';
  }

  @override
  String get release_core_schedule_builtin => 'wbudowany';

  @override
  String get release_core_memory_gateway_profile => 'gateway';

  @override
  String release_core_memory_profile_summary(String profile, String gateway) {
    return 'Profil $profile na gatewayu $gateway. Kod udostępniania przechowuje tylko powiększenie, czas i filtry.';
  }

  @override
  String release_core_memory_layers_summary(
    int memoryBytes,
    int userBytes,
    String provider,
  ) {
    return 'Pamięć wbudowana $memoryBytes bajtów, pamięć użytkownika $userBytes bajtów. Aktywny provider: $provider.';
  }

  @override
  String get release_core_memory_kind_all => 'Wszystkie';

  @override
  String get release_core_memory_kind_skill => 'Umiejętności';

  @override
  String get release_core_memory_kind_memory => 'Pamięć';

  @override
  String get release_core_workspace_failure_stale => 'zmieniono połączenie';

  @override
  String get release_core_workspace_failure_unbound =>
      'brak zweryfikowanego katalogu roboczego';

  @override
  String get release_core_workspace_failure_denied => 'odmowa uprawnień';

  @override
  String get release_core_workspace_failure_ineligible =>
      'operacja niedozwolona dla tego pliku';

  @override
  String get release_core_workspace_failure_unsupported =>
      'nieobsługiwane przez ten gateway';

  @override
  String get release_core_workspace_failure_mismatch =>
      'zdalny stan uległ zmianie';

  @override
  String get release_core_workspace_failure_invalid =>
      'nieprawidłowa odpowiedź gatewaya';

  @override
  String get release_core_workspace_failure_insecure =>
      'wymagane bezpieczne połączenie';

  @override
  String get release_core_workspace_failure_unavailable =>
      'gateway niedostępny';

  @override
  String get release_core_queue_state_queued => 'W kolejce';

  @override
  String get release_core_queue_state_started => 'Rozpoczęto';

  @override
  String get release_core_queue_state_unknown => 'Nieznany wynik';

  @override
  String get release_core_unknown_state => 'Nieznane';

  @override
  String get release_core_fleet_state_idle => 'Brak połączenia';

  @override
  String get release_core_fleet_state_connected => 'Połączono';

  @override
  String get release_core_fleet_state_reconnecting => 'Ponowne łączenie…';

  @override
  String get release_core_fleet_state_sessionExpired => 'Wylogowano';

  @override
  String get release_core_fleet_state_failed => 'Połączenie nie powiodło się';

  @override
  String release_core_workspace_operation_failed(String reason) {
    return 'Nie udało się potwierdzić operacji gatewaya: $reason.';
  }

  @override
  String get release_core_workspace_invalid_data =>
      'Nie udało się zweryfikować danych lub danych wejściowych. Sprawdź je i spróbuj ponownie.';

  @override
  String
  get release_core_parallel_workspace_layout_changed_in_this_window_but_could_not =>
      'Układ zmieniono w tym oknie, ale nie udało się go zapisać.';

  @override
  String get release_core_parallel_workspace_first_pane => 'Pierwszy panel';

  @override
  String get release_core_parallel_workspace_second_pane => 'Drugi panel';

  @override
  String get release_core_parallel_workspace_unavailable_page =>
      'Niedostępna strona';

  @override
  String release_core_parallel_workspace_close_a_tab_first_maximum(
    String maximum,
  ) {
    return 'Najpierw zamknij kartę (maksymalnie $maximum).';
  }

  @override
  String get release_core_parallel_workspace_dock_beside_current_pane =>
      'Zadokuj obok bieżącego panelu';

  @override
  String get release_core_parallel_workspace_add_chat => 'Dodaj czat';

  @override
  String
  get release_core_parallel_workspace_action_failed_check_the_connection_and_try_again =>
      'Działanie nie powiodło się. Sprawdź połączenie i spróbuj ponownie.';

  @override
  String
  get release_core_parallel_workspace_close_a_tab_before_reopening_another =>
      'Zamknij kartę, zanim otworzysz kolejną.';

  @override
  String release_core_parallel_workspace_replace_layout(String name) {
    return 'Zastąpić układ „$name”?';
  }

  @override
  String
  get release_core_parallel_workspace_layout_limit_reached_replace_an_existing_layout =>
      'Osiągnięto limit układów. Zastąp istniejący układ.';

  @override
  String get release_core_parallel_workspace_restore_layout => 'Przywróć układ';

  @override
  String get release_core_parallel_workspace_workspace_options =>
      'Opcje workspace';

  @override
  String get release_core_parallel_workspace_dock_another_pane =>
      'Zadokuj kolejny panel';

  @override
  String get release_core_parallel_workspace_swap_panes => 'Zamień panele';

  @override
  String get release_core_parallel_workspace_undock_second_pane =>
      'Odłącz drugi panel';

  @override
  String get release_core_parallel_workspace_arrange_side_by_side =>
      'Rozmieść obok siebie';

  @override
  String get release_core_parallel_workspace_arrange_top_to_bottom =>
      'Rozmieść od góry do dołu';

  @override
  String release_core_parallel_workspace_change_split_size(String percent) {
    return 'Zmień rozmiar podziału ($percent%)';
  }

  @override
  String get release_core_parallel_workspace_focus_pane_full_screen =>
      'Powiększ panel na pełny ekran';

  @override
  String get release_core_parallel_workspace_open_chat_in_new_window =>
      'Otwórz czat w nowym oknie';

  @override
  String get release_core_parallel_workspace_hide_pane_keep_running =>
      'Ukryj panel (pozostaw uruchomiony)';

  @override
  String get release_core_parallel_workspace_previous_tab => 'Poprzednia karta';

  @override
  String get release_core_parallel_workspace_next_tab => 'Następna karta';

  @override
  String get release_core_parallel_workspace_move_tab_left =>
      'Przenieś kartę w lewo';

  @override
  String get release_core_parallel_workspace_move_tab_right =>
      'Przenieś kartę w prawo';

  @override
  String get release_core_parallel_workspace_reload_current_tab =>
      'Wczytaj ponownie bieżącą kartę';

  @override
  String get release_core_parallel_workspace_close_tab => 'Zamknij kartę';

  @override
  String get release_core_parallel_workspace_close_other_tabs =>
      'Zamknij pozostałe karty';

  @override
  String get release_core_parallel_workspace_close_tabs_to_the_right =>
      'Zamknij karty po prawej';

  @override
  String get release_core_parallel_workspace_close_all_tabs =>
      'Zamknij wszystkie karty';

  @override
  String get release_core_parallel_workspace_reopen_closed_tab =>
      'Otwórz ponownie zamkniętą kartę';

  @override
  String get release_core_parallel_workspace_save_named_layout =>
      'Zapisz nazwany układ';

  @override
  String get release_core_parallel_workspace_restore_named_layout =>
      'Przywróć nazwany układ';

  @override
  String get release_core_parallel_workspace_refresh_chat_list =>
      'Odśwież listę czatów';

  @override
  String get release_core_parallel_workspace_workspace_tools =>
      'Narzędzia workspace';

  @override
  String get release_core_parallel_workspace_choose_a_chat_for_this_pane =>
      'Wybierz czat dla tego panelu';

  @override
  String release_core_parallel_workspace_choose_chat_for(String pane) {
    return 'Wybierz czat dla $pane';
  }

  @override
  String get release_core_parallel_workspace_add_a_chat_to_start_a_workspace =>
      'Dodaj czat, aby rozpocząć workspace.';

  @override
  String get release_core_parallel_workspace_select_a_tab_to_show_its_pane =>
      'Wybierz kartę, aby pokazać jej panel.';

  @override
  String get release_core_parallel_workspace_parallel_workspace =>
      'Workspace równoległy';

  @override
  String get release_core_parallel_workspace_show_workspace =>
      'Pokaż workspace';

  @override
  String get release_core_parallel_workspace_could_not_load_chats_retry =>
      'Nie udało się wczytać czatów. Spróbuj ponownie';

  @override
  String release_core_parallel_workspace_close(String pane) {
    return 'Zamknij $pane';
  }

  @override
  String release_core_parallel_workspace_switch_pane(String pane) {
    return 'Przełącz panel: $pane';
  }

  @override
  String get release_core_workspace_registry_session_id_copied =>
      'Skopiowano identyfikator sesji.';

  @override
  String get release_core_workspace_registry_chat_details => 'Szczegóły czatu';

  @override
  String get release_core_workspace_registry_server_default =>
      'Domyślne serwera';

  @override
  String get release_core_workspace_registry_session_id =>
      'Identyfikator sesji';

  @override
  String get release_core_workspace_registry_title => 'Tytuł';

  @override
  String get release_core_workspace_label_terminals => 'Terminale';

  @override
  String get release_core_workspace_label_copy_id =>
      'Kopiuj identyfikator sesji';

  @override
  String get release_core_workspace_label_contributions => 'Kontrybucje';

  @override
  String get release_core_workspace_owner_inactive =>
      'Właściciel tego workspace nie jest już aktywny.';

  @override
  String get release_core_workspace_select_chat => 'Najpierw wybierz czat.';

  @override
  String get release_core_workspace_chat_unavailable =>
      'Ten czat nie jest dostępny dla tego połączenia.';

  @override
  String get release_core_workspace_page_unavailable =>
      'Ta strona nie jest dostępna dla tego połączenia.';

  @override
  String release_core_client_queue_count(int count) {
    return '$count w kolejce';
  }

  @override
  String release_core_client_queue_paused_count(int count) {
    return '$count w kolejce — wstrzymane';
  }

  @override
  String release_core_git_diff_truncated(String diff) {
    return '$diff\n… skrócono';
  }

  @override
  String get release_core_search_no_models =>
      'Hermes nie zwrócił żadnych skonfigurowanych modeli do wyboru.';

  @override
  String get release_core_chat_archive_unavailable =>
      'Działanie archiwizacji czatu jest niedostępne.';

  @override
  String get release_core_chat_pin_unconfirmed =>
      'Nie potwierdzono stanu przypięcia.';

  @override
  String get release_core_chat_archive_unconfirmed =>
      'Nie potwierdzono stanu archiwizacji.';

  @override
  String get release_core_chat_archive_history_unavailable =>
      'Zarchiwizowana historia niedostępna';

  @override
  String get release_core_quick_chat_history_unavailable =>
      'Historia Quick Chat niedostępna';

  @override
  String get release_core_chat_project_ownership_unavailable =>
      'Właściciel projektu niedostępny';

  @override
  String get release_core_chat_unknown_project => 'Nieznany projekt';

  @override
  String get release_core_chat_local_search_fallback =>
      'Wyszukiwanie wiadomości niedostępne. Pokazano dopasowania lokalne.';

  @override
  String release_core_fleet_update_eligible(String version) {
    return 'Kwalifikuje się · $version';
  }

  @override
  String get release_core_fleet_update_state_1 =>
      'Pominięto: ta sama instalacja';

  @override
  String get release_core_fleet_update_state_2 => 'Nie sprawdzono';

  @override
  String get release_core_fleet_update_state_3 =>
      'Pominięto: zarządzane w chmurze';

  @override
  String get release_core_fleet_update_state_4 =>
      'Pominięto: nie zarejestrowano jako bezpośredni gateway';

  @override
  String get release_core_fleet_update_state_5 =>
      'Pominięto: rozłączony lub zajęty';

  @override
  String get release_core_fleet_update_state_6 =>
      'Brak odpowiedniej aktualizacji';

  @override
  String get release_core_fleet_update_state_7 =>
      'Nie udało się zweryfikować kwalifikacji';

  @override
  String get release_core_fleet_update_state_8 =>
      'Pominięto: nieaktualny, zajęty lub już zlecony';

  @override
  String get release_core_fleet_update_state_9 => 'Zlecanie';

  @override
  String get release_core_fleet_update_state_10 =>
      'Zaakceptowano; potwierdzenie niedostępne';

  @override
  String get release_core_fleet_update_state_11 =>
      'Zaakceptowano; oczekiwanie na potwierdzenie';

  @override
  String get release_core_fleet_update_state_12 =>
      'Pominięto: czat w tej instalacji jest uruchomiony';

  @override
  String get release_core_fleet_update_state_13 =>
      'Nie potwierdzono; nie wysyłaj ponownie automatycznie';

  @override
  String get release_core_fleet_update_state_14 =>
      'Połącz ponownie, aby sprawdzić potwierdzenie';

  @override
  String get release_core_fleet_update_state_15 => 'Potwierdzenie niedostępne';

  @override
  String get release_core_fleet_update_state_16 =>
      'Oczekiwanie na zgodne potwierdzenie';

  @override
  String get release_core_fleet_update_state_17 =>
      'Zaktualizowano; wymagane dalsze działania';

  @override
  String get release_core_fleet_update_state_19 => 'Częściowo zaktualizowano';

  @override
  String get release_core_fleet_update_state_20 =>
      'Aktualizacja nie powiodła się';

  @override
  String get release_core_fleet_update_state_21 => 'Nie potwierdzono';

  @override
  String get release_core_cloud_status_ready => 'Gotowy';

  @override
  String get release_core_cloud_status_online => 'Dostępny';

  @override
  String get release_core_cloud_status_stopped => 'Zatrzymany';

  @override
  String get release_core_cloud_status_error => 'Błąd';

  @override
  String get ng_release_more_contributions_subtitle =>
      'Sprawdzone karty odpowiedzi dla tego połączenia';

  @override
  String get ng_release_more_gateway_fleet => 'Flota gatewayów';

  @override
  String get ng_release_more_memory_graph => 'Graf pamięci';

  @override
  String get ng_release_more_memory_graph_subtitle =>
      'Oś czasu, zmiany i providerzy pamięci';

  @override
  String get ng_release_more_capabilities_subtitle =>
      'Instaluj i zarządzaj umiejętnościami, wtyczkami, konektorami i backendami narzędzi';

  @override
  String get ng_release_more_browser_vault => 'Sejf przeglądarki';

  @override
  String get ng_release_more_browser_vault_subtitle =>
      'Loginy do witryn, adresy, karty i źródła danych logowania';

  @override
  String get ng_release_more_agent_policy => 'Zasady agenta';

  @override
  String get ng_release_more_agent_policy_subtitle =>
      'Zatwierdzenia, punkty kontrolne, dostęp do przeglądarki i wspólne metryki';

  @override
  String get ng_release_more_schedules => 'Harmonogramy';

  @override
  String get ng_release_more_schedules_subtitle =>
      'Wszystkie profile, szablony, nadrabianie i zatrzymywanie';

  @override
  String get ng_release_more_host_subtitle =>
      'Zdalne logi, stan, konserwacja i aktualizacja';

  @override
  String get ng_release_more_providers_routes => 'Providerzy i trasy';

  @override
  String get ng_release_more_providers_routes_subtitle =>
      'Klucze, endpointy, delegowanie i mieszanki';

  @override
  String get ng_release_more_credits_plans => 'Kredyty i plany';

  @override
  String get ng_release_more_credits_plans_subtitle =>
      'Rozliczenia Nous za zgodą, gdy konto na to pozwala';

  @override
  String get ng_release_sign_in_or => 'lub';

  @override
  String ng_release_deployment_sign_in_hint(String message) {
    return '$message Nadal możesz zalogować się tokenem sesji wdrożenia w następnym kroku.';
  }

  @override
  String get ng_release_message_search_unavailable =>
      'Wyszukiwanie wiadomości niedostępne. Pokazano dopasowania lokalne.';

  @override
  String ng_release_insights_days(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'Dni: $days',
      one: '$days dzień',
    );
    return '$_temp0';
  }

  @override
  String get ng_release_signed_in_you => 'ty';

  @override
  String get release_chat_unsent_prompt_gone =>
      'Tego niewysłanego promptu nie ma już w kolejce.';

  @override
  String ng_release_attachment_not_attached(String name) {
    return 'Gateway nie dołączył pliku $name.';
  }

  @override
  String get ng_release_gateway_not_connected =>
      'Nie połączono jeszcze z gatewayem.';

  @override
  String get ng_release_gateway_unreachable =>
      'Nie udało się połączyć z gatewayem.';

  @override
  String get ng_release_projects_scope_changed =>
      'Zakres projektów nie jest już wybrany';

  @override
  String get ng_release_missing_providers => 'Brakujący providerzy';

  @override
  String get ng_release_missing_tasks => 'Brakujące zadania';

  @override
  String ng_release_age_minutes(int count) {
    return '$count min';
  }

  @override
  String ng_release_age_hours(int count) {
    return '$count godz.';
  }

  @override
  String ng_release_age_days(int count) {
    return '$count dni';
  }

  @override
  String ng_release_age_weeks(int count) {
    return '$count tyg.';
  }

  @override
  String ng_release_age_years(int count) {
    return '$count lat';
  }

  @override
  String ng_release_compact_billions(String count) {
    return '$count mld';
  }

  @override
  String ng_release_compact_millions(String count) {
    return '$count mln';
  }

  @override
  String ng_release_compact_thousands(String count) {
    return '$count tys.';
  }

  @override
  String ng_release_token_thousands(String count) {
    return '$count tys.';
  }

  @override
  String ng_release_elapsed_minutes_seconds(int minutes, int seconds) {
    return '$minutes min $seconds s';
  }

  @override
  String ng_release_elapsed_seconds(int seconds) {
    return '$seconds s';
  }

  @override
  String get ng_release_notification_foreground => 'Ares był na ekranie';

  @override
  String get ng_release_notification_stopped => 'tura została zatrzymana';

  @override
  String get ng_release_more_parallel_workspace => 'Workspace równoległy';

  @override
  String get ng_release_more_parallel_workspace_subtitle =>
      'Otwórz wiele czatów na kartach lub obok siebie.';

  @override
  String get ng_release_more_cli => 'Hermes CLI';

  @override
  String get ng_release_more_cli_subtitle => 'Otwórz terminal i uruchom hermes';

  @override
  String get ng_release_more_cli_insecure =>
      'Wymaga połączenia z gatewayem przez HTTPS lub z tego samego urządzenia. Gateway sieciowy po zwykłym HTTP nie może otworzyć terminala hosta.';

  @override
  String get release_chat_unknown_model => 'nieznany';

  @override
  String release_chat_profile_default(String model) {
    return 'Domyślne w profilu: $model';
  }

  @override
  String release_chat_profile_default_provider(String model, String provider) {
    return 'Domyślne w profilu: $model • $provider';
  }

  @override
  String get release_chat_choose_provider =>
      'Ten model jest dostępny u wielu providerów. Wybierz providera, aby kontynuować.';

  @override
  String get release_chat_slash_needs_gateway =>
      'Polecenia ukośnika wymagają gatewaya Desktop';

  @override
  String get release_chat_recovering_without_resending =>
      'Odzyskiwanie bez ponownego wysyłania';

  @override
  String get release_chat_live_request_unreachable =>
      'Przepraszam, nie udało się połączyć z Hermesem w tej sprawie.';

  @override
  String release_chat_live_working(String tool) {
    return 'Hermes pracuje: $tool. Jeszcze nie skończył.';
  }

  @override
  String get release_chat_live_finished_without_spoken_result =>
      'Hermes zakończył tę prośbę bez odpowiedzi głosowej.';

  @override
  String get release_chat_reply_language_unavailable =>
      'Wybrany język odpowiedzi jest niedostępny';

  @override
  String get release_chat_reply_voice_unavailable =>
      'Wybrany głos odpowiedzi jest niedostępny';

  @override
  String get release_chat_reply_voice_configuration_unavailable =>
      'Konfiguracja głosu odpowiedzi jest niedostępna';

  @override
  String get release_chat_notification_review_action =>
      'Otwórz czat, aby sprawdzić żądane działanie.';

  @override
  String get release_chat_notification_respond =>
      'Otwórz czat, aby odpowiedzieć.';

  @override
  String get release_chat_start_new_main_window =>
      'Rozpocznij nowy czat w głównym oknie.';

  @override
  String get release_chat_no_desktop_gateway => 'Brak gatewaya Desktop';

  @override
  String get release_chat_attachment_preparation_cancelled =>
      'Przygotowanie załącznika zostało anulowane.';

  @override
  String get release_chat_approval_authority_revoked =>
      'Uprawnienie do zatwierdzania zostało odebrane.';

  @override
  String get release_chat_gateway_session_disconnected =>
      'Sesja gatewaya Desktop nie jest już połączona';

  @override
  String get release_chat_stop_requested =>
      'Zlecono zatrzymanie. Czekam, aż Hermes zakończy.';

  @override
  String release_chat_stop_request_failed(String error) {
    return 'Nie udało się zlecić zatrzymania: $error';
  }

  @override
  String get release_chat_queued_prompt_not_sent =>
      'Prompt z kolejki nie został wysłany.';

  @override
  String get release_chat_running_turn_unreachable =>
      'Nie udało się dotrzeć do uruchomionej tury. Ponowne łączenie bez wysyłania.';

  @override
  String get release_chat_wait_for_composer =>
      'Poczekaj, aż pole wiadomości będzie dostępne.';

  @override
  String get release_chat_find_in_transcript => 'Znajdź w zapisie';

  @override
  String get release_chat_open_browser_preview => 'Otwórz podgląd przeglądarki';

  @override
  String get release_chat_more_tools => 'Więcej narzędzi czatu';

  @override
  String get release_chat_queue_until_finished =>
      'Dodaj do kolejki do końca tej tury';

  @override
  String get release_chat_format_bold => 'Pogrubienie';

  @override
  String get release_chat_format_italic => 'Kursywa';

  @override
  String get ng_release_chat_gateway_queue_requirements =>
      'Kolejka gatewaya wymaga dołączonego czatu i promptu zawierającego tylko tekst.';

  @override
  String get ng_release_chat_start_new_main_screen =>
      'Rozpocznij nowy czat z głównego ekranu czatu.';

  @override
  String get ng_release_chat_image => 'obraz';

  @override
  String ng_release_chat_tool_seconds(String seconds) {
    return '$seconds s';
  }

  @override
  String get release_preview_chat_changed =>
      'Czat się zmienił. Połącz podgląd ponownie, aby kontynuować.';

  @override
  String get release_preview_authenticating_chat => 'Uwierzytelnianie czatu…';

  @override
  String release_preview_unavailable_reason(String reason) {
    return 'Podgląd niedostępny: $reason';
  }

  @override
  String get release_preview_operation_failed =>
      'Operacja podglądu nie powiodła się.';

  @override
  String get release_preview_added_to_draft =>
      'Dodano do szkicu. Niczego nie wysłano.';

  @override
  String get release_preview_open_site_title => 'Otworzyć tę witrynę?';

  @override
  String release_preview_open_site_body(String origin) {
    return '$origin\n\nTryb czytnika wczytuje tylko ten dokument. Nie udostępnia Hermesowi plików cookie, danych logowania ani strony.';
  }

  @override
  String get release_preview_open_site => 'Otwórz witrynę';

  @override
  String get release_preview_discard_pins_title =>
      'Odrzucić niezapisane pinezki?';

  @override
  String get release_preview_keep_pins => 'Zachowaj pinezki';

  @override
  String get release_preview_share_page_title =>
      'Udostępnić tę stronę temu czatowi?';

  @override
  String release_preview_share_page_body(String origin) {
    return 'Hermes może czytać wyświetlany tekst i listę elementów z $origin oraz przewijać ten panel. Nawigacja kończy udostępnianie. Formularze i dane logowania nie są udostępniane.';
  }

  @override
  String get release_preview_share_page => 'Udostępnij stronę';

  @override
  String release_preview_comment_number(int number) {
    return 'Komentarz nr $number';
  }

  @override
  String get release_preview_note => 'Notatka';

  @override
  String get release_preview_keep_pin => 'Zachowaj pinezkę';

  @override
  String get release_preview_title => 'Podgląd przeglądarki';

  @override
  String get release_preview_hide => 'Ukryj podgląd';

  @override
  String get release_preview_close_and_forget => 'Zamknij i zapomnij stronę';

  @override
  String get release_preview_site_address => 'Adres witryny';

  @override
  String get release_preview_go_to_address => 'Przejdź do adresu';

  @override
  String get release_preview_forward => 'Dalej';

  @override
  String get release_preview_reload => 'Wczytaj ponownie';

  @override
  String get release_preview_share_with_hermes => 'Udostępnij stronę Hermesowi';

  @override
  String get release_preview_stop_sharing => 'Przestań udostępniać stronę';

  @override
  String get release_preview_annotate =>
      'Dodaj adnotację do elementu lub obszaru';

  @override
  String get release_preview_reader_console => 'Konsola czytnika';

  @override
  String get release_preview_reconnect => 'Połącz podgląd ponownie';

  @override
  String get release_preview_reader_mode_help =>
      'Tryb czytnika: HTML i tekst. Bez skryptów, zasobów osadzonych i profilu przeglądarki z zalogowanym kontem.';

  @override
  String release_preview_sharing_origin(String origin) {
    return 'Czytnik udostępniany temu czatowi: $origin';
  }

  @override
  String get release_preview_annotation_help =>
      'Dotknij elementu lub przeciągnij obszar, aby skomentować.';

  @override
  String get release_preview_reader_requests =>
      'Żądania czytnika (JavaScript wyłączony)';

  @override
  String release_preview_selected_requests(int count) {
    return 'Wybrano: $count · JavaScript wyłączony';
  }

  @override
  String get release_preview_copy_all => 'Kopiuj wszystko';

  @override
  String get release_preview_copy_selected => 'Kopiuj wybrane';

  @override
  String get release_preview_add_log_to_draft => 'Dodaj dziennik do szkicu';

  @override
  String release_preview_requests_draft(String log) {
    return 'Żądania czytnika:\n$log';
  }

  @override
  String release_preview_add_pins_to_draft(int count) {
    return 'Dodaj $count do szkicu';
  }

  @override
  String release_preview_request_loaded(String origin, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Elementy czytnika: $count',
      one: '$count element czytnika',
    );
    return 'HTTP 200 · $origin · $_temp0';
  }

  @override
  String release_preview_annotation_intro(String origin) {
    return 'Przejrzyj te komentarze do podglądu $origin. Dołączone wycinki są ponumerowane w tej samej kolejności.';
  }

  @override
  String get release_preview_reader_region => 'obszar czytnika';

  @override
  String get release_preview_capture_failed =>
      'Nie udało się przechwycić tych pikseli.';

  @override
  String get release_preview_address_not_approved =>
      'Ten adres wykracza poza zatwierdzony origin podglądu.';

  @override
  String get release_preview_page_limit => 'Strona przekracza limit czytnika.';

  @override
  String get release_preview_page_unreadable =>
      'Nie udało się odczytać strony.';

  @override
  String get release_preview_page_complex =>
      'Ta strona jest zbyt złożona dla trybu czytnika.';

  @override
  String release_preview_http_failed(int statusCode) {
    return 'HTTP $statusCode. Nie nastąpiło przekierowanie ani logowanie.';
  }

  @override
  String get release_preview_unsupported_type =>
      'W trybie czytnika można otwierać tylko HTML i zwykły tekst.';

  @override
  String get release_preview_load_insecure =>
      'Nie udało się bezpiecznie wczytać witryny.';

  @override
  String get release_preview_crop_limit => 'Wycinek podglądu przekracza limit.';

  @override
  String get release_preview_image_unreadable =>
      'Wybrany obraz jest pusty lub nieczytelny.';

  @override
  String get release_preview_image_budget =>
      'Wybrany obraz przekracza limit 64 MiB dla szkicu.';

  @override
  String get release_preview_image_format =>
      'Nieobsługiwany format obrazu. Wybierz obraz JPEG, PNG lub WebP.';

  @override
  String get release_preview_image_decode =>
      'Nie udało się bezpiecznie zdekodować wybranego obrazu JPEG, PNG lub WebP.';

  @override
  String get release_preview_image_sanitize =>
      'Nie udało się oczyścić tego obrazu. Wybierz prawidłowy obraz JPEG, PNG lub WebP.';

  @override
  String get release_preview_draft_budget =>
      'Załączniki mogą mieć łącznie maksymalnie 64 MiB na szkic.';

  @override
  String get release_preview_generic_file_limit =>
      'Pliki ogólne mogą mieć maksymalnie 16 MiB każdy.';

  @override
  String get release_preview_image_not_sanitized =>
      'Zdalne obrazy trzeba oczyścić przed przesłaniem.';

  @override
  String get release_preview_stage_failed =>
      'Nie udało się dodać dowodów podglądu do szkicu. Spróbuj ponownie.';

  @override
  String get release_misc_find_hermes_on_lan => 'Znajdź Hermesa w sieci LAN';

  @override
  String release_misc_discovery_failed(String error) {
    return 'Wykrywanie nie powiodło się: $error';
  }

  @override
  String get release_misc_no_lan_servers =>
      'Nie znaleziono serwerów Hermes w sieci lokalnej.';

  @override
  String release_misc_api_key_rejected(String endpoint, int statusCode) {
    return 'Klucz API został odrzucony przez $endpoint (HTTP $statusCode).';
  }

  @override
  String get release_misc_api_key_required =>
      'Serwer wymaga klucza API. Podaj swój API_SERVER_KEY.';

  @override
  String release_misc_gateway_not_found(String endpoint) {
    return 'Endpoint gatewaya $endpoint zwrócił HTTP 404. Sprawdź prefiks ścieżki gatewaya i trasy reverse proxy.';
  }

  @override
  String release_misc_gateway_http_error(String endpoint, int statusCode) {
    return 'Endpoint gatewaya $endpoint zwrócił HTTP $statusCode.';
  }

  @override
  String release_misc_gateway_unreachable(String endpoint) {
    return 'Nie można połączyć się z endpointem gatewaya $endpoint.';
  }

  @override
  String get release_core_schedule_invalid_delivery_target =>
      'Nieprawidłowy cel dostarczenia';

  @override
  String get release_core_file_save_direct_only =>
      'Zapisać można tylko plik znajdujący się bezpośrednio w katalogu roboczym.';

  @override
  String get release_core_file_save_hidden =>
      'Gateway nie może zapisywać ukrytych plików.';

  @override
  String get rel_admin_choose_provider => 'Wybierz providera i model.';

  @override
  String get rel_admin_known_effort => 'Wybierz znany poziom wysiłku.';

  @override
  String get rel_admin_endpoint_name_required => 'Podaj nazwę tego endpointu.';

  @override
  String get rel_admin_endpoint_model_required =>
      'Podaj model, który obsługuje ten endpoint.';

  @override
  String get rel_admin_known_api_mode => 'Wybierz Auto lub znany tryb API.';

  @override
  String get rel_admin_endpoint_id_invalid =>
      'Nie można użyć tego identyfikatora endpointu.';

  @override
  String get rel_admin_endpoint_https =>
      'Użyj HTTPS dla zdalnego endpointu lub HTTP na localhost.';

  @override
  String get rel_admin_key_invalid => 'Tego klucza API nie można zapisać.';

  @override
  String get rel_admin_response_shape =>
      'Odpowiedź gatewaya nie odpowiada oczekiwanemu formatowi.';

  @override
  String get rel_admin_limits_required =>
      'Przed zapisaniem podaj limity iteracji, współbieżności i czasu.';

  @override
  String get rel_admin_route_required =>
      'Każda trasa wymaga nazwy i modelu, zanim będzie można ją zapisać.';

  @override
  String get rel_admin_route_unique => 'Nazwy tras muszą być unikalne.';

  @override
  String get rel_admin_route_default_invalid =>
      'Domyślna trasa musi być jedną z zapisanych tras.';

  @override
  String get rel_admin_policy_required =>
      'Wybierz zasadę głośnych lub cichych zdegradowanych odwołań.';

  @override
  String get rel_admin_mixture_missing =>
      'Gateway nie zwrócił aktywnej mieszanki.';

  @override
  String get rel_admin_mixture_slots_required =>
      'Podaj providera i model dla agregatora oraz każdego odwołania.';

  @override
  String get rel_admin_chat_id_required =>
      'Podaj identyfikator czatu, którego dotyczy ta zmiana.';

  @override
  String rel_admin_http_error(String status) {
    return 'Gateway zwrócił HTTP $status.';
  }

  @override
  String get rel_admin_response_unreadable =>
      'Nie udało się odczytać odpowiedzi gatewaya.';

  @override
  String get rel_admin_connect_before_change =>
      'Przed zmianą rozliczeń lub czatu połącz się z aktywną sesją gatewaya.';

  @override
  String get rel_admin_operation_unavailable =>
      'Ten gateway nie udostępnia tej operacji.';

  @override
  String get rel_admin_key_required => 'Podaj klucz do zapisania.';

  @override
  String get rel_admin_key_save_failed => 'Gateway nie zapisał tego klucza.';

  @override
  String get rel_admin_key_clear_required =>
      'Wybierz klucz providera do wyczyszczenia.';

  @override
  String get rel_admin_key_clear_failed => 'Gateway nie wyczyścił tego klucza.';

  @override
  String get rel_admin_endpoint_save_failed =>
      'Gateway nie zapisał tego endpointu.';

  @override
  String get rel_admin_endpoint_activate_failed =>
      'Gateway nie aktywował tego endpointu.';

  @override
  String get rel_admin_accounts_secure_required =>
      'Konta providerów wymagają uwierzytelnionego gatewaya HTTPS lub localhost.';

  @override
  String get rel_admin_accounts_read_failed =>
      'Nie udało się odczytać kont providerów.';

  @override
  String get rel_admin_account_disconnect_failed =>
      'Gateway nie rozłączył tego konta.';

  @override
  String get rel_admin_account_not_disconnectable =>
      'Tego konta providera nie można rozłączyć.';

  @override
  String get rel_admin_backend_required =>
      'Wybierz jeden z dostępnych backendów delegowania.';

  @override
  String get rel_admin_backend_save_failed =>
      'Gateway nie wybrał tego backendu.';

  @override
  String get rel_admin_routes_save_failed => 'Gateway nie zapisał tych tras.';

  @override
  String get rel_admin_profile_route_required =>
      'Każda trasa profilu wymaga nazwy profilu.';

  @override
  String get rel_admin_profile_route_unique =>
      'Trasy profili muszą być unikalne.';

  @override
  String get rel_admin_profile_route_default_invalid =>
      'Domyślna trasa profilu musi być jednym z dozwolonych profili.';

  @override
  String get rel_admin_profile_routes_save_failed =>
      'Gateway nie zapisał tych tras profili.';

  @override
  String get rel_admin_limits_save_failed =>
      'Gateway nie zapisał tych limitów.';

  @override
  String get rel_admin_mixture_save_failed =>
      'Gateway nie zapisał tej mieszanki.';

  @override
  String get rel_admin_credit_amount_required =>
      'Wybierz jedną z oferowanych kwot kredytu.';

  @override
  String get rel_admin_charge_check_failed =>
      'Nie udało się sprawdzić tego obciążenia.';

  @override
  String get rel_admin_reload_amounts_missing =>
      'Nie podano kwot automatycznego doładowania, więc ich nie zmieniono.';

  @override
  String get rel_admin_plan_required => 'Najpierw wybierz plan.';

  @override
  String get rel_admin_plan_scheduled_only =>
      'Stąd można potwierdzić tylko zaplanowaną zmianę planu.';

  @override
  String get rel_admin_billing_refused =>
      'Gateway odrzucił to żądanie rozliczeniowe.';

  @override
  String get rel_admin_request_refused => 'Gateway odrzucił to żądanie.';

  @override
  String get rel_admin_endpoint_answered => 'Endpoint odpowiedział.';

  @override
  String get rel_admin_endpoint_no_answer => 'Endpoint nie odpowiedział.';

  @override
  String get rel_admin_charge_unknown =>
      'Wynik obciążenia nieznany. Może jeszcze się rozliczyć. Sprawdź portal przed ponowną próbą.';

  @override
  String get rel_admin_connect_before_billing =>
      'Przed odczytem rozliczeń połącz się z aktywną sesją gatewaya. Ta strona niczego nie obciąża.';

  @override
  String get rel_admin_preset_required =>
      'Zapisz preset, zanim go zastosujesz.';

  @override
  String get rel_admin_cancel => 'Anuluj';

  @override
  String get rel_admin_refresh => 'Odśwież';

  @override
  String get rel_admin_credits_and_plans => 'Kredyty i plany';

  @override
  String get rel_admin_saved => 'Zapisano';

  @override
  String get rel_admin_name => 'Nazwa';

  @override
  String get rel_admin_base_url => 'Bazowy URL';

  @override
  String get rel_admin_model => 'Model';

  @override
  String get rel_admin_signed_in => 'Zalogowano';

  @override
  String get rel_admin_not_signed_in => 'Nie zalogowano';

  @override
  String get rel_admin_provider => 'Provider';

  @override
  String get rel_admin_apply_to_this_chat => 'Zastosuj do tego czatu';

  @override
  String get rel_admin_auto => 'Auto';

  @override
  String get rel_admin_chat_completions => 'Chat Completions';

  @override
  String get rel_admin_codex_responses => 'Codex Responses';

  @override
  String get rel_admin_anthropic_messages => 'Anthropic Messages';

  @override
  String get rel_admin_could_not_complete_that_request =>
      'Nie udało się wykonać tego żądania.';

  @override
  String get rel_admin_confirm => 'Potwierdź';

  @override
  String get rel_admin_providers_and_billing => 'Providerzy i rozliczenia';

  @override
  String get rel_admin_api_keys => 'Klucze API';

  @override
  String get rel_admin_custom_endpoints => 'Niestandardowe endpointy';

  @override
  String get rel_admin_provider_accounts => 'Konta providerów';

  @override
  String get rel_admin_effort_and_speed_presets =>
      'Presety wysiłku i szybkości';

  @override
  String get rel_admin_delegation => 'Delegowanie';

  @override
  String get rel_admin_mixture_of_agents => 'Mieszanka agentów';

  @override
  String get rel_admin_no_provider_keys_were_reported_for_this_profile =>
      'Nie zgłoszono żadnych kluczy providerów dla tego profilu.';

  @override
  String get rel_admin_not_saved => 'Nie zapisano';

  @override
  String get rel_admin_new_key_value => 'Nowa wartość klucza';

  @override
  String get rel_admin_provider_key_saved => 'Klucz providera zapisany.';

  @override
  String get rel_admin_save_key => 'Zapisz klucz';

  @override
  String get rel_admin_clear_provider_key => 'Wyczyść klucz providera';

  @override
  String get rel_admin_provider_key_cleared => 'Klucz providera wyczyszczony.';

  @override
  String get rel_admin_clear_key => 'Wyczyść klucz';

  @override
  String get rel_admin_new_endpoint => 'Nowy endpoint';

  @override
  String get rel_admin_api_key => 'Klucz API';

  @override
  String get rel_admin_leave_blank_to_keep_a_key_this_endpoint_already_has =>
      'Pozostaw puste, aby zachować klucz, który ten endpoint już ma.';

  @override
  String get rel_admin_reachable => 'Osiągalny';

  @override
  String get rel_admin_unreachable => 'Nieosiągalny';

  @override
  String get rel_admin_test_endpoint => 'Testuj endpoint';

  @override
  String get rel_admin_endpoint_saved => 'Endpoint zapisany.';

  @override
  String get rel_admin_save_endpoint => 'Zapisz endpoint';

  @override
  String get rel_admin_use_this_endpoint => 'Użyj tego endpointu';

  @override
  String
  get rel_admin_make_this_named_endpoint_the_current_model_for_this_profile =>
      'Ustawić ten nazwany endpoint jako bieżący model tego profilu?';

  @override
  String get rel_admin_endpoint_is_now_current =>
      'Endpoint jest teraz bieżący.';

  @override
  String get rel_admin_use_endpoint => 'Użyj endpointu';

  @override
  String get rel_admin_delete_endpoint => 'Usuń endpoint';

  @override
  String get rel_admin_delete_this_named_endpoint_from_the_profile =>
      'Usunąć ten nazwany endpoint z profilu?';

  @override
  String get rel_admin_endpoint_deleted => 'Endpoint usunięty.';

  @override
  String get rel_admin_signing_in_stays_on_the_provider_sign_in_screen =>
      'Logowanie pozostaje na ekranie logowania providera. Rozłączenie następuje tylko wtedy, gdy ten gateway zgłosi, że konto można usunąć.';

  @override
  String get rel_admin_disconnect_this_provider_account_on_the_gateway =>
      'Rozłączyć to konto providera na gatewayu?';

  @override
  String get rel_admin_provider_account_disconnected =>
      'Konto providera rozłączone.';

  @override
  String get rel_admin_disconnect => 'Rozłącz';

  @override
  String get rel_admin_not_disconnectable => 'Nie można rozłączyć';

  @override
  String get rel_admin_fast => 'Szybko';

  @override
  String get rel_admin_preset_saved_for_this_model =>
      'Preset zapisany dla tego modelu.';

  @override
  String get rel_admin_save_preset => 'Zapisz preset';

  @override
  String get rel_admin_chat_id => 'Identyfikator czatu';

  @override
  String get rel_admin_apply_preset => 'Zastosuj preset';

  @override
  String get rel_admin_set_this_chat_s_effort_and_speed_from_the_saved_preset =>
      'Ustawić wysiłek i szybkość tego czatu z zapisanego presetu?';

  @override
  String get rel_admin_preset_applied_to_this_chat =>
      'Preset zastosowany do tego czatu.';

  @override
  String get rel_admin_this_route_sends_the_picked_effort_unchanged =>
      'Ta trasa wysyła wybrany wysiłek bez zmian.';

  @override
  String get rel_admin_show_route_clamp => 'Pokaż ograniczenie trasy';

  @override
  String get rel_admin_delegation_backend => 'Backend delegowania';

  @override
  String get rel_admin_delegation_backend_saved =>
      'Backend delegowania zapisany.';

  @override
  String get rel_admin_save_backend => 'Zapisz backend';

  @override
  String get rel_admin_max_iterations => 'Maks. iteracji';

  @override
  String get rel_admin_max_concurrent_children =>
      'Maks. równoczesnych procesów podrzędnych';

  @override
  String get rel_admin_child_timeout_seconds =>
      'Limit czasu procesu podrzędnego (s)';

  @override
  String get rel_admin_delegation_effort_leave_unchanged =>
      'Wysiłek delegowania – bez zmian';

  @override
  String get rel_admin_delegation_limits_saved =>
      'Limity delegowania zapisane.';

  @override
  String get rel_admin_save_limits => 'Zapisz limity';

  @override
  String get rel_admin_remove_route => 'Usuń trasę';

  @override
  String get rel_admin_route_name => 'Nazwa trasy';

  @override
  String get rel_admin_route_provider => 'Provider trasy';

  @override
  String get rel_admin_route_model => 'Model trasy';

  @override
  String get rel_admin_route_effort_unchanged => 'Wysiłek trasy bez zmian';

  @override
  String get rel_admin_add_route => 'Dodaj trasę';

  @override
  String get rel_admin_default_route => 'Domyślna trasa';

  @override
  String get rel_admin_delegation_routes_saved => 'Trasy delegowania zapisane.';

  @override
  String get rel_admin_save_routes => 'Zapisz trasy';

  @override
  String get rel_admin_profile_routes_saved => 'Trasy profili zapisane.';

  @override
  String get rel_admin_save_profile_routes => 'Zapisz trasy profili';

  @override
  String get rel_admin_no_mixture_is_loaded => 'Nie wczytano żadnej mieszanki.';

  @override
  String get rel_admin_mixture_enabled => 'Mieszanka włączona';

  @override
  String get rel_admin_loud_degraded_references =>
      'Głośne zdegradowane odwołania';

  @override
  String get rel_admin_silent_degraded_references =>
      'Ciche zdegradowane odwołania';

  @override
  String get rel_admin_aggregator => 'Agregator';

  @override
  String get rel_admin_aggregator_provider => 'Provider agregatora';

  @override
  String get rel_admin_aggregator_model => 'Model agregatora';

  @override
  String get rel_admin_reference_provider => 'Provider odwołania';

  @override
  String get rel_admin_reference_model => 'Model odwołania';

  @override
  String get rel_admin_add_reference_model => 'Dodaj model odwołania';

  @override
  String get rel_admin_mixture_saved => 'Mieszanka zapisana.';

  @override
  String get rel_admin_save_mixture => 'Zapisz mieszankę';

  @override
  String get rel_admin_credit_purchase_submitted => 'Zakup kredytów złożony.';

  @override
  String get rel_admin_credit_purchase_settled => 'Zakup kredytów rozliczony.';

  @override
  String get rel_admin_credit_and_plan_changes_wait_for_confirmation_a_plan =>
      'Zmiany kredytów i planu czekają na potwierdzenie. Plan, który obciążyłby od razu, jest pokazywany, ale nie jest tu potwierdzany.';

  @override
  String get rel_admin_buy_credits => 'Kup kredyty';

  @override
  String get rel_admin_retry_same_charge => 'Ponów to samo obciążenie';

  @override
  String get rel_admin_retry_the_same_credit_charge_this_does_not_start =>
      'Ponów to samo obciążenie kredytów. Nie rozpoczyna to drugiego zakupu.';

  @override
  String get rel_admin_credit_purchases_are_not_available_for_this_account =>
      'Zakupy kredytów nie są dostępne dla tego konta.';

  @override
  String get rel_admin_auto_reload => 'Automatyczne doładowanie';

  @override
  String get rel_admin_read_only_until_this_account_can_charge =>
      'Tylko do odczytu, dopóki to konto nie może obciążać.';

  @override
  String get rel_admin_auto_reload_updated =>
      'Automatyczne doładowanie zaktualizowane.';

  @override
  String get rel_admin_keep_going_on_credits => 'Korzystaj dalej z kredytów';

  @override
  String get rel_admin_continue_on_credits_when_the_plan_window_is_used_up =>
      'Korzystać dalej z kredytów, gdy okno planu się wyczerpie?';

  @override
  String
  get rel_admin_stop_continuing_on_credits_when_the_plan_window_is_used_up =>
      'Przestać korzystać z kredytów, gdy okno planu się wyczerpie?';

  @override
  String get rel_admin_credit_continuation_updated =>
      'Kontynuacja na kredytach zaktualizowana.';

  @override
  String get rel_admin_this_plan_change_is_not_confirmed_from_ares =>
      'Ta zmiana planu nie jest potwierdzana z Ares.';

  @override
  String get rel_admin_this_change_is_scheduled_confirm_to_apply_it =>
      'Ta zmiana jest zaplanowana. Potwierdź, aby ją zastosować.';

  @override
  String get rel_admin_preview_plan => 'Podgląd planu';

  @override
  String get rel_admin_schedule_plan_change => 'Zaplanuj zmianę planu';

  @override
  String get rel_admin_plan_change_scheduled => 'Zmiana planu zaplanowana.';

  @override
  String get rel_admin_confirm_scheduled_plan_change =>
      'Potwierdź zaplanowaną zmianę planu';

  @override
  String rel_admin_remove_key_confirm(String key) {
    return 'Usunąć zapisaną wartość $key z tego profilu?';
  }

  @override
  String rel_admin_current_endpoint(String name) {
    return '$name · bieżący';
  }

  @override
  String rel_admin_endpoint_result(
    String status,
    String transport,
    String count,
    String message,
  ) {
    return '$status · $transport · modele: $count. $message';
  }

  @override
  String rel_admin_disconnect_account(String name) {
    return 'Rozłącz $name';
  }

  @override
  String rel_admin_delegation_blocked(String reason) {
    return 'Delegowanie zablokowane: $reason';
  }

  @override
  String rel_admin_backend_unavailable(String name) {
    return '$name · niedostępny';
  }

  @override
  String rel_admin_reference_number(String number) {
    return 'Odwołanie $number';
  }

  @override
  String rel_admin_reload_enable_confirm(String amount, String threshold) {
    return 'Włączyć automatyczne doładowanie i obciążać $amount, gdy saldo spadnie poniżej $threshold?';
  }

  @override
  String rel_admin_reload_disable_confirm(String amount, String threshold) {
    return 'Wyłączyć automatyczne doładowanie? Obecnie obciąża $amount, gdy saldo spadnie poniżej $threshold.';
  }

  @override
  String get rel_admin_this_plan => 'ten plan';

  @override
  String rel_admin_plan_confirm(String name) {
    return 'Zaplanuj $name. Zmiana jest zaplanowana na koniec bieżącego okresu. Teraz nic nie jest pobierane.';
  }

  @override
  String rel_admin_plan_confirm_price(String name, String price) {
    return 'Zaplanuj $name w cenie $price. Zmiana jest zaplanowana na koniec bieżącego okresu. Teraz nic nie jest pobierane.';
  }

  @override
  String rel_admin_plan_confirm_when(String name, String when) {
    return 'Zaplanuj $name. Zmiana wejdzie w życie $when. Teraz nic nie jest pobierane.';
  }

  @override
  String rel_admin_plan_confirm_price_when(
    String name,
    String price,
    String when,
  ) {
    return 'Zaplanuj $name w cenie $price. Zmiana wejdzie w życie $when. Teraz nic nie jest pobierane.';
  }

  @override
  String rel_admin_balance(String amount) {
    return 'Saldo $amount';
  }

  @override
  String rel_admin_buy_confirm(String amount) {
    return 'Obciąż metodę płatności na tym koncie Nous kwotą \$$amount. To wydatek prawdziwych pieniędzy.';
  }

  @override
  String rel_admin_reload_portal(String url) {
    return 'Zmień automatyczne doładowanie w portalu: $url';
  }

  @override
  String rel_admin_team_portal(String url) {
    return 'Subskrypcje zespołowe zmienia się w portalu: $url';
  }

  @override
  String get rel_admin_effort_none => 'brak';

  @override
  String get rel_admin_effort_minimal => 'minimalny';

  @override
  String get rel_admin_effort_low => 'niski';

  @override
  String get rel_admin_effort_medium => 'średni';

  @override
  String get rel_admin_effort_high => 'wysoki';

  @override
  String get rel_admin_effort_xhigh => 'bardzo wysoki';

  @override
  String get rel_admin_effort_max => 'maksymalny';

  @override
  String get rel_admin_effort_ultra => 'ultra';

  @override
  String get rel_admin_auto_lower => 'auto';

  @override
  String get rel_admin_create => 'Utwórz';

  @override
  String get rel_admin_prompt => 'Prompt';

  @override
  String get rel_admin_new_profile_id => 'Nowy identyfikator profilu';

  @override
  String get rel_admin_this_operation_is_unavailable_on_this_gateway =>
      'Ta operacja jest niedostępna na tym gatewayu.';

  @override
  String get rel_admin_access_denied_by_the_gateway =>
      'Gateway odmówił dostępu.';

  @override
  String get rel_admin_connection_changed_reopen_profiles =>
      'Połączenie się zmieniło. Otwórz ponownie Profile.';

  @override
  String
  get rel_admin_invalid_input_or_gateway_response_check_the_target_before =>
      'Nieprawidłowe dane wejściowe lub odpowiedź gatewaya. Sprawdź cel przed ponowną próbą.';

  @override
  String get rel_admin_could_not_verify_the_result_refresh_the_target_before =>
      'Nie udało się zweryfikować wyniku. Odśwież cel przed kolejną próbą.';

  @override
  String get rel_admin_edit_soul_md => 'Edytuj SOUL.md';

  @override
  String get rel_admin_persona => 'Persona';

  @override
  String get rel_admin_persona_saved => 'Persona zapisana.';

  @override
  String get rel_admin_not_set => 'nie ustawiono';

  @override
  String get rel_admin_enabled => 'Włączone';

  @override
  String get rel_admin_keys_to_remove_comma_separated =>
      'Klucze do usunięcia (oddzielone przecinkami)';

  @override
  String get rel_admin_saved_and_applied_by_the_gateway =>
      'Zapisano i zastosowano przez gateway.';

  @override
  String get rel_admin_saved_a_gateway_restart_may_be_required =>
      'Zapisano. Może być wymagane ponowne uruchomienie gatewaya.';

  @override
  String get rel_admin_create_signed_route => 'Utwórz podpisaną trasę';

  @override
  String get rel_admin_route_id => 'ID trasy';

  @override
  String get rel_admin_signature => 'Podpis';

  @override
  String get rel_admin_events_comma_separated =>
      'Zdarzenia (oddzielone przecinkami)';

  @override
  String get rel_admin_delivery_target => 'Cel dostarczania';

  @override
  String get rel_admin_skills_comma_separated =>
      'Umiejętności (oddzielone przecinkami)';

  @override
  String get rel_admin_delivery_mode => 'Tryb dostarczania';

  @override
  String get rel_admin_delivery_chat_id_optional =>
      'ID czatu dostarczania (opcjonalne)';

  @override
  String get rel_admin_hide_signing_secret => 'Ukryj sekret podpisywania';

  @override
  String get rel_admin_reveal_signing_secret => 'Pokaż sekret podpisywania';

  @override
  String get rel_admin_edit_persona => 'Edytuj personę';

  @override
  String get rel_admin_portable_profile_bundle => 'Przenośny pakiet profilu';

  @override
  String get rel_admin_clone_profile => 'Klonuj profil';

  @override
  String get rel_admin_rename_display_label => 'Zmień etykietę wyświetlania';

  @override
  String get rel_admin_rename_profile => 'Zmień nazwę profilu';

  @override
  String get rel_admin_new_name => 'Nowa nazwa';

  @override
  String get rel_admin_rename_verified => 'Zmianę nazwy zweryfikowano.';

  @override
  String get rel_admin_delete_profile => 'Usuń profil';

  @override
  String get rel_admin_profile_id_to_delete => 'ID profilu do usunięcia';

  @override
  String get rel_admin_profile_deleted => 'Profil usunięty.';

  @override
  String
  get rel_admin_profile_deleted_server_identity_cleanup_is_still_pending =>
      'Profil usunięty. Czyszczenie tożsamości serwera nadal oczekuje.';

  @override
  String get rel_admin_export_profile_archive => 'Eksportuj archiwum profilu';

  @override
  String get rel_admin_import_profile_archive => 'Importuj archiwum profilu';

  @override
  String get rel_admin_import_a_trusted_profile => 'Importuj zaufany profil';

  @override
  String get rel_admin_absolute_archive_path_on_gateway =>
      'Bezwzględna ścieżka archiwum na gatewayu';

  @override
  String get rel_admin_messaging_channels => 'Kanały wiadomości';

  @override
  String get rel_admin_dm_pairing_requests => 'Prośby o parowanie w DM';

  @override
  String get rel_admin_no_pending_or_approved_users =>
      'Brak oczekujących lub zatwierdzonych użytkowników.';

  @override
  String get rel_admin_legacy_pairing_no_verifiable_request_id_ask_the_user =>
      'Starsze parowanie: brak weryfikowalnego ID żądania. Poproś użytkownika o ponowne sparowanie.';

  @override
  String get rel_admin_pairing_change_verified =>
      'Zmianę parowania zweryfikowano.';

  @override
  String get rel_admin_create_telegram_bot_by_qr =>
      'Utwórz bota Telegramu przez kod QR';

  @override
  String get rel_admin_create_telegram_bot => 'Utwórz bota Telegramu';

  @override
  String get rel_admin_bot_name => 'Nazwa bota';

  @override
  String get rel_admin_telegram_bot_creation_qr_code =>
      'Kod QR do utworzenia bota Telegramu';

  @override
  String get rel_admin_check_telegram_pairing => 'Sprawdź parowanie Telegramu';

  @override
  String get rel_admin_waiting_for_telegram => 'Oczekiwanie na Telegram.';

  @override
  String get rel_admin_apply_telegram_bot => 'Zastosuj bota Telegramu';

  @override
  String get rel_admin_allowed_numeric_user_ids =>
      'Dozwolone numeryczne ID użytkowników';

  @override
  String get rel_admin_saved_restart_still_required =>
      'Zapisano. Ponowne uruchomienie nadal wymagane.';

  @override
  String get rel_admin_saved_gateway_restart_requested =>
      'Zapisano; zażądano ponownego uruchomienia gatewaya.';

  @override
  String get rel_admin_cancel_telegram_setup => 'Anuluj konfigurację Telegramu';

  @override
  String get rel_admin_inbound_webhooks => 'Przychodzące webhooki';

  @override
  String get rel_admin_enable_webhook_service => 'Włącz usługę webhooków';

  @override
  String get rel_admin_enable_webhooks => 'Włącz webhooki';

  @override
  String get rel_admin_enabled_restart_still_required =>
      'Włączono. Ponowne uruchomienie nadal wymagane.';

  @override
  String get rel_admin_enabled_restart_requested =>
      'Włączono; zażądano ponownego uruchomienia.';

  @override
  String get rel_admin_route_change_verified => 'Zmianę trasy zweryfikowano.';

  @override
  String get rel_admin_delete_route => 'Usuń trasę';

  @override
  String get rel_admin_disable_route => 'Wyłącz trasę';

  @override
  String get rel_admin_enable_route => 'Włącz trasę';

  @override
  String get rel_admin_back_up_entire_agent_home =>
      'Utwórz kopię zapasową całego katalogu domowego agenta';

  @override
  String get rel_admin_transfer_to_a_cloud_agent => 'Przenieś do agenta Cloud';

  @override
  String get rel_admin_check_backup_progress =>
      'Sprawdź postęp kopii zapasowej';

  @override
  String get rel_admin_save_backup_to_this_device =>
      'Zapisz kopię zapasową na tym urządzeniu';

  @override
  String get rel_admin_save_sensitive_full_home_archive =>
      'Zapisz wrażliwe archiwum całego katalogu domowego';

  @override
  String get rel_admin_save_cancelled => 'Zapisywanie anulowane.';

  @override
  String get rel_admin_backup_saved => 'Kopię zapasową zapisano.';

  @override
  String get rel_admin_up_to_32_mib_larger_archives_remain_on_the_gateway =>
      'Do 32 MiB. Większe archiwa pozostają na gatewayu.';

  @override
  String rel_admin_persona_scope(String scope) {
    return 'Zapisz personę dla $scope.';
  }

  @override
  String rel_admin_configure_channel(String name) {
    return 'Skonfiguruj $name';
  }

  @override
  String rel_admin_channel_warning(String scope) {
    return 'Dotyczy $scope. Puste pole zachowuje istniejącą wartość. Aby usunąć wartość, podaj jej klucz poniżej.';
  }

  @override
  String rel_admin_hook_warning(String scope) {
    return 'Dotyczy $scope. Użyj unikalnej nazwy. Gateway tworzy sekret podpisywania. Jeśli inny operator utworzy tę nazwę jednocześnie, host może zastąpić tę trasę.';
  }

  @override
  String rel_admin_hook_created(String url) {
    return 'Utworzono $url. Zapisz sekret podpisywania przed wyjściem.';
  }

  @override
  String rel_admin_clone_warning(String scope) {
    return 'Skopiuj ustawienia, umiejętności, personę i ewentualne dane uwierzytelniające providerów z $scope. Tokeny wiadomości nie są pobierane.';
  }

  @override
  String rel_admin_cloned(String source, String destination) {
    return 'Sklonowano $source do $destination.';
  }

  @override
  String rel_admin_rename_target(String name) {
    return 'Zmień nazwę $name';
  }

  @override
  String rel_admin_rename_label_warning(String scope) {
    return 'Zmień etykietę prezentacji dla $scope. Jej ID pozostaje domyślne.';
  }

  @override
  String rel_admin_rename_warning(String scope) {
    return 'Zmień nazwę $scope na serwerze. Działający gateway może się zatrzymać.';
  }

  @override
  String rel_admin_delete_target(String name) {
    return 'Usuń $name';
  }

  @override
  String rel_admin_delete_profile_warning(String scope) {
    return 'Trwale usuń $scope, wraz z sesjami i danymi uwierzytelniającymi. Wpisz dokładne ID profilu.';
  }

  @override
  String rel_admin_export_target(String name) {
    return 'Eksportuj $name';
  }

  @override
  String rel_admin_export_warning(String scope) {
    return 'Utwórz plik .tar.gz w $scope. Znane magazyny danych uwierzytelniających są wykluczone, ale prywatne dane mogą pozostać. Sprawdź przed udostępnieniem.';
  }

  @override
  String rel_admin_archive_on(String gateway, String path) {
    return 'Archiwum na $gateway: $path';
  }

  @override
  String rel_admin_import_warning(String gateway) {
    return 'Użyj sprawdzonego pliku .tar.gz, który już znajduje się na $gateway. Może zawierać wtyczki, skrypty i harmonogramy. Wymagane jest nowe ID profilu.';
  }

  @override
  String rel_admin_imported(String name) {
    return 'Zaimportowano $name.';
  }

  @override
  String rel_admin_approve_user(String user) {
    return 'Zatwierdź $user';
  }

  @override
  String rel_admin_revoke_user(String user) {
    return 'Odbierz dostęp $user';
  }

  @override
  String rel_admin_allow_pair(String platform, String scope) {
    return '$platform w $scope: zezwól temu użytkownikowi na dostęp do wiadomości.';
  }

  @override
  String rel_admin_remove_pair(String platform, String scope) {
    return '$platform w $scope: odbierz temu użytkownikowi dostęp do wiadomości.';
  }

  @override
  String rel_admin_telegram_start(String scope) {
    return 'Rozpocznij parowanie Telegramu w $scope za pomocą usługi konfiguracji gatewaya.';
  }

  @override
  String rel_admin_expires(String time) {
    return 'Wygasa: $time';
  }

  @override
  String rel_admin_telegram_apply(String bot, String scope) {
    return 'Włącz @$bot w $scope i spróbuj ponownie uruchomić gateway. Wiadomości mogą wysyłać tylko wymienieni użytkownicy.';
  }

  @override
  String rel_admin_hooks_enable(String scope) {
    return 'Włącz przychodzące webhooki w $scope i spróbuj ponownie uruchomić gateway.';
  }

  @override
  String rel_admin_disable_target(String name) {
    return 'Wyłącz $name';
  }

  @override
  String rel_admin_enable_target(String name) {
    return 'Włącz $name';
  }

  @override
  String rel_admin_hook_change(String name, String scope) {
    return 'Zmień dokładnie $name w $scope.';
  }

  @override
  String rel_admin_backup_warning(String gateway) {
    return 'To nie jest kopia zapasowa ustawień Ares. Zapisz wszystkie profile, sesje i dane uwierzytelniające na $gateway. Archiwum jest wrażliwe.';
  }

  @override
  String rel_admin_backup_started(String gateway) {
    return 'Kopię zapasową rozpoczęto na $gateway.';
  }

  @override
  String rel_admin_backup_verified(String gateway, String path) {
    return 'Kopię zapasową zweryfikowano na $gateway: $path';
  }

  @override
  String rel_admin_backup_running(String gateway) {
    return 'Kopia zapasowa nadal trwa na $gateway.';
  }

  @override
  String get rel_admin_choice_yes => 'tak';

  @override
  String get rel_admin_choice_no => 'nie';

  @override
  String get rel_admin_choice_generic => 'ogólny';

  @override
  String get rel_admin_choice_log => 'dziennik';

  @override
  String get rel_admin_choice_email => 'e-mail';

  @override
  String get rel_admin_choice_github_comment => 'komentarz GitHub';

  @override
  String get rel_admin_choice_agent => 'Agent przetwarza zdarzenie';

  @override
  String get rel_admin_choice_direct => 'Dostarczanie bezpośrednie';

  @override
  String get rel_admin_configured => 'skonfigurowano';

  @override
  String get rel_admin_state_pending_restart => 'oczekuje na restart';

  @override
  String get rel_admin_state_unknown => 'nieznany';

  @override
  String get rel_admin_state_connected => 'połączono';

  @override
  String get rel_admin_state_disconnected => 'rozłączono';

  @override
  String get rel_admin_state_disabled => 'wyłączono';

  @override
  String get rel_admin_state_enabled => 'włączono';

  @override
  String get rel_admin_state_running => 'działa';

  @override
  String get rel_admin_state_stopped => 'zatrzymano';

  @override
  String get rel_admin_state_error => 'błąd';

  @override
  String get rel_admin_state_not_configured => 'nieskonfigurowany';

  @override
  String get rel_admin_state_startup_failed => 'uruchamianie nie powiodło się';

  @override
  String get rel_admin_state_gateway_stopped => 'gateway zatrzymany';

  @override
  String get rel_admin_state_connecting => 'łączenie';

  @override
  String get rel_admin_state_retrying => 'ponawianie';

  @override
  String get rel_admin_state_fatal => 'krytyczny';

  @override
  String get rel_admin_unsupported_or_oversized_profile_archive =>
      'Nieobsługiwane lub zbyt duże archiwum profilu.';

  @override
  String get rel_admin_current_layout => 'Bieżący układ';

  @override
  String get rel_admin_one_pane => 'Jeden panel';

  @override
  String get rel_admin_stacked => 'Ułożone pionowo';

  @override
  String get rel_admin_side_by_side => 'Obok siebie';

  @override
  String get rel_admin_no_supported_appearance_in_this_profile =>
      'Ten profil nie obsługuje wyglądu.';

  @override
  String get rel_admin_review_appearance_saved_with_this_profile =>
      'Sprawdź wygląd zapisany z tym profilem';

  @override
  String get rel_admin_applies_only_to_this_named_profile_on_this_device =>
      'Dotyczy tylko tego nazwanego profilu na tym urządzeniu. Zaimportowany układ zaczyna się od pustych paneli; czaty wybierz samodzielnie.';

  @override
  String get rel_admin_apply_to_this_profile_on_this_device =>
      'Zastosuj do tego profilu na tym urządzeniu';

  @override
  String get rel_admin_export_prepares_a_tar_gz_on_the_gateway_review =>
      'Eksport przygotowuje plik .tar.gz na gatewayu. Przed zapisaniem kopii tutaj sprawdź jego przenośne pliki. Import otwiera lokalne archiwum do przeglądu; samo otwarcie niczego nie przesyła.';

  @override
  String get rel_admin_prepare_profile_export => 'Przygotuj eksport profilu';

  @override
  String get rel_admin_open_tar_gz_from_this_device =>
      'Otwórz plik .tar.gz z tego urządzenia';

  @override
  String get rel_admin_only_selected_text_files_travel_review_for_secrets_and =>
      'Przenoszone są tylko wybrane pliki tekstowe. Sprawdź je pod kątem sekretów i prywatnych informacji. Konfiguracja, umiejętności i harmonogramy mogą zmienić działanie nowego profilu.';

  @override
  String get rel_admin_include_this_reviewed_file =>
      'Dołącz ten sprawdzony plik';

  @override
  String get rel_admin_apply_appearance_to_the_new_profile_on_this_device =>
      'Zastosuj wygląd do nowego profilu na tym urządzeniu';

  @override
  String
  get rel_admin_imports_colours_and_pane_sizes_never_chats_tools_or_session_ids =>
      'Importuje kolory i rozmiary paneli, nigdy czaty, narzędzia ani identyfikatory sesji.';

  @override
  String
  get rel_admin_the_gateway_retains_a_private_staged_copy_import_creates =>
      'Gateway zachowuje prywatną kopię roboczą. Import tworzy nowy profil; nie zastąpi istniejącego.';

  @override
  String get rel_admin_appearance_not_applied_the_gateway_did_not_confirm_the =>
      ' Wygląd nie został zastosowany: gateway nie potwierdził sprawdzonej nakładki.';

  @override
  String get rel_admin_appearance_applied_on_this_device =>
      ' Wygląd zastosowano na tym urządzeniu.';

  @override
  String get rel_admin_appearance_was_not_saved_on_this_device =>
      ' Wygląd nie został zapisany na tym urządzeniu.';

  @override
  String get rel_admin_save_reviewed_profile_bundle =>
      'Zapisz sprawdzony pakiet profilu';

  @override
  String get rel_admin_profile_bundle_saved => 'Pakiet profilu zapisano.';

  @override
  String get rel_admin_import_selected_files => 'Importuj wybrane pliki';

  @override
  String get rel_admin_save_selected_files_to_device =>
      'Zapisz wybrane pliki na urządzeniu';

  @override
  String rel_admin_layout_first_pane(String layout, String percent) {
    return '$layout · $percent% pierwszego panelu';
  }

  @override
  String rel_admin_appearance_summary(String skin, String mode, String layout) {
    return 'Motyw: $skin · Tryb: $mode · $layout';
  }

  @override
  String rel_admin_appearance_applied(String gateway, String profile) {
    return 'Wygląd zastosowano do $gateway / $profile.';
  }

  @override
  String rel_admin_bundle_summary(
    String profile,
    String count,
    String omitted,
  ) {
    return 'Pakiet: $profile · pliki do sprawdzenia: $count · pominięto: $omitted';
  }

  @override
  String rel_admin_imported_on(String name, String gateway) {
    return 'Zaimportowano $name na $gateway.';
  }

  @override
  String get rel_admin_unchanged => 'bez zmian';

  @override
  String get rel_admin_mode_system => 'systemowy';

  @override
  String get rel_admin_mode_light => 'jasny';

  @override
  String get rel_admin_mode_dark => 'ciemny';

  @override
  String get rel_admin_skin_classic => 'klasyczny';

  @override
  String get rel_admin_skin_midnight => 'północ';

  @override
  String get rel_admin_skin_ember => 'żar';

  @override
  String get rel_admin_skin_mono => 'monochromatyczny';

  @override
  String get rel_admin_skin_cyberpunk => 'cyberpunk';

  @override
  String get rel_admin_skin_slate => 'łupek';

  @override
  String get rel_admin_no_available_cloud_agents_in_this_account =>
      'Brak dostępnych agentów Cloud na tym koncie.';

  @override
  String get rel_admin_the_previous_undo_receipt_could_not_be_verified_no =>
      'Nie udało się zweryfikować poprzedniego potwierdzenia cofnięcia. Nie wprowadzono żadnych zmian.';

  @override
  String get rel_admin_transfer_to_cloud => 'Przenieś do Cloud';

  @override
  String
  get rel_admin_connection_changed_leave_this_page_a_restore_already_submitted =>
      'Połączenie uległo zmianie. Opuść tę stronę. Wysłane już przywracanie może być kontynuowane.';

  @override
  String get rel_admin_find_my_cloud_agents => 'Znajdź moje agenty Cloud';

  @override
  String
  get rel_admin_undo_replaces_the_destination_with_its_pre_transfer_backup =>
      'Cofnięcie zastępuje cel jego kopią zapasową sprzed transferu.';

  @override
  String get rel_admin_replace_this_cloud_agent_with_the_entire_source_home =>
      'Zastąp tego agenta Cloud całym katalogiem domowym źródła, wraz z danymi uwierzytelniającymi, rozmowami i plikami. Źródło nie zostanie usunięte. Przychodzące boty wiadomości zostaną wyłączone.';

  @override
  String get rel_admin_type_destination_agent_id =>
      'Wpisz ID agenta docelowego';

  @override
  String
  get rel_admin_could_not_retain_the_local_undo_receipt_keep_this_page_open =>
      'Nie udało się zachować lokalnego potwierdzenia cofnięcia. Nie zamykaj tej strony.';

  @override
  String get rel_admin_undo_transfer => 'Cofnij transfer';

  @override
  String get rel_admin_replace_cloud_agent => 'Zastąp agenta Cloud';

  @override
  String
  get rel_admin_local_undo_receipt_forgotten_no_remote_backup_was_removed =>
      'Zapomniano lokalne potwierdzenie cofnięcia. Nie usunięto żadnej zdalnej kopii zapasowej.';

  @override
  String get rel_admin_forget_local_undo_receipt_only =>
      'Zapomnij tylko lokalne potwierdzenie cofnięcia';

  @override
  String get rel_admin_stop_before_restore => 'Zatrzymaj przed przywróceniem';

  @override
  String get rel_admin_do_not_close_this_page_restore_runs_on_the =>
      'Nie zamykaj tej strony. Przywracanie działa na celu i nie można go anulować.';

  @override
  String get rel_admin_files_restored_destination_gateway_needs_attention =>
      'Pliki przywrócono; docelowy gateway wymaga uwagi.';

  @override
  String rel_admin_transfer_sign_in(String origin) {
    return 'Zaloguj się do dokładnie jednego zapisanego połączenia Ares dla $origin, a następnie wróć tutaj.';
  }

  @override
  String rel_admin_transfer_source(String gateway, String profile) {
    return 'Źródło: $gateway / $profile';
  }

  @override
  String rel_admin_transfer_destination(String name, String origin) {
    return 'Cel: $name · $origin / default';
  }

  @override
  String rel_admin_agent_id(String id) {
    return 'ID agenta: $id';
  }

  @override
  String rel_admin_transfer_status(String phase) {
    return 'Stan: $phase';
  }

  @override
  String rel_admin_copied_percent(String percent) {
    return 'Skopiowano $percent%';
  }

  @override
  String rel_admin_undo_point(String path) {
    return 'Punkt cofnięcia na celu: $path';
  }

  @override
  String rel_admin_messaging_disabled(String channels) {
    return 'Wiadomości wyłączone: $channels';
  }

  @override
  String get rel_admin_phase_prepared => 'przygotowano';

  @override
  String get rel_admin_phase_backup => 'kopia zapasowa';

  @override
  String get rel_admin_phase_upload => 'przesyłanie';

  @override
  String get rel_admin_phase_restore => 'przywracanie';

  @override
  String get rel_admin_phase_finished => 'zakończono';

  @override
  String get rel_admin_phase_failed => 'niepowodzenie';

  @override
  String get rel_admin_phase_undo => 'cofnięcie';

  @override
  String get rel_admin_phase_undone => 'cofnięto';

  @override
  String rel_ops_cap_install_blocked(String verdict, String detail) {
    return 'Instalacja zablokowana ($verdict): $detail';
  }

  @override
  String rel_ops_cap_scan_confirm(String verdict, String requested) {
    return 'Werdykt skanowania: $verdict. Potwierdź $requested przed instalacją.';
  }

  @override
  String rel_ops_cap_install_unconfirmed(String requested) {
    return 'Gateway nie potwierdził instalacji $requested.';
  }

  @override
  String rel_ops_cap_edit_skill(String name) {
    return 'Edytuj $name';
  }

  @override
  String rel_ops_cap_archive_skill(String name) {
    return 'Zarchiwizować $name?';
  }

  @override
  String rel_ops_cap_archive_explanation(String command) {
    return 'Umiejętność została zarchiwizowana i można ją przywrócić za pomocą $command.';
  }

  @override
  String rel_ops_cap_install_anyway(String name) {
    return 'Zainstaluj mimo to $name';
  }

  @override
  String rel_ops_cap_install_despite_scan(String name) {
    return 'Zainstalować $name mimo skanowania?';
  }

  @override
  String rel_ops_cap_scan_warning(String name) {
    return 'Skan bezpieczeństwa zablokował $name. To potwierdzenie dotyczy tylko $name.';
  }

  @override
  String rel_ops_cap_accept_scan_warning(String name) {
    return 'Akceptowanie możliwości nie omija skanowania $name.';
  }

  @override
  String rel_ops_cap_review_scan(String name) {
    return 'Sprawdź skanowanie $name';
  }

  @override
  String rel_ops_cap_desktop_grants(String description) {
    return '$description\nUprawnienia do folderów i skryptów podglądu pozostają w aplikacji Desktop na tym komputerze. Usunięcie wtyczki tutaj nie odbiera tych lokalnych uprawnień.';
  }

  @override
  String rel_ops_cap_remove_plugin(String name) {
    return 'Usunąć $name?';
  }

  @override
  String rel_ops_cap_probe_result(String name, String tools) {
    return 'Sonda $name: $tools';
  }

  @override
  String rel_ops_cap_save_tool_grants_for(String connector) {
    return 'Zapisz uprawnienia narzędzi dla $connector';
  }

  @override
  String rel_ops_cap_backends_for(String name) {
    return 'Backendy dla $name';
  }

  @override
  String rel_ops_cap_use_backend_confirmation(String name) {
    return 'Użyć $name?';
  }

  @override
  String rel_ops_cap_unlock_source(String name) {
    return 'Odblokuj $name';
  }

  @override
  String get rel_ops_cap_capabilities => 'Możliwości';

  @override
  String get rel_ops_cap_plugins => 'Wtyczki';

  @override
  String get rel_ops_cap_connectors => 'Konektory';

  @override
  String get rel_ops_cap_backends => 'Backendy';

  @override
  String get rel_ops_cap_save_skill => 'Zapisz umiejętność';

  @override
  String get rel_ops_cap_archive => 'Archiwizuj';

  @override
  String get rel_ops_cap_hub_identifier => 'Identyfikator huba';

  @override
  String get rel_ops_cap_install => 'Zainstaluj';

  @override
  String get rel_ops_cap_update_all => 'Aktualizuj wszystko';

  @override
  String get rel_ops_cap_unlock => 'Odblokuj';

  @override
  String get rel_ops_cap_lock => 'Zablokuj';

  @override
  String get rel_ops_cap_this_update_adds_capabilities_nothing_changed_yet =>
      'Ta aktualizacja dodaje możliwości. Nic jeszcze nie zmieniono.';

  @override
  String get rel_ops_cap_the_scan_blocked_this_plugin =>
      'Skan bezpieczeństwa zablokował tę wtyczkę.';

  @override
  String get rel_ops_cap_the_plugin_was_not_changed =>
      'Wtyczka nie została zmieniona.';

  @override
  String get rel_ops_cap_repository => 'Repozytorium';

  @override
  String get rel_ops_cap_install_plugin => 'Zainstaluj wtyczkę';

  @override
  String get rel_ops_cap_update_plugins => 'Aktualizuj wtyczki';

  @override
  String get rel_ops_cap_accept_capabilities => 'Akceptuj możliwości';

  @override
  String get rel_ops_cap_update => 'Aktualizuj';

  @override
  String get rel_ops_cap_remove_desktop_half => 'Usuń część desktopową';

  @override
  String get rel_ops_cap_server_name => 'Nazwa serwera';

  @override
  String get rel_ops_cap_command => 'Polecenie';

  @override
  String get rel_ops_cap_http_url => 'Adres URL HTTP';

  @override
  String get rel_ops_cap_add_server => 'Dodaj serwer';

  @override
  String get rel_ops_cap_probe => 'Sprawdź';

  @override
  String get rel_ops_cap_probe_failed => 'Sprawdzenie nie powiodło się.';

  @override
  String get rel_ops_cap_logs => 'Logi';

  @override
  String get rel_ops_cap_mcp_log => 'Log MCP';

  @override
  String get rel_ops_cap_connector => 'Konektor';

  @override
  String get rel_ops_cap_account_alias => 'Alias konta';

  @override
  String get rel_ops_cap_link_account => 'Połącz konto';

  @override
  String get rel_ops_cap_remove_account => 'Usuń konto';

  @override
  String get rel_ops_cap_tool_connector => 'Konektor narzędzi';

  @override
  String get rel_ops_cap_load_tools => 'Wczytaj narzędzia';

  @override
  String get rel_ops_cap_save_tool_grants => 'Zapisz uprawnienia narzędzi';

  @override
  String
  get rel_ops_cap_this_policy_has_no_member_revision_so_tool_grants_stay_unchanged =>
      'Ta zasada nie ma wersji członka, więc uprawnienia narzędzi pozostają bez zmian.';

  @override
  String get rel_ops_cap_active => 'Aktywny';

  @override
  String get rel_ops_cap_use => 'Użyj';

  @override
  String get rel_ops_cap_run_setup => 'Uruchom konfigurację';

  @override
  String get rel_ops_cap_terminal_backends => 'Backendy terminala';

  @override
  String get rel_ops_cap_this_changes_the_terminal_backend_for_this_profile =>
      'To zmienia backend terminala dla tego profilu.';

  @override
  String get rel_ops_cap_use_backend => 'Użyj backendu';

  @override
  String get rel_ops_cap_select => 'Wybierz';

  @override
  String get rel_ops_cap_browser_vault => 'Sejf przeglądarki';

  @override
  String
  get rel_ops_cap_saved_site_logins_addresses_and_cards_passwords_stay_in_the_secure_fields_and_are_not_listed_here =>
      'Zapisane loginy do stron, adresy i karty. Hasła pozostają w bezpiecznych polach i nie są tu wyświetlane.';

  @override
  String get rel_ops_cap_remove_saved_item => 'Usuń zapisaną pozycję';

  @override
  String get rel_ops_cap_delete_this_item => 'Usunąć tę pozycję?';

  @override
  String get rel_ops_cap_unlocked => 'Odblokowano';

  @override
  String get rel_ops_cap_locked => 'Zablokowano';

  @override
  String get rel_ops_cap_not_detected => 'Nie wykryto';

  @override
  String get rel_ops_cap_master_password => 'Hasło główne';

  @override
  String get rel_ops_cap_login => 'Login';

  @override
  String get rel_ops_cap_address => 'Adres';

  @override
  String get rel_ops_cap_card => 'Karta';

  @override
  String get rel_ops_cap_label => 'Etykieta';

  @override
  String get rel_ops_cap_site_origin => 'Origin witryny';

  @override
  String get rel_ops_cap_identifier => 'Identyfikator';

  @override
  String get rel_ops_cap_password => 'Hasło';

  @override
  String get rel_ops_cap_authenticator_key => 'Klucz uwierzytelniający';

  @override
  String get rel_ops_cap_street => 'Ulica';

  @override
  String get rel_ops_cap_city => 'Miasto';

  @override
  String get rel_ops_cap_postal_code => 'Kod pocztowy';

  @override
  String get rel_ops_cap_country => 'Kraj';

  @override
  String get rel_ops_cap_name_on_card => 'Imię i nazwisko na karcie';

  @override
  String get rel_ops_cap_card_number => 'Numer karty';

  @override
  String get rel_ops_cap_expiry_month => 'Miesiąc ważności';

  @override
  String get rel_ops_cap_expiry_year => 'Rok ważności';

  @override
  String get rel_ops_cap_security_code => 'Kod bezpieczeństwa';

  @override
  String get rel_ops_cap_this_gateway_has_no_shared_metrics_consent_method =>
      'Ten gateway nie ma metody zgody na udostępnianie metryk.';

  @override
  String get rel_ops_cap_agent_policy => 'Zasady agenta';

  @override
  String get rel_ops_cap_loading_policy => 'Zasady wczytywania';

  @override
  String get rel_ops_cap_approval_timeout => 'Limit czasu zatwierdzenia';

  @override
  String get rel_ops_cap_confirm_mcp_reloads => 'Potwierdzaj przeładowania MCP';

  @override
  String get rel_ops_cap_command_allowlist => 'Lista dozwolonych komend';

  @override
  String get rel_ops_cap_file_checkpoints => 'Punkty kontrolne plików';

  @override
  String get rel_ops_cap_checkpoint_limit => 'Limit punktów kontrolnych';

  @override
  String get rel_ops_cap_browser_private_urls =>
      'Prywatne adresy URL przeglądarki';

  @override
  String get rel_ops_cap_use_my_real_browser_profile =>
      'Używaj mojego prawdziwego profilu przeglądarki';

  @override
  String get rel_ops_cap_save_policy => 'Zapisz zasady';

  @override
  String get rel_ops_cap_shared_metrics_for_this_profile =>
      'Udostępniane metryki dla tego profilu';

  @override
  String get rel_ops_cap_send_shared_metrics => 'Wysyłaj udostępniane metryki';

  @override
  String get rel_ops_cap_error_enter_a_label => 'Wpisz etykietę.';

  @override
  String get rel_ops_cap_error_enter_a_valid_url_like_https_example_com =>
      'Wpisz poprawny adres URL, np. https://example.com.';

  @override
  String get rel_ops_cap_error_enter_the_identifier_and_password =>
      'Wpisz identyfikator i hasło.';

  @override
  String
  get rel_ops_cap_error_enter_the_card_name_number_expiry_and_security_code =>
      'Wpisz nazwę na karcie, numer, datę ważności i kod bezpieczeństwa.';

  @override
  String get rel_ops_cap_error_enter_the_street_city_postal_code_and_country =>
      'Wpisz ulicę, miasto, kod pocztowy i kraj.';

  @override
  String
  get rel_ops_cap_error_the_gateway_returned_a_response_that_could_not_be_read =>
      'Gateway zwrócił odpowiedź, której nie można odczytać.';

  @override
  String rel_ops_cap_error_the_gateway_refused_the_request_status(
    int statusCode,
  ) {
    return 'Gateway odrzucił żądanie ($statusCode).';
  }

  @override
  String
  rel_ops_cap_error_this_connection_has_no_gateway_socket_so_method_is_unavailable(
    String method,
  ) {
    return 'To połączenie nie ma gniazda gatewaya, więc $method jest niedostępne.';
  }

  @override
  String get rel_ops_cap_error_choose_a_skill => 'Wybierz umiejętność.';

  @override
  String get rel_ops_cap_error_the_skill_text_was_not_returned =>
      'Nie zwrócono treści umiejętności.';

  @override
  String get rel_ops_cap_error_the_skill_was_not_saved =>
      'Nie zapisano umiejętności.';

  @override
  String get rel_ops_cap_error_the_skill_was_not_archived =>
      'Nie zarchiwizowano umiejętności.';

  @override
  String get rel_ops_cap_error_the_skill_was_not_installed =>
      'Nie zainstalowano umiejętności.';

  @override
  String get rel_ops_cap_error_skill_updates_did_not_start =>
      'Aktualizacje umiejętności nie zostały uruchomione.';

  @override
  String get rel_ops_cap_error_the_skill_was_not_removed =>
      'Nie usunięto umiejętności.';

  @override
  String get rel_ops_cap_error_enter_a_skill_or_plugin_identifier =>
      'Wpisz identyfikator umiejętności lub wtyczki.';

  @override
  String get rel_ops_cap_error_choose_a_plugin => 'Wybierz wtyczkę.';

  @override
  String get rel_ops_cap_error_the_plugin_was_not_removed =>
      'Nie usunięto wtyczki.';

  @override
  String get rel_ops_cap_error_the_desktop_half_was_not_removed =>
      'Nie usunięto części desktopowej.';

  @override
  String
  get rel_ops_cap_error_this_gateway_did_not_give_the_plugin_a_stable_key =>
      'Ten gateway nie nadał wtyczce stałego klucza.';

  @override
  String get rel_ops_cap_error_the_plugin_was_not_changed =>
      'Nie zmieniono wtyczki.';

  @override
  String get rel_ops_cap_error_choose_a_server => 'Wybierz serwer.';

  @override
  String get rel_ops_cap_error_name_the_server => 'Podaj nazwę serwera.';

  @override
  String get rel_ops_cap_error_give_the_server_a_command_or_an_http_s_url =>
      'Podaj serwerowi komendę lub adres URL http(s).';

  @override
  String get rel_ops_cap_error_choose_a_toolset => 'Wybierz zestaw narzędzi.';

  @override
  String get rel_ops_cap_error_tool_backend_status_was_not_returned =>
      'Nie zwrócono stanu backendu narzędzi.';

  @override
  String get rel_ops_cap_error_choose_a_provider => 'Wybierz providera.';

  @override
  String get rel_ops_cap_error_this_provider_has_no_setup_action =>
      'Ten provider nie ma akcji konfiguracji.';

  @override
  String get rel_ops_cap_error_setup_did_not_start =>
      'Konfiguracja nie została uruchomiona.';

  @override
  String get rel_ops_cap_error_choose_a_terminal_backend =>
      'Wybierz backend terminala.';

  @override
  String get rel_ops_cap_error_name_the_connector => 'Podaj nazwę konektora.';

  @override
  String get rel_ops_cap_error_choose_an_account => 'Wybierz konto.';

  @override
  String
  get rel_ops_cap_error_reload_the_connector_policy_before_changing_tool_grants =>
      'Wczytaj ponownie zasady konektora przed zmianą uprawnień narzędzi.';

  @override
  String get rel_ops_cap_error_choose_an_item => 'Wybierz pozycję.';

  @override
  String get rel_ops_cap_error_choose_a_source => 'Wybierz źródło.';

  @override
  String get rel_ops_cap_error_enter_the_master_password =>
      'Wpisz hasło główne.';

  @override
  String get rel_ops_cap_error_gateway_config_was_not_returned =>
      'Nie zwrócono konfiguracji gatewaya.';

  @override
  String get rel_ops_cap_error_choose_a_known_approval_mode =>
      'Wybierz znany tryb zatwierdzania.';

  @override
  String get rel_ops_cap_error_use_a_positive_limit => 'Podaj dodatni limit.';

  @override
  String get rel_ops_cap_error_the_policy_was_not_saved =>
      'Nie zapisano zasad.';

  @override
  String get rel_ops_cap_value_manual => 'ręczne';

  @override
  String get rel_ops_cap_value_smart => 'inteligentne';

  @override
  String get rel_ops_cap_value_off => 'wyłączone';

  @override
  String get rel_ops_cap_value_safe => 'bezpieczne';

  @override
  String get rel_ops_cap_value_caution => 'ostrożne';

  @override
  String get rel_ops_cap_value_dangerous => 'niebezpieczne';

  @override
  String get rel_ops_cap_value_blocked => 'zablokowane';

  @override
  String get rel_ops_cap_value_clean => 'czyste';

  @override
  String get rel_ops_cap_value_ready => 'gotowe';

  @override
  String get rel_ops_cap_value_available => 'dostępne';

  @override
  String get rel_ops_cap_value_unavailable => 'niedostępne';

  @override
  String get rel_ops_cap_value_enabled => 'włączone';

  @override
  String get rel_ops_cap_value_disabled => 'wyłączone';

  @override
  String get rel_ops_cap_value_active => 'aktywne';

  @override
  String get rel_ops_cap_value_inactive => 'nieaktywne';

  @override
  String get rel_ops_cap_value_installed => 'zainstalowane';

  @override
  String get rel_ops_cap_value_missing => 'brakujące';

  @override
  String get rel_ops_cap_value_configured => 'skonfigurowane';

  @override
  String get rel_ops_cap_value_not_configured => 'nieskonfigurowane';

  @override
  String get rel_ops_cap_value_error => 'błąd';

  @override
  String get rel_ops_cap_value_unknown => 'nieznane';

  @override
  String get rel_ops_cap_value_login => 'login';

  @override
  String get rel_ops_cap_value_address => 'adres';

  @override
  String get rel_ops_cap_value_payment => 'płatność';

  @override
  String get rel_ops_term_connecting => 'Łączenie…';

  @override
  String get rel_ops_term_unbound =>
      'Brak pasującej aktywnej sesji lub katalogu roboczego hosta. Najpierw otwórz czat, do którego należy terminal.';

  @override
  String get rel_ops_term_unsupported =>
      'Ten gateway nie oferuje tej funkcji terminala. Nie uruchomiono lokalnej powłoki.';

  @override
  String get rel_ops_term_local_pty_unavailable =>
      'Dołączony lokalny PTY jest niedostępny na tym urządzeniu.';

  @override
  String get rel_ops_term_operation_failed =>
      'Nie udało się otworzyć ani kontrolować terminala. Sprawdź host, dane logowania i odcisk klucza. Nie uruchomiono zapasowej powłoki.';

  @override
  String get rel_ops_term_input_refused =>
      'Odrzucono dane wejściowe. Otwórz ponownie czat źródłowy.';

  @override
  String get rel_ops_term_cancel => 'Anuluj';

  @override
  String get rel_ops_term_confirm => 'Potwierdź';

  @override
  String get rel_ops_term_open_device_title =>
      'Otworzyć powłokę na tym urządzeniu?';

  @override
  String get rel_ops_term_ssh_shell => 'Powłoka SSH';

  @override
  String get rel_ops_term_local_shell => 'Powłoka lokalna';

  @override
  String get rel_ops_term_connection_lost => 'Utracono połączenie';

  @override
  String get rel_ops_term_shell_ended => 'Powłoka zakończona';

  @override
  String get rel_ops_term_no_owner =>
      'Ten czat nie ma uwierzytelnionego właściciela terminala gatewaya. Sam adres URL ani logowanie w Cloud nie dają dostępu do powłoki.';

  @override
  String get rel_ops_term_open_gateway_title => 'Otworzyć powłokę gatewaya?';

  @override
  String get rel_ops_term_shell_expired => 'Powłoka zakończona lub wygasła';

  @override
  String get rel_ops_term_disconnected => 'Rozłączono';

  @override
  String get rel_ops_term_gateway_shell => 'Powłoka gatewaya';

  @override
  String get rel_ops_term_close_body =>
      'Zakończ tę powłokę. Aby pozostawić ją działającą, ukryj panel.';

  @override
  String get rel_ops_term_closing => 'Zamykanie…';

  @override
  String get rel_ops_term_close_unconfirmed => 'Nie potwierdzono zamknięcia';

  @override
  String get rel_ops_term_processes_require_chat =>
      'Procesy agenta wymagają uwierzytelnionego czatu, do którego należą.';

  @override
  String get rel_ops_term_watching_processes =>
      'Obserwujesz procesy agenta z tego czatu. Zamknięcie lustra nigdy nie zatrzymuje procesu.';

  @override
  String get rel_ops_term_paste_limit =>
      'Wklejanie jest ograniczone do 16 KiB.';

  @override
  String get rel_ops_term_paste => 'Wklej';

  @override
  String get rel_ops_term_select_first =>
      'Najpierw zaznacz dane wyjściowe terminala.';

  @override
  String get rel_ops_term_open_chat_to_insert =>
      'Otwórz czat źródłowy przed wstawieniem danych wyjściowych.';

  @override
  String get rel_ops_term_added_to_draft =>
      'Dodano do szkicu czatu źródłowego. Nic nie wysłano.';

  @override
  String get rel_ops_term_close => 'Zamknij';

  @override
  String get rel_ops_term_add_selection => 'Dodaj zaznaczenie do szkicu czatu';

  @override
  String get rel_ops_term_new_terminal => 'Nowy terminal';

  @override
  String get rel_ops_term_gateway_terminal => 'Terminal hosta gatewaya';

  @override
  String get rel_ops_term_verified_ssh_terminal => 'Zweryfikowany terminal SSH';

  @override
  String get rel_ops_term_device_local_shell =>
      'To urządzenie (powłoka lokalna)';

  @override
  String get rel_ops_term_local_unavailable_mobile =>
      'Powłoka lokalna niedostępna na urządzeniu mobilnym';

  @override
  String get rel_ops_term_watch_processes => 'Obserwuj procesy agenta';

  @override
  String get rel_ops_term_select_output => 'Zaznacz lub skopiuj dane wyjściowe';

  @override
  String get rel_ops_term_add_selected_output =>
      'Dodaj zaznaczone dane wyjściowe do szkicu czatu';

  @override
  String get rel_ops_term_review_paste => 'Sprawdź wklejenie ze schowka';

  @override
  String get rel_ops_term_reconnect => 'Połącz ponownie z tą samą powłoką';

  @override
  String get rel_ops_term_close_mirror => 'Zamknij lustro';

  @override
  String get rel_ops_term_close_shell => 'Zamknij powłokę';

  @override
  String get rel_ops_term_empty =>
      'Wybierz +, aby otworzyć terminal. Żadna powłoka nie uruchamia się automatycznie.';

  @override
  String rel_ops_term_open_cli_body(String host, String command) {
    return 'Uruchom powłokę na $host w domyślnym katalogu gatewaya, a następnie wykonaj $command. To nie jest powłoka urządzenia.';
  }

  @override
  String get rel_ops_term_cli_empty =>
      'Hermes CLI nie zostało uruchomione. Wybierz +, aby otworzyć terminal.';

  @override
  String get rel_ops_term_reason_stale => 'nieaktualne';

  @override
  String get rel_ops_term_reason_mismatch => 'niezgodność';

  @override
  String get rel_ops_term_reason_unbound => 'brak powiązania';

  @override
  String get rel_ops_term_reason_unsupported => 'nieobsługiwane';

  @override
  String get rel_ops_term_reason_denied => 'odmowa';

  @override
  String get rel_ops_term_reason_ineligible => 'niespełnione warunki';

  @override
  String get rel_ops_term_reason_unavailable => 'niedostępne';

  @override
  String get rel_ops_term_reason_invalid => 'nieprawidłowe';

  @override
  String get rel_ops_term_reason_insecure => 'niezabezpieczone';

  @override
  String rel_ops_term_refused(String reason) {
    return 'Gateway odmówił tej operacji terminala ($reason).';
  }

  @override
  String rel_ops_term_open_device_body(String connection) {
    return 'To jest urządzenie Ares, a nie $connection. Powłoka korzysta z uprawnień aplikacji i startuje w pamięci aplikacji.';
  }

  @override
  String rel_ops_term_open_gateway_body(String host) {
    return 'Uruchom powłokę na $host w zweryfikowanym katalogu roboczym czatu. To nie jest powłoka urządzenia.';
  }

  @override
  String rel_ops_term_close_tab_title(String label) {
    return 'Zamknąć $label?';
  }

  @override
  String rel_ops_term_read_only_status(String status) {
    return 'Tylko do odczytu · $status';
  }

  @override
  String rel_ops_term_paste_title(String label) {
    return 'Wkleić do $label?';
  }

  @override
  String rel_ops_term_output_title(String label) {
    return 'Dane wyjściowe · $label';
  }

  @override
  String rel_ops_term_mirror_status(String label) {
    return 'Lustro procesu tylko do odczytu · $label';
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
    return 'To urządzenie · $number';
  }

  @override
  String rel_ops_term_gateway_tab(String host, int number) {
    return 'Gateway $host · $number';
  }

  @override
  String get rel_ops_term_earlier_output_trimmed =>
      '[Wcześniejsze dane wyjściowe obcięto]';

  @override
  String get rel_ops_term_ssh_dialog_title =>
      'Otwórz zweryfikowany terminal SSH';

  @override
  String get rel_ops_term_ssh_dialog_body =>
      'Użyj odcisku klucza uzyskanego niezależnie od administratora hosta. To otwiera nowe zdalne logowanie, a nie gateway ani powłokę lokalną.';

  @override
  String get rel_ops_term_ssh_host => 'Host SSH';

  @override
  String get rel_ops_term_ssh_port => 'Port';

  @override
  String get rel_ops_term_ssh_user => 'Użytkownik';

  @override
  String get rel_ops_term_ssh_fingerprint => 'Odcisk klucza hosta (SHA256:…)';

  @override
  String get rel_ops_term_ssh_fingerprint_optional =>
      'Odcisk klucza hosta (opcjonalnie)';

  @override
  String get rel_ops_term_ssh_fingerprint_auto_helper =>
      'Zostaw puste: Ares potwierdzi serwer przez bramkę lub zapyta Cię raz.';

  @override
  String get rel_ops_term_ssh_password => 'Hasło SSH (nie jest zapisywane)';

  @override
  String get rel_ops_term_connect => 'Połącz';

  @override
  String get rel_ops_ssh_invalid_destination =>
      'Nieprawidłowy host, port lub użytkownik SSH.';

  @override
  String get rel_ops_ssh_public_key_required =>
      'Wymagany jest publiczny klucz hosta OpenSSH Ed25519.';

  @override
  String get rel_ops_ssh_invalid_public_key =>
      'Nieprawidłowy klucz hosta Ed25519.';

  @override
  String get rel_ops_ssh_invalid_saved_key =>
      'Nieprawidłowy zapisany klucz hosta.';

  @override
  String get rel_ops_ssh_enrollment_unverified =>
      'Nie udało się zweryfikować dodania klucza hosta.';

  @override
  String get rel_ops_ssh_different_key_pinned =>
      'Inny klucz jest już przypięty. Zweryfikuj zmianę osobno.';

  @override
  String get rel_ops_ssh_open_ssh_unavailable =>
      'Systemowy OpenSSH jest niedostępny.';

  @override
  String get rel_ops_ssh_confirm_host_key =>
      'Potwierdź klucz hosta przed połączeniem.';

  @override
  String get rel_ops_ssh_absolute_identity_required =>
      'Wybierz plik tożsamości o ścieżce bezwzględnej.';

  @override
  String get rel_ops_ssh_invalid_remote_port => 'Nieprawidłowy port zdalny.';

  @override
  String get rel_ops_ssh_preview_too_large =>
      'Podgląd przekracza limit 64 KiB.';

  @override
  String get rel_ops_ssh_connection_refused =>
      'Odmówiono połączenia SSH. Sprawdź dodany klucz hosta, tożsamość i usługę.';

  @override
  String get rel_ops_ssh_http_not_ok => 'Zdalna usługa nie zwróciła HTTP 200.';

  @override
  String get rel_ops_ssh_encoded_response =>
      'Ten podgląd nie obsługuje zakodowanych odpowiedzi.';

  @override
  String get rel_ops_ssh_preview_type_unsupported =>
      'Podglądowi podlegają tylko tekst i źródło HTML.';

  @override
  String get rel_ops_ssh_health_unconfirmed =>
      'Usługa nie potwierdziła stanu gatewaya.';

  @override
  String get rel_ops_ssh_enroll_host_key_first =>
      'Najpierw dodaj klucz publiczny hosta.';

  @override
  String get rel_ops_ssh_cancel => 'Anuluj';

  @override
  String get rel_ops_ssh_confirm => 'Potwierdź';

  @override
  String get rel_ops_ssh_pin_title => 'Przypiąć ten klucz hosta SSH?';

  @override
  String rel_ops_ssh_pin_detail(String destination, String fingerprint) {
    return '$destination\n$fingerprint\nPorównaj ten odcisk z administratorem hosta niezależnym kanałem. Żadne połączenie nie zostanie nawiązane.';
  }

  @override
  String get rel_ops_ssh_host_key_pinned => 'Przypięto klucz hosta.';

  @override
  String get rel_ops_ssh_shell_detail =>
      'Otwórz interaktywną powłokę logowania.';

  @override
  String rel_ops_ssh_read_detail(String path, int port) {
    return 'Odczytaj $path na zdalnym 127.0.0.1:$port przez kanał SSH.';
  }

  @override
  String rel_ops_ssh_connect_title(String destination) {
    return 'Połączyć z $destination?';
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
  String get rel_ops_ssh_agent_auth => 'Uwierzytelnij się swoim agentem SSH.';

  @override
  String get rel_ops_ssh_identity_auth => 'Użyj wybranego pliku tożsamości.';

  @override
  String rel_ops_ssh_gateway_responding(int port) {
    return 'Gateway odpowiada na zdalnym porcie pętli zwrotnej $port.';
  }

  @override
  String get rel_ops_ssh_session_closed => 'Sesja SSH zamknięta.';

  @override
  String get rel_ops_ssh_session_unclean =>
      'Sesja SSH zakończona bez czystego wyjścia.';

  @override
  String get rel_ops_ssh_operation_failed =>
      'Operacja SSH nie powiodła się. Sprawdź miejsce docelowe i tożsamość.';

  @override
  String get rel_ops_ssh_title => 'Zweryfikowany SSH';

  @override
  String get rel_ops_ssh_unsupported =>
      'To urządzenie nie ma obsługiwanego systemowego transportu OpenSSH. Przypięty przekaźnik gatewaya automatycznie akceptuje nowe klucze i nie można go użyć do zweryfikowanego dodawania kluczy.';

  @override
  String get rel_ops_ssh_host => 'Host SSH';

  @override
  String get rel_ops_ssh_port => 'Port SSH';

  @override
  String get rel_ops_ssh_user => 'Użytkownik SSH';

  @override
  String get rel_ops_ssh_identity =>
      'Plik tożsamości (opcjonalny; w przeciwnym razie użyj agenta SSH)';

  @override
  String get rel_ops_ssh_public_key =>
      'Publiczny klucz hosta od administratora (ssh-ed25519)';

  @override
  String get rel_ops_ssh_review_key => 'Sprawdź klucz hosta';

  @override
  String get rel_ops_ssh_remote_port => 'Zdalny port usługi loopback';

  @override
  String get rel_ops_ssh_check_gateway => 'Sprawdź gateway przez SSH';

  @override
  String get rel_ops_ssh_preview_source => 'Podejrzyj źródło przez SSH';

  @override
  String get rel_ops_ssh_open_shell => 'Otwórz powłokę SSH';

  @override
  String get rel_ops_ssh_shell_line => 'Wiersz do zdalnej powłoki';

  @override
  String get rel_ops_ssh_disconnect => 'Rozłącz powłokę';

  @override
  String get rel_ops_host_cancel => 'Anuluj';

  @override
  String get rel_ops_host_confirm => 'Potwierdź';

  @override
  String get rel_ops_host_title => 'Host';

  @override
  String get rel_ops_host_refresh => 'Odśwież';

  @override
  String get rel_ops_host_update => 'Zaktualizuj zdalny Hermes';

  @override
  String rel_ops_host_update_confirmation(String profile) {
    return 'To uruchamia aktualizację w miejscu na hoście gatewaya dla profilu $profile. Nie aktualizuje Aresa na tym urządzeniu. Sukces potwierdza pasujące pokwitowanie aktualizacji, a nie to, że host pozostaje osiągalny.';
  }

  @override
  String get rel_ops_host_update_awaiting =>
      'Czekam na pasujące pokwitowanie. Aktualizacja nadal trwa.';

  @override
  String get rel_ops_host_receipt_success =>
      'Pokwitowanie aktualizacji potwierdza sukces.';

  @override
  String get rel_ops_host_receipt_partial =>
      'Aktualizacja wykonana, ale pozostały dalsze kroki.';

  @override
  String get rel_ops_host_receipt_failed =>
      'Pokwitowanie aktualizacji zgłasza błąd.';

  @override
  String get rel_ops_host_receipt_refused =>
      'Pokwitowanie aktualizacji zgłasza odmowę.';

  @override
  String get rel_ops_host_update_running => 'Aktualizacja nadal trwa.';

  @override
  String get rel_ops_host_update_unknown =>
      'Wynik aktualizacji jest nieznany. Działający gateway nie oznacza udanej aktualizacji.';

  @override
  String get rel_ops_host_default_profile => 'domyślny profil gatewaya';

  @override
  String get rel_ops_host_restart => 'Uruchom ponownie zdalny gateway';

  @override
  String rel_ops_host_restart_shared_confirmation(String profiles) {
    return 'To uruchamia ponownie gateway współdzielony przez: $profiles. Trwające tury na tym gatewayu zostaną przerwane. Połącz się ponownie. Osiągalność nie dowodzi, że restart się zakończył.';
  }

  @override
  String rel_ops_host_restart_confirmation(String profile) {
    return 'To uruchamia ponownie zdalny gateway dla profilu $profile. Trwające tury na tym gatewayu zostaną przerwane. Połącz się ponownie.';
  }

  @override
  String get rel_ops_host_restart_running => 'Polecenie restartu nadal działa.';

  @override
  String get rel_ops_host_restart_finished =>
      'Polecenie restartu zakończone. Połącz się z hostem samodzielnie.';

  @override
  String get rel_ops_host_restart_failed =>
      'Polecenie restartu nie powiodło się.';

  @override
  String rel_ops_host_maintenance_running(String name) {
    return '$name nadal działa';
  }

  @override
  String rel_ops_host_maintenance_finished(String name) {
    return '$name: zakończono';
  }

  @override
  String rel_ops_host_maintenance_failed(String name) {
    return '$name: nie udało się';
  }

  @override
  String get rel_ops_host_curator_paused_result => 'Kurator wstrzymany.';

  @override
  String get rel_ops_host_curator_resumed_result => 'Kurator wznowiony.';

  @override
  String get rel_ops_host_reset => 'Zresetuj zdalne pliki pamięci';

  @override
  String rel_ops_host_reset_confirmation(String targetName, String profile) {
    return 'Usunąć plik pamięci $targetName w profilu $profile? Tego nie można cofnąć z Aresa.';
  }

  @override
  String rel_ops_host_reset_result(String targetName, int count) {
    return 'Zresetowano $targetName. Usunięto plików zdalnych: $count.';
  }

  @override
  String get rel_ops_host_share_not_redacted =>
      'Host nie potwierdził usunięcia danych wrażliwych z pakietu. Link nie jest wyświetlany.';

  @override
  String rel_ops_host_scope(String connection, String profile) {
    return 'Te elementy sterują zdalnym gatewayem $connection dla profilu $profile — nie tym urządzeniem i nie aktualizacją klienta Ares.';
  }

  @override
  String rel_ops_host_health_running(String version, int count) {
    return 'Proces gatewaya działa: $version · sesje: $count';
  }

  @override
  String rel_ops_host_health_stopped(String version, int count) {
    return 'Proces gatewaya zatrzymany: $version · sesje: $count';
  }

  @override
  String rel_ops_host_heartbeat_stale(num seconds) {
    return 'Sygnał życia hosta jest nieaktualny (${seconds}s).';
  }

  @override
  String get rel_ops_host_doctor => 'Uruchom Doctor';

  @override
  String get rel_ops_host_security_audit => 'Audyt bezpieczeństwa';

  @override
  String get rel_ops_host_check_receipt => 'Sprawdź pokwitowanie aktualizacji';

  @override
  String get rel_ops_host_logs => 'Logi zdalnego hosta';

  @override
  String get rel_ops_host_search_logs => 'Szukaj w logach hosta';

  @override
  String get rel_ops_host_driver => 'Sterownik zdalnego hosta';

  @override
  String get rel_ops_host_driver_scope =>
      'Gotowość Computer Use zależy od sterownika i uprawnień systemowych maszyny gatewaya, a nie od tego urządzenia.';

  @override
  String rel_ops_host_computer_status(
    String platform,
    String installed,
    String ready,
  ) {
    return '$platform · zainstalowano: $installed · gotowe: $ready';
  }

  @override
  String get rel_ops_host_null => 'brak';

  @override
  String get rel_ops_host_true => 'tak';

  @override
  String get rel_ops_host_false => 'nie';

  @override
  String get rel_ops_host_curator => 'Kurator';

  @override
  String get rel_ops_host_curator_paused => 'Kurator wstrzymany';

  @override
  String get rel_ops_host_curator_running => 'Kurator działa';

  @override
  String get rel_ops_host_no_run => 'Brak ukończonego uruchomienia';

  @override
  String get rel_ops_host_run_curator => 'Uruchom Kuratora teraz';

  @override
  String get rel_ops_host_reset_memory => 'Zresetuj plik pamięci';

  @override
  String get rel_ops_host_reset_user => 'Zresetuj plik użytkownika';

  @override
  String get rel_ops_host_reset_both => 'Zresetuj oba pliki';

  @override
  String get rel_ops_host_share_consent =>
      'Zgadzam się przesłać pakiet diagnostyczny z usuniętymi danymi wrażliwymi ze zdalnego hosta';

  @override
  String get rel_ops_host_share =>
      'Udostępnij diagnostykę bez danych wrażliwych';

  @override
  String get rel_ops_host_update_unknown_installation =>
      'Ta instalacja jest nieznana, więc aktualizacja nie została wysłana';

  @override
  String get rel_ops_host_update_busy_installation =>
      'Na tej instalacji trwa czat';

  @override
  String get rel_ops_host_update_refused => 'Zdalna aktualizacja odrzucona';

  @override
  String get rel_ops_host_error_stale => 'Zdalny workspace: nieaktualny';

  @override
  String get rel_ops_host_error_mismatch => 'Zdalny workspace: niezgodność';

  @override
  String get rel_ops_host_error_unbound => 'Zdalny workspace: niepowiązany';

  @override
  String get rel_ops_host_error_unsupported =>
      'Zdalny workspace: nieobsługiwany';

  @override
  String get rel_ops_host_error_denied => 'Zdalny workspace: odmowa';

  @override
  String get rel_ops_host_error_ineligible =>
      'Zdalny workspace: nie spełnia warunków';

  @override
  String get rel_ops_host_error_unavailable => 'Zdalny workspace: niedostępny';

  @override
  String get rel_ops_host_error_invalid => 'Zdalny workspace: nieprawidłowy';

  @override
  String get rel_ops_host_error_insecure =>
      'Zdalny workspace: niezabezpieczony';

  @override
  String get rel_ops_host_error_request =>
      'Nie udało się wykonać tego żądania.';

  @override
  String get rel_svc_push_api_select_sessions =>
      'Wybierz od 1 do 128 trwałych identyfikatorów sesji, każdy o długości 1–200 znaków ASCII, zawierający tylko litery, cyfry oraz znaki _ . : @ i -. Usuń puste identyfikatory i białe znaki.';

  @override
  String get rel_svc_push_api_unavailable =>
      'Powiadomienia push są niedostępne na tym serwerze.';

  @override
  String get rel_svc_push_api_invalid_vapid =>
      'Nieprawidłowy publiczny klucz VAPID serwera.';

  @override
  String get rel_svc_push_api_update_plugin =>
      'Ten serwer wymaga zaktualizowanej wtyczki powiadomień push do automatycznych subskrypcji.';

  @override
  String get rel_svc_push_status_android_only => 'Tylko Android';

  @override
  String get rel_svc_push_native_prefs_sync_failed =>
      'Nie udało się zsynchronizować natywnych ustawień powiadomień.';

  @override
  String get rel_svc_push_choose_android_connection =>
      'Najpierw wybierz zapisane połączenie na Androidzie.';

  @override
  String get rel_svc_push_status_checking_authorization =>
      'Sprawdzanie autoryzacji serwera';

  @override
  String get rel_svc_push_revoke_persist_failed =>
      'Nie udało się zapisać unieważnienia. Spróbuj ponownie wyłączyć przed wyjściem z aplikacji.';

  @override
  String get rel_svc_push_status_off_api_ready =>
      'Wyłączone; API serwera gotowe';

  @override
  String get rel_svc_push_status_off_revoke_pending =>
      'Wyłączone; oczekuje na unieważnienie po stronie serwera';

  @override
  String get rel_svc_push_status_off_connection_changed =>
      'Wyłączone; zapisane połączenie się zmieniło';

  @override
  String get rel_svc_push_status_pending_endpoint =>
      'Oczekiwanie na punkt końcowy dystrybutora';

  @override
  String get rel_svc_push_status_registering => 'Rejestrowanie';

  @override
  String get rel_svc_push_status_pending_challenge =>
      'Oczekiwanie na zaszyfrowane wyzwanie (czekam na cichy push weryfikacyjny z serwera)';

  @override
  String get rel_svc_push_allow_android_notifications_retry =>
      'Zezwól na powiadomienia Androida w ustawieniach systemowych, a następnie spróbuj ponownie.';

  @override
  String get rel_svc_push_plugin_invalid =>
      'Wtyczka powiadomień push na serwerze jest niedostępna, nieaktualna lub zwróciła nieprawidłową odpowiedź subskrypcji. Poproś operatora o jej aktualizację, a następnie spróbuj ponownie.';

  @override
  String get rel_svc_push_transport_unavailable =>
      'Żaden kanał transportu push nie jest dostępny. Wbudowane dostarczanie wymaga działających Usług Google Play; alternatywnie zainstaluj dystrybutor UnifiedPush i spróbuj ponownie.';

  @override
  String get rel_svc_push_transport_choice =>
      'Dostępnych jest kilka dystrybutorów UnifiedPush. Wybierz jednego w sekcji Zaawansowany transport, a następnie spróbuj ponownie.';

  @override
  String get rel_svc_push_transport_missing =>
      'Wybrany dystrybutor UnifiedPush jest niedostępny. Przywróć go lub wybierz inny w sekcji Zaawansowany transport.';

  @override
  String get rel_svc_push_companion_unavailable =>
      'Komponent towarzyszący powiadomień push na serwerze jest niedostępny. Może brakować lub być wyłączony, albo to połączenie wskazuje na niewłaściwy dashboard. Zainstaluj lub włącz komponent na serwerze, sprawdź połączenie z dashboardem, a następnie odśwież. Zobacz instrukcję konfiguracji serwera powyżej.';

  @override
  String get rel_svc_push_server_denied =>
      'Serwer odrzucił powiadomienia push. Poproś operatora o autoryzację tego podmiotu i tych sesji.';

  @override
  String get rel_svc_push_not_ready =>
      'Powiadomienia push nie są gotowe. Sprawdź autoryzację wtyczki na serwerze, dystrybutora i sieć, a następnie spróbuj ponownie.';

  @override
  String get rel_svc_push_availability_read_failed =>
      'Nie można odczytać dostępności push na Androidzie. Spróbuj ponownie poniżej.';

  @override
  String get rel_svc_push_setup_failed =>
      'Konfiguracja push nie powiodła się. Sprawdź uprawnienia Androida, autoryzację serwera i transport, a następnie spróbuj ponownie.';

  @override
  String rel_svc_push_status(String status) {
    return 'Status: $status';
  }

  @override
  String rel_svc_push_status_bound(
    String bound,
    String connection,
    String status,
  ) {
    return 'Status: powiązane z $bound (nieaktywne dla $connection; uzgadnianie: $status)';
  }

  @override
  String get rel_svc_push_another_saved_connection =>
      'inne zapisane połączenie';

  @override
  String get rel_svc_push_background_notifications => 'Powiadomienia w tle';

  @override
  String rel_svc_push_bound_subtitle(String bound, String connection) {
    return 'Powiązane z $bound — unieważnij to powiązanie poniżej, zanim włączysz je dla $connection';
  }

  @override
  String rel_svc_push_private_activity(String connection) {
    return 'Prywatna aktywność serwera dla $connection';
  }

  @override
  String rel_svc_push_bound_warning_named(String bound) {
    return 'Powiązane z innym zapisanym połączeniem ($bound). Wyłącz i unieważnij to powiązanie, zanim włączysz je dla tego połączenia.';
  }

  @override
  String get rel_svc_push_bound_warning =>
      'Powiązane z innym zapisanym połączeniem. Wyłącz i unieważnij to powiązanie, zanim włączysz je dla tego połączenia.';

  @override
  String get rel_svc_push_local_notifications_muted =>
      'Lokalne powiadomienia są wyłączone powyżej. Zgoda na powiadomienia w tle pozostaje bez zmian, ale zwykłe wskazówki o aktywności w tle są wyciszone, dopóki nie włączysz opcji „Włącz powiadomienia”.';

  @override
  String rel_svc_push_legacy_subscription(int count) {
    return 'Subskrypcja w starym formacie: tylko $count wybranych sesji. Nie rozszerzy się automatycznie. Wyłącz i włącz ponownie, aby objąć sesje autoryzowane przez serwer.';
  }

  @override
  String get rel_svc_push_authorized_binding =>
      'Powiązane tylko z tym zapisanym połączeniem i profilem. Dostęp do sesji wynika z bieżącej autoryzacji serwera.';

  @override
  String get rel_svc_push_revocation_pending =>
      'Oczekuje na unieważnienie po stronie serwera. Dostarczanie lokalne jest wyłączone; spróbuj ponownie, gdy oryginalne zapisane dane logowania będą dostępne.';

  @override
  String get rel_svc_push_refresh_retry => 'Odśwież / spróbuj ponownie';

  @override
  String rel_svc_push_disable_named(String bound) {
    return 'Wyłącz i unieważnij $bound';
  }

  @override
  String get rel_svc_push_other_connection => 'inne połączenie';

  @override
  String get rel_svc_push_disable => 'Wyłącz i unieważnij';

  @override
  String get rel_svc_push_refresh_explanation =>
      'Odświeżenie i ponowna próba sprawdzają dostępność po konfiguracji serwera; nie mogą zainstalować komponentu towarzyszącego. Włączenie powiadomień to nadal osobna decyzja.';

  @override
  String get rel_svc_push_companion_required =>
      'Powiadomienia w tle wymagają osobno zainstalowanego i włączonego komponentu towarzyszącego powiadomień push po stronie serwera. Android nie może go zainstalować. Sama aktualizacja APK nie konfiguruje serwera.';

  @override
  String get rel_svc_push_server_setup_guide =>
      'Instrukcja konfiguracji serwera';

  @override
  String get rel_svc_push_enable_disclosure =>
      'Włącz, aby poprosić o uprawnienie do powiadomień Androida i udostępnić temu serwerowi punkt końcowy tej instalacji oraz klucze szyfrowania. Zaszyfrowane wskazówki o aktywności nie zawierają treści czatów. Uwzględniane są tylko sesje autoryzowane przez twoje logowanie do serwera.';

  @override
  String get rel_svc_push_transport_disclosure =>
      'Wbudowane dostarczanie korzysta z transportu push Google i wymaga Usług Google Play, ale nie zawiera SDK Firebase. Zamiast tego można użyć opcjonalnego dystrybutora UnifiedPush. Dostarczanie jest best-effort; otwórz Hermes ponownie, aby uzgodnić stan.';

  @override
  String get rel_svc_push_advanced_transport => 'Zaawansowany transport';

  @override
  String get rel_svc_push_automatic_explanation =>
      'Opcja automatyczna zachowuje dotychczasowy wybór dystrybutora, a w przeciwnym razie używa wbudowanego dostarczania Google, gdy jest dostępne. Wyłącz przed zmianą transportu.';

  @override
  String get rel_svc_push_transport_label => 'Transport push';

  @override
  String get rel_svc_push_automatic_recommended => 'Automatycznie (zalecane)';

  @override
  String get rel_svc_push_selected_unavailable =>
      'Wybrany dystrybutor (niedostępny)';

  @override
  String get rel_svc_push_no_transport_detected =>
      'Nie wykryto dostępnego transportu. Wbudowane dostarczanie wymaga Usług Google Play; bez nich zainstaluj i skonfiguruj dystrybutor UnifiedPush, a następnie odśwież.';

  @override
  String get rel_svc_push_channel_turns_name => 'Ares: tury';

  @override
  String get rel_svc_push_channel_turns_description =>
      'Powiadomienia o ukończonych turach w tle';

  @override
  String get rel_svc_push_channel_attention_name => 'Ares: uwaga';

  @override
  String get rel_svc_push_channel_attention_description =>
      'Zatwierdzenia i prośby o dane wymagające twojej uwagi';

  @override
  String get rel_svc_push_channel_background_name => 'Ares: tło';

  @override
  String get rel_svc_push_channel_background_description =>
      'Ukończone zadania w tle';

  @override
  String get rel_svc_push_channel_notices_name => 'Ares: komunikaty';

  @override
  String get rel_svc_push_channel_notices_description =>
      'Komunikaty o kredytach i wtyczkach';

  @override
  String get rel_svc_push_diag_not_initialised => 'nie zainicjowano';

  @override
  String get rel_svc_push_diag_replies_off => 'odpowiedzi są wyłączone';

  @override
  String get rel_svc_push_diag_conversation => 'konwersacja';

  @override
  String get rel_svc_push_diag_conversation_permission_denied =>
      'konwersacja; brak uprawnienia';

  @override
  String rel_svc_push_diag_conversation_error(String error) {
    return 'konwersacja: $error';
  }

  @override
  String get rel_svc_push_diag_failures_off =>
      'powiadomienia o błędach są wyłączone';

  @override
  String rel_svc_push_diag_kind_off(String kind) {
    return '$kind jest wyłączone';
  }

  @override
  String get rel_svc_push_diag_windows_setting_unknown =>
      'Windows nie zgłosił swojego ustawienia powiadomień';

  @override
  String get rel_svc_backup_not_hermes_configuration_backup =>
      'Ten plik nie jest kopią zapasową konfiguracji Hermes.';

  @override
  String get rel_svc_backup_newer_version_cannot_import =>
      'Ta kopia zapasowa została utworzona przez nowszą wersję aplikacji i nie można jej zaimportować.';

  @override
  String get rel_svc_backup_missing_client_certificate =>
      'Ta kopia zapasowa deklaruje certyfikat klienta dla połączenia, ale go nie zawiera, więc pełne przywrócenie nie jest możliwe.';

  @override
  String get rel_svc_backup_damaged_unreadable =>
      'Ten plik kopii zapasowej jest uszkodzony i nie można go odczytać.';

  @override
  String get rel_svc_backup_unsupported_preference_type =>
      'Zapisane ustawienie ma nieobsługiwany typ i nie można go wyeksportować.';

  @override
  String get rel_svc_backup_choose_passphrase_api_keys =>
      'Wybierz frazę hasłową — kopia zapasowa zawiera twoje klucze API.';

  @override
  String get rel_svc_backup_could_not_protect_safely =>
      'Nie udało się bezpiecznie zabezpieczyć kopii zapasowej.';

  @override
  String get rel_svc_backup_unsupported_encryption =>
      'Ta kopia zapasowa używa nieobsługiwanego schematu szyfrowania.';

  @override
  String get rel_svc_backup_wrong_passphrase_or_altered =>
      'Nieprawidłowa fraza hasłowa lub plik kopii zapasowej został zmieniony.';

  @override
  String get rel_svc_backup_share_subject =>
      'Kopia zapasowa konfiguracji Hermes';

  @override
  String get rel_svc_backup_selected_file_unreadable =>
      'Nie udało się odczytać tego pliku.';

  @override
  String rel_svc_backup_connections_added(int count) {
    return 'dodano: $count';
  }

  @override
  String rel_svc_backup_connections_updated(int count) {
    return 'zaktualizowano: $count';
  }

  @override
  String rel_svc_backup_connections_removed(int count) {
    return 'usunięto: $count';
  }

  @override
  String get rel_svc_backup_no_connection_changes => 'Bez zmian w połączeniach';

  @override
  String rel_svc_backup_connections_summary(String changes) {
    return 'Połączenia: $changes';
  }

  @override
  String rel_svc_backup_restore_summary(String connections, int count) {
    return '$connections · przywrócone ustawienia: $count';
  }

  @override
  String rel_svc_backup_certificate_not_included(String label, String error) {
    return 'Nie można dołączyć certyfikatu klienta dla „$label” do tej kopii zapasowej: $error';
  }

  @override
  String get rel_svc_backup_certificate_password_needed =>
      'Ten certyfikat wymaga hasła. Wpisz je poniżej, a otworzy się automatycznie.';

  @override
  String get rel_svc_backup_certificate_password_or_corrupt =>
      'Hasło certyfikatu jest nieprawidłowe lub plik jest uszkodzony.';

  @override
  String get rel_svc_backup_certificate_password_incorrect =>
      'Hasło certyfikatu jest nieprawidłowe.';

  @override
  String get rel_svc_backup_certificate_unsupported_encryption =>
      'Ten certyfikat używa metody szyfrowania, której aplikacja nie potrafi odczytać.';

  @override
  String get rel_svc_backup_certificate_unreadable_pkcs12 =>
      'Wybrany plik nie jest czytelnym certyfikatem PKCS#12 (.p12/.pfx).';

  @override
  String get rel_svc_backup_certificate_unreadable =>
      'Nie udało się odczytać wybranego certyfikatu.';

  @override
  String get rel_svc_backup_not_certificate_file =>
      'Ten plik nie jest certyfikatem: wybierz kontener .p12/.pfx albo pliki certyfikatu i klucza PEM.';

  @override
  String get rel_svc_backup_not_pem_certificate =>
      'Wybrany certyfikat nie jest certyfikatem PEM.';

  @override
  String get rel_svc_backup_not_pem_private_key =>
      'Wybrany klucz prywatny nie jest kluczem prywatnym PEM.';

  @override
  String get rel_svc_backup_certificate_pair_unloadable =>
      'Nie udało się wczytać wybranego certyfikatu i klucza prywatnego.';

  @override
  String get rel_svc_backup_saved_certificate_files_unreadable =>
      'Nie udało się odczytać zapisanych plików certyfikatu klienta.';

  @override
  String get rel_svc_backup_client_certificate_storage_failed =>
      'Nie udało się bezpiecznie zapisać certyfikatu klienta na tym urządzeniu.';

  @override
  String get rel_svc_backup_certificate_storage_failed =>
      'Nie udało się bezpiecznie zapisać certyfikatu na tym urządzeniu.';

  @override
  String get rel_svc_backup_client_certificate_label => 'Certyfikat klienta';

  @override
  String rel_svc_backup_search_dashboard_unreachable(String error) {
    return 'Brak połączenia z dashboardem: $error';
  }

  @override
  String get rel_svc_backup_search_credentials_rejected =>
      'Dashboard odrzucił zapisane dane logowania. Sprawdź nazwę użytkownika i hasło dashboardu dla tego połączenia.';

  @override
  String get rel_svc_backup_search_not_supported =>
      'Ten dashboard nie udostępnia wyszukiwania sesji. Zaktualizuj Hermes na hoście lub wróć do wyszukiwania na urządzeniu.';

  @override
  String rel_svc_backup_search_redirected(int statusCode) {
    return 'Dashboard przekierował wyszukiwanie sesji (HTTP $statusCode). Ares nie podąża za przekierowaniami z zapisanymi danymi logowania; sprawdź adres połączenia.';
  }

  @override
  String rel_svc_backup_search_http_failed(int statusCode) {
    return 'Wyszukiwanie sesji nie powiodło się (HTTP $statusCode).';
  }

  @override
  String get rel_svc_backup_search_malformed_response =>
      'Dashboard zwrócił nieprawidłową odpowiedź wyszukiwania.';

  @override
  String get rel_svc_backup_search_unexpected_response =>
      'Dashboard zwrócił nieoczekiwaną odpowiedź wyszukiwania.';

  @override
  String get rel_svc_backup_search_too_many_results =>
      'Dashboard zwrócił więcej wyników wyszukiwania, niż zażądano.';

  @override
  String get rel_svc_backup_message_search_unexpected_response =>
      'Nieoczekiwana odpowiedź wyszukiwania wiadomości.';

  @override
  String get rel_svc_backup_message_search_unexpected_result =>
      'Nieoczekiwany wynik wyszukiwania wiadomości.';

  @override
  String get rel_svc_backup_ai_search_api_key_rejected =>
      'API Hermesa odrzuciło zapisany klucz API.';

  @override
  String rel_svc_backup_ai_search_http_failed(int statusCode) {
    return 'Przeformułowanie zapytania przez AI nie powiodło się (HTTP $statusCode).';
  }

  @override
  String get rel_svc_backup_ai_search_no_usable_query =>
      'Wybrany model nie zwrócił użytecznego zapytania.';

  @override
  String get rel_svc_backup_ai_search_malformed_response =>
      'Hermes zwrócił nieprawidłową odpowiedź przeformułowania przez AI.';

  @override
  String get rel_svc_backup_space_name_already_exists =>
      'Przestrzeń o tej nazwie już istnieje';

  @override
  String get rel_svc_backup_space_name_length_invalid =>
      'Nazwa przestrzeni musi mieć 1–80 znaków';

  @override
  String get ng_rel_svc_backup_gateway_address_required =>
      'Podaj adres swojego dashboardu Hermes.';

  @override
  String ng_rel_svc_backup_gateway_address_scheme(String scheme) {
    return 'Adres musi zaczynać się od http:// lub https:// (otrzymano $scheme).';
  }

  @override
  String get ng_rel_svc_backup_gateway_address_invalid =>
      'Ten adres jest nieprawidłowy.';

  @override
  String get ng_rel_svc_backup_gateway_address_no_host =>
      'Adres nie zawiera nazwy hosta.';

  @override
  String get ng_rel_svc_backup_sign_in_main_window =>
      'Zaloguj się w głównym oknie.';

  @override
  String get rel_svc_backup_sign_in_renewal_failed =>
      'Gateway nie mógł teraz odnowić zalogowania.';

  @override
  String get rel_svc_backup_sign_in_provider_unreachable =>
      'Gateway nie mógł odnowić zalogowania: jego provider logowania jest nieosiągalny.';

  @override
  String get rel_svc_backup_sign_in_renewal_timed_out =>
      'Przekroczono czas odnawiania zalogowania.';

  @override
  String get rel_svc_backup_sign_in_no_tokens =>
      'Gateway nie zwrócił tokenów logowania.';

  @override
  String get ng_rel_svc_backup_probe_timed_out =>
      'Przekroczono czas. Sprawdź adres oraz połączenie VPN lub Tailscale.';

  @override
  String ng_rel_svc_backup_probe_tls_failed(String error) {
    return 'Uzgadnianie TLS nie powiodło się: $error';
  }

  @override
  String ng_rel_svc_backup_gateway_answered_http(int statusCode) {
    return 'Gateway odpowiedział HTTP $statusCode.';
  }

  @override
  String get ng_rel_svc_backup_gateway_answer_timed_out =>
      'Gateway zbyt długo nie odpowiadał.';

  @override
  String ng_rel_svc_backup_browser_callback_not_ready(String error) {
    return 'Nie udało się przygotować powrotu z przeglądarki: $error';
  }

  @override
  String get ng_rel_svc_backup_browser_signed_in_body =>
      'Możesz teraz wrócić do Hermesa.';

  @override
  String get ng_rel_svc_backup_browser_waiting_title => 'Czekam na zalogowanie';

  @override
  String get ng_rel_svc_backup_browser_not_current =>
      'Ta strona nie należy do bieżącego logowania.';

  @override
  String get ng_rel_svc_backup_browser_open_failed =>
      'Nie udało się otworzyć przeglądarki do zalogowania.';

  @override
  String get ng_rel_svc_backup_browser_sign_in_timed_out =>
      'Logowanie trwało zbyt długo. Spróbuj ponownie.';

  @override
  String ng_rel_svc_backup_gateway_refused_sign_in(int statusCode) {
    return 'Gateway odrzucił logowanie (HTTP $statusCode).';
  }

  @override
  String get rel_svc_misc_alert_caution => 'Uwaga';

  @override
  String get rel_svc_misc_alert_important => 'Ważne';

  @override
  String get rel_svc_misc_alert_tip => 'Wskazówka';

  @override
  String get rel_svc_misc_alert_warning => 'Ostrzeżenie';

  @override
  String get rel_svc_misc_allow_folder_session =>
      'Zezwól na ten folder do końca sesji.';

  @override
  String get rel_svc_misc_allow_website_session =>
      'Zezwól na tę witrynę do końca sesji.';

  @override
  String rel_svc_misc_approval_needed_title(String title) {
    return 'Wymaga zatwierdzenia — $title';
  }

  @override
  String get rel_svc_misc_attach_file_reference => 'Dołącz odwołanie do pliku';

  @override
  String get rel_svc_misc_attach_folder_reference =>
      'Dołącz odwołanie do folderu';

  @override
  String get rel_svc_misc_attach_git_context => 'Dołącz kontekst gita';

  @override
  String get rel_svc_misc_attach_image_reference =>
      'Dołącz odwołanie do obrazu';

  @override
  String get rel_svc_misc_attach_staged_diff => 'Dołącz diff z indeksu';

  @override
  String get rel_svc_misc_attach_tool_reference =>
      'Dołącz odwołanie do narzędzia';

  @override
  String get rel_svc_misc_attach_unstaged_diff => 'Dołącz diff spoza indeksu';

  @override
  String get rel_svc_misc_attach_url_reference =>
      'Dołącz odwołanie do adresu URL';

  @override
  String get rel_svc_misc_background_task_completed =>
      'Zadanie w tle ukończone';

  @override
  String rel_svc_misc_background_task_named_completed(String taskId) {
    return 'Zadanie w tle $taskId ukończone';
  }

  @override
  String get rel_svc_misc_chat => 'Czat';

  @override
  String get rel_svc_misc_compacting_context =>
      'Kompresowanie kontekstu rozmowy…';

  @override
  String rel_svc_misc_completed_in(String duration) {
    return 'Ukończono w $duration';
  }

  @override
  String get rel_svc_misc_context_compacted => 'Kontekst rozmowy skompresowany';

  @override
  String get rel_svc_misc_cron_readback_mismatch =>
      'Odczyt modelu cron się nie zgadzał';

  @override
  String get rel_svc_misc_cron_update_rejected =>
      'Aktualizacja zadania cron odrzucona';

  @override
  String get rel_svc_misc_deny_folder_grant =>
      'Nie przyznawaj dostępu do tego folderu.';

  @override
  String get rel_svc_misc_deny_website_grant =>
      'Nie przyznawaj dostępu do tej witryny.';

  @override
  String rel_svc_misc_failed_after(String duration) {
    return 'Niepowodzenie po $duration';
  }

  @override
  String get rel_svc_misc_gateway_folder_unnamed =>
      'Gateway nie wskazał folderu.';

  @override
  String get rel_svc_misc_gateway_idle_unconfirmed =>
      'Gateway jest bezczynny. Nie udało się potwierdzić wyniku poprzedniej tury.';

  @override
  String get rel_svc_misc_gateway_turn_failed =>
      'Tura gatewaya nie powiodła się';

  @override
  String rel_svc_misc_gateway_turn_status(String status) {
    return 'Tura gatewaya: $status';
  }

  @override
  String get rel_svc_misc_gateway_website_unnamed =>
      'Gateway nie wskazał witryny.';

  @override
  String get rel_svc_misc_hermes_review => 'Przegląd Hermesa';

  @override
  String get rel_svc_misc_hermes_turn_failed => 'Tura Hermesa nie powiodła się';

  @override
  String get rel_svc_misc_image_recovery_companion_gap =>
      'Odzyskiwanie obrazów i tekstu nie jest dostępne przy odzyskiwaniu przez companion. Niepotwierdzonego wysłania obrazu nie można przywrócić na tym połączeniu i nic nie jest wysyłane ponownie automatycznie.';

  @override
  String get rel_svc_misc_image_recovery_rest_gap =>
      'Odzyskiwanie obrazów i tekstu nie jest dostępne w Classic REST/SSE. Niepotwierdzonego wysłania obrazu nie można przywrócić na tym połączeniu i nic nie jest wysyłane ponownie automatycznie.';

  @override
  String rel_svc_misc_input_needed_title(String title) {
    return 'Wymagane dane — $title';
  }

  @override
  String get rel_svc_misc_parallel_workspace_connection_changed =>
      'Połączenie uległo zmianie. Otwórz je ponownie, aby użyć workspace.';

  @override
  String get rel_svc_misc_preparing => 'Przygotowywanie';

  @override
  String get rel_svc_misc_save_folder_grant =>
      'Zapisz to uprawnienie do folderu na potrzeby późniejszych żądań.';

  @override
  String get rel_svc_misc_save_website_grant =>
      'Zapisz to uprawnienie do witryny na potrzeby późniejszych żądań.';

  @override
  String get rel_svc_misc_stored_identity_turn_conflict =>
      'Ten czat został otwarty przez zapisaną tożsamość, gdy przyjęto inną turę. Niewysłany prompt nie został wysłany; spróbuj ponownie jawnie po zakończeniu tamtej tury.';

  @override
  String get rel_svc_misc_untitled => 'Bez tytułu';

  @override
  String get rel_svc_misc_wake_capture_silent =>
      'Przechwytywanie słowa aktywującego w kliencie słyszy tylko ciszę — sprawdź dostęp do mikrofonu w systemie i ponownie włącz słowo aktywujące.';

  @override
  String get rel_svc_misc_wake_capture_stalled =>
      'Przechwytywanie słowa aktywującego w kliencie zatrzymało się: nie nadeszły żadne wywołania zwrotne z mikrofonu.';

  @override
  String rel_svc_misc_wake_feed_refused(int count, String detail) {
    return 'Strumień słowa aktywującego odrzucił $count kolejnych klatek$detail — przełącz słowo aktywujące ponownie, aby je uzbroić.';
  }

  @override
  String rel_svc_misc_wake_microphone_failed(String error) {
    return 'Strumień mikrofonu dla słowa aktywującego w kliencie nie powiódł się: $error';
  }

  @override
  String get rel_svc_misc_wake_track_ended =>
      'Ścieżka mikrofonu zakończyła się podczas przechwytywania słowa aktywującego — przełącz słowo aktywujące ponownie, aby je uzbroić.';

  @override
  String get rel_svc_misc_website => 'Witryna';

  @override
  String get rel_svc_lan_timeout =>
      'Wykrywanie w sieci LAN przekroczyło limit czasu';

  @override
  String get rel_svc_notification_permission_denied => 'odmowa uprawnienia';

  @override
  String get rel_svc_notifications_off => 'powiadomienia są wyłączone';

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
  String get fleet_managed_ssh_title => 'SSH zarządzane przez gateway';

  @override
  String get fleet_managed_ssh_intro =>
      'Zarządzaj hostami SSH zapisanymi już na tym gatewayu, z dowolnego urządzenia. Hermes musi być już zainstalowany na zdalnym hoście. To uruchamia lub podłącza należącą do ciebie zdalną usługę, a nie połączenie czatu Ares. Zarządzane aktualizacje i odzyskiwanie są dostępne tylko w natywnej aplikacji Desktop.';

  @override
  String get fleet_managed_ssh_read => 'Odczytaj zapisane hosty SSH';

  @override
  String get fleet_managed_ssh_trust =>
      'Przy pierwszym połączeniu gateway zaufa kluczowi SSH tego hosta i go zapamięta. Późniejsza zmiana klucza zostanie zgłoszona i zablokowana. Gateway nie podaje odcisku klucza, więc Ares nie może go wyświetlić ani zapisać. Kontynuuj tylko wtedy, gdy ufasz temu pierwszemu połączeniu.';

  @override
  String get fleet_managed_ssh_changed =>
      'Klucz SSH tego hosta uległ zmianie. Połączenie zablokowane. Osoba mająca dostęp do hosta gatewaya musi samodzielnie zweryfikować odcisk nowego klucza i usunąć tam stary zaufany klucz. Spróbuj ponownie dopiero po tej weryfikacji i naprawie. Ares nie zastępuje zaufanego klucza.';

  @override
  String get fleet_managed_ssh_disconnect_warning =>
      'Odłączyć tunel SSH i zatrzymać zdalną usługę należącą do tego gatewaya? Może to przerwać pracę innych klientów korzystających z tej usługi.';

  @override
  String get fleet_managed_ssh_verify => 'Zweryfikuj klucz samodzielnie';

  @override
  String fleet_managed_ssh_pending(int seconds) {
    return 'Czekam na gateway: $seconds s. Opuszczenie tej strony nie anuluje bootstrapu. Jeśli żądanie się nie powiedzie, sprawdź status przed ponowną próbą.';
  }

  @override
  String fleet_managed_ssh_status(
    String host,
    int localPort,
    int remotePort,
    String version,
    String reused,
  ) {
    return 'Host: $host\nPort loopback gatewaya: $localPort\nZdalny port loopback: $remotePort\nHermes: $version\nUżyte ponownie: $reused';
  }

  @override
  String get fleet_managed_ssh_disconnect => 'Odłącz';

  @override
  String get ng_slash_suggestions_loading => 'Ładowanie poleceń…';

  @override
  String get ng_slash_suggestions_empty => 'Brak pasujących poleceń';

  @override
  String get ng_slash_suggestions_label => 'Sugestie poleceń';

  @override
  String get ng_slash_suggestions_skill => 'Umiejętność';

  @override
  String get settings_classic_title => 'Ustawienia klasyczne';

  @override
  String get settings_nextgen_title => 'Ustawienia NextGen';

  @override
  String get settings_category_general => 'Ogólne i język';

  @override
  String get settings_category_chat => 'Czat i sesje';

  @override
  String get settings_category_device => 'Urządzenie i skróty';

  @override
  String get settings_category_connections => 'Połączenia i modele';

  @override
  String get settings_category_security => 'Prywatność i kopia zapasowa';

  @override
  String get settings_category_about => 'O aplikacji i pomoc';

  @override
  String get settings_reopen_chat =>
      'Przywracaj ostatni czat po powrocie do gatewaya';

  @override
  String get settings_reopen_chat_hint =>
      'Zimne starty otwierają ekran powitalny. Linki i powiadomienia otwierają wskazany czat.';

  @override
  String get settings_danger => 'Strefa niebezpieczna';

  @override
  String browser_vault_lock_source(String name) {
    return 'Zablokować $name?';
  }

  @override
  String get release_core_fleet_update_state_refused =>
      'Aktualizacja odrzucona';

  @override
  String get git_review_discard_listed_title => 'Odrzucić wymienione zmiany?';

  @override
  String get git_review_discard_listed_body =>
      'Odrzucane są tylko pliki wymienione tutaj: pliki śledzone wracają do HEAD, a wymienione pliki nieśledzone są usuwane. Pliki, które pojawią się po wczytaniu tej listy, zostają zachowane.';

  @override
  String get git_review_scope_changed =>
      'Zmienione pliki nie odpowiadają już liście, którą przejrzałeś. Lista została odświeżona; przejrzyj ją i spróbuj ponownie.';

  @override
  String get git_review_scope_folder =>
      'Ta lista obejmuje cały nieśledzony folder, którego pliki nie są wymienione pojedynczo. Najpierw dodaj do indeksu lub odrzuć ten folder osobno.';

  @override
  String get git_review_scope_incomplete =>
      'Niektórych zmienionych plików nie udało się pokazać, więc działania na całej liście są niedostępne. Działaj na plikach pojedynczo.';

  @override
  String get release_chat_queued_prompt_delivery_uncertain =>
      'Połączenie zerwało się podczas wysyłania promptu z kolejki. Ares sprawdza, czy Hermes go odebrał, i nie wyśle go ponownie, dopóki to nie zostanie ustalone.';

  @override
  String get release_core_client_held_queue_bar_delivery_uncertain =>
      'Sprawdzanie, czy ten prompt został odebrany';

  @override
  String get release_chat_queued_prompt_resend_uncertain =>
      'Ten prompt mógł już dotrzeć do Hermesa. Ponowne wysłanie może uruchomić go dwukrotnie.';

  @override
  String get release_chat_queued_prompt_send_again => 'Wyślij ponownie';

  @override
  String get model_picker_settings_title => 'Wybór modelu';

  @override
  String get model_picker_settings_subtitle =>
      'Wybierz, które providery i modele pokazują selektory modeli';

  @override
  String get model_picker_automatic => 'Automatycznie';

  @override
  String get model_picker_show => 'Pokaż';

  @override
  String get model_picker_hide => 'Ukryj';

  @override
  String get model_picker_explain_confirmed =>
      'Opcja Automatycznie pokazuje providery, które ten gateway zgłasza jako skonfigurowane dla tego profilu.';

  @override
  String get model_picker_explain_unconfirmed =>
      'Ten serwer nie potwierdza, które providery skonfigurowałeś, więc opcja Automatycznie pokazuje tylko providery niestandardowe i lokalne oraz bieżącego providera. Dla każdego innego providera wybierz Pokaż.';

  @override
  String get model_picker_pinned_note =>
      'Model używany przez czat zawsze pozostaje w jego selektorze.';

  @override
  String get model_picker_hint_configured => 'Skonfigurowany';

  @override
  String get model_picker_hint_custom => 'Niestandardowy endpoint';

  @override
  String get model_picker_hint_current => 'Bieżący provider';

  @override
  String get model_picker_hint_local => 'Modele lokalne';

  @override
  String get model_picker_hint_routing => 'Tryb routingu';

  @override
  String get model_picker_hint_unconfirmed =>
      'Znaleziono dane logowania, ale nie potwierdzono konfiguracji';

  @override
  String get model_picker_hint_not_signed_in => 'Nie zalogowano';

  @override
  String model_picker_model_count(int count) {
    return 'Modele: $count';
  }

  @override
  String get model_picker_auto_shown => 'Automatycznie: pokazywany';

  @override
  String get model_picker_auto_hidden => 'Automatycznie: ukryty';

  @override
  String get model_picker_choose_models => 'Wybierz modele';

  @override
  String model_picker_hidden_count(int count) {
    return 'Ukryte: $count';
  }

  @override
  String get model_picker_provider_hidden_note =>
      'Ten provider jest ukryty, więc żaden jego model nie pojawia się w selektorach.';

  @override
  String get model_picker_missing_title => 'Ten gateway już tego nie zgłasza';

  @override
  String get model_picker_forget => 'Zapomnij';

  @override
  String get model_picker_reset => 'Przywróć wszystko do Automatycznie';

  @override
  String model_picker_load_failed(Object error) {
    return 'Nie udało się wczytać providerów: $error';
  }

  @override
  String get model_picker_save_failed =>
      'Nie udało się zapisać ustawień wyboru modelu.';

  @override
  String get model_picker_no_providers =>
      'Ten gateway nie zgłosił żadnych providerów.';

  @override
  String get model_picker_all_hidden =>
      'Wszystkie modele są ukryte przez ustawienia wyboru modelu.';

  @override
  String get notification_connection_missing =>
      'To powiadomienie należy do połączenia, które nie jest już zapisane na tym urządzeniu.';

  @override
  String get whats_new_title => 'Co nowego w Ares';

  @override
  String get whats_new_dismiss => 'Rozumiem';

  @override
  String get whats_new_501_sidebar =>
      'Przesunięcie wstecz od lewej krawędzi otwiera teraz pasek boczny i pozostawia go otwartym.';

  @override
  String get whats_new_501_popup =>
      'Po każdej aktualizacji Ares pokazuje teraz, co się zmieniło.';

  @override
  String get whats_new_520_picker =>
      'Selektor modeli ma nowy wygląd: wypukłe klawisze wsuwają się na ekran, po pięć modeli naraz, plus wyszukiwanie dowolnego modelu.';

  @override
  String get whats_new_520_widgets =>
      'Widgety w odpowiedziach działają teraz na żywo w czacie, zamiast wyświetlać się jako zwykły tekst.';

  @override
  String get whats_new_520_widgets_browser =>
      'Widgety w odpowiedziach można teraz otwierać w przeglądarce, na żywo.';

  @override
  String get whats_new_520_context =>
      'Wskaźnik kontekstu to teraz grubszy pasek z ruchomym polem gwiazd, ze słowem Kontekst i procentem w środku.';

  @override
  String get whats_new_520_local_hermes =>
      'Ares może teraz zainstalować i uruchomić Hermesa na tym komputerze, z lokalnymi modelami. Znajdziesz to w sekcji Uruchom Hermesa na tym komputerze przy dodawaniu połączenia lub w Ustawieniach.';

  @override
  String get whats_new_520_install_game =>
      'Instalacje i pobierania modeli pokazują postęp, a w oczekiwaniu można zagrać w małą grę o deskorolce.';

  @override
  String get whats_new_520_agents =>
      'Agenci mają nowe miejsce na pasku bocznym. Każdy agent nosi medalion greckiego boga, który wybierasz przy tworzeniu lub w opcji Zmień awatar, a dotknięcie otwiera jego czat.';

  @override
  String get whats_new_520_skate =>
      'Deskorolka, gra na jeden przycisk, jest w sekcji Więcej.';

  @override
  String get whats_new_521_agents_status =>
      'Awatary agentów pokazują teraz, co robi każdy agent: zielona poświata podczas pracy, żółta, gdy czeka na ciebie, i czerwona, gdy jego ostatnia tura się nie powiodła. Czat agenta pokazuje u góry jego awatar, nazwę i status.';

  @override
  String get whats_new_521_agents_setup =>
      'Wybierz model agenta na kole modeli, a jego awatar boga przy tworzeniu lub edycji.';

  @override
  String get whats_new_521_bubbles =>
      'Bąbelki agentów: włącz je w Ustawieniach, a przypięci agenci pozostają na ekranie jako bąbelki czatu, gdy Ares jest zminimalizowany. Dotknij bąbelka, aby szybko porozmawiać, nie przerywając tego, co robisz.';

  @override
  String get whats_new_521_local_models =>
      'Modele lokalne: można anulować pobieranie, drugie dotknięcie informuje, że model już się pobiera, Gemma 4 E2B korzysta teraz z narzędzi, licznik prędkości działa, a Hermes aktualizuje się na miejscu z restartem trwającym tylko kilka sekund.';

  @override
  String get whats_new_521_genui =>
      'Karty z tablic GenUI Hermesa pokazują się w czacie, a odpowiedzi mogą mieć zwijane sekcje.';

  @override
  String get whats_new_521_highlights =>
      'Nowe ustawienie czatu wyłącza wyróżnianie czatów z nieprzeczytanymi odpowiedziami. Czaty czekające na twoją odpowiedź i uruchomione czaty pozostają oznaczone.';

  @override
  String get whats_new_521_return_key =>
      'Na telefonach Return ponownie dodaje nową linię; wysyłaj przyciskiem wysyłania.';

  @override
  String get whats_new_521_skate =>
      'Deskorolka przyspiesza w miarę gry, przerwy są bardziej zróżnicowane, a każdy skok wciąż da się pokonać.';

  @override
  String get whats_new_522_fallbacks =>
      'Przypisz każdemu agentowi własne modele zastępcze przy tworzeniu i edycji profilu. Są próbowane kolejno, gdy model agenta jest niedostępny.';

  @override
  String get whats_new_522_fixes =>
      'Karta Pokoje ponownie wczytuje pokoje, a etykieta Klonuj z profilu nie jest już ukryta przy tworzeniu agenta.';

  @override
  String get whats_new_523_mentions =>
      'Wpisz @ na dowolnym czacie, aby oznaczyć agenta. Agenci są teraz na początku, z awatarem i stanem na żywo, a lista pokazuje więcej wierszy przy otwartej klawiaturze.';

  @override
  String get whats_new_524_questions =>
      'Pytania agenta nie znikają już po powrocie do Ares, a długie odpowiedzi są zawijane, aby można było przeczytać każde słowo.';

  @override
  String get whats_new_512_slider =>
      'Przeciągnięcie suwaka wysiłku myślenia na dowolny koniec nie zastępuje już selektora modeli szarym polem.';

  @override
  String get whats_new_511_links =>
      'Linki do plików w odpowiedziach otwierają się teraz w Ares, zamiast prosić o inną aplikację. Linki e-mail i telefoniczne też działają.';

  @override
  String get whats_new_510_nextgen =>
      'Ares używa teraz interfejsu NextGen wszędzie. Tryb klasyczny został usunięty.';

  @override
  String get whats_new_510_picker =>
      'Nowe koło wyboru modelu: obróć do providera, dotknij go, a potem wybierz model. Wstecz wraca do providerów.';

  @override
  String get whats_new_510_slider =>
      'Suwak wysiłku myślenia jest wyższy, z animowanym polem gwiazd, które przyspiesza wraz ze wzrostem wysiłku.';

  @override
  String get whats_new_510_notifications =>
      'Ustawienia powiadomień mieszczą się teraz na jednej stronie, a Android może odbierać push z serwera przez konektor Hermes Mobile.';

  @override
  String get whats_new_510_phone_use =>
      'Użycie telefonu: za twoją zgodą Hermes może odczytać ekran, dotykać i pisać, sprawdzać kalendarz i kontakty oraz tworzyć szkice wiadomości, z zatwierdzaniem każdej wrażliwej akcji.';

  @override
  String get whats_new_510_phone_use_ios =>
      'Użycie telefonu: za twoją zgodą Hermes może sprawdzać kalendarz i kontakty, korzystać z lokalizacji, otwierać linki i aplikacje oraz tworzyć szkice wiadomości i połączeń, z zatwierdzaniem każdej wrażliwej akcji.';

  @override
  String get whats_new_506_play_packaging =>
      'Wersja na telefon z Google Play nie zawiera już obsługi Android Auto.';

  @override
  String get whats_new_505_context_meter =>
      'Zawsze aktywny wskaźnik kontekstu przy polu wiadomości w trybie klasycznym i NextGen. Pokazuje bieżące zużycie okna kontekstu jako procent (zielony, bursztynowy lub czerwony w miarę zapełniania, ~ przy szacunkach i — gdy niedostępne) a dotknięcie otwiera rozbicie na kategorie.';

  @override
  String get whats_new_504_profiles =>
      'Przełączaj profile serwera bezpośrednio w trybie klasycznym i NextGen z jednego logowania na hostach opartych na dashboardzie, które wymieniają profile. Szkice, przypięcia, projekty, stan nieprzeczytania i odzyskiwanie tur pozostają oddzielne dla każdego profilu, a uruchomione tury i źródła powiadomień są zachowywane.';

  @override
  String get whats_new_503_dictation =>
      'Gdy dyktowanie się kończy, tekst pozostaje w szkicu. Wybierz Kontynuuj, aby dopisać więcej, a potem wyślij, gdy będziesz gotowy. Twoja usługa mowy może nadal zatrzymać się po krótkiej pauzie.';

  @override
  String get whats_new_502_drafts =>
      'Niewysłany tekst jest zachowywany jako szkic: przełącz się na inny czat i z powrotem albo opuść nowy czat, a to, co wpisałeś, wciąż tam będzie.';

  @override
  String get whats_new_500_workspace =>
      'Równoległy workspace z kartami i czatami obok siebie.';

  @override
  String get whats_new_500_terminals => 'Terminale i CLI Hermesa.';

  @override
  String get whats_new_500_fleet =>
      'Flota gatewayów, zdalne profile, boty i Kanban.';

  @override
  String get whats_new_500_voice => 'Głos GPT-Live.';

  @override
  String get whats_new_500_history =>
      'Historia sesji, przewijanie wstecz i eksport, plus wyszukiwanie wiadomości.';

  @override
  String get whats_new_500_models =>
      'Ustawienia wyboru modelu do pokazywania lub ukrywania providerów i modeli.';

  @override
  String get whats_new_500_fixes =>
      'Dotknięcia powiadomień otwierają właściwy czat, a prompty z kolejki nie uruchamiają się już dwa razy.';

  @override
  String get whats_new_500_languages => 'Arabski i chiński tradycyjny.';

  @override
  String get dictation_paused_tap_to_continue =>
      'Dyktowanie wstrzymane — dotknij, aby kontynuować';

  @override
  String get server_profile_label => 'Profil serwera';

  @override
  String get server_profile_switch => 'Przełącz profil serwera';

  @override
  String get server_profile_sheet_title => 'Profile serwera';

  @override
  String server_profile_server_default_subtitle(String profile) {
    return 'Użyj domyślnego profilu serwera ($profile)';
  }

  @override
  String get server_profile_server_default_hint =>
      'Użyj domyślnego profilu serwera';

  @override
  String get server_profile_unavailable_current =>
      'Wybrany profil nie jest już wymieniany na tym serwerze';

  @override
  String get server_profile_load_failed =>
      'Nie udało się wczytać profili serwera';

  @override
  String get server_profile_unsupported =>
      'Ten serwer nie obsługuje przełączania profili. Twoje bieżące połączenie pozostaje aktywne.';

  @override
  String get server_profile_auth_failed =>
      'Uwierzytelnianie zostało odrzucone podczas wczytywania profili serwera. Twoje bieżące połączenie pozostaje aktywne.';

  @override
  String get server_profile_malformed =>
      'Serwer zwrócił nieoczekiwaną listę profili. Twoje bieżące połączenie pozostaje aktywne.';

  @override
  String get server_profile_network_failed =>
      'Nie udało się połączyć z serwerem, aby wczytać profile. Twoje bieżące połączenie pozostaje aktywne.';

  @override
  String get server_profile_save_failed =>
      'Nie udało się zapisać wybranego profilu serwera.';

  @override
  String get server_profile_switch_connection => 'Przełącz połączenie';

  @override
  String get server_profile_saved_connections => 'Zapisane połączenia';

  @override
  String get ng_local_title => 'Lokalny Hermes';

  @override
  String get ng_local_run_on_device => 'Uruchom Hermesa na tym urządzeniu';

  @override
  String get ng_local_run_on_device_subtitle =>
      'Eksperymentalny czat offline z modelem na urządzeniu. Bez awaryjnego przejścia do chmury.';

  @override
  String get ng_local_experimental_badge => 'Eksperymentalne · Czat podstawowy';

  @override
  String get ng_local_experimental_notice =>
      'Eksperymentalny, tekstowy czat lokalny bez narzędzi agenta i trybu myślenia. Działa tylko, gdy Ares jest na pierwszym planie, i nigdy nie przechodzi awaryjnie na modele w chmurze ani zdalne.';

  @override
  String get ng_local_single_model_notice =>
      'Ta eksperymentalna kompilacja obsługuje tylko jeden przypięty model (bez katalogu modeli i wyszukiwania). Logowanie do Hugging Face nie jest wymagane.';

  @override
  String get ng_local_runtime_section => 'Runtime i pochodzenie';

  @override
  String get ng_local_fork_commit => 'Fork Hermesa';

  @override
  String get ng_local_upstream_base => 'Baza upstream';

  @override
  String get ng_local_context_window => 'Okno kontekstu';

  @override
  String get ng_local_model_section => 'Przypięty model';

  @override
  String get ng_local_model_size_ram_note =>
      'Rozmiar pobierania to ~639 MB, ale wnioskowanie wymaga znacznie więcej RAM (zwykle ~1,5–1,8 GiB w pamięci na wagi modelu, pamięć podręczną KV i runtime Pythona).';

  @override
  String get ng_local_device_preflight => 'Sprawdzenie urządzenia';

  @override
  String ng_local_ram_summary(String available, String total) {
    return 'Dostępne $available z $total RAM';
  }

  @override
  String ng_local_storage_summary(String free) {
    return 'Wolne miejsce: $free';
  }

  @override
  String get ng_local_storage_insufficient =>
      'Za mało wolnego miejsca, aby pobrać i zweryfikować model.';

  @override
  String get ng_local_memory_low =>
      'Pamięć urządzenia jest niska; wnioskowanie może być wolne lub Android może wyładować model z pamięci.';

  @override
  String get ng_local_download_model => 'Pobierz model (~639 MB)';

  @override
  String get ng_local_start_without_model => 'Uruchom bez lokalnego modelu';

  @override
  String get ng_connector_pair => 'Sparuj ten telefon';

  @override
  String get ng_connector_unpair => 'Rozłącz parowanie';

  @override
  String get ng_connector_pairing => 'Parowanie…';

  @override
  String get ng_connector_relay_missing => 'Przekaźnik offline';

  @override
  String ng_connector_relay_missing_hint(String command) {
    return 'Przekaźnik push Ares nie działa na serwerze. Zainstaluj go za pomocą $command';
  }

  @override
  String ng_connector_this_phone(int received, int shown) {
    return 'Ten telefon odbiera push z serwera. Odebrano: $received, pokazano: $shown.';
  }

  @override
  String get ng_notify_section_device => 'Na tym urządzeniu';

  @override
  String get ng_notify_section_server => 'Push z serwera';

  @override
  String get ng_connector_title => 'Konektor Hermes Mobile';

  @override
  String get ng_connector_hint =>
      'Oficjalna wtyczka Nous: alerty push, gdy Hermes odpowiada, potrzebuje zatwierdzenia, zadaje pytanie lub zadanie cron coś dostarczy.';

  @override
  String get ng_connector_checking => 'Sprawdzanie';

  @override
  String get ng_connector_paired => 'Sparowano';

  @override
  String get ng_connector_not_paired => 'Niesparowano';

  @override
  String get ng_connector_not_paired_hint =>
      'Sparuj ten telefon, aby otrzymywać powiadomienia z serwera, nawet gdy Ares jest zamknięty.';

  @override
  String get ng_connector_missing => 'Niezainstalowany';

  @override
  String get ng_connector_unavailable => 'Niedostępne';

  @override
  String get ng_connector_plugin_page => 'Strona wtyczki';

  @override
  String get ng_connector_announcement => 'Ogłoszenie';

  @override
  String get ng_connector_refresh => 'Odśwież';

  @override
  String get ng_push_previews_title =>
      'Pokazuj podgląd wiadomości w powiadomieniach';

  @override
  String get ng_push_previews_off_hint =>
      'Powiadomienia informują tylko o nowej aktywności, bez treści wiadomości.';

  @override
  String get ng_push_previews_on_hint =>
      'Powiadomienia pokazują do 240 znaków każdej ukończonej odpowiedzi. Tekst mogą odczytać tylko Twój serwer Hermes i ten telefon.';

  @override
  String get ng_push_previews_lock_title =>
      'Pokazuj podgląd na ekranie blokady';

  @override
  String get ng_push_previews_lock_off_hint =>
      'Ekran blokady pokazuje tylko, że jest nowa aktywność.';

  @override
  String get ng_push_previews_lock_on_hint =>
      'Każdy, kto widzi Twój ekran blokady, może przeczytać podgląd.';

  @override
  String get ng_push_previews_unavailable =>
      'Podgląd wiadomości wymaga powiadomień push z serwera sparowanych z tym połączeniem, z serwera, który je obsługuje. Sparuj powyżej lub zaktualizuj wtyczkę push serwera.';

  @override
  String ng_connector_relay(String relay, String source) {
    return 'Przekaźnik $relay ($source)';
  }

  @override
  String ng_connector_missing_hint(String command) {
    return 'Zainstaluj go na serwerze: $command';
  }

  @override
  String ng_local_download_offline(String size) {
    return 'Pobierz do użytku offline ~$size';
  }

  @override
  String get ng_local_no_model_installed =>
      'Brak modelu zainstalowanego na urządzeniu';

  @override
  String get ng_local_import_model => 'Importuj GGUF';

  @override
  String get ng_local_load_model => 'Wczytaj model na urządzeniu';

  @override
  String get ng_local_resume_download => 'Wznów pobieranie';

  @override
  String get ng_local_pause_download => 'Wstrzymaj';

  @override
  String get ng_local_cancel_download => 'Anuluj';

  @override
  String get ng_local_already_downloading => 'Ten model już się pobiera';

  @override
  String get ng_agent_status_working => 'Pracuje';

  @override
  String get ng_agent_status_waiting => 'Czeka na ciebie';

  @override
  String get ng_agent_status_error => 'Ostatnia tura nie powiodła się';

  @override
  String get ng_local_retry_download => 'Ponów pobieranie';

  @override
  String get ng_local_delete_model => 'Usuń model';

  @override
  String get ng_local_verifying_model =>
      'Weryfikowanie sumy kontrolnej SHA-256…';

  @override
  String get ng_local_downloading => 'Pobieranie';

  @override
  String get ng_skate_start =>
      'Dotknij, aby pojeździć na deskorolce w oczekiwaniu';

  @override
  String get ng_skate_again => 'Wyłożyłeś się. Dotknij, aby spróbować ponownie';

  @override
  String get ng_skate_start_desktop =>
      'Kliknij lub naciśnij Space, aby pojeździć na deskorolce w oczekiwaniu';

  @override
  String get ng_skate_again_desktop =>
      'Wyłożyłeś się. Kliknij lub naciśnij Space, aby spróbować ponownie';

  @override
  String get ng_skate_play => 'Dotknij, aby zagrać';

  @override
  String get ng_skate_play_desktop => 'Kliknij lub naciśnij Space, aby zagrać';

  @override
  String get ng_skate => 'Deskorolka';

  @override
  String get ng_skate_subtitle => 'Gra o deskorolce na jeden przycisk';

  @override
  String get ng_skate_semantics =>
      'Gra o deskorolce. Dotknij, aby przeskakiwać przeszkody.';

  @override
  String get ng_local_model_ready => 'Model zweryfikowany na urządzeniu';

  @override
  String get ng_local_model_not_downloaded => 'Nie pobrano';

  @override
  String get ng_local_start => 'Uruchom lokalnego Hermesa';

  @override
  String get ng_local_stop => 'Zatrzymaj lokalnego Hermesa';

  @override
  String get ng_local_use_this_device => 'Użyj tego urządzenia';

  @override
  String get ng_local_starting => 'Uruchamianie lokalnego Hermesa…';

  @override
  String get ng_local_stopping => 'Zatrzymywanie…';

  @override
  String get ng_local_running_status =>
      'Działa na urządzeniu (prywatny loopback)';

  @override
  String get ng_local_stopped_status => 'Zatrzymano';

  @override
  String get ng_local_device_account_label => 'To urządzenie (lokalny Hermes)';

  @override
  String get ng_local_on_device_loopback => 'Na urządzeniu (prywatny loopback)';

  @override
  String get ng_local_resuming_title =>
      'Uruchamianie lokalnego Hermesa na tym urządzeniu';

  @override
  String get ng_local_resuming_body =>
      'Czekam, aż prywatny runtime na urządzeniu i zweryfikowany model będą gotowe. Nie zostanie użyty żaden zapasowy model w chmurze.';

  @override
  String get ng_local_open_setup => 'Otwórz ustawienia lokalnego Hermesa';

  @override
  String get ng_local_switch_gateway => 'Przełącz gateway';

  @override
  String get ng_local_unsupported_message =>
      'Lokalny Hermes nie jest dostępny w tej wersji ani na tym urządzeniu.';

  @override
  String get ng_local_badge_on_device => 'Na urządzeniu';

  @override
  String get ng_local_full_subtitle =>
      'Uruchom Hermesa na tym telefonie. Rozmawiaj offline z modelem na urządzeniu albo podłącz providera w chmurze, aby korzystać z narzędzi.';

  @override
  String get ng_local_full_notice =>
      'Hermes działa na tym urządzeniu wraz ze swoimi narzędziami. Model na urządzeniu obsługuje tylko tekst i działa tylko przy otwartym Aresie; modele w chmurze mogą używać narzędzi i pracować w tle.';

  @override
  String get ng_local_greeting_checking => 'Hermes działa na tym urządzeniu.';

  @override
  String get ng_local_greeting_provider_required =>
      'Nie skonfigurowano modelu. Podłącz providera w chmurze przed rozpoczęciem czatu albo pobierz model na urządzenie w ustawieniach lokalnego Hermesa.';

  @override
  String get ng_local_greeting_on_device =>
      'Ten czat korzysta z modelu na urządzeniu: tylko tekst, bez narzędzi, i działa tylko przy otwartym Aresie. Wybierz model w chmurze, aby używać narzędzi.';

  @override
  String ng_local_greeting_tools(String model, String toolsets) {
    return '$model może tu używać narzędzi: $toolsets.';
  }

  @override
  String ng_local_greeting_no_tools(String model) {
    return '$model nie ma tu włączonych narzędzi, więc odpowiada tylko tekstem.';
  }

  @override
  String ng_local_context_tokens(String tokens) {
    return '$tokens tokenów';
  }

  @override
  String get ng_model_badge_on_device =>
      'Na urządzeniu · tylko tekst · tylko na pierwszym planie';

  @override
  String ng_model_badge_tools(String toolsets) {
    return 'Narzędzia: $toolsets';
  }

  @override
  String get ng_model_badge_no_tools => 'Brak narzędzi';

  @override
  String get ng_cloud_providers => 'Providerzy w chmurze';

  @override
  String get ng_cloud_providers_subtitle =>
      'Klucze API i logowanie do providerów dla Hermesa na tym urządzeniu';

  @override
  String get ng_cloud_providers_intro =>
      'Dodaj klucz lub zaloguj się, aby Hermes na tym urządzeniu mógł korzystać z modeli w chmurze. To, co wpiszesz, trafia prosto do Hermesa na tym urządzeniu; Ares nie zachowuje kopii.';

  @override
  String get ng_cloud_api_keys => 'Klucze API';

  @override
  String get ng_cloud_key_saved => 'Zapisano';

  @override
  String get ng_cloud_key_not_set => 'Nie ustawiono';

  @override
  String ng_cloud_key_title(String provider) {
    return 'Klucz API $provider';
  }

  @override
  String get ng_cloud_key_field => 'Klucz API';

  @override
  String get ng_cloud_key_save => 'Sprawdź i zapisz';

  @override
  String get ng_cloud_key_remove => 'Usuń klucz';

  @override
  String ng_cloud_key_saved_toast(String provider) {
    return 'Zapisano klucz $provider';
  }

  @override
  String ng_cloud_key_removed_toast(String provider) {
    return 'Usunięto klucz $provider';
  }

  @override
  String get ng_cloud_key_rejected =>
      'Ten klucz został odrzucony. Sprawdź go i spróbuj ponownie.';

  @override
  String get ng_cloud_key_save_failed =>
      'Nie udało się zapisać klucza. Nic nie zostało zmienione.';

  @override
  String get ng_cloud_keys_unavailable =>
      'Nie udało się wczytać kluczy providerów z Hermesa na tym urządzeniu.';

  @override
  String get ng_cloud_no_keys =>
      'Ten Hermes nie zwraca żadnych kluczy providerów.';

  @override
  String get ng_cloud_more => 'Więcej';

  @override
  String get ng_cloud_default_model => 'Domyślny model';

  @override
  String get ng_cloud_default_model_subtitle =>
      'Wybierz model używany w nowych czatach: lokalny lub w chmurze';

  @override
  String get ng_onboarding_cloud_title =>
      'Podłącz providera w chmurze (opcjonalne)';

  @override
  String get ng_onboarding_cloud_body =>
      'Model na urządzeniu rozmawia offline, tylko tekstem. Podłącz providera w chmurze, aby Hermes mógł używać narzędzi i pracować w tle. Możesz to zrobić później w Ustawieniach → Lokalny Hermes.';

  @override
  String get ng_onboarding_cloud_connect => 'Podłącz providera w chmurze';

  @override
  String get ng_onboarding_cloud_skip => 'Pomiń teraz';

  @override
  String get ng_local_background_title => 'Praca w tle dla modeli w chmurze';

  @override
  String get ng_local_background_subtitle =>
      'Czaty z modelami w chmurze działają dalej i pokazują powiadomienie po opuszczeniu Aresa. Model na urządzeniu działa tylko przy otwartym Aresie.';

  @override
  String get ng_local_background_permission_denied =>
      'Zezwól Aresowi na powiadomienia, aby mógł pracować w tle.';

  @override
  String get ng_local_background_unavailable =>
      'Ta wersja nie potrafi jeszcze utrzymać Hermesa w tle.';

  @override
  String get ng_local_background_failed =>
      'Nie udało się zmienić działania w tle. Spróbuj ponownie.';

  @override
  String get ng_phone_use_title => 'Użycie telefonu';

  @override
  String get ng_phone_use_settings_subtitle =>
      'Pozwól Hermesowi (na tym telefonie lub na zdalnym serwerze) używać tego telefonu';

  @override
  String get ng_phone_use_search_terms =>
      'użycie telefonu ułatwienia dostępu ekran dotknięcie wpisywanie kalendarz kontakty zdalny serwer';

  @override
  String get ng_phone_use_unavailable =>
      'Użycie telefonu nie jest dostępne na tym urządzeniu ani w tej wersji Aresa.';

  @override
  String get ng_phone_use_save_failed =>
      'Nie udało się zapisać ustawień użycia telefonu.';

  @override
  String get ng_phone_use_intro_heading =>
      'Pozwól Hermesowi używać tego telefonu';

  @override
  String get ng_phone_use_intro_body =>
      'Hermes może czytać ekran, dotykać i wpisywać tekst za ciebie oraz korzystać z twojego kalendarza, kontaktów, szkiców SMS i połączeń, alarmów, lokalizacji, powiadomień i schowka: tylko gdy ta opcja jest włączona, tylko w kategoriach, na które pozwolisz, i pyta przed każdą zmianą. Nigdy nie czyta ani nie wpisuje haseł i nigdy nie działa wewnątrz Aresa.';

  @override
  String get ng_phone_use_intro_body_ios =>
      'Hermes może sprawdzać twój kalendarz i kontakty, używać twojej lokalizacji, otwierać linki i aplikacje, tworzyć szkice wiadomości i połączeń oraz korzystać ze schowka: tylko gdy ta opcja jest włączona, tylko w kategoriach, na które pozwolisz, i pyta przed każdą zmianą.';

  @override
  String get ng_phone_use_play_note =>
      'Wersja Aresa z Google Play nie obejmuje czytania ani sterowania ekranem.';

  @override
  String get ng_phone_use_intro_servers =>
      'Hermes na urządzeniu: działa od razu, nic nie trzeba instalować. Ma już poprawkę client-toolsets i wtyczkę ares_phone.\nZdalny serwer Hermesa: wymaga poprawki client-toolsets i wtyczki ares_phone na serwerze.';

  @override
  String get ng_phone_use_intro_servers_ios =>
      'Zdalny serwer Hermesa: wymaga poprawki client-toolsets i wtyczki ares_phone na serwerze.';

  @override
  String get ng_phone_use_remote_guide_link =>
      'Jak skonfigurować użycie telefonu na zdalnym serwerze Hermesa';

  @override
  String get ng_phone_use_master_on =>
      'Włączone. Nowe czaty mogą używać kategorii poniżej.';

  @override
  String get ng_phone_use_master_off =>
      'Wyłączone. Hermes nie może używać tego telefonu.';

  @override
  String get ng_phone_use_section_android_access => 'Dostęp do Androida';

  @override
  String get ng_phone_use_section_permissions => 'Uprawnienia';

  @override
  String get ng_phone_use_reset_disclosures => 'Zresetuj informacje o dostępie';

  @override
  String get ng_phone_use_section_categories => 'Czego Hermes może używać';

  @override
  String get ng_phone_use_section_activity => 'Aktywność';

  @override
  String get ng_phone_use_clear_activity => 'Wyczyść';

  @override
  String get ng_phone_use_no_activity =>
      'Brak dotychczasowych akcji na telefonie.';

  @override
  String get ng_phone_use_allow_without_asking => 'Zezwalaj bez pytania';

  @override
  String get ng_phone_use_access_open => 'Otwórz';

  @override
  String get ng_phone_use_status_on => 'Włączone';

  @override
  String get ng_phone_use_status_granted => 'Przyznano';

  @override
  String get ng_phone_use_access_a11y_title => 'Usługa ułatwień dostępu';

  @override
  String get ng_phone_use_access_a11y_fix =>
      'Wymagane do czytania i sterowania ekranem. Włącz „Ares phone use”.';

  @override
  String get ng_phone_use_access_notifications_title => 'Dostęp do powiadomień';

  @override
  String get ng_phone_use_access_notifications_fix =>
      'Opcjonalne: potrzebne tylko do czytania powiadomień.';

  @override
  String get ng_phone_use_access_calendar_title => 'Uprawnienie do kalendarza';

  @override
  String get ng_phone_use_access_calendar_fix =>
      'Opcjonalne: potrzebne do czytania wydarzeń.';

  @override
  String get ng_phone_use_access_contacts_title => 'Uprawnienie do kontaktów';

  @override
  String get ng_phone_use_access_contacts_fix =>
      'Opcjonalne: potrzebne do wyszukiwania kontaktów.';

  @override
  String get ng_phone_use_access_location_title => 'Uprawnienie do lokalizacji';

  @override
  String get ng_phone_use_access_location_fix =>
      'Opcjonalne: potrzebne do lokalizacji.';

  @override
  String get ng_phone_use_location_precise => 'Dokładna';

  @override
  String get ng_phone_use_location_approximate => 'Przybliżona';

  @override
  String get ng_phone_use_cat_screen_read_title => 'Czytanie ekranu';

  @override
  String get ng_phone_use_cat_screen_read_desc =>
      'To, co jest na ekranie, oraz zrzuty ekranu (wymaga usługi ułatwień dostępu)';

  @override
  String get ng_phone_use_cat_screen_control_title => 'Sterowanie ekranem';

  @override
  String get ng_phone_use_cat_screen_control_desc =>
      'Dotknięcia, wpisywanie, przesuwanie, przewijanie, wstecz/ekran główny';

  @override
  String get ng_phone_use_cat_apps_title => 'Otwieranie aplikacji i linków';

  @override
  String get ng_phone_use_cat_apps_desc =>
      'Uruchamianie aplikacji po nazwie, otwieranie linków';

  @override
  String get ng_phone_use_cat_apps_desc_ios =>
      'Otwieranie aplikacji przez schemat URL, otwieranie linków';

  @override
  String get ng_phone_use_cat_calendar_title => 'Kalendarz';

  @override
  String get ng_phone_use_cat_calendar_desc =>
      'Czytanie wydarzeń; nowe wydarzenia otwierają się w twoim kalendarzu do zapisania';

  @override
  String get ng_phone_use_cat_contacts_title => 'Kontakty';

  @override
  String get ng_phone_use_cat_contacts_desc =>
      'Wyszukiwanie nazw, numerów i adresów e-mail';

  @override
  String get ng_phone_use_cat_messaging_title => 'Szkice SMS i połączeń';

  @override
  String get ng_phone_use_cat_messaging_desc =>
      'Otwiera szkic lub klawiaturę telefonu; Wyślij/Zadzwoń naciskasz sam';

  @override
  String get ng_phone_use_cat_alarms_title => 'Alarmy i minutniki';

  @override
  String get ng_phone_use_cat_alarms_desc =>
      'Otwiera aplikację Zegar z alarmem lub minutnikiem';

  @override
  String get ng_phone_use_cat_location_title => 'Lokalizacja';

  @override
  String get ng_phone_use_cat_location_desc =>
      'Ostatnia znana lokalizacja (GPS nie jest włączany)';

  @override
  String get ng_phone_use_cat_location_desc_ios =>
      'Jednorazowa lokalizacja podczas używania (bez śledzenia w tle)';

  @override
  String get ng_phone_use_cat_notifications_title => 'Powiadomienia';

  @override
  String get ng_phone_use_cat_notifications_desc =>
      'Czytanie bieżących powiadomień (wymaga dostępu do powiadomień)';

  @override
  String get ng_phone_use_cat_clipboard_title => 'Schowek';

  @override
  String get ng_phone_use_cat_clipboard_desc => 'Czytanie i kopiowanie tekstu';

  @override
  String get ng_phone_use_disclosure_accessibility_title =>
      'Informacja o dostępie do ułatwień dostępu';

  @override
  String get ng_phone_use_disclosure_accessibility_body =>
      'Gdy poprosisz Hermesa o odczytanie lub sterowanie ekranem, Ares korzysta z ułatwień dostępu Androida, aby odczytać tekst na ekranie, elementy interaktywne, nazwę aplikacji na pierwszym planie oraz (na żądanie) zrzuty ekranu, a także wykonać w twoim imieniu dotknięcia, wpisywanie, przesunięcia, przewijanie i nawigację. Pola haseł i ekrany samego Aresa są zawsze blokowane.';

  @override
  String get ng_phone_use_disclosure_notifications_title =>
      'Informacja o dostępie do powiadomień';

  @override
  String get ng_phone_use_disclosure_notifications_body =>
      'Gdy poprosisz Hermesa o sprawdzenie powiadomień, Ares odczytuje bieżące aktywne powiadomienia. Powiadomienia nigdy nie są buforowane ani zbierane w tle.';

  @override
  String get ng_phone_use_disclosure_calendar_title =>
      'Informacja o dostępie do kalendarza';

  @override
  String get ng_phone_use_disclosure_calendar_body =>
      'Gdy poprosisz Hermesa o sprawdzenie harmonogramu, Ares odczytuje wydarzenia z kalendarza urządzenia (tylko do odczytu; utworzenie wydarzenia otwiera aplikację kalendarza, abyś zapisał je sam).';

  @override
  String get ng_phone_use_disclosure_contacts_title =>
      'Informacja o dostępie do kontaktów';

  @override
  String get ng_phone_use_disclosure_contacts_body =>
      'Gdy poprosisz Hermesa o znalezienie kontaktu, Ares przeszukuje nazwy kontaktów, numery telefonów i adresy e-mail na twoim urządzeniu.';

  @override
  String get ng_phone_use_disclosure_location_title =>
      'Informacja o dostępie do lokalizacji';

  @override
  String get ng_phone_use_disclosure_location_body =>
      'Gdy poprosisz Hermesa o twoją lokalizację, Ares odczytuje ostatnią znaną lokalizację urządzenia (bez włączania ciągłego śledzenia GPS).';

  @override
  String get ng_phone_use_disclosure_location_body_ios =>
      'Gdy poprosisz Hermesa o twoją lokalizację, Ares pobiera jednorazowy odczyt lokalizacji, gdy aplikacja jest używana (bez ciągłego śledzenia i śledzenia w tle).';

  @override
  String get ng_phone_use_disclosure_usage_note =>
      'Jak wykorzystywane są te dane: dostęp do nich następuje tylko wtedy, gdy użycie telefonu i dana kategoria są włączone, i tylko gdy jest potrzebny do wykonania twojego polecenia. Dane są wysyłane wyłącznie do serwera Hermesa, z którym się połączyłeś (albo przetwarzane na urządzeniu przez twojego lokalnego Hermesa), i Ares nie udostępnia ich podmiotom trzecim.';

  @override
  String get ng_phone_use_disclosure_not_now => 'Nie teraz';

  @override
  String get ng_phone_use_disclosure_agree => 'Zgadzam się i kontynuuj';

  @override
  String get ng_phone_use_remote_guide_title => 'Konfiguracja zdalnego serwera';

  @override
  String get ng_phone_use_remote_guide_open_github => 'Otwórz na GitHubie';

  @override
  String get ng_phone_use_remote_guide_browser_error =>
      'Nie udało się otworzyć przeglądarki.';

  @override
  String get ng_phone_use_remote_guide_load_error =>
      'Nie udało się wczytać instrukcji konfiguracji.';

  @override
  String get ng_phone_use_approval_title =>
      'Zezwolić na tę akcję na telefonie?';

  @override
  String ng_phone_use_desc_tap_element(String elementId) {
    return 'Dotknij elementu $elementId';
  }

  @override
  String ng_phone_use_desc_long_press_element(String elementId) {
    return 'Przytrzymaj element $elementId';
  }

  @override
  String ng_phone_use_desc_tap_at(String x, String y) {
    return 'Dotknij punktu ($x, $y)';
  }

  @override
  String ng_phone_use_desc_long_press_at(String x, String y) {
    return 'Przytrzymaj punkt ($x, $y)';
  }

  @override
  String ng_phone_use_desc_type(int count, String text) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Wpisz $count znaku: „$text”',
      many: 'Wpisz $count znaków: „$text”',
      few: 'Wpisz $count znaki: „$text”',
      one: 'Wpisz $count znak: „$text”',
    );
    return '$_temp0';
  }

  @override
  String ng_phone_use_desc_swipe(String x1, String y1, String x2, String y2) {
    return 'Przesuń od ($x1, $y1) do ($x2, $y2)';
  }

  @override
  String ng_phone_use_desc_scroll(String direction) {
    return 'Przewiń $direction';
  }

  @override
  String ng_phone_use_desc_navigate(String action) {
    return 'Naciśnij $action';
  }

  @override
  String ng_phone_use_desc_open_app(String app) {
    return 'Otwórz aplikację „$app”';
  }

  @override
  String ng_phone_use_desc_open_url(String url) {
    return 'Otwórz $url';
  }

  @override
  String ng_phone_use_desc_calendar_create(String title) {
    return 'Otwórz Kalendarz z „$title” (przycisk Zapisz nadal naciśniesz sam)';
  }

  @override
  String ng_phone_use_desc_sms_draft(String recipient) {
    return 'Otwórz szkic SMS do $recipient (przycisk Wyślij nadal naciśniesz sam)';
  }

  @override
  String ng_phone_use_desc_call_draft(String number) {
    return 'Otwórz klawiaturę telefonu z numerem $number (przycisk Zadzwoń nadal naciśniesz sam)';
  }

  @override
  String ng_phone_use_desc_timer(String seconds) {
    return 'Uruchom minutnik na $seconds s';
  }

  @override
  String get ng_phone_use_desc_show_alarms => 'Pokaż alarmy';

  @override
  String ng_phone_use_desc_set_alarm(String time) {
    return 'Ustaw alarm na $time';
  }

  @override
  String ng_phone_use_desc_clipboard_write(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Skopiuj $count znaku do schowka',
      many: 'Skopiuj $count znaków do schowka',
      few: 'Skopiuj $count znaki do schowka',
      one: 'Skopiuj $count znak do schowka',
    );
    return '$_temp0';
  }

  @override
  String ng_phone_use_desc_generic(String tool) {
    return 'Uruchom $tool';
  }

  @override
  String get ng_desktop_local_error_not_installed =>
      'Hermes nie jest jeszcze zainstalowany na tym komputerze.';

  @override
  String ng_desktop_local_error_exited(String code) {
    return 'Hermes zakończył działanie podczas uruchamiania (kod wyjścia $code).';
  }

  @override
  String ng_desktop_local_error_crashed(String code) {
    return 'Hermes nieoczekiwanie się zatrzymał (kod wyjścia $code).';
  }

  @override
  String get ng_desktop_local_error_health_timeout =>
      'Hermes zbyt długo nie osiągał gotowości.';

  @override
  String get ng_desktop_local_error_spawn_failed =>
      'Nie udało się uruchomić Hermesa na tym komputerze.';

  @override
  String get ng_desktop_local_account_label => 'Ten komputer (lokalny Hermes)';

  @override
  String get ng_desktop_local_run_on_computer =>
      'Uruchom Hermesa na tym komputerze';

  @override
  String get ng_desktop_local_run_subtitle =>
      'Zainstaluj i uruchom Hermesa lokalnie z modelami lokalnymi lub providerami w chmurze.';

  @override
  String get ng_desktop_local_badge_computer => 'Ten komputer';

  @override
  String get ng_desktop_local_use_this_computer => 'Użyj tego komputera';

  @override
  String ng_desktop_local_running_on_port(String port) {
    return 'Działa na tym komputerze (port $port)';
  }

  @override
  String get ng_desktop_local_resuming_title =>
      'Uruchamianie lokalnego Hermesa na tym komputerze';

  @override
  String get ng_desktop_local_resuming_body =>
      'Czekam, aż lokalny Hermes na tym komputerze będzie gotowy.';

  @override
  String get ng_desktop_local_connect_this_mac =>
      'Połącz z Hermesem na tym Macu';

  @override
  String get ng_desktop_local_connect_this_mac_subtitle =>
      'Szukaj dashboardu Hermesa, który już działa na tym komputerze (port 9119).';

  @override
  String get ng_desktop_local_connect_this_mac_not_found =>
      'Nie znaleziono dashboardu Hermesa na localhost, port 9119. Najpierw uruchom Hermesa na tym komputerze, a potem spróbuj ponownie.';

  @override
  String get ng_desktop_local_connect_this_mac_found =>
      'Znaleziono Hermesa na localhost, port 9119.';

  @override
  String get ng_desktop_local_hermes_section => 'Hermes na tym komputerze';

  @override
  String get ng_desktop_local_notice =>
      'Ares zarządza prywatną instalacją Hermesa we własnym folderze, oddzielnie od istniejącej konfiguracji Hermesa na tym komputerze.';

  @override
  String get ng_desktop_local_checking =>
      'Sprawdzam instalację lokalnego Hermesa…';

  @override
  String get ng_desktop_local_not_installed => 'Niezainstalowany';

  @override
  String get ng_desktop_local_not_installed_body =>
      'Pobierz i zainstaluj najnowsze oficjalne wydanie Hermesa w prywatnym folderze Aresa.';

  @override
  String get ng_desktop_local_install => 'Zainstaluj Hermesa';

  @override
  String get ng_desktop_local_installing => 'Instalowanie Hermesa…';

  @override
  String get ng_desktop_local_updating => 'Aktualizowanie Hermesa…';

  @override
  String get ng_desktop_local_cancel_install => 'Anuluj';

  @override
  String ng_desktop_local_installed_version(String version) {
    return 'Zainstalowany (v$version)';
  }

  @override
  String get ng_desktop_local_installed_unknown => 'Zainstalowany';

  @override
  String ng_desktop_local_update_available(String version) {
    return 'Dostępna aktualizacja (v$version)';
  }

  @override
  String get ng_desktop_local_update => 'Aktualizuj';

  @override
  String ng_desktop_local_restart_pending(String version) {
    return 'Hermes $version jest gotowy. Uruchom ponownie, aby dokończyć aktualizację; to zajmie kilka sekund.';
  }

  @override
  String get ng_desktop_local_restart_update =>
      'Uruchom ponownie, aby zaktualizować';

  @override
  String get ng_desktop_local_install_failed => 'Instalacja nie powiodła się';

  @override
  String ng_desktop_local_install_failed_code(String code) {
    return 'Instalacja nie powiodła się (kod wyjścia $code)';
  }

  @override
  String get ng_desktop_local_retry_install => 'Spróbuj ponownie';

  @override
  String get ng_desktop_local_view_log => 'Pokaż dziennik';

  @override
  String get ng_desktop_local_log_title => 'Dzienniki lokalnego Hermesa';

  @override
  String get ng_desktop_local_log_install_tab => 'Instalator';

  @override
  String get ng_desktop_local_log_server_tab => 'Serwer';

  @override
  String get ng_desktop_local_log_empty => 'Brak danych w dzienniku.';

  @override
  String get ng_desktop_local_log_copied => 'Skopiowano dziennik';

  @override
  String get ng_desktop_local_models_section => 'Modele lokalne';

  @override
  String get ng_desktop_local_models_start_hint =>
      'Uruchom lokalnego Hermesa powyżej, aby sprawdzić dopasowanie do sprzętu, pobrać modele i zarządzać lokalnym serwerem modeli.';

  @override
  String get ng_desktop_local_models_unavailable =>
      'Ta wersja Hermesa nie udostępnia API modeli lokalnych. Zaktualizuj Hermesa, aby zarządzać tu modelami lokalnymi.';

  @override
  String get ng_desktop_local_hardware_title => 'Sprzęt i silnik';

  @override
  String ng_desktop_local_hardware_unified(String vram) {
    return 'Pamięć zunifikowana: $vram';
  }

  @override
  String ng_desktop_local_hardware_vram(String vram) {
    return 'Pamięć GPU: $vram';
  }

  @override
  String ng_desktop_local_hardware_ram(String available, String total) {
    return 'RAM systemu: $available wolne z $total';
  }

  @override
  String ng_desktop_local_engine_installed(String backend) {
    return 'Silnik modeli lokalnych gotowy ($backend)';
  }

  @override
  String get ng_desktop_local_engine_not_installed =>
      'Silnik modeli lokalnych nie jest jeszcze zainstalowany';

  @override
  String get ng_desktop_local_engine_install => 'Zainstaluj silnik';

  @override
  String get ng_desktop_local_server_running => 'Serwer modeli działa';

  @override
  String get ng_desktop_local_server_stopped => 'Serwer modeli zatrzymany';

  @override
  String get ng_desktop_local_server_start => 'Uruchom serwer';

  @override
  String get ng_desktop_local_server_stop => 'Zatrzymaj serwer';

  @override
  String get ng_desktop_local_catalog_section => 'Katalog modeli';

  @override
  String get ng_desktop_local_catalog_empty => 'Brak modeli w katalogu.';

  @override
  String get ng_desktop_local_custom_models_section =>
      'Pobrane i zaimportowane modele';

  @override
  String get ng_desktop_local_phone_section => 'Małe modele';

  @override
  String ng_desktop_local_phone_ram(String ram) {
    return '$ram RAM';
  }

  @override
  String get ng_desktop_local_phone_tools => 'Narzędzia';

  @override
  String get ng_desktop_local_phone_chat => 'Tylko podstawowy czat';

  @override
  String get ng_desktop_local_pill_recommended => 'Polecany';

  @override
  String get ng_desktop_local_pill_active => 'Aktywny';

  @override
  String get ng_desktop_local_pill_loaded => 'Wczytany';

  @override
  String get ng_desktop_local_pill_downloaded => 'Pobrany';

  @override
  String get ng_desktop_local_pill_too_big => 'Za duży';

  @override
  String get ng_desktop_local_pill_needs_ram => 'Używa RAM';

  @override
  String get ng_desktop_local_pill_fits_gpu => 'Mieści się w GPU';

  @override
  String get ng_desktop_local_pill_vision => 'Wizja';

  @override
  String get ng_desktop_local_pill_needs_engine =>
      'Wymagana aktualizacja silnika';

  @override
  String get ng_desktop_local_action_download => 'Pobierz';

  @override
  String get ng_desktop_local_action_activate => 'Aktywuj';

  @override
  String get ng_desktop_local_action_eject => 'Wyładuj';

  @override
  String get ng_desktop_local_action_delete => 'Usuń';

  @override
  String ng_desktop_local_delete_confirm(String model) {
    return 'Usunąć $model z tego komputera?';
  }

  @override
  String get ng_desktop_local_job_paused => 'Wstrzymano';

  @override
  String get ng_desktop_local_hf_section => 'Szukaj GGUF w Hugging Face';

  @override
  String get ng_desktop_local_hf_hint =>
      'Szukaj modeli GGUF (np. Qwen3, Llama, Gemma)…';

  @override
  String get ng_desktop_local_hf_search => 'Szukaj';

  @override
  String get ng_desktop_local_hf_no_results =>
      'Nie znaleziono pasujących repozytoriów GGUF.';

  @override
  String ng_desktop_local_hf_files_title(String repo) {
    return 'Pliki GGUF w $repo';
  }

  @override
  String get ng_desktop_local_hf_no_files =>
      'W tym repozytorium nie znaleziono plików GGUF, których można użyć.';

  @override
  String get ng_desktop_local_sideload_title => 'Importuj lokalny plik GGUF';

  @override
  String get ng_desktop_local_sideload_subtitle =>
      'Zarejestruj plik .gguf, który już jest na tym komputerze, w miarę możliwości bez kopiowania go.';

  @override
  String get ng_desktop_local_sideload_button => 'Importuj GGUF';

  @override
  String ng_desktop_local_sideload_success(String model) {
    return 'Zaimportowano $model';
  }

  @override
  String ng_desktop_local_catalog_engine_hint(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Pojawi się jeszcze $count modelu',
      many: 'Pojawi się jeszcze $count modeli',
      few: 'Pojawią się jeszcze $count modele',
      one: 'Pojawi się jeszcze $count model',
    );
    return '$_temp0 po zainstalowaniu najnowszego Hermesa i jego silnika modeli.';
  }

  @override
  String get ng_room_send_unsupported =>
      'Ta brama nie obsługuje wiadomości w pokojach. Zaktualizuj bramę, a następnie sprawdź ponownie.';

  @override
  String get ng_room_send_denied =>
      'Brama odrzuciła tę wiadomość do pokoju. Sprawdź uprawnienia połączenia i spróbuj ponownie.';

  @override
  String get ng_room_send_owner_unreachable =>
      'Brama będąca właścicielem tego pokoju nie odpowiedziała. Sprawdź jej dostępność, a następnie sprawdź ponownie.';

  @override
  String get ng_room_send_worker_unavailable =>
      'Proces roboczy pokoju jest niedostępny. Poproś operatora bramy o jego sprawdzenie i spróbuj ponownie. Stan sterowania pokojem nie oznacza gotowości procesu roboczego.';

  @override
  String get ng_room_send_runtime_required =>
      'Proces roboczy pokoju jest niedostępny. Poproś operatora bramy o jego sprawdzenie i spróbuj ponownie.';

  @override
  String get ng_room_send_account_denied =>
      'Brama odrzuciła tę wiadomość do pokoju. Sprawdź uprawnienia połączenia i wybrane konto, a następnie sprawdź ponownie.';

  @override
  String get ng_room_send_approval_pending =>
      'Pokój czeka na zatwierdzenie. Przejrzyj oczekujące działania i sprawdź ponownie.';

  @override
  String get ng_room_send_room_missing =>
      'Ten pokój nie jest już dostępny. Sprawdź go ponownie przed wysłaniem.';

  @override
  String get ng_room_send_unconfirmed =>
      'Brama nie mogła potwierdzić tej wiadomości do pokoju. Sprawdź pokój przed ponowną próbą.';

  @override
  String get ng_room_send_not_admitted =>
      'Ta próba nie została przyjęta. Zachowano szkic i pliki.';

  @override
  String get ng_room_send_unknown_kept =>
      'Dostarczenie nie zostało potwierdzone. Zachowano szkic i pliki. Ponowna próba użyje tego samego identyfikatora wiadomości, a nie nowej wiadomości.';

  @override
  String ng_room_send_rpc_code(String explanation, int code) {
    return '$explanation (RPC $code)';
  }

  @override
  String get ng_room_execution_problem =>
      'Wykonywanie w pokoju zgłosiło problem. Sprawdź ponownie stan pokoju.';

  @override
  String get ng_host_browser_zoom_in => 'Powiększ';

  @override
  String get ng_host_browser_zoom_out => 'Pomniejsz';

  @override
  String get ng_host_browser_zoom_reset => 'Dopasuj do widoku';

  @override
  String get ng_host_browser_title => 'Przeglądarka hosta';

  @override
  String get ng_host_browser_more_subtitle =>
      'Obserwuj przeglądarkę, której Hermes używa na swoim komputerze';

  @override
  String get ng_host_browser_not_installed_title =>
      'Nie skonfigurowano na tym Hermes';

  @override
  String get ng_host_browser_not_installed_body =>
      'Ten serwer Hermes wymaga wtyczki ares_browser_view. Skopiuj ją do folderu wtyczek serwera, włącz i uruchom ponownie panel.';

  @override
  String get ng_host_browser_open_guide => 'Otwórz instrukcję konfiguracji';

  @override
  String get ng_host_browser_not_configured_title =>
      'Brak przeglądarki na tym Hermes';

  @override
  String get ng_host_browser_not_configured_body =>
      'Ten profil Hermes nie ma skonfigurowanej przeglądarki Camofox (CAMOFOX_URL).';

  @override
  String get ng_host_browser_unreachable_title => 'Przeglądarka nie odpowiada';

  @override
  String get ng_host_browser_unreachable_body =>
      'Hermes nie może połączyć się ze swoją przeglądarką Camofox. Sprawdź, czy działa na komputerze Hermes.';

  @override
  String get ng_host_browser_no_tabs_title => 'Nic nie jest otwarte';

  @override
  String get ng_host_browser_no_tabs_body =>
      'Gdy Hermes otworzy stronę narzędziami przeglądarki, pojawi się ona tutaj.';

  @override
  String get ng_host_browser_error_title =>
      'Nie udało się wczytać przeglądarki hosta';

  @override
  String get ng_host_browser_untitled => 'Strona bez tytułu';

  @override
  String get ng_host_browser_pages => 'Otwarte strony';

  @override
  String get ng_host_browser_control => 'Sterowanie';

  @override
  String get ng_host_browser_control_off =>
      'Tylko podgląd. Włącz, aby klikać, przewijać i pisać na stronie.';

  @override
  String get ng_host_browser_control_on =>
      'Dotknięcia i wpisywany tekst trafiają do przeglądarki na komputerze Hermes. Hermes może używać jej jednocześnie.';

  @override
  String ng_host_browser_picture_of(String title) {
    return 'Obraz na żywo: $title';
  }

  @override
  String get ng_host_browser_address_hint => 'Adres internetowy';

  @override
  String get ng_host_browser_go => 'Przejdź';

  @override
  String get ng_host_browser_type_hint => 'Wpisz tekst na stronie';

  @override
  String get ng_host_browser_send_text => 'Wyślij tekst';

  @override
  String get ng_host_browser_back => 'Wstecz';

  @override
  String get ng_host_browser_forward => 'Dalej';

  @override
  String get ng_host_browser_reload => 'Odśwież';

  @override
  String ng_host_browser_press_key(String key) {
    return 'Naciśnij $key';
  }

  @override
  String get ng_host_browser_tab_closed => 'Ta strona została zamknięta.';

  @override
  String get ng_host_browser_address_refused =>
      'Można otwierać wyłącznie adresy internetowe (http lub https).';

  @override
  String get ng_host_browser_input_refused => 'Przeglądarka tego nie przyjęła.';

  @override
  String get ng_sidebar_agents_setting_title =>
      'Pokaż agentów na pasku bocznym';

  @override
  String get ng_sidebar_agents_setting_subtitle =>
      'Wyświetl agentów, czaty grupowe i sesje agentów nad ostatnimi czatami';

  @override
  String get ng_sidebar_agents_expand => 'Rozwiń sekcję agentów';

  @override
  String get ng_sidebar_agents_collapse => 'Zwiń sekcję agentów';

  @override
  String get ng_sidebar_agents_open_menu => 'Otwórz agentów';

  @override
  String get ng_sidebar_order => 'Kolejność na pasku bocznym';

  @override
  String get ng_sidebar_groups_first => 'Najpierw grupy';

  @override
  String get ng_sidebar_agents_first => 'Najpierw agenci';

  @override
  String get ng_sidebar_agents_group_chats => 'Czaty grupowe';

  @override
  String get ng_sidebar_agents_sessions => 'Sesje agentów';

  @override
  String ng_sidebar_agents_show_all(int count) {
    return 'Pokaż wszystkie ($count)';
  }

  @override
  String get ng_sidebar_agents_show_less => 'Pokaż mniej';

  @override
  String get ng_sidebar_agents_loading => 'Wczytywanie agentów…';

  @override
  String get ng_sidebar_agents_empty => 'Nie ma jeszcze agentów';

  @override
  String get ng_sidebar_agents_load_failed => 'Nie udało się wczytać agentów';

  @override
  String get ng_agent_browser_title => 'Przeglądarka agenta';

  @override
  String get ng_agent_browser_settings_subtitle =>
      'Pozwól Hermes otwierać i obsługiwać strony w Ares na Twoich oczach';

  @override
  String get ng_agent_browser_search_terms =>
      'agent przeglądarka webview podgląd kliknij wpisz automatyzacja';

  @override
  String get ng_auto_notifications_title =>
      'Powiadomienia o wiadomościach w Android Auto';

  @override
  String get ng_auto_notifications_hint =>
      'Gdy Android Auto jest połączone, odpowiedzi trafiają do samochodu, są odczytywane na głos i można na nie odpowiedzieć głosem — nawet gdy Ares jest otwarty na tym telefonie.';

  @override
  String get ng_auto_notifications_search_terms =>
      'android auto samochód jazda wiadomości czytanie na głos odpowiedź głosowa powiadomienia';

  @override
  String get ng_agent_browser_settings_desc =>
      'Hermes może otwierać strony w Ares, czytać je oraz klikać i pisać na nich na Twoich oczach. Strony korzystają z własnej pamięci przeglądarki Ares na tym urządzeniu. Hermes nigdy nie widzi haseł ani pól kart płatniczych, a Ty możesz przejąć sterowanie w dowolnej chwili.';

  @override
  String get ng_agent_browser_not_available_linux =>
      'Niedostępne w systemie Linux';

  @override
  String get ng_agent_browser_clear_data => 'Wyczyść dane przeglądania';

  @override
  String get ng_agent_browser_clear_data_subtitle =>
      'Usuń pliki cookie i dane witryn zapisane przez przeglądarkę agenta na tym urządzeniu';

  @override
  String get ng_agent_browser_clear_data_confirm_title =>
      'Wyczyścić dane przeglądarki agenta?';

  @override
  String get ng_agent_browser_clear_data_confirm_body =>
      'Spowoduje to wylogowanie z witryn otwartych w przeglądarce agenta oraz usunięcie ich plików cookie i pamięci lokalnej na tym urządzeniu.';

  @override
  String get ng_agent_browser_clear_data_done =>
      'Wyczyszczono dane przeglądarki agenta';

  @override
  String get ng_agent_browser_hermes_driving => 'Hermes steruje';

  @override
  String get ng_agent_browser_user_control => 'Ty sterujesz';

  @override
  String get ng_agent_browser_take_over => 'Przejmij sterowanie';

  @override
  String get ng_agent_browser_hand_back => 'Oddaj sterowanie';

  @override
  String get ng_agent_browser_take_over_hint =>
      'Przejmij sterowanie, aby działać';

  @override
  String get ng_agent_browser_back => 'Wstecz';

  @override
  String get ng_agent_browser_forward => 'Dalej';

  @override
  String get ng_agent_browser_reload => 'Odśwież';

  @override
  String get ng_agent_browser_stop => 'Zatrzymaj wczytywanie';

  @override
  String get ng_agent_browser_open_external =>
      'Otwórz w przeglądarce systemowej';

  @override
  String get ng_agent_browser_close => 'Zamknij przeglądarkę agenta';

  @override
  String get ng_agent_browser_collapse => 'Zminimalizuj przeglądarkę agenta';

  @override
  String get ng_agent_browser_expand => 'Otwórz przeglądarkę agenta';

  @override
  String get ng_agent_browser_url_hint => 'Wpisz adres internetowy';

  @override
  String get ng_agent_browser_edit_url => 'Edytuj adres';

  @override
  String get ng_agent_browser_activity_title => 'Aktywność agenta';

  @override
  String get ng_agent_browser_activity_empty =>
      'Brak działań agenta na tej stronie.';

  @override
  String get ng_agent_browser_consent_title =>
      'Hermes chce otworzyć stronę w Ares';

  @override
  String get ng_agent_browser_consent_body =>
      'Włącz przeglądarkę agenta, aby Hermes mógł otwierać i obsługiwać strony obok czatu. Hasła i pola kart płatniczych pozostają ukryte, a Ty możesz przejąć sterowanie w dowolnej chwili.';

  @override
  String get ng_agent_browser_consent_turn_on => 'Włącz przeglądarkę agenta';

  @override
  String get ng_agent_browser_consent_not_now => 'Nie teraz';

  @override
  String get ng_agent_browser_linux_notice =>
      'Przeglądarka agenta nie jest dostępna w systemie Linux.';

  @override
  String get ng_agent_browser_empty_hint =>
      'Wpisz powyżej adres internetowy, aby się zalogować lub przeglądać, a następnie oddaj sterowanie Hermes, gdy będziesz gotowy.';

  @override
  String get ng_agent_browser_open_menu => 'Otwórz przeglądarkę agenta';

  @override
  String get ng_agent_browser_enable_prompt_title =>
      'Włączyć przeglądarkę agenta?';

  @override
  String get ng_agent_browser_enable_and_open => 'Włącz i otwórz';

  @override
  String get ng_agent_browser_dismiss => 'Zamknij';

  @override
  String ng_agent_browser_act_clicked(String target) {
    return 'Kliknięto „$target”';
  }

  @override
  String ng_agent_browser_act_typed(String target) {
    return 'Wpisano tekst w „$target”';
  }

  @override
  String ng_agent_browser_act_hovered(String target) {
    return 'Najechano na „$target”';
  }

  @override
  String ng_agent_browser_act_pressed(String target) {
    return 'Naciśnięto „$target”';
  }

  @override
  String get ng_agent_browser_act_scrolled => 'Przewinięto stronę';

  @override
  String get ng_agent_browser_act_read => 'Odczytano stronę';

  @override
  String get ng_host_browser_chat_setting_title =>
      'Pokaż przeglądarkę hosta w czatach';

  @override
  String get ng_host_browser_chat_setting_subtitle =>
      'Pasek nad polem wiadomości, gdy Hermes używa przeglądarki na swoim komputerze. Dotknij, aby obserwować.';

  @override
  String get ng_host_browser_dock_open => 'Obserwuj przeglądarkę hosta';

  @override
  String get ng_host_browser_dock_using => 'Hermes używa swojej przeglądarki';

  @override
  String get ng_host_browser_install => 'Zainstaluj na tym serwerze';

  @override
  String get ng_host_browser_install_confirm_title =>
      'Zainstalować wtyczkę przeglądarki hosta?';

  @override
  String get ng_host_browser_install_confirm_body =>
      'Ares poprosi ten serwer Hermes o pobranie wtyczki ares_browser_view z github.com/rusty4444/ares i jej włączenie. Wtyczka dodaje strony, z których Ares odczytuje obraz przeglądarki, chronione logowaniem panelu. Nie dodaje narzędzi i niczego nie zmienia dla modelu.';

  @override
  String get ng_host_browser_installing => 'Instalowanie…';

  @override
  String get ng_host_browser_install_failed =>
      'Wtyczka nie została zainstalowana.';

  @override
  String get ng_host_browser_restart_title =>
      'Zainstalowano. Uruchom ponownie, aby zakończyć';

  @override
  String get ng_host_browser_restart_body =>
      'Wtyczka jest na serwerze, ale ten Hermes wczytuje ją dopiero przy uruchomieniu. Uruchom ponownie bramę w sekcji Host, a następnie wróć tutaj. Ponowne uruchomienie przerywa trwające czaty.';

  @override
  String get ng_host_browser_open_host => 'Otwórz Host';

  @override
  String get ng_host_browser_setup_link => 'Skonfiguruj na serwerze';

  @override
  String get ng_core_handoff_title => 'Kończenie zadań grupowych';

  @override
  String get ng_core_handoff_supported =>
      'Ten połączony serwer obsługuje przekazywanie ukończenia zadań grupowych.';

  @override
  String get ng_core_handoff_update =>
      'Wymagana jest aktualizacja Core. Instalacja wtyczki nie doda tej funkcji. Ares nie może jeszcze bezpiecznie zaktualizować tego istniejącego serwera; żadne grupy ani dane nie zostały przeniesione.';

  @override
  String get ng_core_handoff_unknown =>
      'Nie udało się zweryfikować funkcji Core tego serwera. Nie podjęto próby aktualizacji.';

  @override
  String get ng_server_plugins_title => 'Wtyczki serwera';

  @override
  String get ng_server_plugins_more_subtitle =>
      'Zainstaluj na swoim Hermes składniki wymagane przez funkcje Ares';

  @override
  String get ng_server_plugins_intro =>
      'Te wtyczki działają na Twoim serwerze Hermes. Ares prosi Hermes o pobranie i włączenie wtyczki; nic nie jest instalowane bez potwierdzenia.';

  @override
  String get ng_server_plugins_restart_note =>
      'Jeśli wtyczka nie działa po instalacji, uruchom ponownie bramę w sekcji Host. Ponowne uruchomienie przerywa trwające czaty.';

  @override
  String get ng_server_plugins_state_on => 'Zainstalowana';

  @override
  String get ng_server_plugins_state_off => 'Zainstalowana, wyłączona';

  @override
  String get ng_server_plugins_state_missing => 'Niezainstalowana';

  @override
  String get ng_server_plugins_enable => 'Włącz';

  @override
  String ng_server_plugins_confirm_title(String name) {
    return 'Zainstalować $name?';
  }

  @override
  String ng_server_plugins_confirm_body(String name, String source) {
    return 'Ares poprosi ten serwer Hermes o pobranie $name ze źródła $source i włączenie.';
  }

  @override
  String ng_server_plugins_installed(String name) {
    return 'Zainstalowano $name.';
  }

  @override
  String get ng_server_plugins_unavailable =>
      'Ten Hermes nie może wyświetlać ani instalować wtyczek z Ares.';

  @override
  String get ng_server_plugins_also_needed => 'Również wymagane';

  @override
  String get ng_server_plugins_host_browser_for =>
      'Przeglądarka hosta: pokazuje przeglądarkę używaną przez Hermes na swoim komputerze.';

  @override
  String get ng_server_plugins_camofox_for =>
      'Przeglądarka sterowana przez Hermes, pokazywana w przeglądarce hosta.';

  @override
  String get ng_server_plugins_camofox_note =>
      'Serwer przeglądarki Camofox z ustawionym CAMOFOX_URL na serwerze Hermes.';

  @override
  String get ng_server_plugins_mobile_push_for =>
      'Powiadomienia w tle przez UnifiedPush.';

  @override
  String get ng_server_plugins_mobile_push_note =>
      'Klucz podpisujący i ustawienia serwera. Zobacz instrukcję konfiguracji powiadomień push.';

  @override
  String get ng_server_plugins_connector_for =>
      'Paruje to urządzenie do powiadomień push.';

  @override
  String get ng_server_plugins_connector_note =>
      'Przekaźnik push dostępny dla konektora, na przykład przekaźnik push Ares.';

  @override
  String get ng_server_plugins_relay_for =>
      'Dostarcza powiadomienia konektora do Ares.';

  @override
  String get ng_server_plugins_relay_note =>
      'Sama usługa przekaźnika, uruchamiana na serwerze przez install.sh z repozytorium Ares.';

  @override
  String get ng_server_plugins_phone_for =>
      'Obsługa telefonu, gdy czat działa na tym serwerze zamiast na telefonie.';

  @override
  String get ng_server_plugins_phone_note =>
      'Hermes z obsługą narzędzi klienta. Starsze serwery wymagają poprawki z instrukcji obsługi telefonu.';

  @override
  String ng_sidebar_agent_sessions_show(String name) {
    return 'Pokaż sesje agenta $name';
  }

  @override
  String ng_sidebar_agent_sessions_hide(String name) {
    return 'Ukryj sesje agenta $name';
  }

  @override
  String get ng_room_settings => 'Ustawienia pokoju';

  @override
  String get ng_room_image_section => 'Obraz pokoju';

  @override
  String get ng_room_image_choose => 'Wybierz obraz';

  @override
  String get ng_room_image_use_faces => 'Użyj twarzy członków';

  @override
  String get ng_room_image_device_only =>
      'Ten obraz jest przechowywany na tym urządzeniu.';

  @override
  String get ng_room_image_too_large =>
      'Ten obraz jest zbyt duży. Wybierz obraz mniejszy niż 15 MB.';

  @override
  String get ng_room_image_unreadable =>
      'Nie udało się odczytać obrazu. Wybierz plik PNG, JPEG, WebP lub GIF.';

  @override
  String get ng_room_image_save_failed =>
      'Nie udało się zapisać obrazu pokoju.';

  @override
  String get ng_room_name_section => 'Nazwa pokoju';

  @override
  String get ng_room_name_save => 'Zapisz nazwę';

  @override
  String get ng_room_name_saved => 'Zmieniono nazwę pokoju.';

  @override
  String get ng_room_context_section => 'Kontekst pokoju';

  @override
  String get ng_room_context_optional => 'Opcjonalnie';

  @override
  String get ng_room_purpose_label => 'Cel';

  @override
  String get ng_room_purpose_hint => 'Do czego służy ten pokój';

  @override
  String get ng_room_notes_label => 'Wspólne notatki';

  @override
  String get ng_room_notes_hint =>
      'Informacje, o których powinien pamiętać każdy członek';

  @override
  String get ng_room_who_replies => 'Kto odpowiada';

  @override
  String get ng_room_routing_everyone => 'Wszyscy';

  @override
  String get ng_room_routing_lead => 'Lider';

  @override
  String get ng_room_routing_auto => 'Automatycznie';

  @override
  String get ng_room_lead_label => 'Członek prowadzący';

  @override
  String get ng_room_lead_required => 'Wybierz członka prowadzącego.';

  @override
  String get ng_room_context_next_message =>
      'Członkowie zobaczą te zmiany od następnej wiadomości.';

  @override
  String get ng_room_context_save => 'Zapisz kontekst';

  @override
  String get ng_room_context_saved => 'Zapisano kontekst pokoju.';

  @override
  String ng_room_context_create_failed(String error) {
    return 'Utworzono pokój, ale nie udało się zapisać jego kontekstu: $error';
  }

  @override
  String get ng_room_members_section => 'Członkowie';

  @override
  String get ng_room_members_idle_note =>
      'Członków można zmieniać tylko wtedy, gdy pokój jest bezczynny.';

  @override
  String get ng_room_members_peer_locked =>
      'Agenci z innych bram pozostają w tym pokoju.';

  @override
  String get ng_room_members_save => 'Zapisz członków';

  @override
  String get ng_room_members_saved => 'Zaktualizowano członków pokoju.';

  @override
  String get ng_room_changed_reloaded =>
      'Pokój się zmienił. Wczytano najnowsze ustawienia.';

  @override
  String get ng_room_disband_section => 'Strefa niebezpieczna';

  @override
  String get ng_room_disband => 'Rozwiąż pokój';

  @override
  String get ng_room_disband_hint =>
      'Rozwiązanie trwale zamyka ten pokój i zatrzymuje jego pracę.';

  @override
  String ng_room_disband_confirm_title(String name) {
    return 'Rozwiązać $name?';
  }

  @override
  String get ng_room_disband_confirm_body =>
      'Ta operacja jest trwała i nie można jej cofnąć. Cała trwająca praca w tym pokoju zostanie zatrzymana.';

  @override
  String get ng_room_disbanded => 'Pokój rozwiązany.';

  @override
  String ng_room_options(String name) {
    return 'Opcje pokoju $name';
  }

  @override
  String get ng_room_no_server_settings =>
      'Ten serwer Hermes nie obsługuje zmiany ustawień pokoju z Ares.';

  @override
  String get ng_h1se_inbox_title => 'Skrzynka odbiorcza';

  @override
  String get ng_h1se_inbox_running => 'W toku';

  @override
  String get ng_h1se_inbox_unread => 'Nieprzeczytane';

  @override
  String ng_h1se_inbox_unread_count(int count) {
    return 'Nieprzeczytane: $count';
  }

  @override
  String get ng_h1se_inbox_no_preview => 'Podgląd niedostępny';

  @override
  String get ng_h1se_inbox_empty_title => 'Skrzynka odbiorcza jest pusta';

  @override
  String get ng_h1se_inbox_empty_body =>
      'Tutaj pojawią się zaplanowane zadania ustawione na dostarczanie do skrzynki odbiorczej.';

  @override
  String get ng_h1se_inbox_load_failed =>
      'Nie udało się wczytać skrzynki odbiorczej';

  @override
  String get ng_h1se_inbox_mark_read => 'Oznacz jako przeczytane';

  @override
  String get ng_h1se_inbox_mark_unread => 'Oznacz jako nieprzeczytane';

  @override
  String get ng_h1se_inbox_mark_read_failed =>
      'Nie udało się zmienić stanu przeczytania';

  @override
  String get ng_h1se_inbox_search_hint => 'Filtruj uruchomienia w skrzynce';

  @override
  String get ng_h1se_inbox_refresh => 'Odśwież skrzynkę odbiorczą';

  @override
  String get ng_h1se_hk_title => 'Porządkowanie sesji';

  @override
  String get ng_h1se_hk_subtitle =>
      'Statystyki, usuwanie zbiorcze, czyszczenie, eksport i import';

  @override
  String get ng_h1se_hk_stats_section => 'Statystyki magazynu';

  @override
  String get ng_h1se_hk_stat_total => 'Łącznie';

  @override
  String get ng_h1se_hk_stat_active => 'Aktywne';

  @override
  String get ng_h1se_hk_stat_archived => 'Zarchiwizowane';

  @override
  String get ng_h1se_hk_stat_messages => 'Wiadomości';

  @override
  String get ng_h1se_hk_actions_section => 'Konserwacja';

  @override
  String ng_h1se_hk_delete_empty(int count) {
    return 'Usuń puste czaty ($count)';
  }

  @override
  String get ng_h1se_hk_delete_empty_none => 'Brak pustych czatów do usunięcia';

  @override
  String ng_h1se_hk_delete_empty_confirm_title(int count) {
    return 'Usunąć $count pustych czatów?';
  }

  @override
  String ng_h1se_hk_delete_empty_confirm_body(int count) {
    return 'Trwale usuwa to $count zakończonych pustych czatów. Aktywne i zarchiwizowane czaty zostają zachowane.';
  }

  @override
  String ng_h1se_hk_deleted_empty_result(int count) {
    return 'Usunięto $count pustych czatów.';
  }

  @override
  String get ng_h1se_hk_prune => 'Usuń stare czaty';

  @override
  String get ng_h1se_hk_prune_subtitle =>
      'Usuń zakończone czaty starsze niż podana liczba dni';

  @override
  String get ng_h1se_hk_prune_days_label => 'Starsze niż (dni)';

  @override
  String get ng_h1se_hk_prune_include_archived =>
      'Uwzględnij zarchiwizowane czaty';

  @override
  String get ng_h1se_hk_prune_preview => 'Sprawdź liczbę pasujących czatów';

  @override
  String get ng_h1se_hk_prune_invalid_days => 'Wpisz co najmniej 1 dzień.';

  @override
  String get ng_h1se_hk_prune_none_matched =>
      'Brak zakończonych czatów starszych niż podany okres.';

  @override
  String ng_h1se_hk_prune_confirm_title(int count) {
    return 'Usunąć $count starych czatów?';
  }

  @override
  String ng_h1se_hk_prune_confirm_body(int count, int days) {
    return 'Zakończone czaty starsze niż $days dni zostaną trwale usunięte. Liczba czatów: $count.';
  }

  @override
  String ng_h1se_hk_prune_confirm_skipped(int skipped) {
    return 'Aktywne czaty zostaną pominięte: $skipped.';
  }

  @override
  String ng_h1se_hk_prune_done(int count) {
    return 'Usunięto $count starych czatów.';
  }

  @override
  String get ng_h1se_hk_import => 'Importuj czaty (JSON)';

  @override
  String get ng_h1se_hk_import_subtitle =>
      'Przywróć wyeksportowane pliki JSON sesji do tego profilu';

  @override
  String ng_h1se_hk_import_done(int imported, int skipped) {
    return 'Zaimportowano $imported czatów (pominięto $skipped).';
  }

  @override
  String get ng_h1se_hk_import_invalid =>
      'Ten plik nie jest prawidłowym eksportem sesji JSON.';

  @override
  String get ng_h1se_hk_export_chat => 'Eksportuj czat jako JSON';

  @override
  String get ng_h1se_hk_export_saved => 'Wyeksportowano czat jako JSON.';

  @override
  String get ng_h1se_hk_chats_section => 'Czaty';

  @override
  String get ng_h1se_hk_select_all => 'Zaznacz wszystkie';

  @override
  String get ng_h1se_hk_clear_selection => 'Wyczyść';

  @override
  String ng_h1se_hk_delete_selected(int count) {
    return 'Usuń zaznaczone ($count)';
  }

  @override
  String ng_h1se_hk_bulk_confirm_title(int count) {
    return 'Usunąć $count czatów?';
  }

  @override
  String ng_h1se_hk_bulk_confirm_body(int count) {
    return 'Zaznaczone czaty zostaną trwale usunięte. Liczba czatów: $count.';
  }

  @override
  String ng_h1se_hk_bulk_deleted(int count) {
    return 'Usunięto $count czatów.';
  }

  @override
  String ng_h1se_hk_bulk_deleted_with_skipped(int deleted, int skipped) {
    return 'Usunięto $deleted czatów (pominięto $skipped aktywnych).';
  }

  @override
  String get ng_h1se_hk_unavailable => 'Porządkowanie sesji niedostępne';

  @override
  String get ng_h1se_hk_unavailable_body =>
      'Ten serwer Hermes nie obsługuje punktów dostępu do porządkowania sesji.';

  @override
  String get ng_h1se_hk_load_failed =>
      'Nie udało się wczytać danych porządkowania sesji';

  @override
  String get ng_h1se_undo_last_turn => 'Cofnij ostatnią turę';

  @override
  String ng_h1se_undo_done(int count) {
    return 'Cofnięto ostatnią turę (usunięto $count wiadomości).';
  }

  @override
  String get ng_h1se_undo_nothing => 'Nie ma czego cofnąć.';

  @override
  String get ng_h1se_undo_usage =>
      'Użycie: /undo [N] (dodatnia całkowita liczba tur).';

  @override
  String get ng_h1se_undo_busy_running =>
      'Najpierw zatrzymaj bieżącą odpowiedź, a następnie cofnij turę.';

  @override
  String get ng_h1se_undo_busy_compressing =>
      'Trwa /compress; spróbuj cofnąć turę po zakończeniu.';

  @override
  String get ng_h1se_queue_held_banner => 'Kolejka wstrzymana po zatrzymaniu';

  @override
  String ng_h1se_queue_held_count(int count) {
    return 'Kolejka wstrzymana po zatrzymaniu (oczekuje: $count)';
  }

  @override
  String get ng_h1se_queue_resume => 'Wznów kolejkę';

  @override
  String get ng_h1se_queue_resumed => 'Wznowiono kolejkę.';

  @override
  String get ng_h1se_queue_held_subtitle =>
      'Wiadomości w kolejce pozostają wstrzymane do wznowienia lub wysłania nowej wiadomości.';

  @override
  String get ng_h1tt_show_all => 'Pokaż wszystko';

  @override
  String ng_h1tt_show_all_with_size(String size) {
    return 'Pokaż wszystko ($size)';
  }

  @override
  String get ng_h1tt_loading_full_message => 'Wczytywanie pełnej wiadomości…';

  @override
  String get ng_h1tt_full_message_failed =>
      'Nie udało się wczytać pełnej wiadomości';

  @override
  String get ng_h1tt_retry => 'Spróbuj ponownie';

  @override
  String get ng_h1tt_load_more_prompts => 'Wczytaj więcej poleceń';

  @override
  String get ng_h1tt_viewing_earlier_history =>
      'Przeglądanie wcześniejszej historii';

  @override
  String get ng_h1tt_jump_to_latest => 'Przejdź do najnowszych';

  @override
  String get ng_h1tt_jump_to_bottom => 'Przejdź na dół';

  @override
  String ng_h1tt_timeline_count(int loaded, int total) {
    return 'Polecenia: $loaded z $total';
  }

  @override
  String get ng_h1tt_timeline_loading_page => 'Przechodzenie do polecenia…';

  @override
  String get ng_h1tt_timeline_jump_failed =>
      'Nie udało się wczytać tej części rozmowy';

  @override
  String ng_h1tt_sticky_prompt_label(String preview) {
    return 'Przejdź do polecenia: $preview';
  }

  @override
  String get ng_h1tt_timeline_rail_label => 'Oś czasu rozmowy';

  @override
  String ng_h1tt_timeline_marker_label(int index, int total, String preview) {
    return 'Polecenie $index z $total: $preview';
  }

  @override
  String ng_h1tt_timeline_position(int index, int total) {
    return '$index / $total';
  }

  @override
  String get ng_h1pa_search_hint =>
      'Wyszukaj polecenia lub wklej identyfikator sesji';

  @override
  String ng_h1pa_cache_warm(String time) {
    return 'Pamięć podręczna polecenia aktywna: $time';
  }

  @override
  String get ng_h1pa_cache_cold => 'Pamięć podręczna polecenia nieaktywna';

  @override
  String ng_h1pa_turn_time(String time) {
    return 'Tura: $time';
  }

  @override
  String ng_h1ad_mcp_remove_server_title(String name) {
    return 'Usunąć $name?';
  }

  @override
  String ng_h1ad_mcp_remove_server_body(String name) {
    return 'Spowoduje to usunięcie $name z serwerów MCP tego profilu.';
  }

  @override
  String get ng_h1ad_mcp_sign_in => 'Zaloguj się';

  @override
  String ng_h1ad_mcp_oauth_title(String name) {
    return 'Zaloguj się do $name';
  }

  @override
  String get ng_h1ad_mcp_oauth_starting => 'Rozpoczynanie logowania OAuth…';

  @override
  String get ng_h1ad_mcp_oauth_waiting =>
      'Dokończ logowanie w przeglądarce, a następnie wróć tutaj.';

  @override
  String get ng_h1ad_mcp_oauth_open_browser => 'Otwórz w przeglądarce';

  @override
  String get ng_h1ad_mcp_oauth_browser_failed =>
      'Nie udało się automatycznie otworzyć przeglądarki. Otwórz ten odnośnik ręcznie:';

  @override
  String ng_h1ad_mcp_oauth_approved(String name) {
    return 'Zalogowano do $name.';
  }

  @override
  String ng_h1ad_mcp_oauth_approved_tools(String name, int count) {
    return 'Zalogowano do $name (dostępne narzędzia: $count).';
  }

  @override
  String ng_h1ad_mcp_oauth_failed(String error) {
    return 'Logowanie nie powiodło się: $error';
  }

  @override
  String get ng_h1ad_mcp_oauth_timeout =>
      'Upłynął czas oczekiwania na autoryzację w przeglądarce.';

  @override
  String get ng_h1ad_mcp_oauth_cancelled => 'Anulowano logowanie.';

  @override
  String get ng_h1ad_mcp_tool_filter => 'Filtr narzędzi';

  @override
  String ng_h1ad_mcp_tool_filter_title(String name) {
    return 'Filtr narzędzi dla $name';
  }

  @override
  String get ng_h1ad_mcp_filter_mode => 'Tryb filtrowania';

  @override
  String get ng_h1ad_mcp_filter_all => 'Wszystkie narzędzia';

  @override
  String get ng_h1ad_mcp_filter_include =>
      'Uwzględnij tylko wymienione narzędzia';

  @override
  String get ng_h1ad_mcp_filter_exclude => 'Wyklucz wymienione narzędzia';

  @override
  String get ng_h1ad_mcp_filter_names_label =>
      'Nazwy narzędzi (po jednej w wierszu lub rozdzielone przecinkami)';

  @override
  String get ng_h1ad_mcp_filter_load_tools => 'Wczytaj narzędzia serwera';

  @override
  String ng_h1ad_mcp_filter_summary_include(int count) {
    return 'Uwzględnione: $count';
  }

  @override
  String ng_h1ad_mcp_filter_summary_exclude(int count) {
    return 'Wykluczone: $count';
  }

  @override
  String ng_h1ad_mcp_plugin_badge(String plugin) {
    return 'Wtyczka: $plugin';
  }

  @override
  String get ng_h1ad_mcp_oauth_badge => 'OAuth';

  @override
  String get ng_h1ad_mcp_error_not_removed => 'Serwer nie został usunięty.';

  @override
  String get ng_h1ad_mcp_error_oauth_missing =>
      'Brama nie zwróciła procesu OAuth.';

  @override
  String get ng_h1ad_mcp_error_invalid_auth_url =>
      'Brama zwróciła nieprawidłowy adres URL autoryzacji.';

  @override
  String get ng_h1ad_mcp_error_filter_not_saved =>
      'Filtr narzędzi nie został zapisany.';

  @override
  String get ng_h1ad_ts_api_keys => 'Klucze API';

  @override
  String get ng_h1ad_ts_api_keys_note =>
      'Klucze można tylko zapisywać; nigdy nie są odczytywane z powrotem do aplikacji.';

  @override
  String get ng_h1ad_ts_key_set => 'Skonfigurowano';

  @override
  String get ng_h1ad_ts_key_not_set => 'Nie ustawiono';

  @override
  String get ng_h1ad_ts_key_hint_replace =>
      'Wpisz nową wartość, aby zastąpić obecną';

  @override
  String get ng_h1ad_ts_key_hint_enter => 'Wpisz klucz API';

  @override
  String get ng_h1ad_ts_save_keys => 'Zapisz klucze API';

  @override
  String get ng_h1ad_ts_keys_saved => 'Zapisano klucze API.';

  @override
  String get ng_h1ad_ts_model_section => 'Model';

  @override
  String get ng_h1ad_ts_model_label => 'Model generowania';

  @override
  String get ng_h1ad_ts_model_saved => 'Zaktualizowano model.';

  @override
  String get ng_h1ad_ts_error_enter_key => 'Wpisz co najmniej jeden klucz API.';

  @override
  String get ng_h1ad_ts_error_toggle_failed =>
      'Nie udało się zaktualizować zestawu narzędzi.';

  @override
  String get ng_h1ad_ts_error_keys_not_saved =>
      'Klucze API nie zostały zapisane.';

  @override
  String get ng_h1ad_ts_error_choose_model => 'Wybierz model.';

  @override
  String get ng_h1ad_ts_error_model_not_saved => 'Model nie został zapisany.';

  @override
  String get ng_h1ad_hub_check_updates => 'Sprawdź aktualizacje';

  @override
  String get ng_h1ad_hub_checking_updates => 'Sprawdzanie aktualizacji…';

  @override
  String ng_h1ad_hub_updates_available(int count) {
    return 'Dostępne aktualizacje umiejętności: $count';
  }

  @override
  String get ng_h1ad_hub_no_updates =>
      'Wszystkie umiejętności z centrum są aktualne.';

  @override
  String get ng_h1ad_hub_update_badge => 'Dostępna aktualizacja';

  @override
  String get ng_h1ad_hub_section_title => 'Centrum umiejętności';

  @override
  String get ng_h1ad_hub_tab_official => 'Oficjalny katalog';

  @override
  String get ng_h1ad_hub_tab_search => 'Przeszukaj centrum';

  @override
  String get ng_h1ad_hub_source_label => 'Źródło';

  @override
  String get ng_h1ad_hub_source_all => 'Wszystkie źródła';

  @override
  String ng_h1ad_hub_source_rate_limited(String label) {
    return '$label (limit zapytań)';
  }

  @override
  String get ng_h1ad_hub_search_label => 'Szukaj umiejętności';

  @override
  String get ng_h1ad_hub_search_button => 'Szukaj';

  @override
  String get ng_h1ad_hub_featured => 'Polecane';

  @override
  String get ng_h1ad_hub_no_results =>
      'Nie znaleziono pasujących umiejętności.';

  @override
  String get ng_h1ad_hub_empty_official =>
      'Nie znaleziono oficjalnych opcjonalnych umiejętności.';

  @override
  String ng_h1ad_hub_timed_out(String sources) {
    return 'Upłynął czas oczekiwania na niektóre źródła: $sources';
  }

  @override
  String get ng_h1ad_hub_preview => 'Podgląd';

  @override
  String get ng_h1ad_hub_preview_loading =>
      'Wczytywanie podglądu umiejętności…';

  @override
  String ng_h1ad_hub_preview_files(int count) {
    return 'Pliki ($count)';
  }

  @override
  String get ng_h1ad_hub_preview_empty_md =>
      'Ta umiejętność nie ma treści SKILL.md.';

  @override
  String get ng_h1ad_hub_installed => 'Zainstalowano';

  @override
  String ng_h1ad_hub_uninstall_title(String name) {
    return 'Odinstalować $name?';
  }

  @override
  String ng_h1ad_hub_uninstall_body(String name) {
    return 'Spowoduje to usunięcie umiejętności $name z tego profilu.';
  }

  @override
  String get ng_h1ad_hub_uninstall => 'Odinstaluj';

  @override
  String get ng_h1ad_hub_error_preview_missing =>
      'Nie zwrócono podglądu umiejętności.';

  @override
  String get ng_h1ad_mcp_edit_config => 'Edytuj konfigurację';

  @override
  String get ng_h1ad_mcp_config_title => 'Konfiguracja MCP';

  @override
  String get ng_h1ad_mcp_config_hint =>
      'Edytuje sekcję mcp_servers pliku config.yaml. Serwerami dostarczanymi przez wtyczki zarządza się osobno.';

  @override
  String get ng_h1ad_mcp_config_loading => 'Wczytywanie konfiguracji…';

  @override
  String get ng_h1ad_mcp_config_save => 'Zapisz';

  @override
  String get ng_h1ad_mcp_config_saving => 'Zapisywanie…';

  @override
  String get ng_h1ad_mcp_config_discard_title => 'Odrzucić niezapisane zmiany?';

  @override
  String get ng_h1ad_mcp_config_discard_body =>
      'Zmiany konfiguracji MCP nie zostały zapisane.';

  @override
  String get ng_h1ad_mcp_config_keep_editing => 'Kontynuuj edycję';

  @override
  String get ng_h1ad_mcp_config_discard => 'Odrzuć';

  @override
  String ng_h1ad_mcp_config_parse_error(int line, int column, String error) {
    return 'Nieprawidłowy JSON w wierszu $line, kolumnie $column: $error';
  }

  @override
  String get ng_h1ad_mcp_config_root_object =>
      'Konfiguracja musi być obiektem JSON.';

  @override
  String get ng_h1ad_mcp_config_wrap_server =>
      'Umieść wpis serwera pod mcpServers z nazwą serwera.';

  @override
  String get ng_h1ad_mcp_config_wrapper_object =>
      'mcpServers musi być obiektem JSON mapującym nazwy serwerów na konfiguracje.';

  @override
  String get ng_h1ad_mcp_config_entry_name_empty =>
      'Każdy serwer MCP musi mieć niepustą nazwę.';

  @override
  String ng_h1ad_mcp_config_entry_object(String name) {
    return 'Serwer „$name” musi być obiektem JSON.';
  }

  @override
  String ng_h1ad_mcp_config_redacted_notice(String fields) {
    return 'Niektóre dane uwierzytelniające zostały ukryte podczas wczytywania ($fields). Przed zapisaniem zastąp każdą ukrytą wartość prawdziwym sekretem lub odwołaniem do zmiennej środowiskowej.';
  }

  @override
  String ng_h1ad_mcp_config_redacted_refuse(String fields) {
    return 'Nie można zapisać ukrytych danych uwierzytelniających ($fields). Zastąp je prawdziwym sekretem lub odwołaniem do zmiennej środowiskowej.';
  }

  @override
  String get ng_h1ad_mcp_error_config_not_saved =>
      'Konfiguracja MCP nie została zapisana.';

  @override
  String get ng_h1ad_mcp_error_redacted_credentials =>
      'Nie można zapisać ukrytych danych uwierzytelniających. Zastąp je prawdziwym sekretem lub odwołaniem do zmiennej środowiskowej.';

  @override
  String get ng_h1ad_skill_new => 'Nowa umiejętność';

  @override
  String get ng_h1ad_skill_create_title => 'Nowa umiejętność';

  @override
  String get ng_h1ad_skill_create_hint =>
      'Tworzy lokalny plik SKILL.md dla tego profilu.';

  @override
  String get ng_h1ad_skill_name_label => 'Nazwa';

  @override
  String get ng_h1ad_skill_name_hint => 'moja-umiejetnosc';

  @override
  String get ng_h1ad_skill_category_label => 'Kategoria (opcjonalna)';

  @override
  String get ng_h1ad_skill_category_hint => 'devops';

  @override
  String get ng_h1ad_skill_description_label => 'Opis';

  @override
  String get ng_h1ad_skill_description_helper =>
      'Krótkie zdanie wyzwalające (domyślny limit indeksu: 60 znaków, maksymalnie 1024 znaki).';

  @override
  String get ng_h1ad_skill_body_label => 'Instrukcje (treść SKILL.md)';

  @override
  String get ng_h1ad_skill_create_button => 'Utwórz umiejętność';

  @override
  String get ng_h1ad_skill_creating => 'Tworzenie…';

  @override
  String get ng_h1ad_skill_discard_title => 'Odrzucić nową umiejętność?';

  @override
  String get ng_h1ad_skill_discard_body =>
      'Szkic umiejętności nie został utworzony.';

  @override
  String get ng_h1ad_skill_err_name_required =>
      'Nazwa umiejętności jest wymagana.';

  @override
  String ng_h1ad_skill_err_name_too_long(int max) {
    return 'Nazwa umiejętności może mieć najwyżej $max znaków.';
  }

  @override
  String get ng_h1ad_skill_err_name_invalid =>
      'Użyj małych liter, cyfr, łączników, kropek i podkreśleń, zaczynając od litery lub cyfry.';

  @override
  String ng_h1ad_skill_err_category_too_long(int max) {
    return 'Kategoria może mieć najwyżej $max znaków.';
  }

  @override
  String get ng_h1ad_skill_err_category_invalid =>
      'Kategoria musi być pojedynczą nazwą złożoną z małych liter, cyfr, łączników, kropek i podkreśleń.';

  @override
  String get ng_h1ad_skill_err_description_required => 'Opis jest wymagany.';

  @override
  String ng_h1ad_skill_err_description_too_long(int max) {
    return 'Opis może mieć najwyżej $max znaków.';
  }

  @override
  String get ng_h1ad_skill_err_body_required =>
      'Instrukcje umiejętności są wymagane.';

  @override
  String ng_h1ad_skill_err_content_too_long(int max) {
    return 'Treść SKILL.md przekracza $max znaków.';
  }

  @override
  String get ng_h1ad_skill_error_not_created =>
      'Umiejętność nie została utworzona.';

  @override
  String ng_h1cr_remove_reference(String label) {
    return 'Usuń $label';
  }

  @override
  String get ng_h1cr_mention_session_meta => 'Połącz wcześniejszy czat';

  @override
  String get ng_h1cr_no_matching_sessions => 'Brak pasujących czatów';

  @override
  String get ng_h1cr_untitled_chat => 'Czat bez tytułu';

  @override
  String get ng_h1cr_add_to_chat => 'Dodaj do czatu';

  @override
  String get ng_h1ev_restoring_history => 'Przywracanie historii czatu…';

  @override
  String get ng_h1ev_restore_history_failed =>
      'Nie udało się przywrócić historii czatu.';

  @override
  String get ng_h1vs_streaming_dictation_live => 'Transkrypcja na żywo';

  @override
  String get ng_h1vs_streaming_tts_speaking => 'Mówienie na żywo';

  @override
  String get ng_h1vs_stop_speaking => 'Zatrzymaj mowę';

  @override
  String get ng_h1ba_annotate_button => 'Dodaj adnotacje';

  @override
  String get ng_h1ba_annotate_stop => 'Zatrzymaj dodawanie adnotacji';

  @override
  String get ng_h1ba_annotate_banner_hint =>
      'Dotknij elementu lub przeciągnij ramkę, aby go przypiąć';

  @override
  String ng_h1ba_annotate_add_to_chat(int count) {
    return 'Dodaj do czatu ($count)';
  }

  @override
  String ng_h1ba_annotate_pin_area(int width, int height) {
    return 'Obszar ($width×$height)';
  }

  @override
  String ng_h1ba_annotate_remove_pin(int number) {
    return 'Usuń przypięcie $number';
  }

  @override
  String ng_h1ba_annotate_pin_dialog_title(int number) {
    return 'Przypięcie $number';
  }

  @override
  String get ng_h1ba_annotate_note_hint => 'Dodaj komentarz dla Hermes…';

  @override
  String get ng_h1ba_annotate_save_note => 'Zapisz';

  @override
  String ng_h1ba_annotate_cap_reached(int max) {
    return 'Osiągnięto limit przypięć ($max)';
  }

  @override
  String get ng_h1ba_annotate_no_screenshot_platform =>
      'Brak zrzutu ekranu na tej platformie';

  @override
  String get ng_h1ba_annotate_no_screenshot_secret =>
      'Pominięto zrzut ekranu (pole z danymi poufnymi)';

  @override
  String get ng_h1ba_annotate_no_screenshot_failed =>
      'Zrzut ekranu niedostępny';

  @override
  String get ng_h1ba_annotate_added_to_chat => 'Dodano do szkicu czatu';

  @override
  String get ng_h1ba_annotate_failed =>
      'Nie udało się uruchomić trybu adnotacji';

  @override
  String get ng_h1ba_annotate_done => 'Gotowe';

  @override
  String get ng_h1ba_annotate_no_screenshot_zoom =>
      'Pominięto zrzut ekranu (niezgodne powiększenie strony lub obszar widoku)';

  @override
  String get ng_h1mg_wa_setup_title => 'Połącz WhatsApp kodem QR';

  @override
  String get ng_h1mg_wa_setup_subtitle =>
      'Sparuj WhatsApp kodem QR w tym profilu';

  @override
  String get ng_h1mg_wa_mode_label => 'Tryb WhatsApp';

  @override
  String get ng_h1mg_wa_mode_bot => 'Dedykowany bot';

  @override
  String get ng_h1mg_wa_mode_self_chat => 'Czat z samym sobą';

  @override
  String get ng_h1mg_wa_allowed_users_label =>
      'Dozwolone numery telefonów (opcjonalnie, rozdzielone przecinkami)';

  @override
  String get ng_h1mg_wa_reset_session => 'Zastąp istniejącą sesję WhatsApp';

  @override
  String get ng_h1mg_wa_start => 'Rozpocznij parowanie kodem QR';

  @override
  String get ng_h1mg_wa_cancel => 'Anuluj parowanie';

  @override
  String get ng_h1mg_wa_starting => 'Rozpoczynanie parowania WhatsApp…';

  @override
  String get ng_h1mg_wa_installing => 'Instalowanie mostu WhatsApp…';

  @override
  String get ng_h1mg_wa_scan_hint =>
      'Otwórz WhatsApp na telefonie, wybierz Połączone urządzenia i zeskanuj ten kod.';

  @override
  String get ng_h1mg_wa_qr_semantics => 'Kod QR parowania WhatsApp';

  @override
  String get ng_h1mg_wa_connected => 'Połączono WhatsApp';

  @override
  String ng_h1mg_wa_linked_account(String account) {
    return 'Połączone konto: $account';
  }

  @override
  String get ng_h1mg_wa_apply => 'Zapisz i włącz WhatsApp';

  @override
  String get ng_h1mg_wa_expired =>
      'Ten kod QR WhatsApp wygasł. Rozpocznij nowe parowanie, aby spróbować ponownie.';

  @override
  String get ng_h1mg_wa_start_again => 'Rozpocznij ponownie';

  @override
  String get ng_h1mg_wa_busy =>
      'Trwa inna konfiguracja WhatsApp lub WhatsApp jest obecnie używany.';

  @override
  String get ng_h1mg_wa_not_ready =>
      'WhatsApp nadal kończy parowanie. Poczekaj chwilę i spróbuj zapisać ponownie.';

  @override
  String get ng_h1mg_wa_failed =>
      'Parowanie WhatsApp nie powiodło się. Rozpocznij nowe parowanie, aby spróbować ponownie.';

  @override
  String get ng_h1mg_wa_saved_restarting =>
      'Zapisano i włączono WhatsApp. Zażądano ponownego uruchomienia bramy.';

  @override
  String get ng_h1mg_wa_saved_restart_required =>
      'Zapisano i włączono WhatsApp. Nadal wymagane jest ponowne uruchomienie bramy.';

  @override
  String get ng_h1mg_wa_cancelled => 'Anulowano parowanie WhatsApp.';

  @override
  String get ng_h1mg_wa_poll_retrying =>
      'Nadal trwa oczekiwanie na WhatsApp. Ponawianie…';

  @override
  String get ng_h1mg_wa_close => 'Zamknij';

  @override
  String get ng_h1mg_room_members_range_note =>
      'Pokoje mieszczą od 2 do 6 członków.';

  @override
  String get ng_h1mg_room_members_max_reached =>
      'Wybrano maksymalną liczbę 6 członków.';

  @override
  String get ng_h1mg_room_pending_actions_title =>
      'Oczekujące działania pokoju';

  @override
  String ng_h1mg_room_approval_prompt(String name) {
    return '$name wymaga zatwierdzenia';
  }

  @override
  String get ng_h1mg_room_approval_action_label => 'Działanie';

  @override
  String get ng_h1mg_room_approval_command_label => 'Polecenie';

  @override
  String get ng_h1mg_room_approval_details_missing =>
      'Szczegóły zatwierdzenia są niekompletne. Odśwież przed udzieleniem zgody.';

  @override
  String get ng_h1mg_room_approval_allow_once => 'Zezwól raz';

  @override
  String get ng_h1mg_room_approval_deny => 'Odmów';

  @override
  String get ng_h1mg_room_approval_blocks_send =>
      'Rozstrzygnij oczekujące zatwierdzenie przed wysłaniem nowej wiadomości.';

  @override
  String ng_h1mg_room_retry_prompt(String name) {
    return '$name wymaga potwierdzenia ponownej próby';
  }

  @override
  String get ng_h1mg_room_retry_action => 'Spróbuj ponownie';

  @override
  String ng_h1mg_room_discard_prompt(String name) {
    return '$name ma turę o niepewnym stanie';
  }

  @override
  String get ng_h1mg_room_discard_action => 'Odrzuć';

  @override
  String get ng_h1mg_room_discard_confirm_title =>
      'Odrzucić turę o niepewnym stanie?';

  @override
  String ng_h1mg_room_discard_confirm_body(String name) {
    return 'Tura agenta $name mogła już się rozpocząć. Odrzucenie usuwa ją z tego pokoju.';
  }

  @override
  String ng_h1mg_room_continue_paused(int count) {
    return 'Wstrzymano po $count wiadomościach';
  }

  @override
  String get ng_h1mg_room_continue_action => 'Kontynuuj';

  @override
  String get ng_h1mg_room_continued_notice => 'Wznowiono dyskusję';

  @override
  String get ng_h1mg_room_attach_file => 'Załącz plik';

  @override
  String get ng_h1mg_room_uploading_attachment => 'Przesyłanie załącznika…';

  @override
  String get ng_h1mg_room_attachment_too_large =>
      'Załącznik przekracza limit 15 MB.';

  @override
  String get ng_h1mg_room_attachment_limit_reached =>
      'Maksymalnie 8 załączników na wiadomość.';

  @override
  String get ng_h1mg_room_attachment_upload_failed =>
      'Nie udało się przesłać załącznika.';

  @override
  String ng_h1mg_room_attachment_download(String name) {
    return 'Pobierz $name';
  }

  @override
  String ng_h1mg_room_attachment_saved(String name) {
    return 'Zapisano $name.';
  }

  @override
  String get ng_h1mg_room_attachment_download_failed =>
      'Nie udało się pobrać załącznika.';

  @override
  String ng_h1mg_room_remove_attachment(String name) {
    return 'Usuń $name';
  }

  @override
  String ng_h1mg_room_action_failed(String detail) {
    return 'Działanie pokoju nie powiodło się: $detail';
  }

  @override
  String get ng_h1mg_room_disbanded_notice =>
      'Ten pokój został rozwiązany i jest tylko do odczytu.';

  @override
  String get ng_h1mg_channel_test_action => 'Sprawdź połączenie';

  @override
  String get ng_h1mg_channel_testing => 'Sprawdzanie…';

  @override
  String get ng_h1mg_channel_test_unsupported =>
      'Ta brama nie obsługuje testu połączenia.';

  @override
  String get ng_h1mg_channel_test_failed =>
      'Nie udało się sprawdzić połączenia.';

  @override
  String get ng_h1mg_channel_relay_managed_badge => 'Przekaźnik wspólnego bota';

  @override
  String get ng_h1mg_catalog_section_title =>
      'Dostępne platformy komunikacyjne';

  @override
  String get ng_h1mg_catalog_badge_official => 'Oficjalna';

  @override
  String get ng_h1mg_catalog_badge_verified => 'Zweryfikowana';

  @override
  String get ng_h1mg_catalog_disclosure_label => 'Uwaga';

  @override
  String get ng_h1mg_catalog_install_action => 'Zainstaluj';

  @override
  String get ng_h1mg_catalog_installing => 'Instalowanie…';

  @override
  String ng_h1mg_catalog_install_confirm_title(String title) {
    return 'Zainstalować $title?';
  }

  @override
  String ng_h1mg_catalog_install_confirm_body(String title, String scope) {
    return 'Zainstalować i włączyć wtyczkę komunikacyjną $title w $scope?';
  }

  @override
  String ng_h1mg_catalog_blocked_command(String command) {
    return 'Zainstaluj z terminala: $command';
  }

  @override
  String ng_h1mg_catalog_installed_success(String title) {
    return 'Zainstalowano i włączono $title.';
  }

  @override
  String ng_h1mg_catalog_install_failed(String title) {
    return 'Nie udało się zainstalować $title.';
  }

  @override
  String get ng_h1mg_relay_section_title => 'Przekaźnik wiadomości';

  @override
  String get ng_h1mg_relay_section_subtitle =>
      'Połącz konta czatu ze wspólnym botem tej bramy.';

  @override
  String get ng_h1mg_relay_not_ready =>
      'Przekaźnik wiadomości nie jest jeszcze gotowy. Upewnij się, że brama działa, i spróbuj ponownie.';

  @override
  String get ng_h1mg_relay_not_configured =>
      'W tej instancji nie ma aktywnych platform przekaźnika wspólnego bota.';

  @override
  String get ng_h1mg_relay_portal_managed =>
      'Konta tego agenta są łączone przez Nous Portal.';

  @override
  String get ng_h1mg_relay_open_portal => 'Otwórz Portal';

  @override
  String get ng_h1mg_relay_linked_accounts => 'Połączone konta';

  @override
  String get ng_h1mg_relay_no_linked_accounts =>
      'Nie połączono jeszcze żadnych kont.';

  @override
  String ng_h1mg_relay_link_action(String platform) {
    return 'Połącz $platform';
  }

  @override
  String ng_h1mg_relay_link_another(String platform) {
    return 'Połącz kolejne konto $platform';
  }

  @override
  String get ng_h1mg_relay_send_command_hint =>
      'Wyślij to jednorazowe polecenie do wspólnego bota:';

  @override
  String get ng_h1mg_relay_copy_command => 'Kopiuj polecenie';

  @override
  String get ng_h1mg_relay_copied => 'Skopiowano polecenie.';

  @override
  String get ng_h1mg_relay_open_bot => 'Otwórz wspólnego bota';

  @override
  String ng_h1mg_relay_qr_semantics(String platform) {
    return 'Kod QR otwierający wspólnego bota dla $platform';
  }

  @override
  String get ng_h1mg_relay_waiting =>
      'Oczekiwanie na potwierdzenie połączenia…';

  @override
  String ng_h1mg_relay_linked_success(String platform) {
    return 'Połączono konto $platform.';
  }

  @override
  String get ng_h1mg_relay_link_expired =>
      'Kod połączenia wygasł. Rozpocznij ponownie, aby uzyskać nowy kod.';

  @override
  String get ng_h1mg_relay_link_refused =>
      'Żądanie połączenia zostało odrzucone.';

  @override
  String ng_h1mg_relay_link_no_new_account(String platform) {
    return 'Nie połączono nowego konta $platform.';
  }

  @override
  String get ng_h1mg_relay_cancel_link => 'Anuluj łączenie';

  @override
  String get ng_h1mg_relay_unlink_action => 'Odłącz';

  @override
  String get ng_h1mg_relay_unlink_confirm_title => 'Odłączyć konto?';

  @override
  String ng_h1mg_relay_unlink_confirm_body(String account, String platform) {
    return 'Usunąć $account z $platform? Utraci dostęp do tego agenta do czasu ponownego połączenia.';
  }

  @override
  String get ng_h1mg_relay_unlinked_success => 'Odłączono konto.';

  @override
  String get ng_h1mg_relay_open_url_failed =>
      'Nie udało się otworzyć odnośnika w przeglądarce.';

  @override
  String get ng_h1mg_relay_request_failed =>
      'Nie udało się wykonać działania przekaźnika.';

  @override
  String get ng_h1cp_cloud_machines_title => 'Maszyny w chmurze';

  @override
  String get ng_h1cp_cloud_refresh => 'Odśwież';

  @override
  String get ng_h1cp_cloud_no_accounts =>
      'Zaloguj Hermes do Nous Portal, aby zobaczyć tutaj swoje maszyny w chmurze.';

  @override
  String get ng_h1cp_cloud_no_machines =>
      'Ten zespół nie ma jeszcze maszyn w chmurze.';

  @override
  String get ng_h1cp_cloud_scope_required =>
      'To logowanie nastąpiło przed uzyskaniem dostępu do Hermes Cloud. Zaloguj się ponownie do Nous, aby zarządzać maszynami w chmurze.';

  @override
  String get ng_h1cp_cloud_list_stale =>
      'Nie udało się odświeżyć listy maszyn. Wyświetlana jest ostatnia lista z pamięci podręcznej.';

  @override
  String get ng_h1cp_cloud_load_failed =>
      'Nie udało się wczytać maszyn Hermes Cloud.';

  @override
  String get ng_h1cp_cloud_status_running => 'Uruchomiona';

  @override
  String get ng_h1cp_cloud_status_sleeping => 'Uśpiona';

  @override
  String get ng_h1cp_cloud_status_starting => 'Uruchamianie';

  @override
  String get ng_h1cp_cloud_status_stopped => 'Zatrzymana';

  @override
  String get ng_h1cp_cloud_status_error => 'Błąd';

  @override
  String get ng_h1cp_cloud_health_degraded => 'Ograniczona sprawność';

  @override
  String get ng_h1cp_cloud_health_unhealthy => 'Niesprawna';

  @override
  String get ng_h1cp_cloud_this_device => 'To urządzenie';

  @override
  String get ng_h1cp_cloud_this_device_desc =>
      'Brama, z którą obecnie masz połączenie.';

  @override
  String get ng_h1cp_cloud_missing => 'Już nie należy do tego zespołu';

  @override
  String get ng_h1cp_cloud_disconnected => 'Rozłączono';

  @override
  String get ng_h1cp_cloud_connect => 'Połącz';

  @override
  String get ng_h1cp_cloud_start => 'Uruchom';

  @override
  String get ng_h1cp_cloud_reconnect => 'Połącz ponownie';

  @override
  String get ng_h1cp_cloud_start_confirm_title =>
      'Uruchomić maszynę w chmurze?';

  @override
  String ng_h1cp_cloud_start_confirm_body(String name) {
    return 'Uruchomienie $name wybudza ją w Hermes Cloud i zużywa środki Nous Cloud podczas jej działania.';
  }

  @override
  String ng_h1cp_cloud_start_min_balance(String amount) {
    return 'Minimalne wymagane saldo podane przez serwer: $amount.';
  }

  @override
  String ng_h1cp_cloud_started(String name) {
    return '$name działa.';
  }

  @override
  String ng_h1cp_cloud_starting_notice(String name) {
    return '$name uruchamia się. Odśwież za chwilę, aby się połączyć po osiągnięciu gotowości.';
  }

  @override
  String ng_h1cp_cloud_connected(String name) {
    return 'Zapisano i autoryzowano $name.';
  }

  @override
  String ng_h1cp_cloud_reconnected(String name) {
    return 'Ponownie połączono z $name.';
  }

  @override
  String get ng_h1cp_cloud_err_insufficient_balance =>
      'Saldo jest zbyt niskie, aby uruchomić tę maszynę. Doładuj środki w Nous Portal i spróbuj ponownie.';

  @override
  String ng_h1cp_cloud_err_insufficient_balance_min(String amount) {
    return 'Uruchomienie tej maszyny wymaga salda co najmniej $amount. Doładuj środki w Nous Portal i spróbuj ponownie.';
  }

  @override
  String get ng_h1cp_cloud_err_rate_limited =>
      'Zbyt wiele żądań do Hermes Cloud. Poczekaj chwilę i spróbuj ponownie.';

  @override
  String ng_h1cp_cloud_err_rate_limited_wait(int seconds) {
    return 'Hermes Cloud ogranicza liczbę żądań. Spróbuj ponownie za $seconds s.';
  }

  @override
  String get ng_h1cp_cloud_err_signin_required =>
      'Logowanie do Nous Portal wygasło. Zaloguj się ponownie na bramie.';

  @override
  String get ng_h1cp_cloud_err_forbidden =>
      'Twoje konto nie ma uprawnień do wykonania tego działania na tej maszynie.';

  @override
  String get ng_h1cp_cloud_err_not_ready =>
      'Ta maszyna nie jest jeszcze gotowa. Odśwież listę i spróbuj ponownie.';

  @override
  String get ng_h1cp_cloud_err_not_found =>
      'Ta maszyna nie należy już do tego zespołu. Odśwież listę.';

  @override
  String get ng_h1cp_cloud_err_busy =>
      'Na tej maszynie trwa inna zmiana. Spróbuj ponownie za chwilę.';

  @override
  String get ng_h1cp_cloud_err_unreachable =>
      'Nie udało się połączyć z Nous Portal. Sprawdź połączenie z bramą i spróbuj ponownie.';

  @override
  String get ng_h1cp_billing_usage_title => 'Użycie';

  @override
  String get ng_h1cp_billing_usage_plan => 'Plan';

  @override
  String get ng_h1cp_billing_usage_topup => 'Doładowanie';

  @override
  String ng_h1cp_billing_usage_bar_summary(
    String remaining,
    String total,
    String spent,
  ) {
    return 'Pozostało $remaining z $total (wydano $spent)';
  }

  @override
  String ng_h1cp_billing_usage_pct_used(int pct) {
    return 'Wykorzystano $pct%';
  }

  @override
  String ng_h1cp_billing_usage_total_spendable(String amount) {
    return 'Łączne dostępne środki: $amount';
  }

  @override
  String ng_h1cp_billing_usage_renews(String when) {
    return 'Odnowienie: $when';
  }

  @override
  String get ng_h1cp_billing_usage_load => 'Sprawdź użycie';

  @override
  String get ng_h1cp_billing_usage_refresh => 'Odśwież użycie';

  @override
  String get ng_h1cp_billing_step_up_title => 'Zatwierdź zdalne wydatki';

  @override
  String get ng_h1cp_billing_step_up_needed =>
      'To działanie wymaga zatwierdzenia rozliczeń w Nous Portal przed wykonaniem.';

  @override
  String get ng_h1cp_billing_step_up_start => 'Zatwierdź w przeglądarce';

  @override
  String get ng_h1cp_billing_step_up_waiting =>
      'Oczekiwanie na kod weryfikacyjny z bramy…';

  @override
  String ng_h1cp_billing_step_up_enter_code(String code) {
    return 'Otwórz Nous Portal i wpisz kod $code, aby zatwierdzić dostęp do rozliczeń.';
  }

  @override
  String get ng_h1cp_billing_step_up_open => 'Otwórz stronę zatwierdzania';

  @override
  String get ng_h1cp_billing_step_up_copy_code => 'Kopiuj kod';

  @override
  String get ng_h1cp_billing_step_up_code_copied =>
      'Skopiowano kod weryfikacyjny.';

  @override
  String get ng_h1cp_billing_step_up_cancel => 'Anuluj zatwierdzanie';

  @override
  String get ng_h1cp_billing_step_up_granted =>
      'Zatwierdzono zdalne wydatki. Możesz teraz ponowić zmianę.';

  @override
  String get ng_h1cp_billing_step_up_denied =>
      'Nie udzielono zgody na zdalne wydatki. Upewnij się, że jesteś administratorem, i zezwól na zdalne wydatki w Nous Portal.';

  @override
  String get ng_h1cp_billing_step_up_expired =>
      'Kod zatwierdzenia wygasł przed potwierdzeniem. Rozpocznij zatwierdzanie ponownie.';

  @override
  String get ng_h1cp_billing_step_up_cancelled =>
      'Anulowano zatwierdzanie zdalnych wydatków.';

  @override
  String get ng_h1cp_billing_step_up_unsupported =>
      'Ta brama nie obsługuje zatwierdzania rozliczeń w aplikacji. Zarządzaj rozliczeniami w Nous Portal.';

  @override
  String get ng_h1cp_billing_upgrade_ready =>
      'Ta zmiana natychmiast obciąży Twoją kartę. Sprawdź kwotę przed potwierdzeniem.';

  @override
  String get ng_h1cp_billing_upgrade_action => 'Zmień plan na wyższy teraz';

  @override
  String get ng_h1cp_billing_upgrade_confirm_title =>
      'Potwierdź zmianę planu na wyższy';

  @override
  String ng_h1cp_billing_upgrade_confirm_amount(
    String plan,
    String price,
    String amount,
  ) {
    return 'Zmienić plan na $plan ($price/miesiąc) i obciążyć teraz zapisaną kartę kwotą $amount?';
  }

  @override
  String ng_h1cp_billing_upgrade_confirm_prorated(String plan, String price) {
    return 'Zmienić plan na $plan ($price/miesiąc) i obciążyć teraz zapisaną kartę proporcjonalną kwotą?';
  }

  @override
  String ng_h1cp_billing_upgrade_confirm_amount_no_price(
    String plan,
    String amount,
  ) {
    return 'Zmienić plan na $plan i obciążyć teraz zapisaną kartę kwotą $amount?';
  }

  @override
  String ng_h1cp_billing_upgrade_confirm_prorated_no_price(String plan) {
    return 'Zmienić plan na $plan i obciążyć teraz zapisaną kartę proporcjonalną kwotą?';
  }

  @override
  String ng_h1cp_billing_upgrade_credits_delta(String delta) {
    return 'Zmiana miesięcznych środków: $delta';
  }

  @override
  String ng_h1cp_billing_upgrade_done(String plan) {
    return 'Zmieniono plan na $plan.';
  }

  @override
  String ng_h1cp_billing_upgrade_already(String plan) {
    return 'Plan $plan jest już aktywny.';
  }

  @override
  String get ng_h1cp_billing_upgrade_requires_action =>
      'Dokończenie zmiany planu wymaga dodatkowego potwierdzenia płatności w przeglądarce.';

  @override
  String get ng_h1cp_billing_upgrade_open_recovery =>
      'Dokończ potwierdzenie w przeglądarce';

  @override
  String get ng_h1cp_billing_upgrade_payment_failed =>
      'Płatność za zmianę planu nie powiodła się. Zaktualizuj metodę płatności w Nous Portal i spróbuj ponownie.';

  @override
  String get ng_h1cp_billing_upgrade_unknown =>
      'Nie udało się potwierdzić stanu zmiany planu. Odśwież stan przed ponowną próbą, aby uniknąć podwójnego obciążenia.';

  @override
  String get ng_h1cp_billing_upgrade_retry => 'Ponów tę samą zmianę planu';

  @override
  String get ng_h1cp_billing_upgrade_retry_body =>
      'Ponowić to samo żądanie zmiany planu z tym samym kluczem idempotencji? Nie rozpocznie to drugiej zmiany planu.';

  @override
  String get ng_h1cp_billing_upgrade_unsupported =>
      'Ta brama nie obsługuje zmiany planu na wyższy w aplikacji. Zmień plan w Nous Portal.';

  @override
  String ng_h1cp_billing_pending_cancel(String plan, String when) {
    return 'Twój plan $plan zostanie anulowany $when.';
  }

  @override
  String ng_h1cp_billing_pending_downgrade(String plan, String when) {
    return 'Zmiana planu na $plan jest zaplanowana na $when.';
  }

  @override
  String get ng_h1cp_billing_resume_action => 'Wznów subskrypcję';

  @override
  String get ng_h1cp_billing_keep_plan_action => 'Zachowaj obecny plan';

  @override
  String get ng_h1cp_billing_resume_confirm_title => 'Wznowić subskrypcję?';

  @override
  String ng_h1cp_billing_resume_confirm_price(String plan, String price) {
    return 'Anulować zaplanowaną zmianę i zachować automatyczne odnawianie planu $plan ($price/miesiąc)?';
  }

  @override
  String ng_h1cp_billing_resume_confirm(String plan) {
    return 'Anulować zaplanowaną zmianę i zachować automatyczne odnawianie planu $plan?';
  }

  @override
  String get ng_h1cp_billing_resume_done =>
      'Wznowiono subskrypcję. Twój obecny plan pozostaje aktywny.';

  @override
  String get ng_h1cp_billing_auth_expired =>
      'Sesja rozliczeń Nous Portal wygasła lub została unieważniona. Połącz się ponownie w Nous Portal i odśwież.';

  @override
  String get ng_h1cp_billing_open_portal => 'Otwórz Nous Portal';

  @override
  String get ng_h1cp_billing_recheck_status => 'Odśwież stan';

  @override
  String get ng_h1xm_peer_bots_section => 'Boty na innych bramach';

  @override
  String get ng_h1xm_peer_bots_hint =>
      'Wybierz zapisaną bramę, aby odkryć zdalne boty dla tego pokoju. Aktywne połączenie czatu nie zostanie zmienione.';

  @override
  String get ng_h1xm_peer_gateway_label => 'Zdalna brama';

  @override
  String get ng_h1xm_peer_discover_action => 'Odkryj zdalne boty';

  @override
  String get ng_h1xm_peer_discovering =>
      'Sprawdzanie możliwości zdalnej bramy…';

  @override
  String ng_h1xm_peer_discover_failed(String gateway, String reason) {
    return 'Nie udało się sprawdzić $gateway: $reason';
  }

  @override
  String ng_h1xm_peer_no_bots(String gateway) {
    return 'Nie znaleziono botów na $gateway.';
  }

  @override
  String get ng_h1xm_peer_ready_badge => 'Gotowe';

  @override
  String ng_h1xm_peer_setup_needed(String gateway, String reason) {
    return '$gateway nie może jeszcze udostępnić tego bota: $reason';
  }

  @override
  String get ng_h1xm_peer_setup_api_server =>
      'Włącz tam serwer API (gateway.platforms.api_server) i uruchom ponownie Hermes.';

  @override
  String get ng_h1xm_peer_setup_run_storage =>
      'Upewnij się, że Hermes może zapisywać trwałe rekordy uruchomień na tamtym komputerze, i uruchom go ponownie.';

  @override
  String get ng_h1xm_peer_setup_room_key =>
      'Upewnij się, że Hermes może utworzyć klucz uprawnień RoomLink na tamtym komputerze.';

  @override
  String get ng_h1xm_peer_setup_approvals =>
      'Włącz ręczne lub inteligentne zatwierdzanie poleceń (approvals.mode) na tamtym komputerze.';

  @override
  String get ng_h1xm_peer_setup_address =>
      'Ustaw dostępny adres HTTPS lub pętli zwrotnej gateway.room_link_url na tamtym komputerze.';

  @override
  String get ng_h1xm_peer_setup_background =>
      'Uruchom tam stałą bramę (hermes gateway run lub usługę).';

  @override
  String get ng_h1xm_peer_setup_update =>
      'Zaktualizuj Hermes na tamtym komputerze i sprawdź ponownie.';

  @override
  String get ng_h1xm_peer_setup_generic =>
      'Zaktualizuj tam Hermes, włącz serwer API z gateway.room_link_url i pozostaw zatwierdzanie włączone.';

  @override
  String get ng_h1xm_peer_grant_confirm_title =>
      'Zatwierdzić uprawnienia pokoju między maszynami?';

  @override
  String ng_h1xm_peer_grant_confirm_body(String home, String targets) {
    return 'Utworzyć uprawnienia RoomLink ograniczone do pokoju na wybranych zdalnych bramach i zarejestrować je na $home: $targets';
  }

  @override
  String get ng_h1xm_peer_grant_confirm_action => 'Zatwierdź i dołącz';

  @override
  String ng_h1xm_peer_created_unjoined(String names) {
    return 'Utworzono pokój, ale $names nie zakończyli jeszcze dołączania. Użyj opcji Dołącz ponownie w pokoju.';
  }

  @override
  String ng_h1xm_room_authority_line(String gateway, String epoch) {
    return 'Właściciel: $gateway · epoka $epoch';
  }

  @override
  String get ng_h1xm_peer_badge_ready => 'połączono';

  @override
  String get ng_h1xm_peer_badge_missing => 'nie dołączono';

  @override
  String get ng_h1xm_peer_badge_reauth => 'dostęp wygasł';

  @override
  String get ng_h1xm_peer_badge_offline => 'offline';

  @override
  String get ng_h1xm_peer_join_section => 'Członkowie z innych maszyn';

  @override
  String ng_h1xm_peer_status_missing(String name) {
    return '$name nie dołączył jeszcze do tego pokoju.';
  }

  @override
  String ng_h1xm_peer_status_reauth(String name) {
    return 'Dostęp agenta $name wygasł. Wybierz jego bramę i potwierdź, aby wydać nowe uprawnienia pokoju.';
  }

  @override
  String ng_h1xm_peer_status_offline(String name) {
    return 'Nie można połączyć się z bramą agenta $name. Następna wiadomość ponowi próbę; możesz też dołączyć go ponownie.';
  }

  @override
  String get ng_h1xm_peer_rejoin_action => 'Dołącz ponownie zdalnego członka';

  @override
  String ng_h1xm_peer_rejoin_select_gateway(String name) {
    return 'Wybierz zapisaną bramę dla $name';
  }

  @override
  String get ng_h1xm_peer_rejoin_no_saved =>
      'Najpierw dodaj bramę tego członka i zaloguj się do niej, a następnie spróbuj ponownie.';

  @override
  String ng_h1xm_peer_rejoin_failed(String name, String reason) {
    return 'Nie udało się dołączyć $name: $reason';
  }

  @override
  String ng_h1xm_peer_rejoin_success(String name) {
    return '$name dołączył do pokoju.';
  }

  @override
  String ng_h1xm_peer_start_without_action(String name) {
    return 'Rozpocznij nowy pokój bez $name';
  }

  @override
  String ng_h1xm_peer_start_without_confirm_title(String name) {
    return 'Rozpocząć nowy pokój bez $name?';
  }

  @override
  String get ng_h1xm_peer_start_without_confirm_body =>
      'Tworzy nowy pokój z pozostałymi członkami. Pierwotny pokój jest rozwiązywany dopiero wtedy, gdy wszyscy pozostali zdalni członkowie dołączą i potwierdzą zatrzymanie oraz unieważnienie uprawnień. Wcześniejsze wiadomości nie są kopiowane.';

  @override
  String get ng_h1xm_peer_start_without_confirm_button =>
      'Rozpocznij nowy pokój';

  @override
  String get ng_h1xm_peer_start_without_kept =>
      'Utworzono nowy pokój, ale zachowano pierwotny, ponieważ niektórzy członkowie nie zakończyli migracji.';

  @override
  String get ng_h1xm_room_authority_lost => 'Zmieniono właściciela pokoju';

  @override
  String get ng_h1xm_room_authority_claimed => 'Przejęto własność pokoju';

  @override
  String get ng_h1xm_bots_relay_action => 'Między bramami i dostarczenia';

  @override
  String get ng_h1xm_relay_sheet_title => 'Między bramami i dostarczenia';

  @override
  String get ng_h1xm_waits_title => 'Oczekiwanie na członków zespołu';

  @override
  String get ng_h1xm_waits_empty =>
      'Brak nierozstrzygniętych dostarczeń do członków zespołu.';

  @override
  String get ng_h1xm_waits_queued => 'W kolejce';

  @override
  String get ng_h1xm_waits_claimed => 'Podjęto';

  @override
  String get ng_h1xm_waits_working => 'W trakcie pracy';

  @override
  String get ng_h1xm_waits_approval => 'Czeka na Ciebie — zatwierdź lub odmów';

  @override
  String get ng_h1xm_waits_clarify => 'Czeka na Ciebie — odpowiedz na pytanie';

  @override
  String ng_h1xm_waits_failed(String reason) {
    return 'Niepowodzenie: $reason';
  }

  @override
  String get ng_h1xm_waits_unknown_outcome => 'Wynik nieznany';

  @override
  String get ng_h1xm_waits_never_resent =>
      'Nic tutaj nie jest ponownie wysyłane automatycznie. Nieznany wynik oznacza, że członek zespołu mógł już wykonać działanie — otwórz jego czat przed ponowną prośbą.';

  @override
  String get ng_h1xm_waits_stale =>
      'Nie udało się odświeżyć — wyświetlany jest ostatni znany stan.';

  @override
  String get ng_h1xm_waits_open => 'Otwórz';

  @override
  String get ng_h1xm_waits_dismiss => 'Zamknij';

  @override
  String get ng_h1xm_waits_unsupported =>
      'Ta brama nie udostępnia stanu dostarczeń do członków zespołu.';

  @override
  String get ng_h1xm_dm_section => 'Prywatna wiadomość do bota między bramami';

  @override
  String get ng_h1xm_dm_target_bot => 'Bot docelowy';

  @override
  String get ng_h1xm_dm_message_label => 'Wiadomość';

  @override
  String ng_h1xm_dm_message_hint(String sender) {
    return 'Wyślij prywatną wiadomość od @$sender do bota na wybranej zdalnej bramie';
  }

  @override
  String get ng_h1xm_dm_send_action => 'Wyślij wiadomość między bramami';

  @override
  String get ng_h1xm_dm_confirm_title =>
      'Wysłać prywatną wiadomość do bota między bramami?';

  @override
  String ng_h1xm_dm_confirm_body(
    String sender,
    String home,
    String target,
    String peer,
  ) {
    return 'Dostarczyć tę wiadomość od @$sender ($home) do @$target na $peer?';
  }

  @override
  String ng_h1xm_dm_settled(String target, String reply) {
    return 'Dostarczono do @$target: $reply';
  }

  @override
  String ng_h1xm_dm_in_progress(String target, String status) {
    return 'Przyjęto na @$target ($status). Sprawdź jego czat, aby zobaczyć odpowiedź.';
  }

  @override
  String ng_h1xm_dm_failed(String target, String reason) {
    return 'Dostarczenie do @$target nie powiodło się: $reason';
  }

  @override
  String ng_h1xm_dm_unknown(String target) {
    return 'Wynik dostarczenia do @$target jest nieznany. Nie wysyłaj ponownie automatycznie — najpierw sprawdź czat docelowego bota.';
  }

  @override
  String get ng_h1xm_relay_ops_section =>
      'Lista zdalnych agentów i przekaźnik skrzynki nadawczej';

  @override
  String get ng_h1xm_relay_sync_action => 'Synchronizuj listy zdalnych agentów';

  @override
  String get ng_h1xm_relay_sync_confirm_title =>
      'Zsynchronizować listy agentów między bramami?';

  @override
  String ng_h1xm_relay_sync_confirm_body(String home, String peer) {
    return 'Udostępnić identyfikatory i tytuły agentów między $home a $peer, aby boty mogły zwracać się do siebie między bramami?';
  }

  @override
  String ng_h1xm_relay_sync_done(String homeCount, String peerCount) {
    return 'Zsynchronizowano $homeCount lokalnych i $peerCount zdalnych agentów.';
  }

  @override
  String get ng_h1xm_relay_drain_action =>
      'Przekaż oczekującą pocztę wychodzącą';

  @override
  String get ng_h1xm_relay_outbox_pending_badge =>
      'Oczekująca poczta wychodząca';

  @override
  String get ng_h1xm_relay_drain_empty =>
      'Brak oczekujących kopert między bramami w skrzynce nadawczej.';

  @override
  String ng_h1xm_relay_drain_summary(String count) {
    return 'Przetworzono $count kopert ze skrzynki nadawczej.';
  }

  @override
  String get ng_h1xm_relay_no_peers =>
      'Dodaj kolejne zalogowane połączenie z bramą, aby używać pokojów między bramami i przekaźnika botów.';

  @override
  String get ng_h1xm_peer_changed_refresh =>
      'Zapisane połączenia zdalne zmieniły się. Wybierz i potwierdź ponownie odświeżoną bramę zdalną.';

  @override
  String get ng_h1xm_relay_sync_unavailable =>
      'Synchronizacja list parami jest wyłączona, ponieważ bramy zastępują całą listę zdalną podczas synchronizacji, usuwając innych zdalnych agentów.';

  @override
  String get ng_h1mg_room_migration_title_pending => 'Migracja w toku';

  @override
  String get ng_h1mg_room_migration_title_ready =>
      'Gotowe do zakończenia migracji';

  @override
  String get ng_h1mg_room_migration_title_uncertain =>
      'Potwierdzanie zakończenia migracji';

  @override
  String get ng_h1mg_room_migration_title_blocked => 'Migracja wymaga uwagi';

  @override
  String ng_h1mg_room_migration_original_line(String room, String status) {
    return 'Pierwotny pokój: $room ($status)';
  }

  @override
  String ng_h1mg_room_migration_status_active(String revision) {
    return 'aktywny · wersja $revision';
  }

  @override
  String get ng_h1mg_room_migration_status_disbanded => 'rozwiązany';

  @override
  String get ng_h1mg_room_migration_status_drifted => 'zmieniono na serwerze';

  @override
  String get ng_h1mg_room_migration_status_unknown => 'stan niezweryfikowany';

  @override
  String ng_h1mg_room_migration_waiting_peers(String peers) {
    return 'Dołącz ponownie wszystkie zachowane zdalne boty ($peers) przed zakończeniem migracji. Samo ponowne dołączenie nie kończy pierwotnego pokoju.';
  }

  @override
  String ng_h1mg_room_migration_missing_members(String peers) {
    return 'Ten pokój zastępczy nie zawiera już wszystkich zachowanych zdalnych botów ($peers). Zachowano pierwotny pokój.';
  }

  @override
  String get ng_h1mg_room_migration_ready_hint =>
      'Wszystkie zachowane zdalne boty są połączone. Sprawdź i zakończ migrację, gdy będziesz gotowy zamknąć pierwotny pokój.';

  @override
  String get ng_h1mg_room_migration_finish_action => 'Zakończ migrację';

  @override
  String get ng_h1mg_room_migration_retry_finish_action =>
      'Ponów zakończenie migracji';

  @override
  String get ng_h1mg_room_migration_recheck_action => 'Sprawdź pierwotny pokój';

  @override
  String get ng_h1mg_room_migration_open_original_action =>
      'Otwórz pierwotny pokój';

  @override
  String get ng_h1mg_room_migration_abandon_action => 'Zamknij migrację';

  @override
  String get ng_h1mg_room_migration_finish_confirm_title =>
      'Zakończyć migrację i zamknąć pierwotny pokój?';

  @override
  String ng_h1mg_room_migration_finish_confirm_body(
    String replacement,
    String original,
  ) {
    return 'Pokój zastępczy $replacement ma połączonych wszystkich zachowanych zdalnych członków. Zamknięcie pierwotnego pokoju $original zatrzyma jego pracę, unieważni dostęp zdalnych członków i trwale go rozwiąże.';
  }

  @override
  String get ng_h1mg_room_migration_finish_confirm_button =>
      'Zamknij pierwotny pokój';

  @override
  String get ng_h1mg_room_migration_abandon_confirm_title =>
      'Wyłączyć śledzenie migracji?';

  @override
  String ng_h1mg_room_migration_abandon_confirm_body(String original) {
    return 'Pierwotny pokój $original nie zostanie zamknięty i pozostanie bez zmian na serwerze. Usunąć monit migracji z tego urządzenia?';
  }

  @override
  String get ng_h1mg_room_migration_abandon_confirm_button => 'Zamknij';

  @override
  String ng_h1mg_room_migration_completed_banner(String original) {
    return 'Migracja zakończona — pierwotny pokój $original został zamknięty.';
  }

  @override
  String ng_h1mg_room_migration_source_drifted(String original, String detail) {
    return 'Pierwotny pokój $original zmienił się od rozpoczęcia migracji ($detail). Migrację bezpiecznie przerwano, aby nie zamknąć zmienionego pokoju. Otwórz pierwotny pokój, aby go sprawdzić, lub zamknij ten komunikat.';
  }

  @override
  String ng_h1mg_room_migration_source_already_disbanded(String original) {
    return 'Pierwotny pokój $original jest już rozwiązany. Nie wymaga dalszych działań.';
  }

  @override
  String ng_h1mg_room_migration_uncertain_disband(String original) {
    return 'Nie udało się potwierdzić zamknięcia $original. Spróbuj ponownie, aby bezpiecznie sprawdzić stan pierwotnego pokoju przed kolejnym działaniem.';
  }

  @override
  String get ng_h1mg_room_migration_drift_authority =>
      'zmieniła się brama właściciela';

  @override
  String get ng_h1mg_room_migration_drift_epoch =>
      'zmieniła się epoka właściciela';

  @override
  String get ng_h1mg_room_migration_drift_revision => 'zmieniła się wersja';

  @override
  String get ng_h1mg_room_migration_drift_members =>
      'zmienił się skład członków';

  @override
  String ng_h1mg_room_migration_disband_refused(
    String original,
    String reason,
  ) {
    return 'Nie udało się zamknąć pierwotnego pokoju $original: $reason. Pierwotny pokój nadal jest zachowany; spróbuj ponownie, gdy będzie gotowy.';
  }

  @override
  String get ng_h1mg_room_migration_owner_switched =>
      'Zmieniono połączenie lub konto. Otwórz pokój ponownie na koncie właściciela, aby zarządzać migracją.';

  @override
  String get ng_h1mg_room_migration_replacement_disbanded =>
      'Ten pokój zastępczy został rozwiązany, więc nie można stąd zakończyć migracji.';

  @override
  String ng_h1mg_room_migration_original_probe_failed(
    String original,
    String reason,
  ) {
    return 'Nie udało się zweryfikować pierwotnego pokoju $original: $reason. Spróbuj ponownie, aby sprawdzić stan.';
  }

  @override
  String ng_h1mg_room_migration_outgoing_banner(
    String replacement,
    String removed,
  ) {
    return 'Utworzono pokój zastępczy ($replacement) dla tego pokoju (usunięto $removed).';
  }

  @override
  String get ng_h1mg_room_migration_open_replacement_action =>
      'Otwórz pokój zastępczy';

  @override
  String get ng_h1mg_room_migration_storage_failed =>
      'Nie udało się zapisać stanu migracji pokoju na tym urządzeniu. Spróbuj ponownie, gdy pamięć urządzenia będzie dostępna.';

  @override
  String get ng_h1mg_room_migration_identity_unavailable =>
      'Nie udało się zweryfikować certyfikatu klienta lub tożsamości danych uwierzytelniających tego połączenia dla migracji pokoju.';

  @override
  String ng_cacheui_warm(String time) {
    return 'Pamięć podręczna aktywna · $time';
  }

  @override
  String get ng_cacheui_cold => 'Pamięć podręczna nieaktywna';

  @override
  String ng_cacheui_warm_semantics(String time) {
    return 'Pamięć podręczna polecenia aktywna, pozostało $time';
  }

  @override
  String get ng_cacheui_cold_semantics =>
      'Pamięć podręczna polecenia nieaktywna';

  @override
  String get ng_cacheui_setting_status_title =>
      'Stan pamięci podręcznej polecenia';

  @override
  String get ng_cacheui_setting_status_subtitle =>
      'Pokaż nad wskaźnikiem kontekstu, czy pamięć podręczna polecenia jest aktywna';

  @override
  String get ng_cacheui_setting_animate_title =>
      'Animuj ikonę pamięci podręcznej';

  @override
  String get ng_cacheui_setting_animate_subtitle =>
      'Odtwarzaj subtelny ruch płomienia i płatka śniegu na ikonie pamięci podręcznej';

  @override
  String get ng_cacheui_setting_animate_disabled_hint =>
      'Włącz stan pamięci podręcznej polecenia, aby animować ikonę';

  @override
  String get ng_discover_title => 'Odkrywaj';

  @override
  String get ng_discover_more_subtitle =>
      'Przeglądaj i instaluj wtyczki, narzędzia i umiejętności';

  @override
  String get ng_discover_skills_tab => 'Umiejętności';

  @override
  String get ng_discover_plugins_tab => 'Wtyczki';

  @override
  String get ng_discover_filter_all => 'Wszystkie';

  @override
  String get ng_discover_filter_available => 'Dostępne';

  @override
  String get ng_discover_filter_installed => 'Zainstalowane';

  @override
  String get ng_discover_search_skills_hint => 'Szukaj umiejętności';

  @override
  String get ng_discover_search_plugins_hint => 'Szukaj wtyczek';

  @override
  String get ng_discover_source_filter_label => 'Źródło';

  @override
  String get ng_discover_source_all => 'Wszystkie źródła';

  @override
  String get ng_discover_tier_filter_label => 'Poziom';

  @override
  String get ng_discover_tier_all => 'Wszystkie poziomy';

  @override
  String get ng_discover_category_filter_label => 'Kategoria';

  @override
  String get ng_discover_category_all => 'Wszystkie kategorie';

  @override
  String get ng_discover_status_installed => 'Zainstalowano';

  @override
  String get ng_discover_status_enabled => 'Włączono';

  @override
  String get ng_discover_status_disabled => 'Wyłączono';

  @override
  String get ng_discover_status_needs_setup => 'Wymaga konfiguracji';

  @override
  String get ng_discover_status_restart_required =>
      'Wymaga ponownego uruchomienia';

  @override
  String get ng_discover_status_update_available => 'Dostępna aktualizacja';

  @override
  String get ng_discover_badge_featured => 'Polecane';

  @override
  String get ng_discover_source_gateway => 'Katalog bramy';

  @override
  String get ng_discover_source_public_feed => 'Oficjalny katalog Hermes';

  @override
  String get ng_discover_check_updates => 'Sprawdź aktualizacje';

  @override
  String get ng_discover_checking_updates => 'Sprawdzanie aktualizacji…';

  @override
  String get ng_discover_no_updates => 'Wszystko jest aktualne.';

  @override
  String ng_discover_updates_found(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Dostępnych $count aktualizacji',
      many: 'Dostępnych $count aktualizacji',
      few: 'Dostępne $count aktualizacje',
      one: 'Dostępna 1 aktualizacja',
    );
    return '$_temp0';
  }

  @override
  String ng_discover_update_check_failed(String error) {
    return 'Sprawdzanie aktualizacji nie powiodło się: $error';
  }

  @override
  String get ng_discover_update_check_unavailable =>
      'Nie udało się zakończyć sprawdzania. Sprawdź połączenie i spróbuj ponownie.';

  @override
  String get ng_discover_update_check_partial =>
      'Nie udało się sprawdzić niektórych zainstalowanych wtyczek. Spróbuj ponownie później.';

  @override
  String get ng_discover_empty_title => 'Jeszcze nic tu nie ma';

  @override
  String get ng_discover_empty_filtered =>
      'Żadne elementy nie pasują do bieżącego wyszukiwania lub filtrów.';

  @override
  String get ng_discover_clear_filters => 'Wyczyść filtry';

  @override
  String get ng_discover_error_title => 'Nie udało się wczytać katalogu';

  @override
  String get ng_discover_permission_denied_title => 'Odmowa dostępu';

  @override
  String get ng_discover_permission_denied_body =>
      'Ta brama odmówiła dostępu do katalogu. Sprawdź uprawnienia konta i spróbuj ponownie.';

  @override
  String get ng_discover_unsupported_skills =>
      'Ta brama nie obsługuje centrum odkrywania umiejętności. Zainstalowane umiejętności pozostają dostępne.';

  @override
  String ng_discover_unsupported_plugins(String detail) {
    return 'Nie udało się wczytać ani tej bramy, ani oficjalnego kanału wtyczek ($detail). Nadal możesz instalować ze zweryfikowanego repozytorium Git lub zarządzać zainstalowanymi wtyczkami poniżej.';
  }

  @override
  String get ng_discover_retry => 'Spróbuj ponownie';

  @override
  String get ng_discover_refresh => 'Odśwież';

  @override
  String get ng_discover_details => 'Szczegóły';

  @override
  String get ng_discover_install => 'Zainstaluj';

  @override
  String get ng_discover_installing => 'Instalowanie…';

  @override
  String get ng_discover_enable => 'Włącz';

  @override
  String get ng_discover_disable => 'Wyłącz';

  @override
  String get ng_discover_update => 'Zaktualizuj';

  @override
  String get ng_discover_remove => 'Usuń';

  @override
  String get ng_discover_install_from_git => 'Zainstaluj z Git';

  @override
  String get ng_discover_git_source_label =>
      'Repozytorium lub właściciel/repozytorium';

  @override
  String get ng_discover_git_source_hint =>
      'https://github.com/owner/repo lub owner/repo#subdir';

  @override
  String get ng_discover_git_ref_label =>
      'Przypięty SHA commitu (opcjonalne 40 znaków szesnastkowych)';

  @override
  String get ng_discover_git_ref_hint =>
      'Pozostaw puste, aby najpierw ustalić dokładny commit. Nazwy gałęzi nie są dozwolone.';

  @override
  String get ng_discover_git_ref_invalid =>
      'Odwołanie commitu musi być pełnym 40-znakowym SHA szesnastkowym. Nazwy gałęzi nie są dozwolone.';

  @override
  String get ng_discover_inspect_action => 'Sprawdź źródło';

  @override
  String get ng_discover_inspecting => 'Sprawdzanie źródła…';

  @override
  String get ng_discover_insecure_scheme_warning =>
      'Ten URL używa nieszyfrowanego lub lokalnego schematu. Zalecane https:// lub git@.';

  @override
  String get ng_discover_detail_origin => 'Pochodzenie źródła';

  @override
  String get ng_discover_detail_version => 'Wersja';

  @override
  String get ng_discover_detail_commit_ref => 'Przypięty commit';

  @override
  String get ng_discover_detail_installed_ref => 'Zainstalowany commit';

  @override
  String get ng_discover_detail_platforms => 'Platformy';

  @override
  String get ng_discover_detail_requires_hermes => 'Wymaga Hermes';

  @override
  String get ng_discover_detail_permissions => 'Możliwości i uprawnienia';

  @override
  String get ng_discover_detail_setup_env =>
      'Wymagana konfiguracja (zmienne środowiskowe)';

  @override
  String get ng_discover_detail_known_issues =>
      'Konfiguracja i znane zastrzeżenia';

  @override
  String get ng_discover_detail_instructions =>
      'Instrukcje umiejętności (podgląd tylko do odczytu)';

  @override
  String ng_discover_detail_files(int count) {
    return 'Pliki ($count)';
  }

  @override
  String get ng_discover_detail_docs => 'Otwórz dokumentację';

  @override
  String get ng_discover_detail_components => 'Wykryte składniki';

  @override
  String get ng_discover_detail_component_agent => 'Wtyczka agenta';

  @override
  String get ng_discover_detail_component_desktop =>
      'Część interfejsu komputerowego (nie działa na urządzeniach mobilnych)';

  @override
  String get ng_discover_plugin_code_warning =>
      'Wtyczki wykonują kod na hoście bramy i mogą wymagać ręcznego ponownego uruchomienia bramy w celu aktywacji.';

  @override
  String get ng_discover_not_running_note =>
      'Instalacja nie oznacza aktywności, dopóki element nie zostanie włączony i nie zakończy się wymagane ponowne uruchomienie bramy.';

  @override
  String ng_discover_confirm_install_title(String name) {
    return 'Zainstalować $name?';
  }

  @override
  String ng_discover_confirm_install_body(String target, String source) {
    return 'Docelowa brama: $target\nŹródło: $source';
  }

  @override
  String ng_discover_confirm_install_commit(String sha) {
    return 'Przypięty commit: $sha';
  }

  @override
  String ng_discover_confirm_remove_title(String name) {
    return 'Usunąć $name?';
  }

  @override
  String ng_discover_confirm_remove_body(String name, String target) {
    return 'Spowoduje to usunięcie $name z $target. Zainstalowane pliki i konfiguracja tego elementu na bramie mogą zostać usunięte lub wyłączone.';
  }

  @override
  String get ng_discover_install_outcome_unknown =>
      'Wynik instalacji nieznany (utrata połączenia lub przekroczenie czasu). Najpierw odśwież wykaz przed kolejną próbą.';

  @override
  String ng_discover_install_spawned(String target) {
    return 'Rozpoczęto instalację na $target. Odśwież, aby potwierdzić zakończenie.';
  }

  @override
  String ng_discover_install_success(String name, String target) {
    return 'Zainstalowano $name na $target.';
  }

  @override
  String get ng_discover_restart_banner =>
      'Aktywacja zmian wymaga ponownego uruchomienia bramy. Uruchom ją ręcznie ponownie w operacjach hosta, gdy będziesz gotowy.';

  @override
  String ng_discover_setup_banner(String name, String items) {
    return 'Wymagana konfiguracja dla $name: skonfiguruj $items.';
  }

  @override
  String ng_discover_removed_blocked(String reason) {
    return 'Zablokowano w katalogu: $reason';
  }

  @override
  String get ng_discover_owner_changed =>
      'Zmieniono wybraną bramę lub konto. Zamknięto oczekujące szczegóły.';

  @override
  String ng_discover_skill_scan_caution_title(String name) {
    return 'Ostrzeżenie bezpieczeństwa dla $name';
  }

  @override
  String ng_discover_skill_scan_caution_body(String target, String findings) {
    return 'Docelowa brama: $target\nWyniki: $findings\n\nMimo to zainstalować?';
  }

  @override
  String get ng_discover_pending_install => 'Oczekiwanie…';

  @override
  String get ng_discover_outcome_unknown_button => 'Wynik nieznany';

  @override
  String ng_discover_install_spawned_pending(String target) {
    return 'Instalacja trwa na $target. Odśwież, aby sprawdzić zakończenie.';
  }

  @override
  String ng_discover_install_failed(String detail) {
    return 'Instalacja nie powiodła się: $detail';
  }

  @override
  String ng_discover_skill_caution_unavailable(String command) {
    return 'Instalacja z ostrzeżeniem nie jest dostępna przez tę bramę (zdalna instalacja przekazuje --yes bez --force).\n\nPrzejrzyj wyniki i uruchom ręcznie na hoście bramy, jeśli ufasz źródłu:\n$command';
  }

  @override
  String ng_discover_disable_still_running(String name) {
    return 'Wyłączono $name w konfiguracji; aktywne procedury obsługi działają do ręcznego ponownego uruchomienia bramy.';
  }

  @override
  String get ng_discover_disabled_still_running_note =>
      'Wyłączono w konfiguracji; aktywne procedury obsługi działają do ręcznego ponownego uruchomienia bramy.';

  @override
  String ng_discover_missing_deps_banner(String name, String deps) {
    return '$name jest na dysku, ale brakujące zależności wymagają ręcznego ponownego uruchomienia bramy: $deps';
  }

  @override
  String ng_discover_update_restart_banner(String name) {
    return 'Zaktualizowano $name na dysku. Uruchom ręcznie ponownie bramę, gdy będziesz gotowy, aby aktywować zmianę.';
  }

  @override
  String ng_discover_source_drifted(String name) {
    return 'Źródło katalogu dla $name zmieniło się przed wysłaniem. Odśwież i potwierdź zaktualizowane źródło.';
  }

  @override
  String get ng_discover_notice_title => 'Przeglądać katalogi publiczne?';

  @override
  String get ng_discover_notice_body =>
      'Funkcja Odkrywaj łączy się z hermes-agent.nousresearch.com, nousresearch.github.io, clawhub.ai, browse.sh oraz GitHub lub wymienionymi hostami multimediów HTTPS w celu pobierania grafik i filmów demonstracyjnych. Wysyłane jest tylko zapytanie wyszukiwania — nigdy dane uwierzytelniające, pliki cookie, czaty ani identyfikator urządzenia.';

  @override
  String get ng_discover_notice_continue => 'Kontynuuj';

  @override
  String get ng_discover_notice_not_now => 'Nie teraz';

  @override
  String ng_discover_installs_go_to(String target) {
    return 'Instalacje trafiają do $target';
  }

  @override
  String get ng_discover_switch_target => 'Przełącz';

  @override
  String get ng_discover_disconnected_banner =>
      'Brak połączenia z Hermes. Możesz przeglądać, ale instalowanie jest niedostępne.';

  @override
  String get ng_discover_disconnected_reason =>
      'Połącz z Hermes, aby instalować';

  @override
  String get ng_discover_search_hint =>
      'Szukaj wtyczek, narzędzi i umiejętności';

  @override
  String get ng_discover_kind_all => 'Wszystkie';

  @override
  String get ng_discover_kind_plugins => 'Wtyczki';

  @override
  String get ng_discover_kind_tools => 'Narzędzia';

  @override
  String get ng_discover_kind_skills => 'Umiejętności';

  @override
  String get ng_discover_kind_plugin_singular => 'Wtyczka';

  @override
  String get ng_discover_kind_tool_singular => 'Narzędzie';

  @override
  String get ng_discover_kind_skill_singular => 'Umiejętność';

  @override
  String get ng_discover_cat_browser => 'Przeglądarka';

  @override
  String get ng_discover_cat_writing => 'Pisanie';

  @override
  String get ng_discover_cat_design => 'Projektowanie';

  @override
  String get ng_discover_cat_coding => 'Programowanie';

  @override
  String get ng_discover_cat_research => 'Badania';

  @override
  String get ng_discover_cat_data => 'Dane';

  @override
  String get ng_discover_cat_productivity => 'Produktywność';

  @override
  String get ng_discover_cat_media => 'Multimedia';

  @override
  String get ng_discover_cat_voice => 'Głos';

  @override
  String get ng_discover_cat_memory => 'Pamięć';

  @override
  String get ng_discover_cat_automation => 'Automatyzacja';

  @override
  String get ng_discover_cat_models => 'Modele';

  @override
  String get ng_discover_cat_messaging => 'Komunikacja';

  @override
  String get ng_discover_cat_desktop => 'Pulpit';

  @override
  String get ng_discover_section_for_you => 'Dla Ciebie';

  @override
  String get ng_discover_section_popular => 'Popularne';

  @override
  String get ng_discover_section_official_verified =>
      'Oficjalne i zweryfikowane';

  @override
  String get ng_discover_section_new => 'Nowe';

  @override
  String get ng_discover_section_new_catalogue => 'Nowe od ostatniej wizyty';

  @override
  String get ng_discover_section_browse_sh => 'Umiejętności witryn (browse.sh)';

  @override
  String get ng_discover_section_hub => 'Centrum umiejętności Hermes';

  @override
  String get ng_discover_section_search_results => 'Wyniki wyszukiwania';

  @override
  String get ng_discover_tier_official => 'Oficjalne';

  @override
  String get ng_discover_tier_verified => 'Zweryfikowane';

  @override
  String get ng_discover_tier_community => 'Społecznościowe';

  @override
  String get ng_discover_tier_unknown => 'Niezweryfikowane';

  @override
  String get ng_discover_tier_official_desc =>
      'Utrzymywane przez Nous Research i przypięte do sprawdzonego commitu.';

  @override
  String get ng_discover_tier_verified_desc =>
      'Sprawdzone przez Nous Research lub zweryfikowane przez jego katalog.';

  @override
  String get ng_discover_tier_community_desc =>
      'Opublikowane przez społeczność. Hermes skanuje je przed instalacją.';

  @override
  String get ng_discover_tier_unknown_desc =>
      'Katalog nie podał poziomu zaufania. Hermes skanuje je przed instalacją.';

  @override
  String get ng_discover_dir_hermes_catalogue => 'Katalog Hermes';

  @override
  String get ng_discover_dir_clawhub => 'ClawHub';

  @override
  String get ng_discover_dir_browse_sh => 'browse.sh';

  @override
  String get ng_discover_dir_hermes_hub => 'Centrum Hermes';

  @override
  String ng_discover_stat_downloads(String count) {
    return 'Pobrania: $count';
  }

  @override
  String ng_discover_stat_installs(String count) {
    return 'Instalacje: $count';
  }

  @override
  String ng_discover_stat_stars(String count) {
    return 'Gwiazdki: $count';
  }

  @override
  String get ng_discover_stale_cache => 'Kopia offline';

  @override
  String get ng_discover_section_error =>
      'Nie udało się wczytać tego katalogu.';

  @override
  String get ng_discover_no_results =>
      'Brak pasujących wtyczek, narzędzi lub umiejętności.';

  @override
  String ng_discover_by_maintainer(String maintainer) {
    return 'Autor: $maintainer';
  }

  @override
  String ng_discover_version(String version) {
    return 'Wersja $version';
  }

  @override
  String get ng_discover_what_it_adds => 'Co dodaje';

  @override
  String get ng_discover_adds_tools => 'Narzędzia';

  @override
  String get ng_discover_adds_hooks => 'Zaczepy';

  @override
  String get ng_discover_adds_middleware => 'Oprogramowanie pośredniczące';

  @override
  String get ng_discover_requires_env => 'Wymagane zmienne środowiskowe';

  @override
  String get ng_discover_known_issues => 'Znane problemy';

  @override
  String get ng_discover_screenshots => 'Zrzuty ekranu';

  @override
  String get ng_discover_demo => 'Demonstracja';

  @override
  String get ng_discover_play_demo => 'Odtwórz demonstrację';

  @override
  String get ng_discover_open_external_video => 'Otwórz film zewnętrznie';

  @override
  String get ng_discover_open_docs => 'Otwórz dokumentację';

  @override
  String get ng_discover_skill_preview => 'Podgląd SKILL.md';

  @override
  String get ng_discover_installed => 'Zainstalowano';

  @override
  String ng_discover_confirm_title(String name) {
    return 'Zainstalować $name?';
  }

  @override
  String ng_discover_confirm_body(
    String name,
    String directory,
    String tier,
    String target,
  ) {
    return 'Zainstaluj $name z $directory ($tier) na $target.';
  }

  @override
  String get ng_discover_community_warning =>
      'Niesprawdzone przez Nous; Hermes skanuje je przed instalacją.';

  @override
  String get ng_discover_install_refused => 'Odmowa instalacji';

  @override
  String get ng_discover_scan_blocked =>
      'Zablokowano przez skanowanie bezpieczeństwa';

  @override
  String get ng_discover_consent_title => 'Wymagane dodatkowe możliwości';

  @override
  String get ng_discover_consent_accept => 'Zaakceptuj i zainstaluj';

  @override
  String get ng_discover_close => 'Zamknij';

  @override
  String get ng_discover_setting_title => 'Odkrywaj katalogi publiczne';

  @override
  String get ng_discover_setting_subtitle =>
      'Zezwól funkcji Odkrywaj na łączenie z hermes-agent.nousresearch.com, nousresearch.github.io, clawhub.ai, browse.sh oraz hostami GitHub i multimediów. Wyłączenie natychmiast zatrzymuje żądania do zewnętrznych katalogów.';

  @override
  String ng_gap_verbose_in_tokens(String count) {
    return 'wejście $count';
  }

  @override
  String ng_gap_verbose_out_tokens(String count) {
    return 'wyjście $count';
  }

  @override
  String ng_gap_verbose_tools_count(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count narzędzia',
      many: '$count narzędzi',
      few: '$count narzędzia',
      one: '1 narzędzie',
    );
    return '$_temp0';
  }

  @override
  String get ng_gap_clarify_images_unsupported =>
      'Załączniki obrazów wymagają aktywnej sesji bramy.';

  @override
  String get ng_gap_clarify_image_upload_failed =>
      'Nie udało się przesłać obrazu. Usuń go lub spróbuj ponownie.';

  @override
  String get ng_gap_clarify_request_expired =>
      'To pytanie nie jest już aktywne.';

  @override
  String get ng_gap_clarify_picker_busy =>
      'Zakończ aktywny wybór obrazu przed otwarciem kolejnego.';

  @override
  String get ng_free_models_title => 'Bezpłatne modele';

  @override
  String get ng_free_models_subtitle =>
      'Monitoruj bezpłatne modele u dostawców i ich przydziały';

  @override
  String get ng_free_models_notify_new_title => 'Nowe bezpłatne modele';

  @override
  String get ng_free_models_notify_new_hint =>
      'Powiadamiaj, gdy u skonfigurowanych dostawców pojawi się nowy bezpłatny model';

  @override
  String get ng_free_models_notify_unavailable_title =>
      'Przydzielony bezpłatny model niedostępny';

  @override
  String get ng_free_models_notify_unavailable_hint =>
      'Powiadamiaj, gdy przydzielony bezpłatny model zostanie usunięty lub stanie się płatny';

  @override
  String get ng_free_models_consent_title =>
      'Bezpośrednie sprawdzanie katalogów dostawców';

  @override
  String get ng_free_models_consent_body =>
      'Ares wysyła nieuwierzytelnione żądania GET tylko do publicznych katalogów modeli dostawców. Nie są wysyłane wiadomości czatu, zapytania, klucze API, tokeny bramy ani pliki cookie.';

  @override
  String get ng_free_models_consent_accept => 'Kontynuuj i wczytaj katalogi';

  @override
  String get ng_free_models_consent_enable => 'Zezwól i włącz';

  @override
  String get ng_free_models_automotive_blocked =>
      'Przeglądanie katalogów bezpłatnych modeli i sprawdzanie w tle są niedostępne w trybie zaparkowanego samochodu.';

  @override
  String get ng_free_models_refresh => 'Odśwież katalogi';

  @override
  String ng_free_models_last_checked(String time) {
    return 'Ostatnie sprawdzenie: $time';
  }

  @override
  String get ng_free_models_never_checked => 'Jeszcze nie sprawdzono';

  @override
  String get ng_free_models_checking => 'Sprawdzanie katalogów…';

  @override
  String get ng_free_models_stale => 'Nieaktualne';

  @override
  String get ng_free_models_search_hint =>
      'Szukaj modeli, identyfikatorów lub dostawców';

  @override
  String get ng_free_models_filter_all_providers => 'Wszyscy dostawcy';

  @override
  String get ng_free_models_filter_all => 'Wszystkie dostępne';

  @override
  String get ng_free_models_filter_new => 'Nowe';

  @override
  String get ng_free_models_filter_assigned => 'Przydzielone';

  @override
  String get ng_free_models_filter_removed => 'Usunięte';

  @override
  String get ng_free_models_filter_paid => 'Już nie są bezpłatne';

  @override
  String get ng_free_models_providers_heading => 'Skonfigurowani dostawcy';

  @override
  String get ng_free_models_no_providers =>
      'Nie znaleziono skonfigurowanych dostawców w tym profilu bramy.';

  @override
  String get ng_free_models_unsupported_pricing => 'Nieobsługiwany katalog cen';

  @override
  String get ng_free_models_provider_error =>
      'Sprawdzanie nie powiodło się — wyświetlana jest ostatnia poprawna migawka';

  @override
  String get ng_free_models_assigned_heading => 'Przydzielone bezpłatne modele';

  @override
  String get ng_free_models_available_heading => 'Dostępne bezpłatne modele';

  @override
  String get ng_free_models_empty_models =>
      'Nie znaleziono pasujących bezpłatnych modeli.';

  @override
  String get ng_free_models_status_free => 'Bezpłatny';

  @override
  String get ng_free_models_status_new => 'Nowy bezpłatny';

  @override
  String get ng_free_models_status_removed => 'Usunięty';

  @override
  String get ng_free_models_status_paid => 'Już nie jest bezpłatny';

  @override
  String get ng_free_models_status_rate_limited =>
      'Ograniczony limitem zapytań';

  @override
  String get ng_free_models_status_unknown => 'Nieznana cena';

  @override
  String ng_free_models_context_tokens(String count) {
    return 'Kontekst: $count';
  }

  @override
  String get ng_free_models_tools => 'Narzędzia';

  @override
  String get ng_free_models_reasoning => 'Rozumowanie';

  @override
  String get ng_free_models_allocations_heading => 'Przydziały Ares';

  @override
  String ng_free_models_coverage_partial(String reasons) {
    return 'Częściowy wykaz: $reasons';
  }

  @override
  String get ng_free_models_open_pricing => 'Otwórz cennik dostawcy';

  @override
  String get ng_free_models_open_models => 'Otwórz zarządzanie modelami';

  @override
  String get ng_free_models_open_agents => 'Otwórz agentów';

  @override
  String get ng_free_models_open_providers => 'Otwórz dostawców';

  @override
  String get ng_free_models_master_off_hint =>
      'Powiadomienia urządzenia są wyłączone w Ustawienia → Powiadomienia.';

  @override
  String get ng_free_models_open_settings => 'Ustawienia powiadomień';

  @override
  String get ng_free_models_permission_denied_hint =>
      'System operacyjny odmówił uprawnienia do powiadomień.';

  @override
  String get ng_free_models_grant_permission => 'Zezwól na powiadomienia';

  @override
  String get ng_free_models_schedule_note =>
      'Sprawdzanie odbywa się co około 60 minut (w miarę możliwości systemu; wstrzymywane po wymuszonym zatrzymaniu lub przez systemowe ograniczenia baterii) oraz po wznowieniu aplikacji, gdy dane są nieaktualne. Limity katalogu publicznego nie gwarantują limitu konta.';

  @override
  String ng_free_models_batch_new_title(String count, String provider) {
    return 'Nowe bezpłatne modele u $provider: $count';
  }

  @override
  String ng_free_models_single_new_title(String provider) {
    return 'Nowy bezpłatny model u $provider';
  }

  @override
  String get ng_free_models_removed_alert_title =>
      'Przydzielony bezpłatny model usunięty';

  @override
  String get ng_free_models_paid_alert_title =>
      'Przydzielony bezpłatny model jest teraz płatny';

  @override
  String ng_free_models_alert_affected(
    String model,
    String provider,
    String targets,
  ) {
    return '$model ($provider) — używany przez: $targets';
  }

  @override
  String get ng_free_models_tap_wrong_account =>
      'Wróć do tej bramy i profilu, aby wyświetlić to powiadomienie.';

  @override
  String ng_free_models_alias_mapping(String alias, String canonical) {
    return 'Alias $alias → $canonical';
  }

  @override
  String get ng_free_models_open_monitor => 'Przeglądaj bezpłatne modele';

  @override
  String get ng_group_workspace_no_rooms =>
      'Brak pasujących czatów grupowych. Użyj +, aby utworzyć lub dołączyć.';

  @override
  String get ng_group_workspace_rooms_unsupported =>
      'Ta brama nie obsługuje czatów grupowych.';

  @override
  String get ng_group_workspace_expand => 'Pokaż pracujących agentów';

  @override
  String get ng_group_workspace_collapse => 'Ukryj pracujących agentów';

  @override
  String get ng_group_workspace_no_active => 'Żaden agent nie pracuje';

  @override
  String get ng_group_workspace_chat_unavailable => 'Bieżący czat niedostępny';

  @override
  String get ng_group_workspace_kanban_unavailable =>
      'Powiązania zadań pokoju są niedostępne na tej bramie.';

  @override
  String ng_group_workspace_active(int count) {
    return 'Aktywni agenci: $count';
  }

  @override
  String get ng_group_workspace_expand_groups => 'Rozwiń czaty grupowe';

  @override
  String get ng_group_workspace_collapse_groups => 'Zwiń czaty grupowe';

  @override
  String get ng_group_feedback_checking => 'Sprawdzanie stanu wykonania';

  @override
  String get ng_group_feedback_unavailable =>
      'Aktualizacje niedostępne · ponawianie';

  @override
  String get ng_group_feedback_stopping => 'Zatrzymywanie';

  @override
  String get ng_group_feedback_attention => 'Wymaga uwagi';

  @override
  String get ng_group_feedback_round_limit => 'Wstrzymano · limit rund';

  @override
  String get ng_group_feedback_message_limit => 'Wstrzymano · limit wiadomości';

  @override
  String get ng_group_feedback_time_limit => 'Wstrzymano · limit czasu';

  @override
  String get ng_group_feedback_provider_limit => 'Wstrzymano · limit dostawcy';

  @override
  String get ng_group_feedback_quiescent =>
      'Brak tur gotowych do wykonania · ukończenie niepotwierdzone';

  @override
  String ng_group_feedback_checked(String time) {
    return 'Sprawdzono $time';
  }

  @override
  String ng_group_feedback_last_activity(String activity) {
    return 'Ostatnia aktywność: $activity';
  }

  @override
  String get ng_group_feedback_quiet_short => 'Brak tur gotowych do wykonania';

  @override
  String get ng_room_tasks_empty => 'Brak potwierdzonych zadań pokoju';

  @override
  String get ng_room_tasks_failed =>
      'Nie udało się odczytać powiązań lub szczegółów zadań pokoju';

  @override
  String ng_room_tasks_blocked(int count) {
    return '$count zablokowanych';
  }

  @override
  String get managed_server_title => 'Osobny serwer zarządzany przez Ares';

  @override
  String get managed_server_existing_core =>
      'Aktualizator istniejącego hosta korzysta z zainstalowanego źródła. Nie może zainstalować rdzenia wspólnego kontekstu Ares. Zamiast tego możesz wybrać osobny serwer zarządzany; pierwotne połączenie zostanie zachowane.';

  @override
  String get managed_server_body =>
      'Opcjonalna instalacja przez zweryfikowane SSH dla kont Linux/macOS bez uprawnień root, z Python 3.11+, git, bash i curl. Tworzy osobne prywatne środowisko uruchomieniowe i katalog domowy. Dane uwierzytelniające dostawców, historia, profile, usługi ani istniejące instalacje Hermes nie są kopiowane ani zmieniane. Skonfiguruj dostawców osobno. Wbudowane środowiska Androida, instalacje Docker i systemowe oraz publiczne punkty nasłuchu nie są obsługiwane. Wersja 1 uruchamia się wyłącznie na pętli zwrotnej; zdalny dostęp wymaga osobno skonfigurowanego bezpiecznego tunelu. Połączenie nie jest dodawane automatycznie. Istniejące wersje zarządzane oraz transakcje nieznane lub zajęte są odrzucane, a nie nadpisywane.';

  @override
  String get managed_server_install => 'Zainstaluj osobny serwer';

  @override
  String get managed_server_start => 'Uruchom na pętli zwrotnej (osobna zgoda)';

  @override
  String get managed_server_receipt =>
      'Odczytaj istniejące potwierdzenie działania';

  @override
  String managed_server_consent(
    String identity,
    String fingerprint,
    String release,
  ) {
    return 'Potwierdź konto SSH $identity i niezależnie zweryfikowany klucz hosta:\n$fingerprint\n\nZainstaluj $release wyłącznie w ~/.local/share/ares-server. Pobieranie i instalacja zależności używają wydzielonego katalogu. Bez instalacji jako root/sudo i automatycznej migracji. Zamknięcie tego ekranu zatrzymuje przyjmowanie działań klienta, lecz przyjęty już zdalny krok może się zakończyć; odczytaj jego potwierdzenie zamiast ponawiać. Instalacja nie aktywuje serwera.';
  }

  @override
  String get managed_server_start_consent =>
      'Uruchom wyłącznie przygotowany i zweryfikowany serwer zarządzany przez Ares na uwierzytelnionej pętli zwrotnej. Nie uruchomi to ponownie pierwotnego serwera, nie otworzy publicznego ani lokalnego sieciowego punktu nasłuchu, nie skonfiguruje dostawcy, nie włączy udostępniania ani nie doda połączenia. Nowa sesja nie jest pierwotnym czatem. Po utracie odpowiedzi odczytaj potwierdzenie działania; nie uruchamiaj kolejnej kopii.';

  @override
  String get managed_server_progress =>
      'Operacja przyjęta. Oczekiwanie na dokładne trwałe potwierdzenie i natywny odczyt weryfikacyjny…';

  @override
  String get managed_server_progress_short => 'Trwa…';

  @override
  String get managed_server_staged =>
      'Przygotowano osobny serwer. Uwierzytelnione runtime.describe i chat.bridge.describe zakończyły się pomyślnie w jednorazowym katalogu domowym. Instancja zarządzana nie została uruchomiona. Wymagana jest osobna zgoda na uruchomienie.';

  @override
  String get managed_server_ready =>
      'Instancja zarządzana została uruchomiona na pętli zwrotnej. Uwierzytelnione odczyty natywne powiodły się; udostępnianie pozostaje wyłączone. Konfiguracja dostawcy i bezpiecznego tunelu są osobne. Pierwotne połączenie nie zmieniło się.';

  @override
  String get managed_server_unknown =>
      'Brak zweryfikowanego wyniku. Host, klucz, pobieranie wydania lub potwierdzenie mogą być niedostępne albo właściciel się zmienił. Nie ponawiaj instalacji ani nie uruchamiaj kolejnej kopii. Odczytaj istniejące potwierdzenie działania na tym samym zweryfikowanym koncie SSH.';

  @override
  String managed_server_refused(String reason) {
    return 'Odmowa operacji zarządzanej: $reason. Nie potwierdzono zgodności ani połączenia.';
  }

  @override
  String get whats_new_531_managed_server =>
      'Opcjonalna instalacja osobnego serwera wspólnego kontekstu zarządzanego przez Ares przez zweryfikowane SSH. Istniejące serwery, dostawcy i historia pozostają bez zmian. Instalacja i aktywacja na pętli zwrotnej wymagają osobnej zgody; bez automatycznej migracji i publicznego punktu nasłuchu.';

  @override
  String get ng_host_browser_trackpad => 'Gładzik';

  @override
  String get ng_host_browser_trackpad_hint =>
      'Przeciągnij, aby przesunąć kursor. Dotknij, aby kliknąć.';

  @override
  String get ng_host_browser_click => 'Kliknij';

  @override
  String get whats_new_531_html_files =>
      'Pliki HTML otwierają się teraz jako wyrenderowane podglądy, z przełącznikiem kodu źródłowego.';

  @override
  String get whats_new_531_group_completion =>
      'W grupach prowadzonych przez lidera ukończona praca automatycznie wraca do lidera w ramach limitów pokoju. Wymaga zaktualizowanego serwera.';

  @override
  String get whats_new_531_browser_precision =>
      'Zdalne sterowanie przeglądarką ma teraz gładzik. Zaktualizowana wtyczka przeglądarki zachowuje punkt dotknięcia.';

  @override
  String get group_hide_idle => 'Ukryj wpisy bezczynności i pominięcia';

  @override
  String get group_push_messages => 'Wiadomości grupowe w tle';

  @override
  String get group_push_idle =>
      'Powiadamiaj o pominięciach (wszystkie subskrybowane grupy)';

  @override
  String get group_push_disclosure =>
      'Najpierw włącz powiadomienia w tle w Ustawieniach. Wymaga zaktualizowanego serwera i wyraźnej zgody operatora dla tego pokoju. Zmiana wyboru odnawia szyfrowaną zgodę; wcześniejsze powiadomienia są odrzucane.';

  @override
  String get group_task_actions => 'Zadania';

  @override
  String get group_task_create => 'Utwórz zadanie';

  @override
  String get group_task_assign => 'Przypisz lub zmień przypisanie zadania';

  @override
  String get group_task_board => 'Tablica';

  @override
  String get group_task_card => 'Zadanie';

  @override
  String get group_task_title => 'Tytuł';

  @override
  String get group_task_description => 'Opis';

  @override
  String get group_task_agent => 'Agent';

  @override
  String get group_task_close => 'Zamknij';

  @override
  String get group_task_scheduling =>
      'Serwer planuje przypisane zadania. Zmiana przypisania może zatrzymać bieżący proces roboczy. Zapisanie nie potwierdza, że agent rozpoczął pracę.';

  @override
  String get group_task_board_only =>
      'Tylko zadanie tablicy: ten serwer nie może powiązać ręcznie utworzonego zadania z tą grupą. Zapisana tablica i identyfikator zadania pozostają tutaj dostępne do zamknięcia tego okna.';

  @override
  String get group_task_peer =>
      'Zdalnych agentów nie można przypisywać przez lokalne API Kanban tego serwera.';

  @override
  String get group_task_saved => 'Zapisano i zweryfikowano';

  @override
  String get group_task_failed =>
      'Niedostępne lub zmienione. Zamknij i otwórz ponownie, aby odświeżyć uprawnienia i cele.';

  @override
  String get group_task_unverified =>
      'Nie udało się zweryfikować wyniku zapisu. Sprawdź tablicę przed utworzeniem kolejnego zadania.';

  @override
  String get group_task_open_board => 'Otwórz zadanie tablicy';

  @override
  String get ng_wheel_list_view => 'Widok listy';

  @override
  String get ng_wheel_picker_view => 'Widok koła';

  @override
  String get ng_wheel_previous => 'Poprzedni';

  @override
  String get ng_wheel_next => 'Następny';

  @override
  String get maintenance_title => 'Konserwacja serwera przez SSH';

  @override
  String get maintenance_body =>
      'Zaktualizuj ten istniejący serwer zamiast tworzyć drugi. Sprawdzony zestaw zmian zachowuje niezwiązane modyfikacje dostawców i ustawienia. Obsługiwane wykrywanie obejmuje własną bramę i panel uruchamiane przez launchd w macOS, standardowe usługi użytkownika systemd w Linuksie oraz zweryfikowane bramy uruchamiane ręcznie. Serwery Windows oraz nieznane lub zajęte procesy korzystające z instalacji są odrzucane. Akceptowana jest wyłącznie wersja bazowa 750c82d8 w ~/.hermes/hermes-agent. Użyj nazwy hosta tego połączenia. Przygotowanie nie zmienia Core. Zatrzymanie i zastosowanie zmian oraz ponowne uruchomienie wymagają osobnych zgód.';

  @override
  String get maintenance_stage => 'Przygotuj zweryfikowany zestaw zmian';

  @override
  String get maintenance_stop_apply => 'Zatrzymaj serwer i zastosuj zmiany';

  @override
  String get maintenance_activate => 'Zatwierdź ponowne uruchomienie';

  @override
  String get maintenance_rollback =>
      'Przywróć zweryfikowane pliki; pozostaw serwer zatrzymany';

  @override
  String get maintenance_staged =>
      'Przygotowano. Core pozostaje bez zmian, a serwer nie został zatrzymany.';

  @override
  String get maintenance_applied =>
      'Zastosowano. Serwer jest wyłączony. Ponowne uruchomienie wymaga osobnej zgody.';

  @override
  String get maintenance_activated =>
      'Uruchomiono, ale działająca funkcja nie została jeszcze zweryfikowana z uwierzytelnieniem. Odczytaj potwierdzenie; nie uruchamiaj serwera ponownie.';

  @override
  String get maintenance_unknown =>
      'Wynik jest niepewny. Odczytaj zapisane potwierdzenie. Nie powtarzaj operacji zmieniającej stan. Po częściowym zastosowaniu zmian serwer pozostaje zatrzymany i wymaga sprawdzenia przez właściciela.';

  @override
  String get maintenance_apply_consent =>
      'Spowoduje to wyłączenie istniejącej bramy, jej własnego panelu i wszystkich obsługiwanych profili. Użyj natywnego zatrzymania bez zgody na przerywanie pracy; nie zmieniaj zasad zamykania nadzorcy procesów. Zastosuj wyłącznie sprawdzony zestaw zmian po potwierdzeniu zatrzymania wszystkich znanych procesów korzystających z instalacji. Stan zajęty, nieznany lub sprzeczny jest odrzucany. Bez automatycznego ponownego uruchamiania. Zatwierdzić zatrzymanie i zastosowanie zmian?';

  @override
  String get maintenance_activate_consent =>
      'Uruchomić ponownie te same własne usługi ze zweryfikowanymi plikami? Ares sprawdzi rzeczywiste działające procesy oraz funkcję Core z uwierzytelnieniem. Model, dostawcy, ustawienia i pokoje pozostają bez zmian.';

  @override
  String get maintenance_restart_old =>
      'Zatwierdź ponowne uruchomienie przywróconego Core';

  @override
  String get maintenance_restart_old_consent =>
      'Uruchomić ponownie te same własne usługi z dokładnie przywróconymi starymi plikami? Ares sprawdzi skróty starych plików i działający proces. Jest to wycofanie zmian, a nie potwierdzenie gotowości nowej funkcji Core.';

  @override
  String get maintenance_rolled_back_running =>
      'Przywrócone Core działa i zostało zweryfikowane. Nie jest oznaczone jako gotowe do obsługi nowej funkcji.';

  @override
  String get maintenance_rolled_back_stopped =>
      'Stare pliki zostały przywrócone i zweryfikowane. Serwer pozostaje wyłączony; ponowne uruchomienie starego Core wymaga osobnej zgody.';

  @override
  String get maintenance_new_action =>
      'Zweryfikuj zakończoną operację i zezwól na nowe żądanie';

  @override
  String get maintenance_new_action_consent =>
      'Przed zamknięciem zakończonej operacji ponownie sprawdź końcowe potwierdzenie, aktualne skróty plików i działający serwer. Nie powoduje to zatrzymania, zastosowania zmian ani ponownego uruchomienia. Nieznane lub niedokończone zmiany stanu pozostają zablokowane. Nowe żądanie wymaga osobnej zgody.';

  @override
  String get whats_new_532_kanban_bar =>
      'Czaty grupowe wyświetlają teraz stały pasek Kanban — żółty dla aktywnych lub czerwony dla zablokowanych zadań — który rozwija listę zadań i agentów oraz otwiera zweryfikowane czaty pracowników, jeśli obsługuje to zgodna brama.';

  @override
  String get whats_new_532_group_activity =>
      'Rozwinięty widok aktywności grupy wyświetla teraz wszystkich pracujących agentów, a układ klawiatury i zabezpieczenia nawigacji zostały ulepszone.';

  @override
  String get maintenance_inspect => 'Sprawdź gotowość';

  @override
  String get maintenance_inspect_consent =>
      'Uruchomić kontrolę gotowości tylko do odczytu przez SSH? Żadne usługi nie zostaną zatrzymane ani pliki zmienione.';

  @override
  String get maintenance_voice_not_needed =>
      'Kontrola gotowości zakończona pomyślnie. Nie działa osobna usługa Voice; użyj standardowego przepływu aktualizacji.';

  @override
  String get maintenance_voice_available =>
      'Kontrola gotowości zakończona pomyślnie. Znaną bezczynną usługę Voice można tymczasowo wstrzymać i przywrócić po zweryfikowanej aktywacji lub cofnięciu.';

  @override
  String get maintenance_voice_busy =>
      'Kontrola gotowości wykryła aktywną pracę na serwerze lub w usłudze Voice. Poczekaj na bezczynność; żadne usługi nie zostały zatrzymane.';

  @override
  String get maintenance_voice_unsupported =>
      'Kontrola gotowości zablokowana. Nieznane, obce lub niezweryfikowane usługi albo pliki nie mogą korzystać ze współpracy z Voice.';

  @override
  String get maintenance_voice_consent_checkbox =>
      'Tymczasowo wstrzymaj zweryfikowaną usługę Voice przed przygotowaniem i przywróć ją po zweryfikowanym zakończeniu lub anulowaniu';

  @override
  String get maintenance_stage_voice =>
      'Wstrzymaj Voice i przygotuj zweryfikowaną deltę';

  @override
  String get maintenance_stage_voice_consent =>
      'Ponownie sprawdź wszystkie pliki bazowe, powiązanie właściciela i bezczynność, a następnie zatrzymaj wyłącznie zweryfikowaną niezależną usługę Voice przez publiczne CLI przed przygotowaniem kopii zapasowych. Pliki Core nie ulegają zmianie w tym kroku. Zatwierdzić?';

  @override
  String get maintenance_voice_paused =>
      'Zweryfikowana usługa Voice jest wstrzymana dla tej operacji konserwacji. Przywróć ją po zweryfikowanej aktywacji Core, cofnięciu lub anulowaniu.';

  @override
  String get maintenance_voice_restored =>
      'Zweryfikowana usługa Voice została przywrócona i potwierdzona jako uruchomiona.';

  @override
  String get maintenance_voice_stopped_staging =>
      'Usługa Voice została zatrzymana, ale przygotowanie zostało odrzucone przed zmianą jakiegokolwiek pliku Core. Core jest niezmieniony; użyj Przywróć Voice, aby odzyskać.';

  @override
  String get maintenance_restore_voice => 'Przywróć usługę Voice';

  @override
  String get maintenance_restore_voice_consent =>
      'Uruchomić wyłącznie zweryfikowaną niezależną usługę Voice po potwierdzeniu plików Core i działającego serwera? Ares sprawdza nowy proces Voice i jego świeżość. Bez automatycznych ponowień.';

  @override
  String get maintenance_cancel_restore_voice =>
      'Anuluj aktualizację i przywróć Voice';

  @override
  String get maintenance_cancel_restore_voice_consent =>
      'Anulować bez zmieniania Core i przywrócić wyłącznie zweryfikowaną niezależną usługę Voice? Zapisane potwierdzenie konserwacji pozostaje w rejestrze do wglądu.';

  @override
  String get maintenance_cancelled_voice_restored =>
      'Aktualizacja anulowana przed zastosowaniem w Core. Stary Core i zweryfikowana usługa Voice działają.';

  @override
  String get maintenance_ux_title => 'Zaktualizuj serwer';

  @override
  String get maintenance_ux_benefit =>
      'Aktualizuje oprogramowanie Hermes na Twoim serwerze, aby czaty grupowe mogły przekazywać zadania agentom i dostawać raport po zakończeniu każdego z nich, oraz aby można było wysyłać pliki do 256 MiB (pliki powyżej 25 MiB wymagają tej aktualizacji).';

  @override
  String get maintenance_ux_target_label => 'Serwer docelowy';

  @override
  String get maintenance_ux_not_checked => 'Jeszcze niesprawdzono';

  @override
  String get maintenance_ux_not_checked_hint =>
      'Sprawdź serwer, aby rozpocząć. Sprawdzenie jest tylko do odczytu — nic nie zostanie zatrzymane ani zmienione.';

  @override
  String maintenance_ux_last_checked(String time) {
    return 'Ostatnia obserwacja: $time';
  }

  @override
  String get maintenance_ux_saved_record_banner =>
      'Zapisano z poprzedniej sesji — wymagane ponowne sprawdzenie bieżącego stanu serwera.';

  @override
  String get maintenance_ux_badge_not_checked => 'Jeszcze niesprawdzono';

  @override
  String get maintenance_ux_badge_checking => 'W toku';

  @override
  String get maintenance_ux_badge_ready_to_prepare => 'Gotowy do przygotowania';

  @override
  String get maintenance_ux_badge_busy => 'Serwer zajęty';

  @override
  String get maintenance_ux_badge_blocked => 'Niegotowy';

  @override
  String get maintenance_ux_badge_prepared => 'Pliki przygotowane';

  @override
  String get maintenance_ux_badge_restart_required => 'Wymagany restart';

  @override
  String get maintenance_ux_badge_awaiting_verify =>
      'Oczekiwanie na weryfikację';

  @override
  String get maintenance_ux_badge_voice_paused => 'Voice wstrzymany';

  @override
  String get maintenance_ux_badge_updated => 'Zaktualizowano';

  @override
  String get maintenance_ux_badge_rolled_back =>
      'Przywrócono poprzednią wersję';

  @override
  String get maintenance_ux_badge_cancelled => 'Aktualizacja anulowana';

  @override
  String get maintenance_ux_badge_uncertain => 'Wymagane sprawdzenie stanu';

  @override
  String get maintenance_ux_steps_heading => 'Kroki aktualizacji';

  @override
  String get maintenance_ux_step_check => 'Sprawdź';

  @override
  String get maintenance_ux_step_prepare => 'Przygotuj';

  @override
  String get maintenance_ux_step_install => 'Zainstaluj';

  @override
  String get maintenance_ux_step_restart => 'Restart i weryfikacja';

  @override
  String get maintenance_ux_step_restore_voice => 'Przywróć Voice';

  @override
  String get maintenance_ux_how_it_works =>
      'Jak to działa: Ares loguje się do serwera przez SSH i wykonuje każdy krok dopiero po Twojej zgodzie. Sprawdzenie niczego nie zmienia. Ustawienia, modele, czaty i pokoje zostają zachowane, a w razie problemu możesz przywrócić poprzednią wersję.';

  @override
  String get maintenance_ux_step_check_desc =>
      'sprawdza serwer bez zmieniania czegokolwiek i upewnia się, że nie trwają żadne czaty ani zadania.';

  @override
  String get maintenance_ux_step_prepare_desc =>
      'pobiera aktualizację i tworzy kopię obecnych plików. Serwer dalej działa.';

  @override
  String get maintenance_ux_step_install_desc =>
      'na chwilę zatrzymuje serwer i podmienia pliki na nowe.';

  @override
  String get maintenance_ux_step_restart_desc =>
      'ponownie uruchamia serwer i sprawdza, czy aktualizacja działa.';

  @override
  String maintenance_ux_progress_step(int step, int total) {
    return 'Krok $step z $total';
  }

  @override
  String get maintenance_ux_trust_title => 'Zaufać temu serwerowi?';

  @override
  String maintenance_ux_trust_body(String host) {
    return 'Ares po raz pierwszy łączy się z $host przez SSH, a Twoja bramka nie mogła potwierdzić, który to komputer. Oto odcisk klucza SSH serwera:';
  }

  @override
  String get maintenance_ux_trust_note =>
      'Aby go sprawdzić, uruchom na serwerze ssh-keygen -lf /etc/ssh/ssh_host_ed25519_key.pub. Ares zapamięta odpowiedź i zatrzyma się, jeśli klucz tego serwera kiedykolwiek się zmieni.';

  @override
  String get maintenance_ux_trust_accept => 'Zaufaj i kontynuuj';

  @override
  String get maintenance_ux_err_host_key_gateway_body =>
      'Serwer pod tym adresem nie jest komputerem, na którym działa Twoja bramka: jego klucz SSH nie pasuje do kluczy zgłaszanych przez bramkę. Ares przerwał przed zalogowaniem. Jeśli łączysz się z serwerem przez inny adres lub kontener, wpisz jego odcisk w oknie SSH.';

  @override
  String get maintenance_ux_err_host_key_changed_body =>
      'Klucz SSH tego serwera różni się od zatwierdzonego wcześniej. Może się tak zdarzyć po ponownej instalacji serwera, ale może też oznaczać, że ktoś przechwytuje połączenie. Ares przerwał przed zalogowaniem. Jeśli spodziewałeś się zmiany, wpisz nowy odcisk w oknie SSH.';

  @override
  String get maintenance_ux_phase_preparing =>
      'Przygotowywanie zweryfikowanego sprawdzenia...';

  @override
  String get maintenance_ux_phase_connecting => 'Łączenie przez SSH...';

  @override
  String get maintenance_ux_phase_sending => 'Wysyłanie żądania do serwera...';

  @override
  String get maintenance_ux_phase_waiting =>
      'Oczekiwanie na wynik z serwera...';

  @override
  String get maintenance_ux_phase_verifying =>
      'Weryfikacja działającego serwera...';

  @override
  String maintenance_ux_elapsed_seconds(int seconds) {
    return 'Upłynęło: ${seconds}s';
  }

  @override
  String get maintenance_ux_cta_check => 'Sprawdź serwer';

  @override
  String get maintenance_ux_cta_check_again => 'Sprawdź ponownie';

  @override
  String get maintenance_ux_cta_prepare => 'Przygotuj aktualizację';

  @override
  String get maintenance_ux_cta_prepare_voice => 'Wstrzymaj Voice i przygotuj';

  @override
  String get maintenance_ux_cta_install => 'Zatrzymaj serwer i zainstaluj';

  @override
  String get maintenance_ux_cta_restart => 'Uruchom ponownie i zweryfikuj';

  @override
  String get maintenance_ux_cta_restore_voice => 'Przywróć usługę Voice';

  @override
  String get maintenance_ux_cta_cancel_voice => 'Anuluj i przywróć Voice';

  @override
  String get maintenance_ux_cta_check_status => 'Sprawdź stan aktualizacji';

  @override
  String get maintenance_ux_cta_reconcile_voice =>
      'Sprawdź oczekujący stan Voice';

  @override
  String get maintenance_ux_cta_rollback => 'Przywróć poprzednie pliki';

  @override
  String get maintenance_ux_cta_restart_old => 'Uruchom poprzedni serwer';

  @override
  String get maintenance_ux_cta_finish =>
      'Zweryfikuj i zezwól na przyszłe aktualizacje';

  @override
  String get maintenance_ux_cta_recheck => 'Sprawdź ponownie';

  @override
  String get maintenance_ux_state_ready_prepare_body =>
      'Sprawdzenie powiodło się. Serwer jest gotowy do przygotowania aktualizacji bez zatrzymywania go i bez zmian w Core.';

  @override
  String get maintenance_ux_state_ready_prepare_voice_body =>
      'Sprawdzenie powiodło się. Usługa Voice jest bezczynna i można ją bezpiecznie wstrzymać. Przygotowanie nie zmienia plików Core.';

  @override
  String get maintenance_ux_state_busy_body =>
      'Hermes jest zajęty: na serwerze trwają czaty lub zadania, w tym czaty otwarte w tej aplikacji. Poczekaj, aż się skończą, i sprawdź ponownie. Nic nie zostało zatrzymane ani zmienione.';

  @override
  String get maintenance_ux_state_unsupported_body =>
      'Ta konfiguracja serwera nie jest gotowa na automatyczną aktualizację. Nic nie zatrzymano ani nie zmieniono.';

  @override
  String get maintenance_ux_state_staged_body =>
      'Pliki aktualizacji są przygotowane. Serwer działa bez zmian na poprzedniej wersji. Instalacja zatrzyma go na chwilę, a restart wymaga osobnej zgody.';

  @override
  String get maintenance_ux_state_staged_voice_note =>
      'Usługa Voice jest wstrzymana. Możesz teraz zainstalować albo anulować i przywrócić Voice bez zmian w Core.';

  @override
  String get maintenance_ux_state_voice_stopped_body =>
      'Voice został wstrzymany, ale przygotowanie odrzucono przed zmianą Core. Przywróć teraz Voice.';

  @override
  String get maintenance_ux_state_applied_body =>
      'Pliki aktualizacji są zainstalowane, a serwer jest offline. Zatwierdź restart, aby go uruchomić i zweryfikować.';

  @override
  String get maintenance_ux_state_activated_body =>
      'Serwer uruchomił się ponownie, ale nowa funkcja nie została jeszcze potwierdzona. Sprawdź stan aktualizacji — nie restartuj ponownie.';

  @override
  String get maintenance_ux_state_core_verified_voice_body =>
      'Aktualizacja serwera została zweryfikowana, ale Voice nadal jest wstrzymany. Przywróć Voice, aby zakończyć.';

  @override
  String get maintenance_ux_state_ready_body =>
      'Serwer jest zaktualizowany i zweryfikowany. Linki i kończenie zadań grupowych są gotowe.';

  @override
  String get maintenance_ux_state_ready_voice_note =>
      'Usługa Voice również została przywrócona i działa.';

  @override
  String get maintenance_ux_state_rolled_back_stopped_body =>
      'Przywrócono poprzednie pliki serwera. Serwer jest offline i nie został zaktualizowany. Uruchom poprzedni serwer, gdy będziesz gotowy.';

  @override
  String get maintenance_ux_state_rolled_back_running_body =>
      'Serwer działa na przywróconej poprzedniej wersji. Nowa aktualizacja nie jest zainstalowana.';

  @override
  String get maintenance_ux_state_cancelled_body =>
      'Aktualizacja anulowana przed zmianą Core. Poprzedni serwer i Voice działają.';

  @override
  String get maintenance_ux_state_pending_local_body =>
      'Na tym urządzeniu znaleziono wcześniejszy zapis aktualizacji. To zapis lokalny, nie bieżący stan — sprawdź stan aktualizacji przed kolejnym krokiem.';

  @override
  String get maintenance_ux_state_unknown_body =>
      'Nie udało się potwierdzić ostatniego kroku. Nie powtarzaj go. Sprawdź zapisane potwierdzenie na serwerze.';

  @override
  String get maintenance_ux_state_refused_body =>
      'Serwer odrzucił ten krok, aby chronić instalację. Sprawdź powód poniżej.';

  @override
  String maintenance_ux_ssh_body(String host) {
    return 'Zaloguj się do $host nazwą użytkownika i hasłem, których używasz do SSH na tym komputerze. Ares używa hasła jeden raz i nigdy go nie zapisuje.';
  }

  @override
  String maintenance_ux_ssh_host_helper(String host) {
    return 'Musi dokładnie odpowiadać hostowi: $host';
  }

  @override
  String maintenance_ux_confirm_target(String target) {
    return 'Cel: $target';
  }

  @override
  String get maintenance_ux_confirm_inspect =>
      'Wykonać sprawdzenie tylko do odczytu? Nic nie zostanie zatrzymane ani zmienione.';

  @override
  String get maintenance_ux_confirm_stage =>
      'Przygotować zweryfikowane kopie aktualizacji? Serwer pozostanie online, a Core bez zmian.';

  @override
  String get maintenance_ux_confirm_stage_voice =>
      'Wstrzymać bezczynną usługę Voice i przygotować kopie? Pliki Core nie zmienią się w tym kroku.';

  @override
  String get maintenance_ux_confirm_apply =>
      'Tymczasowo zatrzymać serwer i panel, aby zainstalować aktualizację? Ustawienia, modele i pokoje są zachowane. Restart wymaga osobnego potwierdzenia.';

  @override
  String get maintenance_ux_confirm_activate =>
      'Uruchomić ponownie serwer z nowymi plikami i zweryfikować zadania grupowe? Ustawienia, modele i pokoje pozostaną bez zmian.';

  @override
  String get maintenance_ux_confirm_restore_voice =>
      'Ponownie uruchomić usługę Voice i sprawdzić jej działanie?';

  @override
  String get maintenance_ux_confirm_cancel_voice =>
      'Anulować aktualizację bez zmian w Core i uruchomić ponownie Voice?';

  @override
  String get maintenance_ux_confirm_receipt =>
      'Odczytać zapisane potwierdzenie aktualizacji na serwerze? Tylko do odczytu — nic się nie zmieni.';

  @override
  String get maintenance_ux_confirm_reconcile_voice =>
      'Sprawdzić oczekujący krok Voice bez powtarzania go? Nic nie zostanie zatrzymane ani uruchomione.';

  @override
  String get maintenance_ux_confirm_rollback =>
      'Przywrócić poprzednie pliki Core i pozostawić serwer offline? Restart wymaga osobnego potwierdzenia.';

  @override
  String get maintenance_ux_confirm_restart_old =>
      'Uruchomić ponownie serwer z przywróconą poprzednią wersją? Nowa aktualizacja nie będzie aktywna.';

  @override
  String get maintenance_ux_confirm_renew =>
      'Zweryfikować zakończoną aktualizację i wyczyścić ten wpis? Nic nie zostanie zatrzymane ani zrestartowane.';

  @override
  String get maintenance_ux_err_wrong_host_title =>
      'Wpisano niewłaściwy host serwera';

  @override
  String maintenance_ux_err_wrong_host_body(String host) {
    return 'To połączenie wymaga dokładnie hosta $host. Wpisz $host w oknie SSH. Nie wprowadzono żadnych zmian.';
  }

  @override
  String get maintenance_ux_err_invalid_ssh_title => 'Nieprawidłowe dane SSH';

  @override
  String get maintenance_ux_err_invalid_ssh_body =>
      'Sprawdź host, port i nazwę użytkownika. Odcisk jest opcjonalny; jeśli go wpiszesz, musi mieć postać SHA256: i 43 znaki. Na serwerze nic nie zmieniono.';

  @override
  String get maintenance_ux_err_missing_password_title => 'Wymagane hasło SSH';

  @override
  String get maintenance_ux_err_missing_password_body =>
      'Wpisz hasło SSH, aby się połączyć. Hasła nigdy nie są zapisywane. Nic nie zmieniono.';

  @override
  String get maintenance_ux_err_host_key_title => 'Niezgodny odcisk klucza SSH';

  @override
  String get maintenance_ux_err_host_key_body =>
      'Klucz serwera nie pasuje do podanego odcisku. Zweryfikuj go przed kolejną próbą. Nic nie zmieniono.';

  @override
  String get maintenance_ux_err_auth_title => 'Logowanie SSH nie powiodło się';

  @override
  String get maintenance_ux_err_auth_body =>
      'Sprawdź nazwę użytkownika i hasło SSH oraz spróbuj ponownie. Nic nie zmieniono.';

  @override
  String get maintenance_ux_err_connection_title =>
      'Nie można połączyć z serwerem';

  @override
  String get maintenance_ux_err_connection_body_readonly =>
      'Sprawdź, czy serwer jest online i dostępny w sieci, i spróbuj ponownie. Nic nie zmieniono.';

  @override
  String get maintenance_ux_err_connection_body_uncertain =>
      'Połączenie zerwano po wysłaniu kroku. Nie zakładaj, że serwer pozostał bez zmian — sprawdź stan aktualizacji.';

  @override
  String get maintenance_ux_err_timeout_title =>
      'Przekroczono czas odpowiedzi serwera';

  @override
  String get maintenance_ux_err_timeout_body_readonly =>
      'Sprawdzenie przekroczyło limit czasu. Sprawdź sieć i spróbuj ponownie. Nic nie zmieniono.';

  @override
  String get maintenance_ux_err_timeout_body_uncertain =>
      'Upłynął limit czasu po wysłaniu żądania. Sprawdź stan aktualizacji przed kolejną akcją.';

  @override
  String get maintenance_ux_err_target_changed_title =>
      'Zmieniono cel SSH lub zapis';

  @override
  String get maintenance_ux_err_target_changed_body =>
      'Użyj tego samego hosta, portu, użytkownika i odcisku SSH co na początku lub sprawdź ponownie.';

  @override
  String get maintenance_ux_err_diff_release_title =>
      'Oczekuje aktualizacja z innej wersji';

  @override
  String get maintenance_ux_err_diff_release_body =>
      'Najpierw sprawdź stan aktualizacji, aby zakończyć wcześniejszy wpis.';

  @override
  String get maintenance_ux_err_blocked_title =>
      'Działanie zablokowane dla ochrony serwera';

  @override
  String get maintenance_ux_err_blocked_body =>
      'Zapisano już niezakończoną aktualizację. Sprawdź stan zamiast powtarzać krok.';

  @override
  String get maintenance_ux_err_voice_not_restored_title =>
      'Najpierw przywróć usługę Voice';

  @override
  String get maintenance_ux_err_voice_not_restored_body =>
      'Przywróć wstrzymaną usługę Voice przed zakończeniem tego wpisu.';

  @override
  String get maintenance_ux_err_unverified_title =>
      'Nie można zweryfikować działającego serwera';

  @override
  String get maintenance_ux_err_unverified_body =>
      'Nie udało się potwierdzić procesu serwera. Sprawdź stan po zakończeniu uruchamiania.';

  @override
  String get maintenance_ux_err_malformed_title =>
      'Nie można zweryfikować odpowiedzi serwera';

  @override
  String get maintenance_ux_err_malformed_body_readonly =>
      'Serwer zwrócił nieczytelne lub niezgodne potwierdzenie. Nic nie zmieniono.';

  @override
  String get maintenance_ux_err_malformed_body_uncertain =>
      'Po wysłaniu kroku serwer zwrócił nieczytelne potwierdzenie. Sprawdź stan przed kontynuowaniem.';

  @override
  String get maintenance_ux_err_stale_title =>
      'Zmieniło się aktywne połączenie serwera';

  @override
  String get maintenance_ux_err_stale_body =>
      'Wróć do Wtyczek serwera i otwórz ten ekran ponownie dla bieżącego serwera.';

  @override
  String get maintenance_ux_err_unknown_title => 'Coś poszło nie tak';

  @override
  String get maintenance_ux_err_unknown_body_readonly =>
      'Nie udało się ukończyć sprawdzenia. Nie wprowadzono zmian. Poniżej możesz skopiować bezpieczny raport diagnostyczny.';

  @override
  String get maintenance_ux_err_unknown_body_uncertain =>
      'Krok zakończył się bez potwierdzenia. Sprawdź stan aktualizacji przed kontynuowaniem.';

  @override
  String get maintenance_ux_reason_busy =>
      'Na serwerze lub w usłudze Voice nadal trwają czaty lub zadania.';

  @override
  String get maintenance_ux_reason_restarting =>
      'Hermes uruchamia się ponownie na serwerze. Aktualizacja poczeka, aż wróci i nic nie będzie działać.';

  @override
  String get maintenance_ux_reason_other_gateway =>
      'Na tym serwerze działa inny proces bramy.';

  @override
  String get maintenance_ux_reason_unsupported_env =>
      'Ta instalacja lub menedżer usług nie obsługuje automatycznych aktualizacji.';

  @override
  String get maintenance_ux_reason_baseline =>
      'Obecne pliki serwera nie odpowiadają oczekiwanej wersji bazowej.';

  @override
  String get maintenance_ux_reason_lifecycle =>
      'Serwer nie potwierdził poprawnego zatrzymania lub uruchomienia.';

  @override
  String get maintenance_ux_reason_voice_unavail =>
      'Nie udało się automatycznie sterować usługą Voice.';

  @override
  String get maintenance_ux_reason_generic =>
      'Serwer odrzucił ten krok, aby chronić konfigurację.';

  @override
  String get maintenance_ux_details_title =>
      'Szczegóły techniczne i odzyskiwanie';

  @override
  String get maintenance_ux_copy_diagnostic => 'Kopiuj raport diagnostyczny';

  @override
  String get maintenance_ux_diagnostic_copied =>
      'Skopiowano raport diagnostyczny (bez haseł).';

  @override
  String get maintenance_ux_details_version => 'Wersja aktualizacji';

  @override
  String get maintenance_ux_details_action_id => 'ID akcji';

  @override
  String get maintenance_ux_details_raw_state => 'Surowy stan';

  @override
  String get maintenance_ux_details_raw_code => 'Kod diagnostyczny';

  @override
  String get maintenance_ux_details_recovery => 'Akcje odzyskiwania';

  @override
  String get whats_new_533_guided_maintenance =>
      'Prowadzona konserwacja serwera przez zweryfikowane SSH pokazuje teraz rzeczywisty postęp kroków, jasne wyjaśnienia błędów i bezpieczną kolejną czynność, z zachowaniem wyraźnej zgody na każdy krok.';

  @override
  String get whats_new_533_group_labels_files =>
      'Czaty grupowe wyświetlają teraz dokładnie etykiety autorów przekazane przez serwer oraz prezentują pliki grupowe jako karty z opcjami Zapisz i Udostępnij.';

  @override
  String get ng_room_sender_automated => 'Automatyczna aktualizacja';

  @override
  String get ng_room_sender_unknown => 'Nieznany nadawca';

  @override
  String get ng_room_media_unavailable => 'Plik niedostępny';

  @override
  String get ng_room_media_unavailable_origin =>
      'Plik od tego nadawcy jest niedostępny w tej bramce.';

  @override
  String get attachment_unauthorized =>
      'Brak uprawnień do pobrania tego pliku.';

  @override
  String get attachment_not_found => 'Nie znaleziono pliku w bramce.';

  @override
  String get attachment_download_cancelled => 'Anulowano pobieranie.';

  @override
  String get attachment_cancel_download => 'Anuluj pobieranie';

  @override
  String get attachment_save_file => 'Zapisz plik';

  @override
  String attachment_kanban_label(String id) {
    return 'Załącznik Kanban #$id';
  }

  @override
  String ng_board_upload_too_large(int limitMb) {
    return 'Plik przekracza limit wysyłania $limitMb MB.';
  }

  @override
  String ng_board_upload_memory_limit(int limitMb) {
    return 'Ta przeglądarka może wysyłać w pamięci tylko pliki do $limitMb MB.';
  }

  @override
  String get whats_new_534_free_models_deadline =>
      'Sprawdzanie bezpłatnych modeli w tle zatrzymuje się teraz czysto po upływie limitu czasu, bez wysyłania dodatkowych zapytań do botów.';

  @override
  String get whats_new_534_video_cleanup =>
      'Podglądy wideo bezpiecznie usuwają swoje pliki tymczasowe.';

  @override
  String get whats_new_535_gateway_html_preview =>
      'Pliki HTML utworzone przez agenta na serwerze Hermes otwierają się teraz w izolowanym podglądzie Ares zamiast wyświetlać błąd.';

  @override
  String get whats_new_535_status_bar_collapse =>
      'Wyłączenie zużycia kontekstu w ustawieniach paska stanu ukrywa teraz wskaźnik i jego szczegóły. Gdy wszystkie elementy stanu są wyłączone, pasek stanu nie zajmuje miejsca.';

  @override
  String get whats_new_535_custom_headers_auth =>
      'Niestandardowe nagłówki żądań dodane dla bramy są teraz wysyłane także podczas odświeżania tokenu logowania, awaryjnego sprawdzania stanu oraz logowania hasłem.';

  @override
  String get whats_new_536_context_meter_default =>
      'Wskaźnik kontekstu znów jest domyślnie widoczny. Nadal możesz go ukryć w Status w menu +, a Ares zapamięta Twój wybór.';

  @override
  String get whats_new_536_status_chips_keyboard =>
      'Etykiety stanu nad polem wiadomości nie są już ucinane przy otwartej klawiaturze. Gdy brakuje miejsca, wiersz jest ukrywany do czasu zamknięcia klawiatury.';

  @override
  String get whats_new_536_server_update_ssh =>
      'Aktualizacja serwera nie wymaga już odcisku SSH: Ares potwierdza serwer przez bramkę albo pyta Cię raz. Każdy krok wyjaśnia, co robi, a postęp pokazuje ten sam pasek co wskaźnik kontekstu.';

  @override
  String get whats_new_537_enter_sends =>
      'Enter wysyła teraz wiadomość za każdym razem, także w czatach grupowych, a Shift+Enter dodaje nowy wiersz. Aby Enter dodawał nowy wiersz, włącz to w Ustawieniach, w sekcji Skróty klawiszowe.';

  @override
  String get whats_new_537_send_button_spacing =>
      'Przycisk wysyłania nie dotyka już krawędzi pola wiadomości.';

  @override
  String get ng_booster_title => 'Wzmacniacz limitów';

  @override
  String ng_booster_intro(int hours) {
    return 'Gdy limit subskrypcji odnawia się w ciągu $hours godz. i wciąż coś w nim zostało, brama ustawia ten model jako domyślny z wysokim wysiłkiem, a potem wraca do poprzedniego, gdy limit się wyczerpie lub odnowi.';
  }

  @override
  String get ng_booster_state_boosting => 'Wzmacnianie';

  @override
  String get ng_booster_state_watching => 'Obserwowanie';

  @override
  String get ng_booster_state_observe => 'Tylko obserwacja';

  @override
  String get ng_booster_state_paused => 'Wstrzymano';

  @override
  String get ng_booster_pause => 'Wstrzymaj';

  @override
  String get ng_booster_resume => 'Wznów';

  @override
  String get ng_booster_paused_toast => 'Wzmacniacz wstrzymany.';

  @override
  String get ng_booster_resumed_toast => 'Wzmacniacz wznowiony.';

  @override
  String get ng_booster_action_failed =>
      'Nie udało się zmienić wzmacniacza. Spróbuj ponownie.';

  @override
  String get ng_booster_unavailable =>
      'Nie udało się wczytać wzmacniacza limitów.';

  @override
  String ng_booster_active(String model, String effort) {
    return 'Używa $model z wysiłkiem $effort';
  }

  @override
  String ng_booster_active_reason(String window, String percent, String time) {
    return '$window: zostało $percent%, odnowienie $time';
  }

  @override
  String ng_booster_returns_to(String model) {
    return 'Potem powrót do $model';
  }

  @override
  String get ng_booster_not_run =>
      'Wzmacniacz nie działał jeszcze na tej bramie.';

  @override
  String get ng_booster_observe_note =>
      'Tylko obserwacja: zapisuje, co by zrobił, i nie zmienia modelu domyślnego.';

  @override
  String get ng_booster_usage_stale =>
      'Brak danych o użyciu lub są nieaktualne, więc nowe wzmocnienie się nie rozpocznie.';

  @override
  String ng_booster_error(String message) {
    return 'Ostatnie uruchomienie zgłosiło problem: $message';
  }

  @override
  String get ng_booster_watched => 'Obserwowane limity';

  @override
  String get ng_booster_eligible => 'Gotowy';

  @override
  String ng_booster_left(String percent) {
    return 'Zostało $percent%';
  }

  @override
  String ng_booster_resets(String time) {
    return 'odnowienie $time';
  }

  @override
  String get ng_booster_unknown => 'nieznany';

  @override
  String get ng_booster_recent => 'Ostatnie zmiany';

  @override
  String get ng_booster_event_start => 'Wzmocniono';

  @override
  String get ng_booster_event_switch => 'Przełączono';

  @override
  String get ng_booster_event_revert => 'Przywrócono';

  @override
  String get ng_booster_event_abandon => 'Zachowano Twoją zmianę';

  @override
  String get ng_booster_event_heal => 'Przywrócono wysiłek';

  @override
  String get ng_booster_event_would => 'Wzmocniłby';

  @override
  String get ng_booster_event_error => 'Problem';

  @override
  String get ng_boosterhost_title => 'Wzmacniacz limitów';

  @override
  String get ng_boosterhost_intro =>
      'Instaluje wzmacniacz limitów na serwerze tej bramy przez SSH, tak jak konserwacja serwera aktualizuje Core czatu grupowego. Działa co 5 minut, startuje w trybie obserwacji i zmienia model domyślny dopiero po włączeniu. Obserwowane limity ustawia się w jego pliku ustawień na serwerze.';

  @override
  String get ng_boosterhost_card_body =>
      'Najpierw zużywa limity subskrypcji, które zaraz się odnowią. Zainstaluj, zaktualizuj lub włącz go przez SSH.';

  @override
  String get ng_boosterhost_open => 'Skonfiguruj';

  @override
  String get ng_boosterhost_not_checked =>
      'Jeszcze nie sprawdzono. „Sprawdź serwer” łączy się przez SSH i niczego nie zmienia.';

  @override
  String get ng_boosterhost_check => 'Sprawdź serwer';

  @override
  String get ng_boosterhost_install => 'Zainstaluj';

  @override
  String get ng_boosterhost_update => 'Zaktualizuj';

  @override
  String get ng_boosterhost_activate => 'Włącz';

  @override
  String get ng_boosterhost_activate_title => 'Włączyć wzmacniacz?';

  @override
  String get ng_boosterhost_activate_body =>
      'Od teraz serwer sam zmienia swój model domyślny, gdy limit zaraz się odnowi, a potem przywraca poprzedni. Możesz go wstrzymać na stronie Modele.';

  @override
  String get ng_boosterhost_remove => 'Usuń';

  @override
  String get ng_boosterhost_remove_title => 'Usunąć wzmacniacz limitów?';

  @override
  String get ng_boosterhost_remove_body =>
      'Najpierw cofane jest trwające wzmocnienie, więc model domyślny wraca do poprzedniego. Ustawienia i dziennik zmian zostają na serwerze.';

  @override
  String ng_boosterhost_installed(String version) {
    return 'Zainstalowano: $version';
  }

  @override
  String get ng_boosterhost_not_installed => 'Nie zainstalowano';

  @override
  String ng_boosterhost_update_available(String version) {
    return 'Dostępna jest aktualizacja ($version).';
  }

  @override
  String get ng_boosterhost_unmanaged =>
      'Jest tu kopia zainstalowana poza Ares. Instalacja ją zastąpi, a starą kopię zostawi na serwerze.';

  @override
  String ng_boosterhost_schedule(String state) {
    return 'Harmonogram: $state';
  }

  @override
  String get ng_boosterhost_sched_loaded => 'działa co 5 minut';

  @override
  String get ng_boosterhost_sched_stopped => 'zainstalowany, ale nie działa';

  @override
  String get ng_boosterhost_sched_missing => 'nie skonfigurowano';

  @override
  String get ng_boosterhost_sched_unsupported =>
      'ten serwer nie ma ani launchd, ani systemd';

  @override
  String ng_boosterhost_mode(String mode) {
    return 'Tryb: $mode';
  }

  @override
  String get ng_boosterhost_mode_active => 'Aktywny';

  @override
  String ng_boosterhost_rules(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Obserwuje $count limitu',
      many: 'Obserwuje $count limitów',
      few: 'Obserwuje $count limity',
      one: 'Obserwuje 1 limit',
      zero: 'Brak obserwowanych limitów',
    );
    return '$_temp0';
  }

  @override
  String get ng_boosterhost_no_rules =>
      'Dodaj reguły w ~/.hermes/plugin-data/model-booster/settings.json na serwerze, aby wybrać obserwowane limity.';

  @override
  String ng_boosterhost_main_model(String model) {
    return 'Model domyślny: $model';
  }

  @override
  String get ng_boosterhost_working => 'Trwa praca na serwerze…';

  @override
  String get ng_boosterhost_done => 'Gotowe.';

  @override
  String get ng_boosterhost_err_connect =>
      'Nie udało się połączyć przez SSH. Sprawdź host, port, nazwę użytkownika, hasło i odcisk.';

  @override
  String get ng_boosterhost_err_details =>
      'Te dane SSH są nieprawidłowe. Sprawdź host, nazwę użytkownika i odcisk (SHA256:…).';

  @override
  String get ng_boosterhost_err_unreachable =>
      'Serwer nie odpowiedział pod tym adresem i portem.';

  @override
  String get ng_boosterhost_err_host_key =>
      'Klucz hosta serwera się nie zgadza. Niczego nie wysłano.';

  @override
  String get ng_boosterhost_err_receipt =>
      'Odpowiedź serwera nie pasuje do tego żądania, więc niczego nie zakładamy. Sprawdź serwer ponownie.';

  @override
  String get ng_boosterhost_err_hermes =>
      'Nie znaleziono Hermes w folderze domowym tego konta na serwerze.';

  @override
  String get ng_boosterhost_err_busy =>
      'Na serwerze trwa inna zmiana wzmacniacza. Spróbuj ponownie za chwilę.';

  @override
  String get ng_boosterhost_err_enable =>
      'Wtyczka została skopiowana, ale Hermes nie mógł jej włączyć.';

  @override
  String get ng_boosterhost_err_import =>
      'Wtyczki nie udało się uruchomić z Pythonem Hermes na tym serwerze. Niczego nie zmieniono.';

  @override
  String get ng_boosterhost_err_not_installed =>
      'Wzmacniacz nie jest zainstalowany na tym serwerze.';

  @override
  String get ng_boosterhost_err_settings =>
      'Ustawienia wzmacniacza na serwerze są nieprawidłowe.';

  @override
  String ng_boosterhost_err_other(String code) {
    return 'Serwer nie mógł tego dokończyć ($code).';
  }

  @override
  String get whats_new_538_quota_booster =>
      'Wzmacniacz limitów: serwer może przełączyć się na model subskrypcji, którego limit zaraz się odnowi, używać go z wysokim wysiłkiem, aż limit się wyczerpie lub odnowi, a potem wrócić do poprzedniego. Skonfiguruj go w Więcej › Wtyczki serwera, a obserwuj lub wstrzymuj na stronie Modele.';

  @override
  String get maint_queue_cta_run_when_idle =>
      'Uruchom, gdy serwer będzie bezczynny';

  @override
  String get maint_queue_cta_cancel => 'Anuluj zaplanowaną aktualizację';

  @override
  String get maint_queue_confirm_title =>
      'Uruchomić aktualizację w bezczynności?';

  @override
  String get maint_queue_confirm_body =>
      'Ares będzie sprawdzać serwer co 5 minut i zainstaluje aktualizację, gdy nic nie będzie działać (brama uruchomi się krótko ponownie). Jeśli aktualizacja nie przejdzie weryfikacji, zostanie automatycznie cofnięta. Kolejka wygasa po 7 dniach i usuwa się po zakończeniu.';

  @override
  String get maint_queue_confirm_cancel_title =>
      'Anulować zaplanowaną aktualizację?';

  @override
  String get maint_queue_confirm_cancel_body =>
      'Usunąć zaplanowane zadanie aktualizacji z serwera? Nic nie zostało zatrzymane ani zmienione.';

  @override
  String get maint_queue_voice_checkbox =>
      'Wstrzymaj także bezczynną usługę Voice podczas aktualizacji, a potem uruchom ją ponownie';

  @override
  String get maint_queue_badge_waiting => 'Oczekiwanie na bezczynność';

  @override
  String get maint_queue_badge_running => 'Trwa aktualizacja';

  @override
  String get maint_queue_badge_failed =>
      'Zaplanowana aktualizacja nie powiodła się';

  @override
  String get maint_queue_badge_expired => 'Kolejka wygasła';

  @override
  String get maint_queue_badge_cancelled => 'Kolejka anulowana';

  @override
  String get maint_queue_waiting_title => 'Oczekiwanie na bezczynność serwera';

  @override
  String get maint_queue_waiting_body =>
      'Serwer sprawdza stan co 5 minut i zainstaluje aktualizację automatycznie, gdy nic nie będzie uruchomione, a następnie usunie to zadanie.';

  @override
  String get maint_queue_running_body =>
      'Serwer jest bezczynny i właśnie instaluje aktualizację. Sprawdź status ponownie za chwilę.';

  @override
  String maint_queue_last_checked(String time) {
    return 'Ostatnie sprawdzenie: $time';
  }

  @override
  String maint_queue_waiting_reason(String reason) {
    return 'Powód oczekiwania: $reason';
  }

  @override
  String maint_queue_expires(String time) {
    return 'Wygasa: $time';
  }

  @override
  String get maint_queue_outcome_done =>
      'Zaplanowana aktualizacja zakończyła się automatycznie i usunęła zadanie z harmonogramu.';

  @override
  String maint_queue_outcome_failed(String reason) {
    return 'Zaplanowana aktualizacja zatrzymała się i usunęła zadanie z harmonogramu. $reason';
  }

  @override
  String get maint_queue_outcome_expired =>
      'Zaplanowana aktualizacja wygasła po 7 dniach bez okna bezczynności i usunęła zadanie z harmonogramu. Nic nie zostało zmienione.';

  @override
  String get maint_queue_outcome_cancelled =>
      'Zaplanowana aktualizacja została anulowana, a zadanie usunięte z harmonogramu. Nic nie zostało zmienione.';

  @override
  String get maint_queue_details_state => 'Stan kolejki';

  @override
  String get whats_new_539_run_when_idle =>
      'Konserwacja serwera może teraz poczekać i automatycznie zainstalować aktualizację czatów grupowych, gdy na serwerze nic nie działa.';

  @override
  String get ng_sidebar_shortcuts_title => 'Skróty na pasku bocznym';

  @override
  String get ng_sidebar_shortcuts_subtitle =>
      'Wybierz cztery skróty nad pozycjami Więcej i Ustawienia. Możesz też przytrzymać skrót na pasku bocznym.';

  @override
  String get ng_sidebar_shortcuts_change => 'Zmień skrót';

  @override
  String get ng_sidebar_shortcuts_fixed =>
      'Więcej i Ustawienia zawsze zostają na pasku bocznym.';

  @override
  String get ng_sidebar_shortcuts_reset => 'Przywróć domyślne';

  @override
  String ng_sidebar_shortcuts_slot(int number) {
    return 'Skrót $number';
  }

  @override
  String get ng_bubbles_setting_title => 'Osobny dymek dla każdej wiadomości';

  @override
  String get ng_bubbles_setting_subtitle =>
      'Pokazuj każdą wiadomość wysłaną przez asystenta między wywołaniami narzędzi w osobnym dymku z własnym przyciskiem Kopiuj. Kopiuj wszystko zostaje w menu ⋯ odpowiedzi.';

  @override
  String get ng_bubbles_copy_all => 'Kopiuj wszystko';

  @override
  String get ng_bubbles_more_actions => 'Więcej działań';

  @override
  String get ng_bubbles_react => 'Zareaguj';

  @override
  String get ng_bubbles_reaction_thumbs_up => 'Kciuk w górę';

  @override
  String get ng_bubbles_reaction_thumbs_down => 'Kciuk w dół';

  @override
  String get ng_bubbles_reaction_done => 'Załatwione';

  @override
  String get ng_bubbles_reaction_looking => 'Przyglądam się';

  @override
  String get ng_bubbles_reaction_question => 'Pytanie';

  @override
  String get whats_new_5310_sidebar_shortcuts =>
      'Wybierz, co otwierają skróty na pasku bocznym, np. Kanban lub Agenci: przytrzymaj skrót albo przejdź do Ustawienia › Czat i sesje.';

  @override
  String get whats_new_5310_run_when_idle_sign_in =>
      'Opcja „Uruchom, gdy serwer będzie bezczynny” pojawia się teraz także na serwerach, których panel wymaga logowania.';

  @override
  String get whats_new_540_toolbar =>
      'Pasek narzędzi czatu: wybierz w Ustawienia › Czat, które akcje mają być widoczne jako ikony. Dopóki nie wybierzesz, wszystkie są w menu; tam też możesz przywrócić stary układ.';

  @override
  String get whats_new_540_push_previews =>
      'Powiadomienia push z serwera mogą pokazywać początek odpowiedzi. Podgląd wiadomości wyłączysz lub dopuścisz na ekranie blokady w Ustawienia › Powiadomienia.';

  @override
  String get whats_new_540_scroll =>
      'Odpowiedzi nie migają już podczas strumieniowania, a nowa odpowiedź zatrzymuje się na pierwszym wierszu z przyciskiem Przejdź do najnowszych (Ustawienia › Czat).';

  @override
  String get whats_new_540_bubbles =>
      'Opcjonalny osobny dymek dla każdej wiadomości w odpowiedzi (Ustawienia › Wygląd), a reakcje emoji są teraz pod jednym przyciskiem Zareaguj.';

  @override
  String get whats_new_540_read_aloud =>
      'Czytanie na głos zaczyna się szybciej przy długich odpowiedziach, można je wstrzymać i wznowić, podświetla czytane zdanie i podaje przyczynę błędu.';

  @override
  String get whats_new_540_questions =>
      'Pytania od Hermes zostają na ekranie, dopóki na nie nie odpowiesz, a karty podagentów i aktywne workery już się nie zawieszają.';

  @override
  String get whats_new_540_render =>
      'Odpowiedzi zawierające tylko [SILENT] są ukrywane. Nowe przełączniki dla składu wzorów matematycznych i dla linków do sesji w czacie (Ustawienia › Czat).';

  @override
  String get whats_new_540_look =>
      'Nowy akcent Jak w systemie, większe obszary dotyku, opcja skalowania ikon razem z rozmiarem tekstu, a zapisanym bramom można teraz zmieniać nazwy.';

  @override
  String get whats_new_540_tailnet =>
      'Połączenia korzystające z wbudowanego Tailscale działają teraz dla czatu i głosu, a komunikat o niedostępności Kanban można zamknąć lub wyłączyć.';

  @override
  String get whats_new_540_car =>
      'Gdy samochód jest połączony, odpowiedzi trafiają do niego i są czytane na głos, nawet gdy Ares jest otwarty na telefonie (Ustawienia › Powiadomienia).';

  @override
  String get whats_new_541_server_update_retry =>
      'Aktualizacja serwera: jeśli serwer stanie się zajęty tuż przed instalacją aktualizacji, Ares teraz czeka i próbuje ponownie, zamiast kończyć błędem.';

  @override
  String get room_tasks_open => 'Zadania grupy';

  @override
  String get room_tasks_title => 'Zadania w tej grupie';

  @override
  String get room_tasks_section_open => 'W toku';

  @override
  String get room_tasks_assign => 'Przypisz do';

  @override
  String get room_tasks_reassign => 'Przypisz ponownie do';

  @override
  String get room_tasks_reassign_running =>
      'To zadanie jest w trakcie wykonywania. Ponowne przypisanie zatrzyma pracę obecnego agenta i przekaże zadanie nowemu agentowi.';

  @override
  String get room_tasks_delete_running =>
      'To zadanie jest uruchomione. Usunięcie go zatrzymuje bieżącą pracę agenta i trwale usuwa zadanie.';

  @override
  String room_tasks_assigned_to(String name) {
    return 'Przypisane do: $name';
  }

  @override
  String room_tasks_assigned_ok(String name) {
    return 'Teraz przypisane do: $name.';
  }

  @override
  String get room_tasks_no_agents =>
      'Żaden inny agent w tej grupie nie może przejąć tego zadania';

  @override
  String get room_tasks_block_reason => 'Dlaczego jest zablokowane';

  @override
  String get room_tasks_no_reason => 'Nie podano powodu.';

  @override
  String get room_tasks_note_hint => 'Twoje rozwiązanie lub decyzja';

  @override
  String room_tasks_note_hint_for(String name) {
    return 'Twoje rozwiązanie lub decyzja dla: $name';
  }

  @override
  String get room_tasks_note_explain =>
      'Twoja odpowiedź zostanie dodana do zadania. Przypisany agent przeczyta ją po wznowieniu zadania.';

  @override
  String get room_tasks_blocked_unassigned =>
      'Nikt nie jest przypisany. Przypisz agenta, aby Twoja odpowiedź do kogoś dotarła.';

  @override
  String get room_tasks_send_only => 'Wyślij, zostaw zablokowane';

  @override
  String get room_tasks_send_unblock => 'Wyślij i odblokuj';

  @override
  String get room_tasks_unblock => 'Odblokuj';

  @override
  String get room_tasks_unblocked => 'Odblokowano.';

  @override
  String room_tasks_sent_only(String name) {
    return 'Wysłano do: $name. Zadanie nadal jest zablokowane.';
  }

  @override
  String get room_tasks_sent_only_unassigned =>
      'Dodano do zadania. Nadal jest zablokowane.';

  @override
  String room_tasks_sent_unblocked(String name) {
    return 'Wysłano do: $name i odblokowano.';
  }

  @override
  String get room_tasks_sent_unblocked_unassigned =>
      'Dodano do zadania i odblokowano.';

  @override
  String get room_tasks_sent_not_unblocked =>
      'Twoja odpowiedź została zapisana, ale zadania nie udało się odblokować. Stuknij ponownie, aby spróbować jeszcze raz; nie zostanie wysłana dwukrotnie.';

  @override
  String get room_tasks_no_longer_blocked =>
      'To zadanie nie jest już zablokowane. Niczego nie wysłano.';

  @override
  String get room_tasks_action_failed =>
      'Nie udało się. Niczego nie zmieniono.';

  @override
  String get whats_new_550_group_tasks =>
      'Zadania grupy: stuknij przycisk zadań u góry czatu grupowego, aby zobaczyć każde zadanie i to, kto się nim zajmuje. Zablokowane zadania są oznaczone na czerwono i możesz od razu na nie odpowiedzieć oraz je odblokować. Możesz też przypisywać agentów lub zmieniać przypisanie.';

  @override
  String get whats_new_551_tailscale =>
      'Wbudowany Tailscale: jeśli pierwsze sprawdzenie serwera się nie powiedzie, Ares zachowuje miejsce tego urządzenia w Twoim tailnecie, więc ponowna próba nie wymaga już nowego klucza uwierzytelniającego. Połączenie działa też, gdy Ares jest w tle, a odrzucony klucz jest teraz wyraźnie zgłaszany.';

  @override
  String get whats_new_556_groups_models =>
      'Czaty grupowe otwierają się bez czekania na opcjonalne szczegóły, a przyjęte wiadomości pojawiają się od razu. W obu selektorach można wpisać własny ID modelu. Także czaty według projektu, załączniki w kolejce i kopia ustawień.';

  @override
  String get whats_new_555_reliability =>
      'Wysyłaj wiadomości i od razu przygotowuj kolejny szkic, z bezpieczniejszym przywracaniem po odmowie. Dyskretniejsze raporty procesów, przyrostowe wyświetlanie czatu i mniej powtarzanych powiadomień; wcześniejsze funkcje pozostają.';

  @override
  String get whats_new_554_commands =>
      'Polecenia ze ukośnikiem: /discard rozwiązuje tury utracone podczas ponownego uruchomienia Hermes bez ponownego wysyłania, /queue używa współdzielonej kolejki serwera, a kolejne skróty edytora otwierają Clear, Retry, Compress, History, Export, Branch, Rewind i Checkpoints.';

  @override
  String get whats_new_552_first_run =>
      'Pierwsze uruchomienie z przewodnikiem: wybierz, gdzie działa Hermes, zainstaluj go na komputerze przez SSH, polecenie lub kod QR, a następnie połącz Nous Portal i skonfiguruj pierwszego agenta.';

  @override
  String get whats_new_552_existing =>
      'Bezpieczna konfiguracja: jeśli Hermes jest już zainstalowany, Ares pozostawia go bez zmian — bez ponownej instalacji, zmiany hasła i restartu. Istniejący SOUL agenta również zostaje zachowany.';

  @override
  String get whats_new_552_nous =>
      'Logowanie do Nous odświeża się po powrocie z przeglądarki bez restartowania Ares. Na komputerze konfiguracja używa przeglądarki systemowej i przycisku Kopiuj zamiast mobilnego arkusza udostępniania.';

  @override
  String get whats_new_552_delete_tasks =>
      'Zadania grupy: usuń zadanie z jego menu, z potwierdzeniem i ostrzeżeniem, jeśli nadal jest uruchomione.';

  @override
  String get whats_new_550_asks_you =>
      'Wzmianki: @nazwy agentów są wyróżniane w czacie, a odpowiedź, która o coś Cię pyta lub czeka na Twoją decyzję, dostaje oznaczenie „Pyta Cię”. Oznaczenie można wyłączyć w Ustawieniach.';

  @override
  String get whats_new_550_groups_profiles =>
      'Grupy: grupa należąca do innego profilu na Twoim serwerze, na przykład utworzona w aplikacji Hermes na komputer, pojawia się teraz na liście grup.';

  @override
  String get whats_new_550_local_hermes =>
      'Local Hermes (eksperymentalne): Hermes może teraz działać na tym urządzeniu, bez konfigurowania serwera. Otwórz Local Hermes w Ustawieniach, aby go uruchomić.';

  @override
  String get ng_message_asks_you => 'Pyta ciebie';

  @override
  String get ng_asks_you_highlight => 'Wyróżniaj wiadomości, które cię pytają';

  @override
  String get ng_asks_you_highlight_summary =>
      'Oznacza odpowiedź, która wymaga decyzji albo na ciebie czeka.';

  @override
  String get ng_fr_tagline =>
      'Twój agent Hermes — na tym urządzeniu i wszędzie, gdzie pracujesz.';

  @override
  String get ng_fr_get_started => 'Rozpocznij';

  @override
  String get ng_fr_existing => 'Już korzystam z Hermes';

  @override
  String get ng_fr_welcome_footnote =>
      'Ares to niezależna aplikacja dla Hermes Agent od Nous Research.';

  @override
  String get ng_fr_where_title => 'Gdzie ma działać Hermes?';

  @override
  String get ng_fr_where_body =>
      'Hermes to agent, a Ares pozwala Ci z nim rozmawiać. Więcej miejsc dodasz później.';

  @override
  String get ng_fr_where_phone => 'Na tym telefonie';

  @override
  String get ng_fr_where_phone_body =>
      'Prywatnie i offline. Dodaj Nous Portal, aby korzystać z narzędzi i większych modeli.';

  @override
  String get ng_fr_where_computer => 'Na moim komputerze';

  @override
  String get ng_fr_where_computer_body =>
      'Zainstaluj Hermes na komputerze Mac, Linux lub Windows. Ares może to zrobić przez SSH.';

  @override
  String get ng_fr_where_server => 'Już działa';

  @override
  String get ng_fr_where_server_body =>
      'Połącz się z Hermes na serwerze, przez Tailscale lub adres HTTPS.';

  @override
  String get ng_fr_install_title => 'Zainstaluj Hermes na komputerze';

  @override
  String get ng_fr_tab_ssh => 'Zainstaluj za mnie';

  @override
  String get ng_fr_tab_command => 'Polecenie';

  @override
  String get ng_fr_tab_qr => 'Kod QR';

  @override
  String get ng_fr_ssh_body =>
      'Ares zaloguje się na Twój komputer Mac lub Linux przez SSH, uruchomi oficjalny instalator Hermes i skonfiguruje logowanie dla tego telefonu. Potrwa to około pięciu minut.';

  @override
  String get ng_fr_ssh_mac =>
      'Mac: włącz „Zdalne logowanie” w Ustawienia systemowe, Ogólne, Udostępnianie.';

  @override
  String get ng_fr_ssh_linux =>
      'Linux: serwer SSH musi być uruchomiony. Windows: użyj zamiast tego polecenia.';

  @override
  String get ng_fr_ssh_button => 'Zainstaluj przez SSH';

  @override
  String get ng_fr_ssh_dialog_body =>
      'Zaloguj się nazwą użytkownika i hasłem z tego komputera. Ares używa hasła raz i nigdy go nie zapisuje.';

  @override
  String get ng_fr_ssh_host_helper =>
      'Nazwa lub lokalny adres komputera, np. 192.168.1.20 albo my-mac.local.';

  @override
  String get ng_fr_step_connecting => 'Łączenie przez SSH';

  @override
  String get ng_fr_step_checking => 'Sprawdzanie instalacji Hermes';

  @override
  String get ng_fr_step_installing => 'Instalowanie Hermes (kilka minut)';

  @override
  String get ng_fr_step_sign_in => 'Konfigurowanie logowania na tym telefonie';

  @override
  String get ng_fr_step_opening => 'Uruchamianie Hermes w Twojej sieci';

  @override
  String ng_fr_ssh_done(String host) {
    return 'Hermes jest zainstalowany i działa na $host.';
  }

  @override
  String get ng_fr_ssh_connect => 'Połącz';

  @override
  String get ng_fr_ssh_log =>
      'Szczegóły znajdziesz w ~/.hermes/logs/ares-install.log na tym komputerze.';

  @override
  String get ng_fr_err_unsupported_os =>
      'Ares może instalować przez SSH na Mac lub Linux. Na Windows użyj polecenia.';

  @override
  String get ng_fr_err_no_git =>
      'Ten komputer potrzebuje najpierw Git. Na Mac uruchom xcode-select --install. Na Linux zainstaluj pakiet git.';

  @override
  String get ng_fr_err_no_curl => 'Ten komputer potrzebuje najpierw curl.';

  @override
  String get ng_fr_err_download =>
      'Nie udało się pobrać instalatora Hermes. Sprawdź połączenie tego komputera z internetem.';

  @override
  String get ng_fr_err_install => 'Instalator Hermes zatrzymał się z błędem.';

  @override
  String get ng_fr_err_listen =>
      'Hermes jest zainstalowany, ale jeszcze nie odpowiada. Poczekaj minutę i przeszukaj sieć.';

  @override
  String get ng_fr_err_generic =>
      'Coś poszło nie tak na tym komputerze. Nic więcej nie zostało zmienione.';

  @override
  String get ng_fr_cmd_posix => 'Mac lub Linux';

  @override
  String get ng_fr_cmd_windows => 'Windows';

  @override
  String get ng_fr_cmd_step1_terminal => '1. Otwórz Terminal i uruchom:';

  @override
  String get ng_fr_cmd_step1_powershell => '1. Otwórz PowerShell i uruchom:';

  @override
  String get ng_fr_cmd_step2 => '2. Udostępnij go temu telefonowi:';

  @override
  String get ng_fr_cmd_step3 =>
      '3. Zostaw ten ekran otwarty. Ares szuka Hermes w Twoim Wi-Fi.';

  @override
  String get ng_fr_cmd_share => 'Wyślij na mój komputer';

  @override
  String ng_fr_share_text(String command, String expose, String url) {
    return 'Zainstaluj Hermes Agent:\n$command\n\nNastępnie udostępnij go telefonowi:\n$expose\n\nInstrukcja: $url';
  }

  @override
  String get ng_fr_qr_body =>
      'Zeskanuj ten kod komputerem lub tabletem, który chcesz skonfigurować. Otworzy się instrukcja instalacji Hermes.';

  @override
  String get ng_fr_searching => 'Szukam Hermes w Twojej sieci…';

  @override
  String get ng_fr_found => 'Znaleziono Hermes';

  @override
  String get ng_fr_search_again => 'Szukaj ponownie';

  @override
  String get ng_fr_not_found_hint =>
      'Jeszcze nie znaleziono? Sprawdź, czy telefon i komputer są w tej samej sieci Wi-Fi.';

  @override
  String get ng_fr_nous_title => 'Zaloguj się do Nous Portal';

  @override
  String get ng_fr_nous_body =>
      'Jedno logowanie daje temu Hermes dostęp do modeli i narzędzi Nous Portal. Nie masz konta Nous? Załóż je, a potem wybierz plan lub doładuj kredyty w Portalu.';

  @override
  String get ng_fr_nous_sign_in => 'Zaloguj się przez Nous';

  @override
  String get ng_fr_nous_plans => 'Plany i kredyty';

  @override
  String get ng_fr_nous_other => 'Użyj innego dostawcy';

  @override
  String get ng_fr_nous_done => 'Zalogowano do Nous Portal';

  @override
  String get ng_fr_nous_checking => 'Sprawdzam logowanie Nous…';

  @override
  String get ng_fr_agent_title => 'Skonfiguruj pierwszego agenta';

  @override
  String get ng_fr_agent_name => 'Nazwa';

  @override
  String get ng_fr_agent_purpose => 'W czym ma Ci pomagać Twój agent?';

  @override
  String get ng_fr_agent_hint =>
      'Na przykład research, programowanie lub planowanie tygodnia.';

  @override
  String get ng_fr_agent_chip_research => 'Badania';

  @override
  String get ng_fr_agent_chip_coding => 'Programowanie';

  @override
  String get ng_fr_agent_chip_planning => 'Planowanie tygodnia';

  @override
  String get ng_fr_agent_chip_writing => 'Pisanie';

  @override
  String get ng_fr_agent_chip_home => 'Dom i rodzina';

  @override
  String get ng_fr_agent_save => 'Zapisz i kontynuuj';

  @override
  String get ng_fr_agent_failed =>
      'Hermes nie zapisał tych danych. Możesz je zmienić później w Agenci.';

  @override
  String get ng_fr_done_title => 'Wszystko gotowe';

  @override
  String ng_fr_done_body(String name) {
    return 'Przywitaj się z $name. Komputery, dostawców i agentów dodasz w każdej chwili w Więcej.';
  }

  @override
  String get ng_fr_done_notifications => 'Zezwól na powiadomienia';

  @override
  String get ng_fr_done_notifications_body =>
      'Dowiedz się, gdy zadanie się skończy lub agent będzie potrzebować odpowiedzi.';

  @override
  String get ng_fr_done_notifications_on => 'Powiadomienia są włączone';

  @override
  String get ng_fr_done_start => 'Rozpocznij czat';

  @override
  String get ng_fr_err_library =>
      'Na tym komputerze brakuje biblioteki systemowej, której potrzebuje Hermes. Dziennik na tym komputerze podaje pakiet do zainstalowania. Potem spróbuj ponownie.';

  @override
  String get ng_fr_nous_on_computer =>
      'Ten komputer jest dostępny w Twojej sieci bez HTTPS, więc Ares nie może stąd uruchomić logowania do Nous. Uruchom to na tym komputerze, a potem sprawdź ponownie:';

  @override
  String get ng_fr_nous_check_again => 'Sprawdź ponownie';

  @override
  String get ng_fr_highlight_chat =>
      'Czatuj, rozmawiaj i ustawiaj rutyny z tego urządzenia';

  @override
  String get ng_fr_highlight_places =>
      'Hermes na tym urządzeniu, komputerze lub serwerze';

  @override
  String get ng_fr_highlight_models =>
      'Modele Nous Portal albo własny dostawca';

  @override
  String ng_fr_ssh_existing(String host) {
    return 'Hermes jest już na $host. Ares niczego nie zmienił: zaloguj się danymi, których ten komputer już używa.';
  }

  @override
  String get ng_fr_err_existing_unreachable =>
      'Hermes jest już na tym komputerze, ale ten telefon nie może się z nim połączyć. Ares nie zmienia istniejącego Hermesa: uruchom na nim samodzielnie hermes webapp --host 0.0.0.0 albo użyj karty Polecenie.';

  @override
  String get ng_no_project => 'Brak projektu';

  @override
  String get ng_custom_model => 'Własny model';

  @override
  String get ng_custom_model_hint =>
      'Użyj identyfikatora modelu, którego nie ma na liście.';

  @override
  String get ng_custom_model_provider => 'Dostawca';

  @override
  String get ng_custom_model_id => 'Identyfikator modelu';

  @override
  String get ng_custom_model_use => 'Użyj modelu';
}
