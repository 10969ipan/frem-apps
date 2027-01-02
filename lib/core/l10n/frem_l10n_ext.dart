import 'app_localizations.dart';

/// Complete 5-language (`id`, `en`, `ja`, `zh`, `ko`) localization extension
/// covering every studio tool, gallery sheet, settings segment, watermark control,
/// crop panel, collage tool, and preset backup/import UI.
extension FremL10nExt on AppLocalizations {
  String get trWorkspace => _t(id: 'Mode Ruang Kerja', en: 'Workspace mode', ja: 'ワークスペースモード', zh: '工作区模式', ko: '작업 공간 모드');
  String get trChooseWorkspace => _t(id: 'Pilih ruang kerja', en: 'Choose a workspace', ja: 'ワークスペースを選択', zh: '选择工作区', ko: '작업 공간 선택');
  String get trWorkspaceHint => _t(id: 'Keduanya gratis. Ketuk untuk memilih. Kamu bisa beralih kapan saja di Pengaturan.', en: 'Both are free. Tap to choose. Switch anytime in Settings.', ja: 'どちらも無料です。タップして選択し、設定でいつでも変更できます。', zh: '两种模式均免费。点按选择，可随时在设置中切换。', ko: '두 모드 모두 무료입니다. 탭하여 선택하고 설정에서 언제든지 변경하세요.');
  String get trBasicTools => _t(id: 'Edit cepat dengan preset, cahaya, warna, dan potong foto.', en: 'Quick edits with presets, light, color, and crop.', ja: 'プリセット、明るさ、色、切り抜きで手軽に編集。', zh: '使用预设、光线、色彩和裁剪快速编辑。', ko: '프리셋, 밝기, 색상, 자르기로 빠르게 편집하세요.');
  String get trStudioTools => _t(id: 'Kontrol lengkap dengan kurva RGB, masking, dan Canvas.', en: 'Full control with RGB curves, masking, and Canvas.', ja: 'RGBカーブ、マスク、Canvasで細かく調整。', zh: '使用 RGB 曲线、蒙版和 Canvas 精细调整。', ko: 'RGB 곡선, 마스킹, Canvas로 세밀하게 조정하세요.');
  String get trWorkspaceFailed => _t(id: 'Pilihan gagal disimpan. Coba lagi.', en: 'Could not save your choice. Try again.', ja: '保存できませんでした。再試行してください。', zh: '无法保存，请重试。', ko: '저장하지 못했습니다. 다시 시도하세요.');
  String get trOpenCamera => _t(
    id: 'Buka kamera', en: 'Open camera', ja: 'カメラを開く',
    zh: '打开相机', ko: '카메라 열기',
  );

  String get trCameraPermission => _t(
    id: 'Izinkan akses kamera untuk Frem di pengaturan perangkat.',
    en: 'Allow camera access for Frem in device settings.',
    ja: '端末設定でFremのカメラへのアクセスを許可してください。',
    zh: '请在设备设置中允许 Frem 使用相机。',
    ko: '기기 설정에서 Frem의 카메라 접근을 허용하세요.',
  );

  String get trCameraFailed => _t(
    id: 'Foto tidak dapat diambil atau disimpan. Coba lagi.',
    en: 'Could not take or save the photo. Try again.',
    ja: '撮影または保存できませんでした。もう一度お試しください。',
    zh: '无法拍摄或保存照片，请重试。',
    ko: '사진을 찍거나 저장할 수 없습니다. 다시 시도하세요.',
  );

  String _t({
    required String id,
    required String en,
    required String ja,
    required String zh,
    required String ko,
  }) {
    final lang = localeName.split('_').first.toLowerCase();
    return switch (lang) {
      'en' => en,
      'ja' => ja,
      'zh' => zh,
      'ko' => ko,
      _ => id,
    };
  }

