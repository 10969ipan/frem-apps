# Komponen dan aset Frem

## Cakupan lisensi

Copyright © 2026–2027 10969ipan

SPDX-License-Identifier: GPL-3.0-only

Kode asli Frem, termasuk kode Dart, Kotlin, kode native, shader, skrip build, dan pengujian, dapat disalin, dimodifikasi, serta didistribusikan berdasarkan [GNU General Public License versi 3](LICENSE). Program ini disediakan tanpa jaminan sejauh diizinkan hukum. Hak cipta, lisensi, dan atribusi bawaan komponen lain tetap berlaku.

Inventaris ini mengacu pada sumber v1.4.0-beta.3. Periksa kembali saat versi paket atau aset berubah. Daftar ini tidak menyatakan bahwa seluruh isi APK dapat didistribusikan kembali berdasarkan GPL.

## Foto, desain, dan merek

- [Nama, ikon, dan logo Frem](TRADEMARK.md) mengikuti kebijakan identitas proyek.
- Foto di [assets/welcome](assets/welcome) dibuat dengan bantuan AI untuk layar sambutan dan pilihan ruang kerja.
- Gambar contoh di [assets/samples](assets/samples), materi dalam [Frem Desain Draft](Frem%20Desain%20Draft/), dan gambar di [docs/assets](docs/assets) dapat memuat karya pihak lain. Bukti izin untuk semua gambar belum tersedia di repositori. Pastikan hak penggunaan setiap gambar atau ganti dengan aset yang memiliki izin sebelum distribusi.
- Pernyataan GPL untuk kode tidak memberikan lisensi terpisah atas karya visual tersebut.

## Font

Kesembilan keluarga font di bawah ini menyertakan SIL Open Font License 1.1. Pertahankan pemberitahuan hak cipta dan teks lisensi masing-masing saat mendistribusikan font.

- [Abril Fatface](assets/fonts/abrilfatface/OFL.txt)
- [Anton](assets/fonts/anton/OFL.txt)
- [Bangers](assets/fonts/bangers/OFL.txt)
- [Bebas Neue](assets/fonts/bebasneue/OFL.txt)
- [Courgette](assets/fonts/courgette/OFL.txt)
- [Lobster](assets/fonts/lobster/OFL.txt)
- [Orbitron](assets/fonts/orbitron/OFL.txt)
- [Pacifico](assets/fonts/pacifico/OFL.txt)
- [Righteous](assets/fonts/righteous/OFL.txt)

## Android dan ML Kit

Graf dependensi Android diperiksa melalui konfigurasi Gradle `releaseRuntimeClasspath`. Komponen yang perlu diperhatikan meliputi AndroidX ExifInterface 1.4.2 serta pustaka berikut.

| Paket Android | Versi |
| --- | --- |
| com.google.mlkit:vision-common | 17.3.0 |
| com.google.mlkit:face-detection | 16.1.7 |
| com.google.mlkit:segmentation-selfie | 16.0.0-beta6 |
| com.google.android.gms:play-services-mlkit-subject-segmentation | 16.0.0-beta1 |

