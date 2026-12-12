"""Cumulative 5.3.1 follow-up notes in every supported locale."""
import json
from pathlib import Path

TEXT = {
'en': ('HTML files now open as rendered previews, with a Source toggle.', 'In lead-led groups, completed work returns to the lead automatically within room limits. Requires the updated server.', 'Remote browser control now has a trackpad. The updated browser plugin preserves the point you tap.'),
'ar': ('تُفتح ملفات HTML الآن كمعاينات معروضة، مع خيار لعرض المصدر.', 'في المجموعات التي يديرها قائد، تعود نتائج العمل إليه تلقائياً ضمن حدود الغرفة. يتطلب ذلك الخادم المحدّث.', 'يتضمن التحكم بالمتصفح البعيد الآن لوحة لمس. تحافظ إضافة المتصفح المحدّثة على موضع النقر.'),
'de': ('HTML-Dateien öffnen sich jetzt als gerenderte Vorschau mit einer Quelltextansicht.', 'In Gruppen mit Leitung werden abgeschlossene Aufgaben innerhalb der Raumgrenzen automatisch an die Leitung zurückgegeben. Erfordert den aktualisierten Server.', 'Die Fernsteuerung des Browsers hat jetzt ein Touchpad. Das aktualisierte Browser-Plugin bewahrt die genaue Tippstelle.'),
'es': ('Los archivos HTML se abren como vistas renderizadas, con una opción para ver el código fuente.', 'En los grupos con coordinador, el trabajo terminado vuelve automáticamente al coordinador dentro de los límites de la sala. Requiere el servidor actualizado.', 'El control del navegador remoto incluye un panel táctil. El complemento actualizado conserva el punto exacto que tocas.'),
'fr': ('Les fichiers HTML s’ouvrent en aperçu rendu, avec une option pour afficher le code source.', 'Dans les groupes avec coordinateur, le travail terminé lui revient automatiquement dans les limites du salon. Nécessite le serveur mis à jour.', 'Le contrôle du navigateur distant dispose d’un pavé tactile. Le plugin mis à jour conserve le point exact touché.'),
'ja': ('HTMLファイルを描画されたプレビューで開き、ソース表示に切り替えられます。', 'リーダーがいるグループでは、完了した作業がルームの制限内で自動的にリーダーへ戻ります。更新済みサーバーが必要です。', 'リモートブラウザーの操作にトラックパッドを追加しました。更新済みブラウザープラグインはタップした位置を正確に保持します。'),
'ko': ('HTML 파일을 렌더링된 미리보기로 열고 소스 보기로 전환할 수 있습니다.', '리더가 있는 그룹에서는 완료된 작업이 방의 제한 내에서 자동으로 리더에게 돌아갑니다. 업데이트된 서버가 필요합니다.', '원격 브라우저 제어에 트랙패드가 추가되었습니다. 업데이트된 브라우저 플러그인은 탭한 위치를 정확하게 유지합니다.'),
'pt': ('Os ficheiros HTML abrem como pré-visualizações renderizadas, com uma opção para ver o código-fonte.', 'Nos grupos com coordenador, o trabalho concluído regressa automaticamente ao coordenador dentro dos limites da sala. Requer o servidor atualizado.', 'O controlo do navegador remoto tem agora um painel tátil. O plugin atualizado mantém o ponto exato em que toca.'),
'pt_BR': ('Os arquivos HTML abrem como prévias renderizadas, com uma opção para ver o código-fonte.', 'Nos grupos com coordenador, o trabalho concluído retorna automaticamente ao coordenador dentro dos limites da sala. Requer o servidor atualizado.', 'O controle do navegador remoto agora tem um touchpad. O plugin atualizado mantém o ponto exato em que você toca.'),
'ru': ('HTML-файлы открываются как готовые страницы с переключателем просмотра исходного кода.', 'В группах с ведущим результаты завершённой работы автоматически возвращаются ведущему в пределах лимитов комнаты. Требуется обновлённый сервер.', 'В управлении удалённым браузером появилась сенсорная панель. Обновлённый плагин сохраняет точную точку нажатия.'),
'uk': ('HTML-файли відкриваються як готові сторінки з перемикачем перегляду вихідного коду.', 'У групах із координатором результати завершеної роботи автоматично повертаються координатору в межах лімітів кімнати. Потрібен оновлений сервер.', 'У керуванні віддаленим браузером з’явилася сенсорна панель. Оновлений плагін зберігає точну точку натискання.'),
'zh': ('HTML 文件现在以渲染后的预览打开，并可切换查看源代码。', '在设有组长的群组中，已完成的工作会在房间限制内自动返回组长。需要更新后的服务器。', '远程浏览器控制现已加入触控板。更新后的浏览器插件可保留准确的点击位置。'),
'zh_Hans': ('HTML 文件现在以渲染后的预览打开，并可切换查看源代码。', '在设有组长的群组中，已完成的工作会在房间限制内自动返回组长。需要更新后的服务器。', '远程浏览器控制现已加入触控板。更新后的浏览器插件可保留准确的点击位置。'),
'zh_Hant': ('HTML 檔案現在以算繪後的預覽開啟，並可切換檢視原始碼。', '在設有組長的群組中，已完成的工作會在聊天室限制內自動返回組長。需要更新後的伺服器。', '遠端瀏覽器控制現已加入觸控板。更新後的瀏覽器外掛可保留準確的點擊位置。'),
}
KEYS = ('whats_new_531_html_files', 'whats_new_531_group_completion', 'whats_new_531_browser_precision')

if __name__ == '__main__':
    root = Path(__file__).resolve().parents[1] / 'lib/l10n'
    for locale, values in TEXT.items():
        path = root / f'app_{locale}.arb'
        data = json.loads(path.read_text())
        for key, value in zip(KEYS, values, strict=True):
            data[key] = value
            if locale == 'en':
                data['@' + key] = {'description': 'Cumulative 5.3.1 private release follow-up; preserve server/plugin prerequisites.'}
        path.write_text(json.dumps(data, ensure_ascii=False, indent=2) + '\n')
    print('Updated all 14 follow-up release-note translations')