  // Common actions
  String get trImport => _t(id: 'Impor', en: 'Import', ja: 'インポート', zh: '导入', ko: '가져오기');
  String get trExport => _t(id: 'Ekspor', en: 'Export', ja: '書き出し', zh: '导出', ko: '내보내기');
  String get trShare => _t(id: 'Bagikan', en: 'Share', ja: '共有', zh: '分享', ko: '공유');
  String get trSave => _t(id: 'Simpan', en: 'Save', ja: '保存', zh: '保存', ko: '저장');
  String get trDelete => _t(id: 'Hapus', en: 'Delete', ja: '削除', zh: '删除', ko: '삭제');
  String get trCancel => _t(id: 'Batal', en: 'Cancel', ja: 'キャンセル', zh: '取消', ko: '취소');
  String get trDone => _t(id: 'Selesai', en: 'Done', ja: '完了', zh: '完成', ko: '완료');
  String get trReset => _t(id: 'Reset', en: 'Reset', ja: 'リセット', zh: '重置', ko: '초기화');
  String get trOpen => _t(id: 'Buka', en: 'Open', ja: '開く', zh: '打开', ko: '열기');
  String get trCopy => _t(id: 'Salin', en: 'Copy', ja: 'コピー', zh: '复制', ko: '복사');
  String get trCopied => _t(id: 'Tersalin', en: 'Copied', ja: 'コピー済み', zh: '已复制', ko: '복사됨');
  String get trPaste => _t(id: 'Tempel', en: 'Paste', ja: 'ペースト', zh: '粘贴', ko: '붙여넣기');
  String get trPasteEdits => _t(id: 'Tempelkan', en: 'Paste edits', ja: '編集を貼付', zh: '粘贴编辑', ko: '편집 붙여넣기');
  String get trPastePreset => _t(id: 'Tempel preset', en: 'Paste preset', ja: 'プリセット貼付', zh: '粘贴预设', ko: '프리셋 붙여넣기');
  String get trCopyPreset => _t(id: 'Salin Preset', en: 'Copy Preset', ja: 'プリセットをコピー', zh: '复制预设', ko: '프리셋 복사');
  String get trInfo => _t(id: 'Info', en: 'Info', ja: '情報', zh: '信息', ko: '정보');
  String get trDetail => _t(id: 'Detail', en: 'Details', ja: '詳細', zh: '详情', ko: '상세');
  String get trPick => _t(id: 'Pilih', en: 'Choose', ja: '選択', zh: '选择', ko: '선택');
  String get trChange => _t(id: 'Ganti', en: 'Change', ja: '変更', zh: '更换', ko: '변경');
  String get trSeeMore => _t(id: 'Lihat Selengkapnya', en: 'See More', ja: 'もっと見る', zh: '查看更多', ko: '더 보기');
  String get trPhotos => _t(id: 'Foto', en: 'Photos', ja: '枚', zh: '张照片', ko: '장의 사진');
  String get trSelectedCountSuffix => _t(id: 'dipilih', en: 'selected', ja: '件選択', zh: '已选择', ko: '선택됨');
  String get trBackHome => _t(id: 'Kembali ke Beranda', en: 'Back to Home', ja: 'ホームへ戻る', zh: '返回首页', ko: '홈으로 돌아가기');

  // Home Screen & 6 Studio Tools
  String get trStudioFeatures => _t(id: 'Fitur Studio', en: 'Studio Tools', ja: 'スタジオ機能', zh: '工作室工具', ko: '스튜디오 도구');
  String get trQuickTools => _t(id: 'Alat cepat', en: 'Quick tools', ja: 'クイックツール', zh: '快捷工具', ko: '빠른 도구');
  String get trSevenTools => _t(id: '7 Alat', en: '7 Tools', ja: '7ツール', zh: '7项工具', ko: '7개 도구');
  String get trCanvasHint => _t(id: 'Buat desain atau lanjutkan proyek', en: 'Create a design or resume a project', ja: 'デザインを作成・再開', zh: '创建设计或继续项目', ko: '디자인 만들기 또는 프로젝트 이어가기');
  String get trNoRecentEdits => _t(id: 'Belum ada hasil edit', en: 'No recent edits yet', ja: '最近の編集はありません', zh: '暂无最近编辑', ko: '최근 편집 항목 없음');
  String get trNoRecentEditsDesc => _t(
        id: 'Pilih foto dari perangkat atau gunakan salah satu fitur studio di bawah untuk memulai.',
        en: 'Pick a photo from your device or launch one of the studio tools below to get started.',
        ja: '端末から写真を選ぶか、下のスタジオツールから編集を始めましょう。',
        zh: '从设备选择照片，或使用下方任意工作室工具开始编辑。',
        ko: '기기에서 사진을 선택하거나 아래 스튜디오 도구를 사용해 시작하세요.',
      );
  String get trChoosePhoto => _t(id: 'Pilih Foto', en: 'Choose Photo', ja: '写真を選ぶ', zh: '选择照片', ko: '사진 선택');
  String get trUseLatestPhoto => _t(id: 'Gunakan Foto Terakhir', en: 'Use Latest Photo', ja: '最新の写真を使う', zh: '使用最近照片', ko: '최근 사진 사용');
  String get trPickNewPhoto => _t(id: 'Pilih Foto Baru dari Perangkat', en: 'Pick New Photo from Device', ja: '端末から新しい写真を選ぶ', zh: '从设备选择新照片', ko: '기기에서 새 사진 선택');
  String get trCollageFailed => _t(id: 'Kolase gagal disimpan. Periksa ruang penyimpanan dan foto sumber.', en: 'Could not save collage. Check storage and source photos.', ja: 'コラージュを保存できません。空き容量と元の写真を確認してください。', zh: '拼图保存失败，请检查存储空间和原始照片。', ko: '콜라주를 저장하지 못했습니다. 저장 공간과 원본 사진을 확인하세요.');
  String get trToolCollage => _t(id: 'Kolase', en: 'Collage', ja: 'コラージュ', zh: '拼图', ko: '콜라주');
  String get trToolCollageSub => _t(id: 'Gabung 2–4 foto', en: 'Combine 2–4 photos', ja: '2〜4枚を結合', zh: '拼接2–4张照片', ko: '사진 2~4장 합치기');
  String get trToolAutoLight => _t(id: 'Cahaya Otomatis', en: 'Auto Light', ja: '自動補正', zh: '自动光效', ko: '자동 조명');
  String get trToolAutoLightSub => _t(id: 'Koreksi EV & nada', en: 'Balance EV & tone', ja: '露出とトーン補正', zh: '自动校正曝光与色调', ko: '노출 및 톤 보정');
  String get trToolColor => _t(id: 'Setel Warna', en: 'Color Grade', ja: 'カラー調整', zh: '色彩调整', ko: '색상 보정');
  String get trToolColorSub => _t(id: 'HSL & temperatur', en: 'HSL & temperature', ja: 'HSL・色温度', zh: 'HSL与色温', ko: 'HSL 및 색온도');
  String get trToolRetouch => _t(id: 'Poles Wajah', en: 'Face Retouch', ja: '美肌補正', zh: '人像润饰', ko: '얼굴 보정');
  String get trToolRetouchSub => _t(id: 'Haluskan & cerahkan', en: 'Smooth & brighten', ja: '滑らか＆明るく', zh: '磨皮与提亮', ko: '피부 보정 및 밝기');
  String get trToolPresets => _t(id: 'Kelola Preset', en: 'Manage Presets', ja: 'プリセット管理', zh: '管理预设', ko: '프리셋 관리');
  String get trToolPresetsSub => _t(id: 'preset siap', en: 'presets ready', ja: '件利用可能', zh: '个可用预设', ko: '개 프리셋 준비됨');
  String get trToolBgRemoval => _t(id: 'Hapus Latar', en: 'Remove BG', ja: '背景切り抜き', zh: '抠图去背景', ko: '배경 제거');
  String get trToolBgRemovalSub => _t(id: 'Potong & ganti warna', en: 'Cutout & swap color', ja: '切り抜き＆背景色変更', zh: '发丝抠图换色', ko: '배경 분리 및 색상 변경');