Lisensi MIT pada plugin Flutter ML Kit mencakup kode penghubung. SDK dan model Google mengikuti [ketentuan ML Kit](https://developers.google.com/ml-kit/terms) dan [ketentuan Google APIs](https://developers.google.com/terms). Kompatibilitas distribusi gabungan dengan GPL belum dikonfirmasi. Sebelum mendistribusikan APK turunan, tinjau persyaratan SDK, model, dan dependensi Android transitif. Tidak ada pengecualian penautan tambahan yang diberikan di sini.

## Flutter dan Dart

Versi paket tercatat di [pubspec.lock](pubspec.lock). APK Android menyertakan pemberitahuan Flutter dalam `assets/flutter_assets/NOTICES.Z`. Inventaris berikut mencakup dependensi langsung dan transitif dari graf paket aplikasi, termasuk paket untuk platform lain. Paket khusus pengembangan tidak disertakan. Tautan paket mengarah ke lisensi versi terkait. Untuk paket dengan beberapa pemberitahuan, baca seluruh berkas lisensinya.

| Paket | Versi | Lisensi / pemberitahuan |
| --- | --- | --- |
| archive | 4.8.3 | [MIT](https://pub.dev/packages/archive/versions/4.8.3/license) |
| args | 2.7.0 | [BSD-3-Clause](https://pub.dev/packages/args/versions/2.7.0/license) |
| async | 2.13.1 | [BSD-3-Clause](https://pub.dev/packages/async/versions/2.13.1/license) |
| characters | 1.4.1 | [BSD-3-Clause](https://pub.dev/packages/characters/versions/1.4.1/license) |
| cli_util | 0.6.2 | [BSD-3-Clause](https://pub.dev/packages/cli_util/versions/0.6.2/license) |
| clock | 1.1.2 | [Apache-2.0](https://pub.dev/packages/clock/versions/1.1.2/license) |
| code_assets | 1.2.1 | [BSD-3-Clause](https://pub.dev/packages/code_assets/versions/1.2.1/license) |
| collection | 1.19.1 | [BSD-3-Clause](https://pub.dev/packages/collection/versions/1.19.1/license) |
| convert | 3.1.2 | [BSD-3-Clause](https://pub.dev/packages/convert/versions/3.1.2/license) |
| cross_file | 0.3.5+5 | [BSD-3-Clause](https://pub.dev/packages/cross_file/versions/0.3.5+5/license) |
| crypto | 3.0.8 | [BSD-3-Clause](https://pub.dev/packages/crypto/versions/3.0.8/license) |
| cupertino_icons | 1.0.9 | [MIT](https://pub.dev/packages/cupertino_icons/versions/1.0.9/license) |
| dbus | 0.7.15 | [MPL-2.0](https://pub.dev/packages/dbus/versions/0.7.15/license) |
| exif | 3.3.0 | [MIT](https://pub.dev/packages/exif/versions/3.3.0/license) |
| ffi | 2.2.0 | [BSD-3-Clause](https://pub.dev/packages/ffi/versions/2.2.0/license) |
| file | 7.0.1 | [BSD-3-Clause](https://pub.dev/packages/file/versions/7.0.1/license) |
| file_picker | 11.0.3 | [MIT](https://pub.dev/packages/file_picker/versions/11.0.3/license) |
| file_selector_linux | 0.9.4+1 | [BSD-3-Clause](https://pub.dev/packages/file_selector_linux/versions/0.9.4+1/license) |
| file_selector_macos | 0.9.5+1 | [BSD-3-Clause](https://pub.dev/packages/file_selector_macos/versions/0.9.5+1/license) |
| file_selector_platform_interface | 2.7.0 | [BSD-3-Clause](https://pub.dev/packages/file_selector_platform_interface/versions/2.7.0/license) |
| file_selector_windows | 0.9.3+6 | [BSD-3-Clause](https://pub.dev/packages/file_selector_windows/versions/0.9.3+6/license) |
| fixnum | 1.1.1 | [BSD-3-Clause](https://pub.dev/packages/fixnum/versions/1.1.1/license) |
| flutter | 0.0.0 | [Flutter BSD-3-Clause](https://github.com/flutter/flutter/blob/master/LICENSE) |
| flutter_localizations | 0.0.0 | [Flutter BSD-3-Clause](https://github.com/flutter/flutter/blob/master/LICENSE) |
| flutter_plugin_android_lifecycle | 2.0.35 | [BSD-3-Clause](https://pub.dev/packages/flutter_plugin_android_lifecycle/versions/2.0.35/license) |
| flutter_riverpod | 2.6.1 | [MIT](https://pub.dev/packages/flutter_riverpod/versions/2.6.1/license) |
| flutter_web_plugins | 0.0.0 | [Flutter BSD-3-Clause](https://github.com/flutter/flutter/blob/master/LICENSE) |
| gal | 2.3.3 | [BSD-3-Clause](https://pub.dev/packages/gal/versions/2.3.3/license) |
| go_router | 14.8.1 | [BSD-3-Clause](https://pub.dev/packages/go_router/versions/14.8.1/license) |
| google_mlkit_commons | 0.12.0 | [MIT](https://pub.dev/packages/google_mlkit_commons/versions/0.12.0/license) |
| google_mlkit_face_detection | 0.14.0 | [MIT](https://pub.dev/packages/google_mlkit_face_detection/versions/0.14.0/license) |
| google_mlkit_selfie_segmentation | 0.11.0 | [MIT](https://pub.dev/packages/google_mlkit_selfie_segmentation/versions/0.11.0/license) |
| google_mlkit_subject_segmentation | 0.1.0 | [MIT](https://pub.dev/packages/google_mlkit_subject_segmentation/versions/0.1.0/license) |
| hooks | 2.0.2 | [BSD-3-Clause](https://pub.dev/packages/hooks/versions/2.0.2/license) |
| http | 1.7.0 | [BSD-3-Clause](https://pub.dev/packages/http/versions/1.7.0/license) |
| http_parser | 4.1.3 | [BSD-3-Clause](https://pub.dev/packages/http_parser/versions/4.1.3/license) |
| image | 4.15.1 | [MIT](https://pub.dev/packages/image/versions/4.15.1/license) |
| image_picker | 1.2.4 | [BSD-3-Clause dan Apache-2.0](https://pub.dev/packages/image_picker/versions/1.2.4/license) |
| image_picker_android | 0.8.13+17 | [BSD-3-Clause dan Apache-2.0](https://pub.dev/packages/image_picker_android/versions/0.8.13+17/license) |
| image_picker_for_web | 3.1.1 | [BSD-3-Clause](https://pub.dev/packages/image_picker_for_web/versions/3.1.1/license) |
| image_picker_ios | 0.8.13+10 | [BSD-3-Clause dan Apache-2.0](https://pub.dev/packages/image_picker_ios/versions/0.8.13+10/license) |
| image_picker_linux | 0.2.2 | [BSD-3-Clause](https://pub.dev/packages/image_picker_linux/versions/0.2.2/license) |
| image_picker_macos | 0.2.2+1 | [BSD-3-Clause](https://pub.dev/packages/image_picker_macos/versions/0.2.2+1/license) |
| image_picker_platform_interface | 2.11.2 | [BSD-3-Clause](https://pub.dev/packages/image_picker_platform_interface/versions/2.11.2/license) |
| image_picker_windows | 0.2.2 | [BSD-3-Clause](https://pub.dev/packages/image_picker_windows/versions/0.2.2/license) |
| intl | 0.20.2 | [BSD-3-Clause](https://pub.dev/packages/intl/versions/0.20.2/license) |
| jni | 1.3.0 | [BSD-3-Clause](https://pub.dev/packages/jni/versions/1.3.0/license) |
| jni_flutter | 1.1.1 | [BSD-3-Clause](https://pub.dev/packages/jni_flutter/versions/1.1.1/license) |
| jni_util | 1.0.1 | [BSD-3-Clause](https://pub.dev/packages/jni_util/versions/1.0.1/license) |
| json_annotation | 4.12.0 | [BSD-3-Clause](https://pub.dev/packages/json_annotation/versions/4.12.0/license) |
| logging | 1.3.0 | [BSD-3-Clause](https://pub.dev/packages/logging/versions/1.3.0/license) |
| material_color_utilities | 0.13.0 | [Apache-2.0](https://pub.dev/packages/material_color_utilities/versions/0.13.0/license) |
| material_symbols_icons | 4.2960.0 | [Apache-2.0](https://pub.dev/packages/material_symbols_icons/versions/4.2960.0/license) |
| meta | 1.17.0 | [BSD-3-Clause](https://pub.dev/packages/meta/versions/1.17.0/license) |
| mime | 2.1.0 | [BSD-3-Clause](https://pub.dev/packages/mime/versions/2.1.0/license) |
| objective_c | 9.5.0 | [BSD-3-Clause](https://pub.dev/packages/objective_c/versions/9.5.0/license) |
| package_config | 3.0.0 | [BSD-3-Clause](https://pub.dev/packages/package_config/versions/3.0.0/license) |
| path | 1.9.1 | [BSD-3-Clause](https://pub.dev/packages/path/versions/1.9.1/license) |
| path_provider | 2.1.6 | [BSD-3-Clause](https://pub.dev/packages/path_provider/versions/2.1.6/license) |
| path_provider_android | 2.3.1 | [BSD-3-Clause](https://pub.dev/packages/path_provider_android/versions/2.3.1/license) |
| path_provider_foundation | 2.6.0 | [BSD-3-Clause](https://pub.dev/packages/path_provider_foundation/versions/2.6.0/license) |
| path_provider_linux | 2.2.2 | [BSD-3-Clause](https://pub.dev/packages/path_provider_linux/versions/2.2.2/license) |
| path_provider_platform_interface | 2.1.3 | [BSD-3-Clause](https://pub.dev/packages/path_provider_platform_interface/versions/2.1.3/license) |
| path_provider_windows | 2.3.0 | [BSD-3-Clause](https://pub.dev/packages/path_provider_windows/versions/2.3.0/license) |
| petitparser | 7.0.2 | [MIT](https://pub.dev/packages/petitparser/versions/7.0.2/license) |
| photo_manager | 3.13.0 | [Apache-2.0](https://pub.dev/packages/photo_manager/versions/3.13.0/license) |
| platform | 3.1.6 | [BSD-3-Clause](https://pub.dev/packages/platform/versions/3.1.6/license) |
| plugin_platform_interface | 2.1.8 | [BSD-3-Clause](https://pub.dev/packages/plugin_platform_interface/versions/2.1.8/license) |
| posix | 6.5.4 | [MIT](https://pub.dev/packages/posix/versions/6.5.4/license) |
| pub_semver | 2.2.1 | [BSD-3-Clause](https://pub.dev/packages/pub_semver/versions/2.2.1/license) |
| record_use | 0.6.0 | [BSD-3-Clause](https://pub.dev/packages/record_use/versions/0.6.0/license) |
| riverpod | 2.6.1 | [MIT](https://pub.dev/packages/riverpod/versions/2.6.1/license) |
| share_plus | 10.1.4 | [BSD-3-Clause](https://pub.dev/packages/share_plus/versions/10.1.4/license) |
| share_plus_platform_interface | 5.0.2 | [BSD-3-Clause](https://pub.dev/packages/share_plus_platform_interface/versions/5.0.2/license) |
| shared_preferences | 2.5.6 | [BSD-3-Clause](https://pub.dev/packages/shared_preferences/versions/2.5.6/license) |
| shared_preferences_android | 2.4.23 | [BSD-3-Clause](https://pub.dev/packages/shared_preferences_android/versions/2.4.23/license) |
| shared_preferences_foundation | 2.5.7 | [BSD-3-Clause](https://pub.dev/packages/shared_preferences_foundation/versions/2.5.7/license) |
| shared_preferences_linux | 2.4.1 | [BSD-3-Clause](https://pub.dev/packages/shared_preferences_linux/versions/2.4.1/license) |
| shared_preferences_platform_interface | 2.4.2 | [BSD-3-Clause](https://pub.dev/packages/shared_preferences_platform_interface/versions/2.4.2/license) |
| shared_preferences_web | 2.4.3 | [BSD-3-Clause](https://pub.dev/packages/shared_preferences_web/versions/2.4.3/license) |
| shared_preferences_windows | 2.4.1 | [BSD-3-Clause](https://pub.dev/packages/shared_preferences_windows/versions/2.4.1/license) |
| sky_engine | 0.0.0 | [Flutter engine, beragam lisensi](https://github.com/flutter/flutter/tree/master/engine) |
| source_span | 1.10.2 | [BSD-3-Clause](https://pub.dev/packages/source_span/versions/1.10.2/license) |
| sprintf | 7.0.0 | [BSD-2-Clause](https://pub.dev/packages/sprintf/versions/7.0.0/license) |
| stack_trace | 1.12.1 | [BSD-3-Clause](https://pub.dev/packages/stack_trace/versions/1.12.1/license) |
| state_notifier | 1.0.0 | [MIT](https://pub.dev/packages/state_notifier/versions/1.0.0/license) |
| string_scanner | 1.4.1 | [BSD-3-Clause](https://pub.dev/packages/string_scanner/versions/1.4.1/license) |
| term_glyph | 1.2.2 | [BSD-3-Clause](https://pub.dev/packages/term_glyph/versions/1.2.2/license) |
| typed_data | 1.4.0 | [BSD-3-Clause](https://pub.dev/packages/typed_data/versions/1.4.0/license) |
| url_launcher_linux | 3.2.3 | [BSD-3-Clause](https://pub.dev/packages/url_launcher_linux/versions/3.2.3/license) |
| url_launcher_platform_interface | 2.3.2 | [BSD-3-Clause](https://pub.dev/packages/url_launcher_platform_interface/versions/2.3.2/license) |
| url_launcher_web | 2.4.3 | [BSD-3-Clause](https://pub.dev/packages/url_launcher_web/versions/2.4.3/license) |
| url_launcher_windows | 3.1.6 | [BSD-3-Clause](https://pub.dev/packages/url_launcher_windows/versions/3.1.6/license) |
| uuid | 4.7.0 | [MIT](https://pub.dev/packages/uuid/versions/4.7.0/license) |
| vector_math | 2.2.0 | [BSD-3-Clause](https://pub.dev/packages/vector_math/versions/2.2.0/license) |
| web | 1.1.1 | [BSD-3-Clause](https://pub.dev/packages/web/versions/1.1.1/license) |
| win32 | 5.15.0 | [BSD-3-Clause](https://pub.dev/packages/win32/versions/5.15.0/license) |
| xdg_directories | 1.1.0 | [BSD-3-Clause](https://pub.dev/packages/xdg_directories/versions/1.1.0/license) |
| xml | 7.0.1 | [MIT](https://pub.dev/packages/xml/versions/7.0.1/license) |
| yaml | 3.1.4 | [MIT](https://pub.dev/packages/yaml/versions/3.1.4/license) |
