"""Add source-ordered, translated labels for the remote-browser trackpad."""
import json
from pathlib import Path

LABELS = {
    'en': ('Trackpad', 'Drag to move the cursor. Tap to click.', 'Click'),
    'ar': ('لوحة اللمس', 'اسحب لتحريك المؤشر. المس للنقر.', 'نقر'),
    'de': ('Touchpad', 'Ziehen, um den Zeiger zu bewegen. Zum Klicken tippen.', 'Klicken'),
    'es': ('Panel táctil', 'Arrastra para mover el cursor. Toca para hacer clic.', 'Clic'),
    'fr': ('Pavé tactile', 'Faites glisser pour déplacer le curseur. Touchez pour cliquer.', 'Cliquer'),
    'ja': ('トラックパッド', 'ドラッグでカーソルを移動し、タップでクリックします。', 'クリック'),
    'ko': ('트랙패드', '드래그하여 커서를 이동하고 탭하여 클릭하세요.', '클릭'),
    'pt': ('Painel tátil', 'Arraste para mover o cursor. Toque para clicar.', 'Clicar'),
    'pt_BR': ('Touchpad', 'Arraste para mover o cursor. Toque para clicar.', 'Clicar'),
    'ru': ('Трекпад', 'Перетаскивайте для перемещения курсора. Коснитесь для щелчка.', 'Нажать'),
    'uk': ('Трекпад', 'Перетягуйте для переміщення курсора. Торкніться для клацання.', 'Клацнути'),
    'zh': ('触控板', '拖动以移动光标，轻触以点击。', '点击'),
    'zh_Hans': ('触控板', '拖动以移动光标，轻触以点击。', '点击'),
    'zh_Hant': ('觸控板', '拖曳以移動游標，輕觸以點擊。', '點擊'),
}
KEYS = ('ng_host_browser_trackpad', 'ng_host_browser_trackpad_hint', 'ng_host_browser_click')


def main():
    root = Path(__file__).resolve().parents[1] / 'lib/l10n'
    for locale, labels in LABELS.items():
        path = root / f'app_{locale}.arb'
        data = json.loads(path.read_text())
        for key, label in zip(KEYS, labels, strict=True):
            data[key] = label
            if locale == 'en':
                data['@' + key] = {'description': 'Remote browser control trackpad; not a local browser or model action.'}
        path.write_text(json.dumps(data, ensure_ascii=False, indent=2) + '\n')
    print(f'Updated {len(LABELS)} translated locale files')


if __name__ == '__main__':
    main()