  // Copied Preset Banner
  String get trPresetCopiedPrefix => _t(id: 'Preset tersalin:', en: 'Preset copied:', ja: 'コピー済みプリセット:', zh: '已复制预设:', ko: '복사된 프리셋:');
  String get trPresetCopiedHint => _t(
        id: 'Tahan foto di Galeri atau Hasil Edit untuk menempelkan preset',
        en: 'Long-press photos in Gallery or Edits to paste this preset',
        ja: 'ギャラリーまたは編集一覧で写真を長押ししてペーストできます',
        zh: '在图库或已编辑列表中长按照片即可粘贴此预设',
        ko: '갤러리 또는 편집 목록에서 사진을 길게 눌러 프리셋을 붙여넣으세요',
      );

  // Edit Hub
  String get trStudioReady => _t(id: 'Studio Editor Siap', en: 'Studio Editor Ready', ja: 'エディター準備完了', zh: '编辑器已就绪', ko: '스튜디오 편집기 준비됨');
  String get trStudioReadyDesc => _t(
        id: 'Pilih foto dari galeri perangkat Anda untuk mulai mengedit cahaya, kurva RGB, HSL, crop, optika lensa, dan RAW.',
        en: 'Pick a photo from your device to edit light, RGB curves, HSL, crop, lens optics, and RAW.',
        ja: '端末から写真を選んで、光・RGBカーブ・HSL・切り抜き・レンズ補正を編集できます。',
        zh: '从设备选择照片，即可调整光效、RGB曲线、HSL、裁剪、镜头与RAW。',
        ko: '기기에서 사진을 선택해 조명, RGB 커브, HSL, 자르기, 렌즈 및 RAW를 편집하세요.',
      );
  String get trChooseDevicePhoto => _t(id: 'Pilih Foto dari Perangkat', en: 'Pick Photo from Device', ja: '端末から写真を選ぶ', zh: '从设备选择照片', ko: '기기에서 사진 선택');
  String get trRecentPresetsUsed => _t(id: 'Preset Terakhir', en: 'Last Used Preset', ja: '最近使ったプリセット', zh: '最近使用的预设', ko: '최근 사용한 프리셋');
  String get trUsedCount => _t(id: 'Digunakan', en: 'Used', ja: '件使用', zh: '已使用', ko: '사용됨');
  String get trNoRecentPresets => _t(
        id: 'Belum ada preset yang baru digunakan. Terapkan preset di Editor agar muncul di sini dan siap disalin.',
        en: 'No recently used presets yet. Apply a preset in the Editor to see and copy it here.',
        ja: '最近使ったプリセットはまだありません。エディターで適用するとここに表示されます。',
        zh: '暂无最近使用的预设。在编辑器中应用预设后将显示于此。',
        ko: '최근 사용한 프리셋이 없습니다. 편집기에서 프리셋을 적용하면 여기에 표시됩니다.',
      );
  String get trLatestDevicePhotos => _t(id: 'Foto Terbaru di Perangkat', en: 'Recent Device Photos', ja: '端末の最新写真', zh: '设备最新照片', ko: '기기 최근 사진');

