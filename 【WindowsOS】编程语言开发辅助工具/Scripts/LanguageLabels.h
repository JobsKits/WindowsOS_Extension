// LanguageLabels.h | JobsLanguageTools
// Created by Jobs on 2026年12月21日，星期一.
// 顺序与面板语言标识、译文一致。原生扩展不加载 PowerShell。
#pragma once
#include <string>
namespace JobsLanguage {
static constexpr const char* Locales[] = {"zh-Hans","zh-Hant","en","bo","ja","fr","es","de","ru","ko"};
inline const wchar_t* Title(const wchar_t* source, size_t index) {
    if (index == 0 || index >= 10) return source;
    static constexpr const wchar_t* labels[][10] = {
        {L"🦀 Rust 开发辅助工具", L"🦀 Rust 開發輔助工具", L"🦀 Rust development tools", L"🦀 Rust གསར་སྤེལ་ལག་ཆ།", L"🦀 Rust 開発ツール", L"🦀 Outils de développement Rust", L"🦀 Herramientas de desarrollo de Rust", L"🦀 Rust-Entwicklungswerkzeuge", L"🦀 Инструменты разработки Rust", L"🦀 Rust 개발 도구"},
        {L"🩺 工具链体检", L"🩺 工具鏈健檢", L"🩺 Check toolchain", L"🩺 ལག་ཆའི་རྒྱུད་ལ་བརྟག་པ།", L"🩺 ツールチェーンを診断", L"🩺 Vérifier la chaîne d’outils", L"🩺 Comprobar la cadena de herramientas", L"🩺 Toolchain prüfen", L"🩺 Проверить инструментарий", L"🩺 도구 모음 진단"},
        {L"📥 拉取依赖", L"📥 取得相依套件", L"📥 Fetch dependencies", L"📥 རྟེན་ཆ་ལེན་པ།", L"📥 依存関係を取得", L"📥 Récupérer les dépendances", L"📥 Obtener dependencias", L"📥 Abhängigkeiten abrufen", L"📥 Получить зависимости", L"📥 의존성 가져오기"},
        {L"🔍 检查代码", L"🔍 檢查程式碼", L"🔍 Check code", L"🔍 ཨང་རྟགས་ལ་བརྟག་པ།", L"🔍 コードをチェック", L"🔍 Vérifier le code", L"🔍 Comprobar código", L"🔍 Code prüfen", L"🔍 Проверить код", L"🔍 코드 검사"},
        {L"📦 调试构建", L"📦 偵錯建置", L"📦 Build for debugging", L"📦 ནོར་སེལ་ཆེད་བཟོ་བ།", L"📦 デバッグビルド", L"📦 Compiler pour le débogage", L"📦 Compilar para depuración", L"📦 Debug-Build erstellen", L"📦 Собрать для отладки", L"📦 디버그 빌드"},
        {L"🚀 发布构建", L"🚀 發行建置", L"🚀 Build for release", L"🚀 འགྲེམས་སྤེལ་ཆེད་བཟོ་བ།", L"🚀 リリースビルド", L"🚀 Compiler pour la publication", L"🚀 Compilar para distribución", L"🚀 Release-Build erstellen", L"🚀 Собрать для выпуска", L"🚀 릴리스 빌드"},
        {L"▶️ 运行项目", L"▶️ 執行專案", L"▶️ Run project", L"▶️ ལས་གཞི་འཁོར་སྐྱོད།", L"▶️ プロジェクトを実行", L"▶️ Exécuter le projet", L"▶️ Ejecutar proyecto", L"▶️ Projekt ausführen", L"▶️ Запустить проект", L"▶️ 프로젝트 실행"},
        {L"🧪 运行测试", L"🧪 執行測試", L"🧪 Run tests", L"🧪 ཚོད་ལྟ་བྱེད་པ།", L"🧪 テストを実行", L"🧪 Exécuter les tests", L"🧪 Ejecutar pruebas", L"🧪 Tests ausführen", L"🧪 Запустить тесты", L"🧪 테스트 실행"},
        {L"📐 检查格式", L"📐 檢查格式", L"📐 Check formatting", L"📐 རྣམ་གཞག་ལ་བརྟག་པ།", L"📐 書式をチェック", L"📐 Vérifier le formatage", L"📐 Comprobar formato", L"📐 Formatierung prüfen", L"📐 Проверить форматирование", L"📐 서식 검사"},
        {L"🔎 代码检查", L"🔎 程式碼檢測", L"🔎 Lint code", L"🔎 ཨང་རྟགས་སྐྱོན་བཤེར།", L"🔎 静的解析を実行", L"🔎 Analyser le code", L"🔎 Analizar código", L"🔎 Code analysieren", L"🔎 Выполнить статический анализ", L"🔎 정적 코드 분석"},
        {L"📚 生成文档", L"📚 產生文件", L"📚 Generate documentation", L"📚 ཡིག་ཆ་བཟོ་བ།", L"📚 ドキュメントを生成", L"📚 Générer la documentation", L"📚 Generar documentación", L"📚 Dokumentation erstellen", L"📚 Создать документацию", L"📚 문서 생성"},
        {L"🧹 清理构建产物", L"🧹 清理建置產物", L"🧹 Clean build output", L"🧹 བཟོ་སྐྲུན་ཐོན་རྫས་གཙང་སེལ།", L"🧹 ビルド出力を削除", L"🧹 Nettoyer les sorties de compilation", L"🧹 Limpiar resultados de compilación", L"🧹 Build-Ausgaben bereinigen", L"🧹 Очистить результаты сборки", L"🧹 빌드 출력 정리"},
        {L"☕ Java 开发辅助工具", L"☕ Java 開發輔助工具", L"☕ Java development tools", L"☕ Java གསར་སྤེལ་ལག་ཆ།", L"☕ Java 開発ツール", L"☕ Outils de développement Java", L"☕ Herramientas de desarrollo de Java", L"☕ Java-Entwicklungswerkzeuge", L"☕ Инструменты разработки Java", L"☕ Java 개발 도구"},
        {L"📥 解析依赖", L"📥 解析相依套件", L"📥 Resolve dependencies", L"📥 རྟེན་ཆ་ཐག་གཅོད།", L"📥 依存関係を解決", L"📥 Résoudre les dépendances", L"📥 Resolver dependencias", L"📥 Abhängigkeiten auflösen", L"📥 Разрешить зависимости", L"📥 의존성 해결"},
        {L"📦 构建项目", L"📦 建置專案", L"📦 Build project", L"📦 ལས་གཞི་བཟོ་བ།", L"📦 プロジェクトをビルド", L"📦 Compiler le projet", L"📦 Compilar proyecto", L"📦 Projekt erstellen", L"📦 Собрать проект", L"📦 프로젝트 빌드"},
        {L"🐹 Go 开发辅助工具", L"🐹 Go 開發輔助工具", L"🐹 Go development tools", L"🐹 Go གསར་སྤེལ་ལག་ཆ།", L"🐹 Go 開発ツール", L"🐹 Outils de développement Go", L"🐹 Herramientas de desarrollo de Go", L"🐹 Go-Entwicklungswerkzeuge", L"🐹 Инструменты разработки Go", L"🐹 Go 개발 도구"},
        {L"📥 下载依赖", L"📥 下載相依套件", L"📥 Download dependencies", L"📥 རྟེན་ཆ་ཕབ་ལེན།", L"📥 依存関係をダウンロード", L"📥 Télécharger les dépendances", L"📥 Descargar dependencias", L"📥 Abhängigkeiten herunterladen", L"📥 Скачать зависимости", L"📥 의존성 다운로드"},
        {L"🧩 整理依赖", L"🧩 整理相依套件", L"🧩 Tidy dependencies", L"🧩 རྟེན་ཆ་སྒྲིག་པ།", L"🧩 依存関係を整理", L"🧩 Organiser les dépendances", L"🧩 Organizar dependencias", L"🧩 Abhängigkeiten bereinigen", L"🧩 Упорядочить зависимости", L"🧩 의존성 정리"},
        {L"🔷 C++ 开发辅助工具", L"🔷 C++ 開發輔助工具", L"🔷 C++ development tools", L"🔷 C++ གསར་སྤེལ་ལག་ཆ།", L"🔷 C++ 開発ツール", L"🔷 Outils de développement C++", L"🔷 Herramientas de desarrollo de C++", L"🔷 C++-Entwicklungswerkzeuge", L"🔷 Инструменты разработки C++", L"🔷 C++ 개발 도구"},
        {L"⚙️ 配置构建", L"⚙️ 設定建置", L"⚙️ Configure build", L"⚙️ བཟོ་སྐྲུན་སྒྲིག་འགོད།", L"⚙️ ビルドを構成", L"⚙️ Configurer la compilation", L"⚙️ Configurar compilación", L"⚙️ Build konfigurieren", L"⚙️ Настроить сборку", L"⚙️ 빌드 구성"},
        {L"🔹 C 开发辅助工具", L"🔹 C 開發輔助工具", L"🔹 C development tools", L"🔹 C གསར་སྤེལ་ལག་ཆ།", L"🔹 C 開発ツール", L"🔹 Outils de développement C", L"🔹 Herramientas de desarrollo de C", L"🔹 C-Entwicklungswerkzeuge", L"🔹 Инструменты разработки C", L"🔹 C 개발 도구"},
        {L"💎 Ruby 开发辅助工具", L"💎 Ruby 開發輔助工具", L"💎 Ruby development tools", L"💎 Ruby གསར་སྤེལ་ལག་ཆ།", L"💎 Ruby 開発ツール", L"💎 Outils de développement Ruby", L"💎 Herramientas de desarrollo de Ruby", L"💎 Ruby-Entwicklungswerkzeuge", L"💎 Инструменты разработки Ruby", L"💎 Ruby 개발 도구"},
        {L"📥 安装依赖", L"📥 安裝相依套件", L"📥 Install dependencies", L"📥 རྟེན་ཆ་སྒྲིག་འཇུག", L"📥 依存関係をインストール", L"📥 Installer les dépendances", L"📥 Instalar dependencias", L"📥 Abhängigkeiten installieren", L"📥 Установить зависимости", L"📥 의존성 설치"},
        {L"🔍 检查依赖", L"🔍 檢查相依套件", L"🔍 Check dependencies", L"🔍 རྟེན་ཆ་ལ་བརྟག་པ།", L"🔍 依存関係をチェック", L"🔍 Vérifier les dépendances", L"🔍 Comprobar dependencias", L"🔍 Abhängigkeiten prüfen", L"🔍 Проверить зависимости", L"🔍 의존성 검사"},
        {L"📋 列出任务", L"📋 列出工作", L"📋 List tasks", L"📋 ལས་ཀའི་ཐོ་གཞུང་སྟོན་པ།", L"📋 タスクを一覧表示", L"📋 Lister les tâches", L"📋 Listar tareas", L"📋 Aufgaben auflisten", L"📋 Показать список задач", L"📋 작업 목록 보기"},
        {L"🐍 Python 开发辅助工具", L"🐍 Python 開發輔助工具", L"🐍 Python development tools", L"🐍 Python གསར་སྤེལ་ལག་ཆ།", L"🐍 Python 開発ツール", L"🐍 Outils de développement Python", L"🐍 Herramientas de desarrollo de Python", L"🐍 Python-Entwicklungswerkzeuge", L"🐍 Инструменты разработки Python", L"🐍 Python 개발 도구"},
        {L"🐍 创建虚拟环境", L"🐍 建立虛擬環境", L"🐍 Create virtual environment", L"🐍 རྟོག་བཟོས་ཁོར་ཡུག་བཟོ་བ།", L"🐍 仮想環境を作成", L"🐍 Créer un environnement virtuel", L"🐍 Crear entorno virtual", L"🐍 Virtuelle Umgebung erstellen", L"🐍 Создать виртуальное окружение", L"🐍 가상 환경 만들기"},
        {L"📦 构建分发包", L"📦 建置發行套件", L"📦 Build distribution packages", L"📦 འགྲེམས་སྤེལ་ཐུམ་བུ་བཟོ་བ།", L"📦 配布パッケージをビルド", L"📦 Créer les paquets de distribution", L"📦 Crear paquetes de distribución", L"📦 Distributionspakete erstellen", L"📦 Собрать пакеты для распространения", L"📦 배포 패키지 빌드"},
        {L"🧰 编程语言开发辅助工具", L"🧰 程式語言開發輔助工具", L"🧰 Programming language tools", L"🧰 བྱ་རིམ་སྐད་ཡིག་གསར་སྤེལ་ལག་ཆ།", L"🧰 プログラミング言語の開発ツール", L"🧰 Outils de programmation", L"🧰 Herramientas de programación", L"🧰 Programmierwerkzeuge", L"🧰 Инструменты программирования", L"🧰 프로그래밍 언어 개발 도구"},
    };
    for (const auto& row : labels) {
        if (std::wcscmp(row[0], source) == 0) return row[index];
    }
    return source;
}
}
