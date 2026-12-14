#!/usr/bin/env python3
"""Translate only the managed-server messages; preserve catalog source order."""
import json
from pathlib import Path
from add_managed_server_l10n import MESSAGES

KEYS = list(MESSAGES)
TRANSLATIONS = {
'de': [
'Separater Ares-verwalteter Server',
'Der bisherige Host-Updater folgt seiner installierten Quelle und kann den Ares-Kern für gemeinsamen Kontext nicht installieren. Optional kann ein separater verwalteter Server eingerichtet werden. Die ursprüngliche Verbindung bleibt erhalten.',
'Optionale Installation über SSH mit geprüftem Hostschlüssel für Linux/macOS-Konten ohne Root-Rechte, mit Python 3.11+, Git, Bash und Curl. Laufzeit und Datenverzeichnis sind getrennt. Bestehende Hermes-Installationen, Zugangsdaten, Verlauf, Profile und Dienste bleiben unverändert und werden nicht kopiert. Anbieter müssen separat eingerichtet werden. Eingebettetes Android, Docker/Systeminstallationen und öffentliche Listener werden nicht unterstützt. Version 1 startet nur auf Loopback; Fernzugriff benötigt einen separat eingerichteten sicheren Tunnel. Keine Verbindung wird automatisch hinzugefügt. Vorhandene verwaltete Versionen sowie unbekannte oder laufende Vorgänge werden nicht überschrieben.',
'Separaten Server installieren',
'Auf Loopback starten (separate Zustimmung)',
'Vorhandenen Vorgangsbeleg lesen',
'SSH-Konto {identity} und unabhängig geprüften Hostschlüssel bestätigen:\n{fingerprint}\n\n{release} nur unter ~/.local/share/ares-server installieren. Downloads und Abhängigkeiten bleiben im eigenen Präfix. Keine Root-/Sudo-Installation oder automatische Migration. Beim Schließen kann ein bereits zugelassener entfernter Schritt noch enden. Danach den Beleg lesen statt erneut installieren. Die Installation startet den Server nicht.',
'Nur den bereitgestellten und geprüften Ares-Server auf authentifiziertem Loopback starten. Der ursprüngliche Server wird nicht neu gestartet. Kein öffentlicher/LAN-Listener, keine Anbietereinrichtung, Freigabe oder neue Verbindung. Eine neue Sitzung ist nicht der ursprüngliche Chat. Bei verlorener Antwort den Beleg lesen; keine zweite Instanz starten.',
'Vorgang zugelassen. Warte auf dauerhaften Beleg und native Rückprüfung …',
'Separater Server bereitgestellt. Authentifizierte Prüfungen von runtime.describe und chat.bridge.describe in einem temporären Datenverzeichnis bestanden. Die verwaltete Instanz läuft noch nicht. Zum Start ist eine separate Zustimmung nötig.',
'Verwaltete Instanz auf Loopback gestartet. Native Prüfungen bestanden; Freigabe bleibt aus. Anbieter und sicherer Tunnel sind separat einzurichten. Die ursprüngliche Verbindung ist unverändert.',
'Kein geprüftes Ergebnis. Host, Schlüssel, Download oder Beleg sind eventuell nicht verfügbar, oder das Konto wurde gewechselt. Nicht erneut installieren oder eine zweite Instanz starten. Den vorhandenen Beleg mit demselben geprüften SSH-Konto lesen.',
'Verwalteter Vorgang abgelehnt: {reason}. Kompatibilität und Verbindung sind nicht bestätigt.',
'Optionaler separater Ares-Server für gemeinsamen Kontext über geprüftes SSH. Bestehende Server, Anbieter und Verlauf bleiben unverändert. Installation und Loopback-Start benötigen separate Zustimmung; keine automatische Migration oder öffentliche Freigabe.'
],
'es': [
'Servidor independiente gestionado por Ares',
'El actualizador del host sigue su origen instalado y no puede instalar el núcleo de contexto compartido de Ares. Puedes optar por un servidor gestionado independiente. La conexión original se conserva.',
'Instalación opcional por SSH con clave de host verificada, para cuentas Linux/macOS sin root con Python 3.11+, Git, Bash y Curl. Crea un entorno y un directorio de datos independientes. No copia ni modifica credenciales, historial, perfiles, servicios ni instalaciones existentes de Hermes. Configura los proveedores aparte. No admite Android integrado, instalaciones Docker/de sistema ni escucha pública. La versión 1 solo inicia en loopback; el acceso remoto requiere un túnel seguro configurado aparte. No añade conexiones automáticamente. Rechaza versiones gestionadas existentes y operaciones ocupadas o desconocidas, sin sobrescribirlas.',
'Instalar servidor independiente',
'Iniciar en loopback (consentimiento aparte)',
'Leer el recibo de la operación existente',
'Confirma la cuenta SSH {identity} y la clave del host verificada de forma independiente:\n{fingerprint}\n\nInstalar {release} solo en ~/.local/share/ares-server. Las descargas y dependencias usan ese prefijo propio. Sin instalación root/sudo ni migración automática. Al cerrar, un paso remoto ya autorizado podría terminar; lee su recibo en vez de reintentarlo. Instalar no activa el servidor.',
'Iniciar solo el servidor Ares preparado y verificado en loopback autenticado. No reinicia el servidor original ni abre escucha pública/LAN, configura proveedores, activa el uso compartido o añade conexiones. Una sesión nueva no es el chat original. Si se pierde la respuesta, lee el recibo; no inicies otra copia.',
'Operación autorizada. Esperando el recibo persistente exacto y la comprobación nativa…',
'Servidor independiente preparado. runtime.describe y chat.bridge.describe autenticados verificados en un directorio temporal. La instancia gestionada aún no está iniciada. Se necesita consentimiento aparte para iniciarla.',
'Instancia gestionada iniciada en loopback. Comprobaciones nativas autenticadas correctas; compartir sigue desactivado. Configura el proveedor y el túnel seguro aparte. La conexión original no ha cambiado.',
'No hay resultado verificado. El host, la clave, la descarga o el recibo pueden no estar disponibles, o cambió el propietario. No reinstales ni inicies otra copia. Lee el recibo existente con la misma cuenta SSH verificada.',
'Operación gestionada rechazada: {reason}. No se confirma compatibilidad ni conexión.',
'Instalación opcional de un servidor Ares independiente de contexto compartido mediante SSH verificado. Conserva servidores, proveedores e historial existentes. Instalar e iniciar en loopback requieren consentimientos separados; sin migración automática ni escucha pública.'
],
'fr': [
'Serveur distinct géré par Ares',
'La mise à jour de cet hôte suit son origine installée et ne peut pas installer le cœur Ares à contexte partagé. Vous pouvez choisir un serveur géré distinct. La connexion initiale est conservée.',
'Installation facultative par SSH avec clé d’hôte vérifiée, pour un compte Linux/macOS non root disposant de Python 3.11+, Git, Bash et Curl. Crée un environnement et un dossier de données distincts. Aucun identifiant fournisseur, historique, profil, service ou Hermes existant n’est copié ou modifié. Configurez les fournisseurs séparément. Android intégré, Docker/installations système et écoute publique ne sont pas pris en charge. La version 1 démarre uniquement en boucle locale ; l’accès distant nécessite un tunnel sécurisé configuré séparément. Aucune connexion ajoutée automatiquement. Les versions gérées existantes et les opérations occupées ou inconnues sont refusées, jamais écrasées.',
'Installer un serveur distinct',
'Démarrer en boucle locale (accord séparé)',
'Lire le reçu de l’opération existante',
'Confirmez le compte SSH {identity} et la clé d’hôte vérifiée indépendamment :\n{fingerprint}\n\nInstaller {release} uniquement dans ~/.local/share/ares-server. Téléchargements et dépendances restent dans ce préfixe dédié. Aucune installation root/sudo ni migration automatique. Un travail distant déjà autorisé peut se terminer après fermeture ; lisez son reçu au lieu de réessayer. Installer n’active pas le serveur.',
'Démarrer uniquement le serveur Ares préparé et vérifié en boucle locale authentifiée. Ne redémarre pas le serveur initial, n’expose aucun port public/LAN, ne configure aucun fournisseur et n’active ni partage ni connexion. Une nouvelle session n’est pas le chat d’origine. Si la réponse est perdue, lisez le reçu ; ne lancez pas une seconde instance.',
'Opération autorisée. Attente du reçu durable exact et de la vérification native…',
'Serveur distinct préparé. Les appels authentifiés runtime.describe et chat.bridge.describe ont réussi dans un dossier temporaire. L’instance gérée n’est pas démarrée. Un accord séparé est requis pour démarrer.',
'Instance gérée démarrée en boucle locale. Vérifications natives authentifiées réussies ; le partage reste désactivé. Fournisseur et tunnel sécurisé sont à configurer séparément. La connexion initiale est inchangée.',
'Aucun résultat vérifié. Hôte, clé, téléchargement ou reçu peut être indisponible, ou le compte a changé. Ne réinstallez pas et ne démarrez pas une autre instance. Lisez le reçu existant avec le même compte SSH vérifié.',
'Opération gérée refusée : {reason}. Compatibilité et connexion ne sont pas confirmées.',
'Installation facultative d’un serveur Ares distinct à contexte partagé via SSH vérifié. Serveurs, fournisseurs et historique existants sont conservés. Installation et démarrage en boucle locale nécessitent des accords séparés ; aucune migration automatique ni écoute publique.'
],
'pt': [
'Servidor separado gerenciado pelo Ares',
'O atualizador do host segue a origem instalada e não pode instalar o núcleo de contexto compartilhado do Ares. Você pode optar por um servidor gerenciado separado. A conexão original é mantida.',
'Instalação opcional via SSH com chave do host verificada, para contas Linux/macOS sem root com Python 3.11+, Git, Bash e Curl. Cria ambiente e diretório de dados separados. Não copia nem altera credenciais, histórico, perfis, serviços ou instalações existentes do Hermes. Configure os provedores separadamente. Não suporta Android integrado, Docker/instalações de sistema ou escuta pública. A versão 1 inicia apenas em loopback; acesso remoto exige um túnel seguro configurado à parte. Nenhuma conexão é adicionada automaticamente. Versões gerenciadas existentes e operações ocupadas ou desconhecidas são recusadas, não sobrescritas.',
'Instalar servidor separado',
'Iniciar em loopback (consentimento separado)',
'Ler recibo da operação existente',
'Confirme a conta SSH {identity} e a chave do host verificada independentemente:\n{fingerprint}\n\nInstalar {release} apenas em ~/.local/share/ares-server. Downloads e dependências usam esse prefixo próprio. Sem instalação root/sudo ou migração automática. Ao fechar, uma etapa remota já autorizada pode terminar; leia o recibo em vez de repetir. A instalação não ativa o servidor.',
'Iniciar apenas o servidor Ares preparado e verificado em loopback autenticado. Não reinicia o servidor original, abre escuta pública/LAN, configura provedor, ativa compartilhamento ou adiciona conexão. Uma sessão nova não é o chat original. Se a resposta se perder, leia o recibo; não inicie outra cópia.',
'Operação autorizada. Aguardando o recibo persistente exato e a verificação nativa…',
'Servidor separado preparado. runtime.describe e chat.bridge.describe autenticados verificados em um diretório temporário. A instância gerenciada ainda não foi iniciada. É necessário consentimento separado para iniciar.',
'Instância gerenciada iniciada em loopback. Verificações nativas autenticadas concluídas; compartilhar permanece desativado. Provedor e túnel seguro são configurações separadas. A conexão original não mudou.',
'Sem resultado verificado. Host, chave, download ou recibo podem estar indisponíveis, ou a conta mudou. Não reinstale nem inicie outra cópia. Leia o recibo existente na mesma conta SSH verificada.',
'Operação gerenciada recusada: {reason}. Compatibilidade e conexão não são confirmadas.',
'Instalação opcional de servidor Ares separado com contexto compartilhado por SSH verificado. Servidores, provedores e histórico existentes são mantidos. Instalação e início em loopback exigem consentimentos separados; sem migração automática nem escuta pública.'
],
'ru': [
'Отдельный сервер под управлением Ares',
'Обновление этого хоста следует установленному источнику и не может установить ядро общего контекста Ares. Можно выбрать отдельный управляемый сервер. Исходное подключение сохранится.',
'Установка только по согласию через SSH с проверенным ключом хоста для обычных учётных записей Linux/macOS с Python 3.11+, Git, Bash и Curl. Создаёт отдельную среду и каталог данных. Не копирует и не меняет ключи провайдеров, историю, профили, службы и существующие установки Hermes. Провайдеры настраиваются отдельно. Встроенный Android, Docker/системные установки и публичные слушатели не поддерживаются. Версия 1 запускается только на loopback; для удалённого доступа нужен отдельно настроенный защищённый туннель. Подключение автоматически не добавляется. Существующие управляемые версии, занятые и неизвестные операции не перезаписываются.',
'Установить отдельный сервер',
'Запустить на loopback (отдельное согласие)',
'Прочитать квитанцию существующей операции',
'Подтвердите учётную запись SSH {identity} и независимо проверенный ключ хоста:\n{fingerprint}\n\nУстановить {release} только в ~/.local/share/ares-server. Загрузки и зависимости остаются в этом каталоге. Без root/sudo и автоматического переноса. После закрытия уже разрешённый удалённый шаг может завершиться; прочитайте квитанцию вместо повторной установки. Установка не запускает сервер.',
'Запустить только подготовленный и проверенный сервер Ares на аутентифицированном loopback. Исходный сервер не перезапускается; публичный/LAN-доступ, провайдеры, общий доступ и подключения не настраиваются. Новая сессия — не исходный чат. При потере ответа прочитайте квитанцию; не запускайте вторую копию.',
'Операция допущена. Ожидание точной постоянной квитанции и нативной проверки…',
'Отдельный сервер подготовлен. Аутентифицированные runtime.describe и chat.bridge.describe проверены во временном каталоге данных. Управляемая среда ещё не запущена. Для запуска нужно отдельное согласие.',
'Управляемый сервер запущен на loopback. Нативные проверки с аутентификацией пройдены; общий доступ выключен. Провайдер и защищённый туннель настраиваются отдельно. Исходное подключение не изменено.',
'Проверенного результата нет. Хост, ключ, загрузка или квитанция могут быть недоступны либо учётная запись изменилась. Не переустанавливайте и не запускайте вторую копию. Прочитайте существующую квитанцию через ту же проверенную учётную запись SSH.',
'Управляемая операция отклонена: {reason}. Совместимость и подключение не подтверждены.',
'Отдельный сервер общего контекста Ares по согласию через проверенный SSH. Существующие серверы, провайдеры и история не меняются. Установка и запуск на loopback требуют отдельных согласий; без автоматического переноса и публичного слушателя.'
],
'uk': [
'Окремий сервер під керуванням Ares',
'Оновлювач хоста використовує встановлене джерело й не може встановити ядро спільного контексту Ares. Можна обрати окремий керований сервер. Початкове підключення зберігається.',
'Установлення лише за згодою через SSH із перевіреним ключем хоста для звичайних облікових записів Linux/macOS із Python 3.11+, Git, Bash і Curl. Створює окреме середовище та каталог даних. Не копіює і не змінює ключі провайдерів, історію, профілі, служби чи наявні встановлення Hermes. Провайдери налаштовуються окремо. Вбудований Android, Docker/системні встановлення й публічні слухачі не підтримуються. Версія 1 запускається лише на loopback; віддалений доступ потребує окремо налаштованого захищеного тунелю. Підключення автоматично не додається. Наявні керовані версії, зайняті та невідомі операції не перезаписуються.',
'Установити окремий сервер',
'Запустити на loopback (окрема згода)',
'Прочитати квитанцію наявної операції',
'Підтвердьте обліковий запис SSH {identity} і незалежно перевірений ключ хоста:\n{fingerprint}\n\nУстановити {release} лише в ~/.local/share/ares-server. Завантаження й залежності залишаються у власному каталозі. Без root/sudo та автоматичного перенесення. Після закриття вже дозволений віддалений крок може завершитися; прочитайте квитанцію замість повторного встановлення. Установлення не запускає сервер.',
'Запустити лише підготовлений і перевірений сервер Ares на автентифікованому loopback. Початковий сервер не перезапускається; публічний/LAN-доступ, провайдери, спільний доступ і підключення не налаштовуються. Нова сесія — не початковий чат. Якщо відповідь втрачена, прочитайте квитанцію; не запускайте другу копію.',
'Операцію допущено. Очікування точної постійної квитанції та нативної перевірки…',
'Окремий сервер підготовлено. Автентифіковані runtime.describe і chat.bridge.describe перевірено в тимчасовому каталозі. Кероване середовище ще не запущено. Для запуску потрібна окрема згода.',
'Керований сервер запущено на loopback. Нативні перевірки з автентифікацією пройдено; спільний доступ вимкнено. Провайдер і захищений тунель налаштовуються окремо. Початкове підключення не змінено.',
'Перевіреного результату немає. Хост, ключ, завантаження або квитанція можуть бути недоступні чи обліковий запис змінився. Не перевстановлюйте й не запускайте другу копію. Прочитайте наявну квитанцію через той самий перевірений обліковий запис SSH.',
'Керовану операцію відхилено: {reason}. Сумісність і підключення не підтверджено.',
'Окремий сервер спільного контексту Ares за згодою через перевірений SSH. Наявні сервери, провайдери й історія не змінюються. Установлення та запуск на loopback потребують окремих згод; без автоматичного перенесення й публічного слухача.'
],
'ja': [
'Ares 管理の独立サーバー',
'既存ホストの更新はインストール元に従うため、Ares の共有コンテキスト対応コアは導入できません。別の管理サーバーを任意で追加できます。元の接続は保持されます。',
'ホスト鍵を検証した SSH による任意のインストールです。Python 3.11 以降、Git、Bash、Curl を備えた Linux/macOS の非 root アカウントが対象です。独立した実行環境とデータ領域を作成し、既存の Hermes、認証情報、履歴、プロファイル、サービスはコピーも変更もしません。プロバイダーは別途設定してください。組み込み Android、Docker/システム導入、公開リスナーには非対応です。バージョン 1 はループバックのみで起動します。リモート接続には別途安全なトンネルが必要です。接続は自動追加されません。既存の管理バージョン、不明または実行中の操作は上書きせず拒否します。',
'独立サーバーをインストール',
'ループバックで起動（別途同意）',
'既存操作の記録を確認',
'SSH アカウント {identity} と、別の方法で検証したホスト鍵を確認してください：\n{fingerprint}\n\n{release} を ~/.local/share/ares-server 内だけにインストールします。ダウンロードと依存関係も専用領域を使います。root/sudo や自動移行は行いません。画面を閉じても許可済みのリモート処理は完了する場合があります。再実行せず記録を確認してください。インストールではサーバーは起動しません。',
'準備・検証済みの Ares 管理サーバーだけを認証付きループバックで起動します。元のサーバーの再起動、公開/LAN リスナー、プロバイダー設定、共有の有効化、接続の追加は行いません。新しいセッションは元のチャットとは別物です。応答が失われた場合は記録を確認し、別のプロセスを起動しないでください。',
'操作を受け付けました。永続記録とネイティブ API の確認を待っています…',
'独立サーバーを準備しました。一時データ領域で認証付き runtime.describe と chat.bridge.describe の確認に成功しました。管理インスタンスは未起動です。起動には別途同意が必要です。',
'管理インスタンスをループバックで起動しました。認証付きネイティブ確認は成功し、共有は無効のままです。プロバイダーと安全なトンネルは別途設定してください。元の接続は変更していません。',
'結果を検証できません。ホスト、鍵、ダウンロード、操作記録が利用できないか、対象アカウントが変わりました。再インストールや別プロセスの起動は行わず、同じ検証済み SSH アカウントで既存の記録を確認してください。',
'管理操作を拒否しました：{reason}。互換性と接続は確認されていません。',
'検証済み SSH で、共有コンテキスト対応の独立した Ares 管理サーバーを任意で導入できます。既存サーバー、プロバイダー、履歴は変更しません。インストールとループバック起動にはそれぞれ同意が必要です。自動移行や公開リスナーはありません。'
],
'ko': [
'별도의 Ares 관리 서버',
'기존 호스트 업데이트는 설치된 원본을 따르므로 Ares 공유 컨텍스트 코어를 설치할 수 없습니다. 별도의 관리 서버를 선택적으로 설치할 수 있으며 원래 연결은 유지됩니다.',
'호스트 키를 검증한 SSH를 통한 선택적 설치입니다. Python 3.11+, Git, Bash, Curl을 갖춘 Linux/macOS의 비루트 계정이 필요합니다. 독립된 실행 환경과 데이터 디렉터리를 만들며 기존 Hermes, 공급자 자격 증명, 기록, 프로필, 서비스는 복사하거나 변경하지 않습니다. 공급자는 별도로 설정하세요. 내장 Android, Docker/시스템 설치, 공개 수신은 지원하지 않습니다. 버전 1은 루프백에서만 시작하며 원격 접근에는 별도의 보안 터널이 필요합니다. 연결은 자동으로 추가되지 않습니다. 기존 관리 버전과 사용 중이거나 상태를 알 수 없는 작업은 덮어쓰지 않고 거부합니다.',
'별도 서버 설치',
'루프백에서 시작 (별도 동의)',
'기존 작업 영수증 확인',
'SSH 계정 {identity} 및 별도 경로로 검증한 호스트 키를 확인하세요:\n{fingerprint}\n\n{release}를 ~/.local/share/ares-server 안에만 설치합니다. 다운로드와 종속성도 전용 경로를 사용합니다. root/sudo 설치나 자동 이전은 없습니다. 화면을 닫아도 이미 허용된 원격 단계는 완료될 수 있습니다. 재시도 대신 영수증을 확인하세요. 설치만으로 서버가 시작되지는 않습니다.',
'준비 및 검증된 Ares 관리 서버만 인증된 루프백에서 시작합니다. 원래 서버 재시작, 공개/LAN 수신, 공급자 설정, 공유 활성화, 연결 추가는 하지 않습니다. 새 세션은 원래 채팅과 별개입니다. 응답을 잃으면 영수증을 확인하고 다른 인스턴스를 시작하지 마세요.',
'작업이 허용되었습니다. 영구 영수증과 네이티브 확인을 기다리는 중…',
'별도 서버를 준비했습니다. 임시 데이터 디렉터리에서 인증된 runtime.describe 및 chat.bridge.describe 확인을 통과했습니다. 관리 인스턴스는 아직 시작되지 않았습니다. 시작에는 별도 동의가 필요합니다.',
'관리 인스턴스를 루프백에서 시작했습니다. 인증된 네이티브 확인에 성공했으며 공유는 꺼져 있습니다. 공급자와 보안 터널은 별도로 설정하세요. 원래 연결은 변경되지 않았습니다.',
'검증된 결과가 없습니다. 호스트, 키, 다운로드 또는 영수증을 사용할 수 없거나 계정이 변경되었습니다. 재설치하거나 다른 인스턴스를 시작하지 마세요. 동일한 검증된 SSH 계정에서 기존 영수증을 확인하세요.',
'관리 작업 거부: {reason}. 호환성이나 연결을 확인할 수 없습니다.',
'검증된 SSH를 통해 별도의 Ares 공유 컨텍스트 서버를 선택적으로 설치할 수 있습니다. 기존 서버, 공급자, 기록은 변경하지 않습니다. 설치와 루프백 시작에는 각각 동의가 필요하며 자동 이전이나 공개 수신은 없습니다.'
],
'zh': [
'独立的 Ares 托管服务器',
'现有主机更新器遵循已安装的来源，无法安装 Ares 共享上下文核心。你可以自愿安装独立的托管服务器，原连接将保留。',
'通过已验证主机密钥的 SSH 自愿安装。需要非 root 的 Linux/macOS 账户以及 Python 3.11+、Git、Bash 和 Curl。创建独立的运行环境和数据目录，不复制或修改现有 Hermes、提供商凭据、历史记录、配置档案或服务。提供商需另行设置。不支持内置 Android、Docker/系统安装或公共监听。版本 1 仅在回环地址启动；远程访问需要另行配置安全隧道。不会自动添加连接。现有托管版本以及繁忙或状态未知的事务将被拒绝，不会覆盖。',
'安装独立服务器',
'在回环地址启动（另行同意）',
'读取现有操作回执',
'请确认 SSH 账户 {identity} 及通过独立渠道验证的主机密钥：\n{fingerprint}\n\n仅在 ~/.local/share/ares-server 中安装 {release}。下载和依赖项也使用该专用目录。不使用 root/sudo 安装，不自动迁移。关闭界面后，已获准的远程步骤仍可能完成；请读取回执，不要重试安装。安装不会启动服务器。',
'仅在经过身份验证的回环地址启动已暂存并验证的 Ares 托管服务器。不重启原服务器，不开放公共/LAN 监听，不设置提供商、不启用共享，也不添加连接。新会话并非原聊天。若响应丢失，请读取操作回执，不要启动第二个副本。',
'操作已获准。正在等待持久回执和原生接口核验…',
'独立服务器已暂存。在临时数据目录中，经过身份验证的 runtime.describe 和 chat.bridge.describe 核验已通过。托管实例尚未启动，启动需要另行同意。',
'托管实例已在回环地址启动。原生身份核验已通过，共享仍然关闭。提供商和安全隧道需要另行设置。原连接未改变。',
'没有经过验证的结果。主机、密钥、下载或回执可能不可用，或者账户已变更。请勿重装或启动第二个副本。请使用同一个已验证 SSH 账户读取现有回执。',
'托管操作被拒绝：{reason}。尚未确认兼容性或连接。',
'可自愿通过已验证的 SSH 安装独立的 Ares 共享上下文服务器。现有服务器、提供商和历史记录保持不变。安装和回环启动分别需要同意；不会自动迁移或开放公共监听。'
],
'zh_Hant': [
'獨立的 Ares 託管伺服器',
'現有主機更新器遵循已安裝的來源，無法安裝 Ares 共用內容脈絡核心。你可以自願安裝獨立的託管伺服器，原連線將保留。',
'透過已驗證主機金鑰的 SSH 自願安裝。需要非 root 的 Linux/macOS 帳號，以及 Python 3.11+、Git、Bash 和 Curl。建立獨立的執行環境和資料目錄，不複製或修改現有 Hermes、供應商憑證、歷史紀錄、設定檔或服務。供應商需另行設定。不支援內建 Android、Docker/系統安裝或公開接聽。版本 1 僅在回環位址啟動；遠端存取需要另行設定安全通道。不會自動新增連線。現有託管版本以及忙碌或狀態不明的交易將被拒絕，不會覆寫。',
'安裝獨立伺服器',
'在回環位址啟動（另行同意）',
'讀取現有操作回執',
'請確認 SSH 帳號 {identity} 及透過獨立管道驗證的主機金鑰：\n{fingerprint}\n\n僅在 ~/.local/share/ares-server 中安裝 {release}。下載和相依項目也使用該專用目錄。不使用 root/sudo 安裝，不自動移轉。關閉介面後，已獲准的遠端步驟仍可能完成；請讀取回執，不要重試安裝。安裝不會啟動伺服器。',
'僅在經過身分驗證的回環位址啟動已暫存並驗證的 Ares 託管伺服器。不重新啟動原伺服器，不開放公開/LAN 接聽，不設定供應商、不啟用共用，也不新增連線。新工作階段並非原聊天。若回應遺失，請讀取操作回執，不要啟動第二個副本。',
'操作已獲准。正在等待持久回執及原生介面核驗…',
'獨立伺服器已暫存。在臨時資料目錄中，經過身分驗證的 runtime.describe 和 chat.bridge.describe 核驗已通過。託管執行個體尚未啟動，啟動需要另行同意。',
'託管執行個體已在回環位址啟動。原生身分核驗已通過，共用仍然關閉。供應商和安全通道需要另行設定。原連線未改變。',
'沒有經過驗證的結果。主機、金鑰、下載或回執可能無法使用，或帳號已變更。請勿重新安裝或啟動第二個副本。請使用同一個已驗證 SSH 帳號讀取現有回執。',
'託管操作遭拒：{reason}。尚未確認相容性或連線。',
'可自願透過已驗證的 SSH 安裝獨立的 Ares 共用內容脈絡伺服器。現有伺服器、供應商和歷史紀錄保持不變。安裝和回環啟動分別需要同意；不會自動移轉或開放公開接聽。'
],
'ar': [
'خادم مستقل تديره Ares',
'يتبع محدّث المضيف مصدر التثبيت الحالي ولا يمكنه تثبيت نواة السياق المشترك في Ares. يمكنك اختيار خادم مستقل مُدار مع الاحتفاظ بالاتصال الأصلي.',
'تثبيت اختياري عبر SSH مع التحقق من مفتاح المضيف، لحساب Linux/macOS غير جذري مع Python 3.11+ وGit وBash وCurl. ينشئ بيئة تشغيل ومجلد بيانات مستقلين. لا ينسخ أو يغيّر بيانات اعتماد المزوّدين أو السجل أو الملفات الشخصية أو الخدمات أو تثبيتات Hermes الحالية. يجب إعداد المزوّدين بشكل منفصل. لا يدعم Android المضمّن أو تثبيتات Docker/النظام أو الاستماع العام. يبدأ الإصدار 1 على العنوان المحلي loopback فقط؛ ويتطلب الوصول عن بُعد نفقًا آمنًا يُعدّ بشكل منفصل. لا يضيف اتصالًا تلقائيًا. يرفض الإصدارات المُدارة الموجودة والعمليات المشغولة أو مجهولة الحالة دون الكتابة فوقها.',
'تثبيت خادم مستقل',
'بدء على loopback (موافقة منفصلة)',
'قراءة إيصال العملية الحالية',
'أكّد حساب SSH ‏{identity} ومفتاح المضيف المتحقق منه عبر قناة مستقلة:\n{fingerprint}\n\nتثبيت {release} داخل ~/.local/share/ares-server فقط. تستخدم التنزيلات والاعتماديات هذا المسار المستقل. لا تثبيت بصلاحيات root/sudo ولا ترحيل تلقائي. بعد إغلاق الشاشة قد تنتهي خطوة بعيدة سبق السماح بها؛ اقرأ الإيصال بدلًا من إعادة المحاولة. التثبيت لا يبدأ الخادم.',
'بدء خادم Ares المُدار الذي جرى تجهيزه والتحقق منه فقط على loopback مع المصادقة. لا يعيد تشغيل الخادم الأصلي ولا يفتح استماعًا عامًا/LAN ولا يُعدّ مزوّدًا أو يفعّل المشاركة أو يضيف اتصالًا. الجلسة الجديدة ليست المحادثة الأصلية. عند فقدان الرد اقرأ الإيصال ولا تبدأ نسخة ثانية.',
'تم السماح بالعملية. بانتظار الإيصال الدائم المحدد والتحقق عبر الواجهات الأصلية…',
'تم تجهيز الخادم المستقل. نجح التحقق من runtime.describe وchat.bridge.describe مع المصادقة في مجلد بيانات مؤقت. لم يبدأ الخادم المُدار بعد؛ ويتطلب البدء موافقة منفصلة.',
'بدأ الخادم المُدار على loopback. نجح التحقق من الواجهات الأصلية مع المصادقة؛ وتبقى المشاركة معطّلة. إعداد المزوّد والنفق الآمن منفصلان. لم يتغير الاتصال الأصلي.',
'لا توجد نتيجة متحقق منها. قد يتعذر الوصول إلى المضيف أو المفتاح أو التنزيل أو الإيصال، أو ربما تغير الحساب. لا تعِد التثبيت ولا تبدأ نسخة ثانية. اقرأ الإيصال الحالي باستخدام حساب SSH المتحقق منه نفسه.',
'رُفضت العملية المُدارة: {reason}. لم يتم تأكيد التوافق أو الاتصال.',
'تثبيت اختياري لخادم Ares مستقل للسياق المشترك عبر SSH متحقق منه. تبقى الخوادم والمزوّدون والسجل الحالي دون تغيير. يتطلب التثبيت والبدء على loopback موافقتين منفصلتين؛ بلا ترحيل تلقائي أو استماع عام.'
],
}


def main():
    aliases = {'pt_BR': 'pt', 'zh_Hans': 'zh'}
    for file in sorted(Path('lib/l10n').glob('app_*.arb')):
        locale = file.stem.removeprefix('app_')
        if locale == 'en':
            continue
        values = TRANSLATIONS[aliases.get(locale, locale)]
        if len(values) != len(KEYS):
            raise ValueError(f'incomplete translation: {locale}')
        replacements = dict(zip(KEYS, values))
        lines = file.read_text().splitlines(keepends=True)
        for index, line in enumerate(lines):
            for key, value in replacements.items():
                if line.startswith('  ' + json.dumps(key) + ':'):
                    comma = ',' if line.rstrip().endswith(',') else ''
                    lines[index] = '  ' + json.dumps(key) + ': ' + json.dumps(value, ensure_ascii=False) + comma + '\n'
                    break
        text = ''.join(lines)
        actual = json.loads(text)
        for key, value in replacements.items():
            assert actual[key] == value
        file.write_text(text)


if __name__ == '__main__':
    main()