  // Gallery
  String get trTabDevice => _t(id: 'Perangkat', en: 'Device', ja: '端末', zh: '设备', ko: '기기');
  String get trTabEdits => _t(id: 'Edit', en: 'Edits', ja: '編集済み', zh: '已编辑', ko: '편집됨');
  String get trDevicePhotos => _t(id: 'Foto di perangkat', en: 'Device photos', ja: '端末の写真', zh: '设备照片', ko: '기기 사진');
  String get trAllPhotos => _t(id: 'Semua foto', en: 'All photos', ja: 'すべての写真', zh: '所有照片', ko: '모든 사진');
  String get trFilterTitle => _t(id: 'Filter', en: 'Filter', ja: 'フィルター', zh: '筛选', ko: '필터');
  String get trRawFiles => _t(id: 'Mentah (RAW / DNG)', en: 'Raw (RAW / DNG)', ja: 'RAW / DNG', zh: '原始格式 (RAW / DNG)', ko: '원본 (RAW / DNG)');
  String get trPortraitPhotos => _t(id: 'Foto Potret', en: 'Portrait Photos', ja: '縦向き写真', zh: '竖屏照片', ko: '세로 사진');
  String get trLandscapePhotos => _t(id: 'Foto Lanskap', en: 'Landscape Photos', ja: '横向き写真', zh: '横屏照片', ko: '가로 사진');
  String get trCustomDateRange => _t(id: 'Rentang Tanggal Kustom', en: 'Custom Date Range', ja: 'カスタム期間', zh: '自定义日期范围', ko: '사용자 지정 기간');
  String get trAllDates => _t(id: 'Semua tanggal', en: 'All dates', ja: 'すべての日付', zh: '所有日期', ko: '모든 날짜');
  String get trEditBatch => _t(id: 'EDIT BATCH', en: 'BATCH EDIT', ja: '一括編集', zh: '批量编辑', ko: '일괄 편집');
  String get trViewOptions => _t(id: 'LIHAT OPSI', en: 'VIEW OPTIONS', ja: '表示オプション', zh: '视图选项', ko: '보기 옵션');
  String get trSquareGrid => _t(id: 'Kisi persegi', en: 'Square grid', ja: '正方形グリッド', zh: '方形网格', ko: '정사각형 격자');
  String get trJustifiedGrid => _t(id: 'Kisi Rata kiri-kanan', en: 'Justified grid', ja: '均等グリッド', zh: '自适应网格', ko: '맞춤 격자');
  String get trListView => _t(id: 'Tampilan Daftar (List)', en: 'List view', ja: 'リスト表示', zh: '列表视图', ko: '목록 보기');
  String get trGridSegmentation => _t(id: 'Segmentasi kisi', en: 'Grid segmentation', ja: '日付グループ化', zh: '网格分组', ko: '격자 날짜별 구분');
  String get trSegmentByDay => _t(id: 'Segmen menurut Hari', en: 'Segment by Day', ja: '日ごとに分類', zh: '按天分组', ko: '일별 구분');
  String get trSegmentByWeek => _t(id: 'Segmen menurut Minggu', en: 'Segment by Week', ja: '週ごとに分類', zh: '按周分组', ko: '주별 구분');
  String get trSegmentByMonth => _t(id: 'Segmen menurut Bulan', en: 'Segment by Month', ja: '月ごとに分類', zh: '按月分组', ko: '월별 구분');
  String get trByDay => _t(id: 'Per Hari', en: 'By Day', ja: '日別', zh: '按天', ko: '일별');
  String get trByWeek => _t(id: 'Per Minggu', en: 'By Week', ja: '週別', zh: '按周', ko: '주별');
  String get trByMonth => _t(id: 'Per Bulan', en: 'By Month', ja: '月別', zh: '按月', ko: '월별');
  String get trOpenFrom => _t(id: 'BUKA DARI', en: 'OPEN FROM', ja: '次から開く', zh: '打开来源', ko: '다음에서 열기');
  String get trSystemGallery => _t(id: 'Galeri Sistem', en: 'System Gallery', ja: 'システム写真', zh: '系统图库', ko: '시스템 갤러리');
  String get trAllEdits => _t(id: 'Semua Edit', en: 'All Edits', ja: 'すべての編集', zh: '全部已编辑', ko: '모든 편집본');
  String get trAlbums => _t(id: 'Album', en: 'Albums', ja: 'アルバム', zh: '相册', ko: '앨범');
  String get trChooseSourceAlbum => _t(id: 'Pilih Sumber & Album', en: 'Choose Source & Album', ja: 'ソースとアルバムを選択', zh: '选择来源与相册', ko: '소스 및 앨범 선택');
  String get trSaveAllToGallery => _t(id: 'Simpan Semua ke Galeri', en: 'Save All to Gallery', ja: 'すべてギャラリーに保存', zh: '全部保存到图库', ko: '모두 갤러리에 저장');
  String get trNoEditsInSpace => _t(id: 'Belum ada foto di ruang Edit', en: 'No photos in Edits yet', ja: '編集スペースに写真がありません', zh: '编辑空间暂无照片', ko: '편집 공간에 사진이 없습니다');
  String get trDeleteFromEditsTitle => _t(id: 'Hapus dari Daftar Edit?', en: 'Delete from Edits?', ja: '編集一覧から削除しますか？', zh: '从已编辑列表删除？', ko: '편집 목록에서 삭제할까요?');
  String get trDeleteRawSafeNote => _t(
        id: 'File asli / RAW di galeri perangkat Anda tetap aman dan tidak akan terhapus.',
        en: 'Your original / RAW files in the device gallery stay completely safe and untouched.',
        ja: '端末ギャラリー内の元の写真・RAWファイルは削除されず安全に保持されます。',
        zh: '设备图库中的原始/RAW文件将保持完好，不会被删除。',
        ko: '기기 갤러리의 원본/RAW 파일은 안전하게 유지되며 삭제되지 않습니다.',
      );

  // Editor & Presets
  String get trTabEffects => _t(id: 'Efek', en: 'Effects', ja: '効果', zh: '效果', ko: '효과');
  String get trTabDetail => _t(id: 'Detail', en: 'Detail', ja: 'ディテール', zh: '细节', ko: '세부');
  String get trTabBokeh => _t(id: 'Bokeh', en: 'Lens Blur', ja: 'ボケ', zh: '镜头模糊', ko: '렌즈 흐림');
  String get trTabCrop => _t(id: 'Crop', en: 'Crop', ja: '切り抜き', zh: '裁剪', ko: '자르기');
  String get trTabRetouch => _t(id: 'Poles', en: 'Retouch', ja: '美肌', zh: '润饰', ko: '보정');
  String get trBlurIntensity => _t(id: 'Intensitas Blur', en: 'Blur Intensity', ja: 'ぼかし強度', zh: '模糊强度', ko: '흐림 강도');
  String get trBokehBoost => _t(id: 'Kilau Bokeh', en: 'Bokeh Boost', ja: '玉ボケ強調', zh: '散景光斑', ko: '보케 광택');
  String get trInvertFocus => _t(id: 'Balik Fokus (Blur Subjek)', en: 'Invert Focus', ja: 'フォーカス反転', zh: '反转焦点', ko: '초점 반전');
  String get trVerticalPerspective => _t(id: 'Perspektif Vertikal', en: 'Vertical Perspective', ja: '垂直パース', zh: '垂直透视', ko: '수직 원근');
  String get trHorizontalPerspective => _t(id: 'Perspektif Horizontal', en: 'Horizontal Perspective', ja: '水平パース', zh: '水平透视', ko: '수평 원근');
  String get trColorGrading3Way => _t(id: 'Grading 3-Way', en: '3-Way Grading', ja: '3ウェイ調色', zh: '三色调色', ko: '3-Way 그레이딩');
  String get trShadowsShort => _t(id: 'Bayangan', en: 'Shadows', ja: 'シャドウ', zh: '阴影', ko: '어두운 영역');
  String get trMidtonesShort => _t(id: 'Midtone', en: 'Midtones', ja: '中間調', zh: '中间调', ko: '중간 톤');
  String get trHighlightsShort => _t(id: 'Sorotan', en: 'Highlights', ja: 'ハイライト', zh: '高光', ko: '밝은 영역');
  String get trBalanceLabel => _t(id: 'Keseimbangan', en: 'Balance', ja: 'バランス', zh: '平衡', ko: '밸런스');
  String get trSnapshotsTitle => _t(id: 'Versi & Snapshot', en: 'Versions & Snapshots', ja: 'バージョン履歴', zh: '编辑版本快照', ko: '편집 버전 스냅샷');
  String get trSaveSnapshot => _t(id: 'Simpan Versi', en: 'Save Version', ja: 'バージョン保存', zh: '保存版本', ko: '버전 저장');
  String get trSplitLabel => _t(id: 'Split', en: 'Split', ja: '分割比較', zh: '分屏对比', ko: '분할 비교');
  String get trSegAutomationPerf => _t(id: 'Otomatisasi & Performa', en: 'Automation & Performance', ja: '自動化とパフォーマンス', zh: '自动化与性能', ko: '자동화 및 성능');
  String get trSaveCopyToDevice => _t(id: 'Simpan salinan ke perangkat', en: 'Save copy to device', ja: '端末にコピーを保存', zh: '保存副本到设备', ko: '기기에 사본 저장');
  String get trShowOptions => _t(id: 'Tampilkan opsi', en: 'View options', ja: '表示オプション', zh: '显示选项', ko: '보기 옵션');
  String get trCreatePreset => _t(id: 'Buat Preset', en: 'Create Preset', ja: 'プリセットを作成', zh: '创建预设', ko: '프리셋 만들기');
  String get trCopySettings => _t(id: 'Salin Preset / Pengaturan', en: 'Copy Preset / Settings', ja: 'プリセット・設定をコピー', zh: '复制预设/设置', ko: '프리셋 / 설정 복사');
  String get trPasteSettings => _t(id: 'Tempelkan Preset / Pengaturan', en: 'Paste Preset / Settings', ja: 'プリセット・設定を貼付', zh: '粘贴预设/设置', ko: '프리셋 / 설정 붙여넣기');
  String get trResetAllEdits => _t(id: 'Reset Semua Edit', en: 'Reset All Edits', ja: 'すべての編集をリセット', zh: '重置全部编辑', ko: '모든 편집 초기화');
  String get trSelectAll => _t(id: 'Pilih Semua', en: 'Select All', ja: 'すべて選択', zh: '全选', ko: '모두 선택');
  String get trEffectsBasic => _t(id: 'Dasar', en: 'Basic', ja: '基本', zh: '基础', ko: '기본');
  String get trEffectsAdvanced => _t(id: 'Kompleks', en: 'Advanced', ja: '高度', zh: '进阶', ko: '고급');
  String get trProControlBadge => _t(id: 'Kontrol Pro', en: 'Pro Controls', ja: 'プロ設定', zh: '专业控制', ko: '프로 제어');
  String get trTexture => _t(id: 'Tekstur', en: 'Texture', ja: 'テクスチャ', zh: '纹理', ko: '텍스처');
  String get trClarity => _t(id: 'Kejernihan', en: 'Clarity', ja: '明瞭度', zh: '清晰度', ko: '명료도');
  String get trDehaze => _t(id: 'Efek Kabut', en: 'Dehaze', ja: 'かすみの除去', zh: '去朦胧', ko: '디헤이즈');
  String get trVignette => _t(id: 'Vignette', en: 'Vignette', ja: 'ビネット', zh: '暗角', ko: '비네트');
  String get trGrain => _t(id: 'Grain', en: 'Grain', ja: '粒子', zh: '颗粒', ko: '그레인');
  String get trGlow => _t(id: 'Sinar', en: 'Glow', ja: 'グロー', zh: '柔光', ko: '글로우');
  String get trSharpen => _t(id: 'Menajamkan', en: 'Sharpen', ja: 'シャープ', zh: '锐化', ko: '선명하게');
  String get trNoiseReduction => _t(id: 'Noise', en: 'Noise', ja: 'ノイズ軽減', zh: '减少杂色', ko: '노이즈 감소');
  String get trColorNoiseReduction => _t(id: 'Noise Warna', en: 'Color Noise', ja: 'カラーノイズ', zh: '减少颜色杂色', ko: '색상 노이즈');
  String get trSwipePhotosHint => _t(
        id: 'Geser kiri/kanan untuk ganti foto',
        en: 'Swipe left/right to switch photo',
        ja: '左右スワイプで写真を切替',
        zh: '左右滑动切换照片',
        ko: '좌우 스와이프로 사진 전환',
      );
  String get trPrevPhoto => _t(id: 'Foto Sebelumnya', en: 'Previous Photo', ja: '前の写真', zh: '上一张照片', ko: '이전 사진');
  String get trNextPhoto => _t(id: 'Foto Berikutnya', en: 'Next Photo', ja: '次の写真', zh: '下一张照片', ko: '다음 사진');
  String get trBeforeShort => _t(id: 'Asli', en: 'Before', ja: '編集前', zh: '原图', ko: '전');
  String get trAfterShort => _t(id: 'Hasil', en: 'After', ja: '編集後', zh: '效果', ko: '후');
  String get trSkinSmooth => _t(id: 'Haluskan Kulit', en: 'Smooth Skin', ja: '美肌スムース', zh: '磨皮', ko: '피부 보정');
  String get trFaceBrighten => _t(id: 'Cerahkan Wajah', en: 'Brighten Face', ja: '顔を明るく', zh: '面部提亮', ko: '얼굴 밝기');
  String get trWarmGlow => _t(id: 'Rona Hangat', en: 'Warm Glow', ja: '温かみトーン', zh: '暖色光泽', ko: '따뜻한 윤기');
  String get trSoftenShadows => _t(id: 'Haluskan Bayangan', en: 'Soften Shadows', ja: '影をやわらげる', zh: '柔化阴影', ko: '그림자 완화');
  String get trCategoryPortrait => _t(id: 'Potret', en: 'Portrait', ja: 'ポートレート', zh: '人像', ko: '인물');
  String get trCategoryCinema => _t(id: 'Sinema', en: 'Cinema', ja: 'シネマ', zh: '电影', ko: '시네마');
  String get trCustomPresets => _t(id: 'Preset Kustom', en: 'Custom Presets', ja: 'カスタムプリセット', zh: '自定义预设', ko: '사용자 프리셋');
  String get trBuiltInPresets => _t(id: 'Preset Bawaan Studio', en: 'Studio Built-in Presets', ja: 'スタジオ標準プリセット', zh: '工作室内置预设', ko: '스튜디오 기본 프리셋');
  String get trDeletePresetTitle => _t(id: 'Hapus Preset', en: 'Delete Preset', ja: 'プリセットを削除', zh: '删除预设', ko: '프리셋 삭제');
  String get trRenamePreset => _t(id: 'Ubah Nama Preset', en: 'Rename Preset', ja: 'プリセット名を変更', zh: '重命名预设', ko: '프리셋 이름 변경');
  String get trSaveCustomPreset => _t(id: 'Simpan Preset Kustom', en: 'Save Custom Preset', ja: 'カスタムプリセットを保存', zh: '保存自定义预设', ko: '사용자 프리셋 저장');
  String get trCropHint => _t(
        id: 'Geser sudut/sisi di foto untuk crop manual atau pilih rasio platform:',
        en: 'Drag corners/edges to crop freely or pick a platform template:',
        ja: '角や辺をドラッグして自由に切り抜くか、比率テンプレートを選択：',
        zh: '拖动边角自由裁剪，或选择社交平台比例模板：',
        ko: '모서리를 드래그해 자유롭게 자르거나 플랫폼 비율을 선택하세요:',
      );

  // Settings Segments & Details
  String get trSegWatermarkGrid => _t(id: 'Watermark & Komposisi', en: 'Watermark & Composition', ja: '透かし・構図', zh: '水印与构图', ko: '워터마크 및 구도');
  String get trSegPresetsBackup => _t(id: 'Preset & Cadangan', en: 'Presets & Backup', ja: 'プリセット・バックアップ', zh: '预设与备份', ko: '프리셋 및 백업');
  String get trSegAppearanceLang => _t(id: 'Tampilan & Bahasa', en: 'Appearance & Language', ja: '外観と言語', zh: '外观与语言', ko: '화면 및 언어');
  String get trSegStoragePrivacy => _t(id: 'Penyimpanan & Privasi', en: 'Storage & Privacy', ja: 'ストレージ・プライバシー', zh: '存储与隐私', ko: '저장공간 및 개인정보');
  String get trSegAboutUtil => _t(id: 'Tentang & Utilitas', en: 'About & Utilities', ja: 'アプリ情報・その他', zh: '关于与工具', ko: '정보 및 유틸리티');

  String get trDefaultResolution => _t(id: 'Resolusi Ekspor Default', en: 'Default Export Resolution', ja: 'デフォルト書き出し解像度', zh: '默认导出分辨率', ko: '기본 내보내기 해상도');
  String get trDefaultQuality => _t(id: 'Kualitas Kompresi Default', en: 'Default Compression Quality', ja: 'デフォルト圧縮品質', zh: '默认压缩质量', ko: '기본 압축 품질');
  String get trSaveAlbumFolder => _t(id: 'Folder Tujuan Simpan', en: 'Destination Save Album', ja: '保存先アルバム', zh: '保存目标相册', ko: '저장 앨범 폴더');
  String get trSaveAlbumSub => _t(id: 'Album galeri tempat hasil ekspor & kolase disimpan', en: 'Gallery album where exports & collages are saved', ja: '書き出し・コラージュを保存するアルバム', zh: '保存导出照片与拼图的图库相册', ko: '내보내기 및 콜라주가 저장되는 앨범');
  String get trExifPrivacy => _t(id: 'Sertakan Metadata EXIF (Privasi)', en: 'Include EXIF Metadata (Privacy)', ja: 'EXIFメタデータを含める', zh: '包含 EXIF 元数据（隐私）', ko: 'EXIF 메타데이터 포함(개인정보)');
  String get trLowRamMode => _t(id: 'Mode Hemat RAM (HP Entry-Level)', en: 'Low-RAM Mode (Entry-Level Phones)', ja: '省メモリモード（軽量端末向け）', zh: '低内存模式（入门机型）', ko: '저사양 RAM 절약 모드');
  String get trAutoWatermark => _t(id: 'Watermark / Tanda Air Otomatis', en: 'Automatic Watermark', ja: '自動ウォーターマーク', zh: '自动水印', ko: '자동 워터마크');
  String get trWatermarkTypeLabel => _t(id: 'Jenis Watermark', en: 'Watermark Type', ja: '透かしの種類', zh: '水印类型', ko: '워터마크 유형');
  String get trTextLabel => _t(id: 'Teks', en: 'Text', ja: 'テキスト', zh: '文字', ko: '텍스트');
  String get trPhotoLogoLabel => _t(id: 'Foto / Logo', en: 'Photo / Logo', ja: '画像・ロゴ', zh: '图片 / 标志', ko: '사진 / 로고');
  String get trWatermarkTextLabel => _t(id: 'Teks Watermark', en: 'Watermark Text', ja: '透かしテキスト', zh: '水印文字', ko: '워터마크 텍스트');
  String get trWatermarkPosPreview => _t(id: 'Posisi & Pratinjau (Geser Bebas)', en: 'Position & Preview (Drag Freely)', ja: '位置とプレビュー（自由にドラッグ）', zh: '位置与预览（自由拖动）', ko: '위치 및 미리보기 (자유 드래그)');
  String get trWatermarkSize => _t(id: 'Ukuran Watermark', en: 'Watermark Size', ja: '透かしサイズ', zh: '水印大小', ko: '워터마크 크기');
  String get trWatermarkOpacity => _t(id: 'Opasitas Watermark', en: 'Watermark Opacity', ja: '透かしの不透明度', zh: '水印不透明度', ko: '워터마크 투명도');
  String get trDefaultGrid => _t(id: 'Grid Komposisi Default Editor', en: 'Default Editor Composition Grid', ja: 'デフォルト構図グリッド', zh: '编辑器默认构图网格', ko: '기본 편집기 구도 그리드');
  String get trGridOff => _t(id: 'Mati', en: 'Off', ja: 'オフ', zh: '关闭', ko: '끄기');
  String get trBackupPresetsTitle => _t(id: 'Backup Preset Kustom', en: 'Backup Custom Presets', ja: 'カスタムプリセットを書き出し', zh: '备份自定义预设', ko: '사용자 프리셋 백업');
  String get trBackupPresetsSub => _t(id: 'Pilih preset & ekspor sebagai .json atau Adobe Lightroom .xmp', en: 'Choose presets & export as .json or Adobe Lightroom .xmp', ja: 'プリセットを選び .json または Lightroom .xmp で書き出し', zh: '勾选预设并导出为 .json 或 Adobe Lightroom .xmp', ko: '프리셋을 선택해 .json 또는 Adobe Lightroom .xmp로 내보내기');
  String get trImportPresetFileTitle => _t(id: 'Impor Preset (Upload File .json / .xmp)', en: 'Import Preset (Upload .json / .xmp)', ja: 'プリセットを読み込む (.json / .xmp)', zh: '导入预设（上传 .json / .xmp 文件）', ko: '프리셋 가져오기 (.json / .xmp 파일 업로드)');
  String get trImportPresetFileSub => _t(id: 'Mendukung file cadangan Frem (.json) & Adobe Lightroom (.xmp)', en: 'Supports Frem backup (.json) & Adobe Lightroom presets (.xmp)', ja: 'Frem (.json) と Adobe Lightroom (.xmp) に対応', zh: '支持 Frem 备份 (.json) 与 Adobe Lightroom 预设 (.xmp)', ko: 'Frem 백업(.json) 및 Adobe Lightroom(.xmp) 프리셋 지원');
  String get trAutoClean30Days => _t(id: 'Auto-Hapus Riwayat Lama (> 30 Hari)', en: 'Auto-Clean Old History (> 30 Days)', ja: '30日以上前の履歴を自動削除', zh: '自动清理旧历史（> 30天）', ko: '오래된 기록 자동 삭제 (30일 이상)');
  String get trShareAppTitle => _t(id: 'Bagikan Aplikasi Frem', en: 'Share Frem App', ja: 'Fremアプリを共有', zh: '分享 Frem 应用', ko: 'Frem 앱 공유');
  String get trResetSettingsTitle => _t(id: 'Reset Pengaturan ke Default', en: 'Reset Settings to Default', ja: '設定を初期化', zh: '恢复默认设置', ko: '설정 초기화');
  String get trVersion10 => _t(id: 'Versi 1.4.0-beta.3', en: 'Version 1.4.0-beta.3', ja: 'バージョン 1.4.0-beta.3', zh: '版本 1.4.0-beta.3', ko: '버전 1.4.0-beta.3');
  String get trAboutDescription => _t(
        id: 'Frem adalah studio foto untuk menyunting dan membagikan momen favoritmu. Atur cahaya dan warna, poles wajah, ganti latar, atau susun kolase. Simpan gaya editmu sebagai preset untuk foto berikutnya tanpa mengubah foto asli.',
        en: 'Frem is a photo studio for editing and sharing your favorite moments. Adjust light and color, retouch portraits, change backgrounds, or make collages. Save your edits as presets for future photos while keeping the originals intact.',
        ja: 'Fremは、お気に入りの瞬間を編集して共有できるフォトスタジオです。光や色の調整、ポートレートの補正、背景の変更、コラージュ作成ができます。元の写真を残したまま、編集内容をプリセットとして保存できます。',
        zh: 'Frem 是一款用于编辑和分享精彩瞬间的照片工作室。你可以调整光线和色彩、美化人像、更换背景或制作拼贴画。将编辑效果保存为预设，方便下次使用，同时保留原始照片。',
        ko: 'Frem은 소중한 순간을 편집하고 공유하는 사진 스튜디오입니다. 빛과 색을 조절하고 인물을 보정하거나 배경을 바꾸고 콜라주를 만들어 보세요. 원본을 유지하면서 편집 설정을 프리셋으로 저장할 수 있습니다.',
      );

  // Share sheet
  String get trSharePhotoToApps => _t(id: 'Bagikan Foto ke Sosmed / Aplikasi', en: 'Share Photo to Social / Apps', ja: 'SNS・他のアプリに写真を共有', zh: '分享照片到社交软件/应用', ko: 'SNS / 다른 앱으로 사진 공유');
  String get trSharePresetLink => _t(id: 'Bagikan Tautan Preset & Aplikasi', en: 'Share Preset & App Link', ja: 'プリセットとアプリのリンクを共有', zh: '分享预设与应用链接', ko: '프리셋 및 앱 링크 공유');
  String get trCopyLink => _t(id: 'Salin Tautan', en: 'Copy Link', ja: 'リンクをコピー', zh: '复制链接', ko: '링크 복사');
}
